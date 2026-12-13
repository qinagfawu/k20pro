# raphael 移植踩坑记录

按遇到顺序记，每条都是**现象 → 原因 → 解法**。给后来者（和未来的自己）省时间。

---

## 一、机型与资料

### 1. 代号搞错：whyred 不是 K20 Pro
- **现象**：搜 `whyred` 出来的内核源码是 sdm636 的
- **原因**：`whyred` = 红米 Note 5 Pro（骁龙 636）；**K20 Pro / Mi 9T Pro = `raphael`**，至尊版 = `raphaelin`（855+）
- **解法**：认准 `raphael`；下游源码用 [UtsavBalar1231/kernel_xiaomi_raphael](https://github.com/UtsavBalar1231/kernel_xiaomi_raphael)

### 2. 社区成果能省一半命
- **现象**：准备手写 500 行设备树
- **解法**：pmOS/Nura 已有 raphael 主线 6.16.9 移植（屏幕/触摸/USB/3D/蓝牙都 works），直接拿他们的 dts（1086 行）+ 用他们验证过的驱动组合，比手写可靠得多
- 资源：[SM8150 主线内核树](https://gitlab.nura.eco/soc/qualcomm-sm8150/linux)（分支 `sm8150/6.17`）

### 3. GitLab 站点有 Anubis 反爬
- **现象**：`raw` 文件下载返回 HTML 挑战页；`git clone` 报 `schannel: CRYPT_E_REVOCATION_OFFLINE`
- **原因**：nura.eco 用 Anubis 挡爬虫；Windows git 的 schannel 后端吊销检查连不上网
- **解法**：
  ```sh
  git -c http.sslVerify=false clone --depth 1 --filter=blob:none --sparse https://gitlab.nura.eco/...
  git sparse-checkout set arch/arm64/boot/dts/qcom
  ```
  比抓 raw 靠谱得多

---

## 二、boot.img 格式

### 4. K20 Pro 是 header v1 + 未压缩内核
- **现象**：上游 `android-v2` 脚本拒绝，`android-legacy` 也拒绝
- **原因**：
  - `android-v2` 只写 header v2
  - `android-legacy` 只认 **gzip 内核**
  - 而 raphael 的 kernel 区是 `"UNCOMPRESSED_IMG"` 标记 + 未压缩 arm64 Image + 追加 DTB
- **解法**：写专用打包器 `tools/android-raphael.py`

### 5. 小米 Image 的 ARMd magic 不在 0x38
- **现象**：脚本断言 `image[56:60] == b"ARM\x64"` 失败
- **原因**：厂商内核在 Image 前多了一段，magic 在 **0x40**（原厂干净包甚至在 **0x4C**）；且不同版本偏移不同
- **解法**：接受 0x38/0x40 两种；**别依赖 magic 偏移来定位**，它只是完整性检查

### 6. 原厂 boot.img 的 ramdisk 是 0
- **现象**：从线刷包抠的原厂 `boot.img`，`ramdisk_size = 0`
- **原因**：Android 10 的 raphael 把 ramdisk 放在别处；Magisk 版才加了 ramdisk
- **解法**：用 **Magisk 版**当模板（已证明"带 ramdisk 且能启动"）

### 7. ramdisk 是未压缩 cpio，不是 gzip
- **现象**：`gzip.BadGzipFile: Not a gzipped file (b'\x07')`
- **原因**：小米的 ramdisk 直接以 `070701` 开头（未压缩 newc cpio）
- **解法**：先看前 6 字节，是 cpio 就原样用，只有真是 gzip 才解

### 8. payload 里塞自己的 DTB 会让 fdt-handoff 失效
- **现象**：内核起来了但没有内存映射 / 直接挂
- **原因**：`ARM64_FDT_HANDOFF` 只在**收到的树匹配** `/chosen/fdt-handoff` 时才切换到内建树。塞我们自己的 DTB（compatible `xiaomi,raphael`）→ 不匹配 → 内核拿那棵"裸"树启动
- **解法**：payload 保留**模板原有的厂商 DTB**（`qcom,sm8150-cdp` / `RAPHAEL`），让 handoff 生效

### 8b. 真正能启动的格式：gzip(Image) + 追加 DTB，header v0 ⭐
- **现象**：用小米模板（header v1 + UNCOMPRESSED_IMG）怎么都起不来；用 mkbootimg 的 v0 也起不来
- **真相**：拿 pmOS 那个**实测能启动**的 boot.img 拆开看，它的 kernel 区是
  ```
  gzip(Image 45.3 MB) + 追加 DTB (102 KB, compatible "xiaomi,raphael")
  ```
  头部 `header_version = 0`、`kernel_addr = 0x8000`、无 AVB footer。
  单用 `mkbootimg --kernel Image.gz` 少了**追加 DTB**这一步，内核拿不到设备树。
- **解法**：
  ```sh
  cat Image.gz raphael.dtb > kernel-with-dtb
  mkbootimg --kernel kernel-with-dtb --ramdisk initramfs.cpio.gz \
    --kernel_offset 0x8000 --ramdisk_offset 0x1000000 --tags_offset 0x100 \
    --pagesize 4096 --header_version 0 \
    --cmdline "console=ttyMSM0,115200 earlycon=msm_geni_serial,0xa90000"
  ```
- **验证技巧**：`gzip.decompress` 报 `Not a gzipped file (b'\xd0\r')` 就是"gzip 后面紧跟 FDT"的信号，用 `zlib.decompressobj(31)` 取 `unused_data`

### 8c. 最有效的一步：先刷社区验证过的镜像
- 把 [GengWei1997/Nura-raphael-ci](https://github.com/GengWei1997/Nura-raphael-ci) release 里的 `boot.img`（30 MB）`fastboot boot` 进去
- 结果：屏幕亮、`Kernel: 7.3.0-raphael`、进 pmOS debug shell（"Waiting for root partition"）
- **一下子把"硬件/bootloader/设备树有没有问题"全部排除**，只剩打包格式要调
- 这个仓库还有 `firmware-xiaomi-raphael`（61.8 MB，Wi-Fi/GPU/modem 固件）和完整 `phosh.img.gz`

---

## 三、内核配置（最能坑人的地方）

### 9. arm64 没有 `CONFIG_BUILTIN_DTB`
- **现象**：`devices/config` 报 symbol 被丢弃
- **原因**：`BUILTIN_DTB` 只存在于 loongarch/mips/riscv/sh；**arm64 用 `CONFIG_ARM64_FDT_HANDOFF`**（它 `select GENERIC_BUILTIN_DTB`）
- **解法**：`CONFIG_ARM64_FDT_HANDOFF=y` + `CONFIG_BUILTIN_DTB_NAME="qcom/sm8150-xiaomi-raphael"` + dts 里写 `/chosen/fdt-handoff`

### 10. 52 位 VA 让内核在 head.S 静默死亡 ⭐ 最坑
- **现象**：`fastboot boot` 返回 `Booting OKAY`，然后**串口没输出、屏幕没反应、pstore 空白、ABL 直接回 fastboot**
- **原因**：7.3 的 arm64 defconfig 默认 `ARM64_VA_BITS_52`（Linux 6.12+ 的新默认，给支持 LVA 的新硬件）。**SM8150 的 Cortex-A76 是 48 位**，内核在 `head.S` 查 `ID_AA64MMFR0` 发现不支持，直接复位——比串口初始化还早
- **解法**：
  ```
  # CONFIG_ARM64_VA_BITS_52 is not set
  CONFIG_ARM64_VA_BITS_48=y
  # CONFIG_ARM64_PA_BITS_52 is not set
  CONFIG_ARM64_PA_BITS_48=y
  ```

### 11. Kconfig 的 choice 不能"加"只能"换"
- **现象**：只写 `VA_BITS_48=y` 会失败，1 分钟就红
- **原因**：`choice` 只能选一个。defconfig 已有 `VA_BITS_52=y`，再加 `_48=y` → 两个都 y → 最终 48 变成 n → `devices/config` 的校验器直接报错
- **解法**：**必须先 `# CONFIG_ARM64_VA_BITS_52 is not set` 再开 48**

### 12. `devices/config` 是脚本不是 make 目标
- **现象**：`make devices/config` 报 `No rule to make target`
- **解法**：`ARCH=arm64 LLVM=1 sh ./devices/config raphael <objdir>`（要在内核树根目录跑）

### 13. 猜的 symbol 名一半是错的
- **现象**：configure 失败，但报错只说"某个 symbol 被丢弃"
- **实际踩到的**：
  | 写错 | 正确 |
  |---|---|
  | `CONFIG_PHY_QCOM_QMP` | `CONFIG_PHY_QCOM_QMP_USB` |
  | `CONFIG_CHARGER_LN8000` | 7.3 根本没有这个驱动 |
  | `CONFIG_BUILTIN_DTB` | `CONFIG_ARM64_FDT_HANDOFF` |
- **解法**：本地 `git sparse-checkout set '/**/Kconfig'` 然后 grep `^config SYMBOL$`，别猜

---

## 四、linux-perpetua 7.3 的缺口

### 14. 缺 GTX8 触摸驱动
- **现象**：`CONFIG_TOUCHSCREEN_GOODIX_GTX8` 不存在
- **原因**：7.3 只有 `goodix.c` / `goodix_berlin` / `goodix_gt9896`，没有 gtx8；而 K20 Pro 是 **GT9886**（Normandy 协议，属 gtx8 系列）
- **解法**：`tools/overlay-gtx8.sh` 从主线 6.17 拷驱动 + 加 Kconfig/Makefile 条目（幂等）

### 15. `pm8150*.dtsi` 缺 charger / fuel-gauge / RTC / SDAM
- **现象**：dts 引用 `&pm8150b_charger`、`&pm8150b_fg`、`&pm8150_rtc`、`&pm8150_sdam_2` 全找不到
- **原因**：7.3 的 pm8150b.dtsi 只有基础节点（4031 字节），6.17 有充电和电量计（5227 字节）
- **解法**：用 6.17 的超集版本覆盖（overlay 时拷贝）

### 16. 没有 IPA 节点
- **现象**：`&ipa` 引用悬空
- **解法**：从 dts 删掉（IPA 是网络加速器，不影响启动）

---

## 五、环境与工具链

### 17. Windows 无管理员 → WSL 装不了
- **现象**：`wsl --import` 报 `WSL_E_CLASSNOTREG`，解包微软官方 msixbundle 也跑不起来（`Add-AppxPackage` 需要提权）
- **解法**：**所有编译走 GitHub Actions**；本地只做打包（Python 跨平台）和 `fastboot`/`adb`

### 18. 需要 git 但没有 → MinGit 便携版
- **现象**：系统没有 git
- **解法**：`MinGit-2.47.1-64-bit.zip`（45 MB，解压即用），不发安装包、不需管理员

### 19. Magisk 的 su 默认不给 ADB
- **现象**：`adb shell su -c id` 报 `Permission denied`，日志 `su: request rejected (2000)`
- **原因**：Magisk 设置里「超级用户访问」默认是**仅应用**，shell（uid 2000）被全局拒绝——所以在"超级用户"列表里根本找不到 shell 这一条
- **解法**：Magisk → ⚙ 设置 → 超级用户 → 超级用户访问 → **「应用和 ADB」**

### 20. 必须擦 dtbo
- **现象**：不擦的话设备树被覆盖
- **原因**：raphael 的 ABL 会把 `dtbo` 分区的 overlay 合并到内核设备树上，我们的树被小米的覆盖
- **解法**：`fastboot erase dtbo`（备份先做好），失败后用 `fastboot flash dtbo 备份.img` 恢复
- **注意**：擦完 `fdt-handoff` 才能匹配到基础树 `qcom,sm8150-cdp`

---

## 六、GitHub Actions 的坑

### 21. artifact 下载需要登录
- **现象**：`GET /actions/artifacts/<id>/zip` 未认证返回 **401**
- **解法**：workflow 里用 `gh release upload` 把 `boot.img` 发到 release（release asset 公开可下）

### 22. 加步骤后 run 直接 `startup_failure`（0 个 job）
- **现象**：workflow 有效（`state=active`）、YAML 本地解析 OK，但 push 后 run 立即失败且没有任何 job
- **原因**：`run:` 块里直接写 `${{ github.repository }}` 加上 `permissions` 改动导致解析问题（具体触发条件未完全确认）
- **解法**：表达式放 `env:`，`run:` 里用 `$REPO`；改完确认 run 能创建 job 再加复杂度

### 23. paths 过滤漏了目录
- **现象**：修了 `tools/android-raphael.py`，CI 没触发
- **原因**：`on.push.paths` 里没有 `tools/**`
- **解法**：新增任何顶层目录都要同步 paths

### 24. GitHub API 未认证 60 次/小时
- **现象**：轮询 run 状态时 `API rate limit exceeded`
- **解法**：轮询间隔 ≥30 s，出错就退避重试；别对单个 run 高频查

### 25. `continue-on-error` 会把失败标成绿勾
- **现象**：run "成功"，但 boot.img 其实没生成
- **原因**：GitHub 对 `continue-on-error: true` 的失败步骤也显示 success
- **解法**：想知道真结果，看该步骤的日志而不是结论；或者别用 continue-on-error 掩盖关键产物

### 26. 大文件推不上去
- **现象**：`pre-receive hook declined`
- **原因**：提交里带了 128 MB 的 `stock/clean/boot.img`，超过 GitHub 100 MB 单文件限制
- **解法**：`.gitignore` 排除 `stock/clean/`（boot.img 用 18 MB 的 gzip 进仓库）

---

## 七、PowerShell 本地脚本

### 27. 数组的 `-notmatch` 行为反直觉
- **现象**：`adb devices` 明明有设备，脚本判断"没有设备"
- **原因**：`$devices -notmatch 'pattern'` 对**数组**返回"不匹配的元素"，不是布尔值
- **解法**：先 `-join "\`n"` 成字符串再判断

### 28. `"$var: text"` 被当成驱动器引用
- **现象**：`Variable reference is not valid. ':' was not followed by a valid variable name character`
- **解法**：写成 `"${var}: text"`

### 29. 默认执行策略禁止运行 .ps1
- **解法**：`powershell -NoProfile -ExecutionPolicy Bypass -File script.ps1`

---

## 八、验证方法

### 30. 无串口时怎么判断内核有没有起来
- `fastboot boot` 后**回 fastboot** = 内核挂了（ABL 回落）
- 没有 COM 口 = USB gadget 没初始化 = 内核没跑到 init
- pstore 空白 = 内核连 ramoops 都没配好（或死得更早）
- **顺序**：先看 USB 有没有新的 COM 口，比看屏幕可靠

### 31. 屏幕状态是最快的信号
- 有背光/logo = 至少 DSI 被 bootloader 初始化过
- 全黑 = 内核可能没跑到显示，或 PMIC 没供电

---

## 九、pmOS/Nura 的配方（对照用）

从 `nura/pmaports` 的 `linux-xiaomi-raphael/config-xiaomi-raphael.aarch64` 读出来的，值得逐条对照。

### 32. 他们不用 mainline 的 EA8076 驱动
- **现象**：`# CONFIG_DRM_PANEL_SAMSUNG_AMS639RQ08 is not set`，改用 `CONFIG_DRM_PANEL_SS_EA8076_GLOBAL=y`
- **含义**：主线 `panel-samsung-ams639rq08.c` 在他们的机器上**不够用**，自己写了一个 `panel-ss-ea8076-global.c`（未上游）
- **影响**：M0（启动到 shell）无所谓；**M1 点屏时如果黑屏，优先怀疑它**，从 pmaports 拿他们的驱动

### 33. 他们用 append DTB，不开 FDT_HANDOFF
- `deviceinfo_append_dtb="true"`，config 里既没有 `CONFIG_BUILTIN_DTB` 也没有 `CONFIG_ARM64_FDT_HANDOFF`
- **含义**：他们的设备树是**自包含**的（memory / reserved-memory 全部写死），直接追加进 boot.img，内核用它
- **对比**：我们当前走的是 fdt-handoff（继承 bootloader 的内存映射）
- **结论**：两条路都成立。A（handoff）内存映射更准；B（append）更简单、有社区验证。**A 不行就换 B**

### 34. 他们的 config 直接印证了 VA_BITS
```
CONFIG_ARM64_VA_BITS_48=y
# CONFIG_ARM64_VA_BITS_52 is not set
CONFIG_ARM64_PA_BITS_48=y
```
和我在踩坑 10/11 里写的完全一致，等于社区背书。

### 35. pmaports 也要稀疏克隆
```sh
git -c http.sslVerify=false clone --depth 1 --filter=blob:none --sparse \
  https://gitlab.nura.eco/nura/pmaports.git
cd pmaports
git sparse-checkout set 'device/archived/linux-xiaomi-raphael' \
                        'device/archived/device-xiaomi-raphael'
```
全克隆是几十万文件，没必要。

### 36. 固件在 device 包里有清单
`device-xiaomi-raphael/APKBUILD` 和 `modules-initfs` 列了内核模块与固件来源——M1 之后的 Wi-Fi / 基带 / GPU 固件可以直接照它从 Android 分区提取，不用自己猜。
