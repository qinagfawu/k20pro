# raphael（Redmi K20 Pro / Mi 9T Pro）内核与 boot.img 构建说明

本目录是 linux-perpetua 的移植 overlay。这里的两条构建路径产出同一批文件：

| 产物 | 说明 |
|---|---|
| `artifacts/Image` | 已内建设备树的主线内核（`CONFIG_BUILTIN_DTB_NAME`） |
| `artifacts/raphael.dtb` | 单独的设备树，便于 `dtc -I dtb -O dts` 检查 |
| `artifacts/kernel.config` | `devices/config` 合并出来的完整 `.config` |
| `artifacts/System.map` | 符号表 |
| `boot.img` | 用原厂 boot.img 作模板、由 `tools/android-raphael.py` 打包的可刷镜像 |
| `config.log` / `build.log` / `pack.log` | 三段日志，失败时先看这里 |
| `evidence/` | android-raphael 的 avbtool / unpack_bootimg 校验记录 |

> 前提：`devices/raphael`、`arch/arm64/configs/sm8150.config`、`sm8150-xiaomi-raphael.dts*` 都是**未经编译验证**的移植草稿。第一次跑构建大概率会在 Kconfig 或 DTS 上报错，这是 bring-up 的正常步骤，不是脚本坏了。`devices/config` 只要发现某个片段要的配置被 Kconfig 丢掉就会失败，这是它故意的设计。

---

## 一、依赖（Ubuntu 22.04 / 24.04）

```sh
sudo apt update
sudo apt install -y \
  clang lld llvm device-tree-compiler python3 \
  bc bison flex libssl-dev libelf-dev dwarves \
  mkbootimg liblz4-1 cpio xz-utils zstd

# avbtool 不在 Ubuntu 仓库里，AOSP 以单个 Python 脚本发布
mkdir -p ~/bin
curl -fsSL https://raw.githubusercontent.com/LineageOS/android_external_avb/lineage-24.0/avbtool.py \
  -o ~/bin/avbtool
chmod +x ~/bin/avbtool
export PATH="$HOME/bin:$PATH"
```

各工具的用途：

- `clang`、`lld`、`llvm`：内核用 `LLVM=1` 构建（`ld.lld`、`llvm-ar`、`llvm-objcopy` 等都在 `llvm` 包里）。
- `device-tree-compiler`：`dtc`，`make dtbs` 用。
- `mkbootimg`（含 `unpack_bootimg`）：android-raphael 用 `unpack_bootimg` 校验输出。
- `avbtool`：保留原模板的 AVB 属性（`add_hash_footer` / `verify_image`）。
- **不再需要 `liblz4-1`**：raphael 的内核区是未压缩 Image，不是 LZ4 帧。
- `bc bison flex libssl-dev libelf-dev dwarves`：内核构建的常规依赖（`dwarves` 提供 `pahole`，供 BTF 使用）。

---

## 二、路径 A：GitHub Actions（推荐，本机 Windows 也能用）

工作流：[`.github/workflows/build-raphael.yml`](.github/workflows/build-raphael.yml)

1. 把整个 `port/` 目录推到一个 GitHub 仓库（private 也可以，注意 `.github/workflows/` 必须一起推）。
2. 把原厂 boot.img 放到仓库的 `stock/raphael-boot.img`（见第四节）。不要放进公开仓库，里面有小米的签名/AVB 数据。
3. 打开仓库 **Actions → build-raphael → Run workflow**，可以改：
   - `kernel_ref`：linux-perpetua 的分支/tag/commit，默认 `perpetua/v7.3`；
   - `stock_boot_img`：stock boot.img 的仓库内路径，默认 `stock/raphael-boot.img`。
4. 工作流做的事：checkout 本仓库（`port/`）+ checkout `denialwm/linux-perpetua`（`--depth 1 -b perpetua/v7.3`）→ 把设备文件拷进内核树 → 装依赖 → `ARCH=arm64 LLVM=1 sh ./devices/config raphael $OBJDIR` → `make ARCH=arm64 LLVM=1 O=$OBJDIR Image dtbs` → 有 stock 镜像则调 `tools/android-raphael.py` 打包 → 上传 `out/` 整个目录。
5. 产物在 run 页面底部 **Artifacts → raphael-<run号>**，保留 14 天。

触发方式：`push` 到 `main`/`master` 且改动 `devices/`、`arch/`、`stock/`、`build-local.sh`、`README-BUILD.md` 或本工作流时自动跑；其他分支请手动 dispatch。

用时参考：全新编译 30–60 分钟（没有 ccache，第二次也不会快）。失败时 run 日志里会有一个 **Show configuration log on failure** 分组，里面是 `config.log`、`devices-config.log`、`build.log` 的尾部；同样的日志也在 artifact 里。

---

## 三、路径 B：任意 Ubuntu 本地构建

脚本：[`build-local.sh`](build-local.sh)。它和 Actions 做同样的事（拷贝设备文件、配配置、编译、打包），overlay 是幂等的，可以反复跑。

```sh
git clone --depth 1 -b perpetua/v7.3 \
  https://github.com/denialwm/linux-perpetua ~/linux-perpetua

./build-local.sh ~/linux-perpetua ~/stock/raphael-boot.img ~/raphael-out
```

参数（位置参数优先，环境变量作默认值）：

| 参数 | 环境变量 | 默认值 |
|---|---|---|
| `LINUX_PERPETUA_DIR` | `LINUX_PERPETUA_DIR` | `./linux-perpetua`（或在内核树里直接运行） |
| `BOOT_IMG` | `BOOT_IMG` | 空 —— 只编内核，不打包 |
| `OUT_DIR` | `OUT_DIR` | `./out` |

其他环境变量：

- `RAMDISK=/path/initramfs.cpio.gz`：替换模板自带的 ramdisk（**想要能启动必须用它**，见下）。
- `JOBS=8`：并行编译数，默认 `nproc`。
- `OBJDIR=/path/obj`：内核对象目录，默认 `$OUT_DIR/obj`，不会污染内核源码树。
- `NO_OVERLAY=1`：不把本目录的设备文件拷进内核树（你自己已经拷过时用）。

只编内核：

```sh
./build-local.sh ~/linux-perpetua
```

手工等价命令（脚本内部就是这些，便于对照排查）：

```sh
cd ~/linux-perpetua
cp -r ~/port/devices/raphael devices/
cp ~/port/arch/arm64/configs/sm8150.config arch/arm64/configs/
cp ~/port/arch/arm64/boot/dts/qcom/sm8150-xiaomi-raphael.dts* arch/arm64/boot/dts/qcom/
sed -i '/sm8150-mtp\.dtb/a dtb-$(CONFIG_ARCH_QCOM) += sm8150-xiaomi-raphael.dtb' \
  arch/arm64/boot/dts/qcom/Makefile

ARCH=arm64 LLVM=1 sh ./devices/config raphael ../build-raphael
make -j"$(nproc)" ARCH=arm64 LLVM=1 O=../build-raphael Image dtbs
```

> `devices/config` 是内核树里的 shell 脚本，必须在内核树根目录执行，签名是 `[--fragments] DEVICE [OBJDIR]`。网上有时写成 `make devices/config ...`，那不是 make 目标，会直接报 `No rule to make target`。

---

## 四、模板 boot.img（已经拿到）

**本仓库已经带了一份**：`port/stock/raphael-boot.img`（128 MiB），是 2026-12-13 从这台 K20 Pro Premium Edition（MIUI V12.5.6.0.RFKCNXM，Android 11）的 `/dev/block/by-name/boot` 直接 dd 出来的，当前带 Magisk 补丁。

关键事实（已实测）：

```
header_version = 1        page_size = 4096
kernel area    = "UNCOMPRESSED_IMG" + 未压缩 arm64 Image + 4 个追加 DTB
cmdline        = console=ttyMSM0,115200n8 earlycon=msm_geni_serial,0xa90000 ... msm_drm.dsi_display0=dsi_ss_fhd_ea8076_cmd_display:
AVB            = 有 footer（algorithm NONE）
```

正因为是 header v1 + 未压缩内核，上游的 `devices/boot/android-v2`（只写 v2）和 `android-legacy`（只认 gzip 内核）都用不了，所以本工程自带 [`tools/android-raphael.py`](tools/android-raphael.py)：

```
UNCOMPRESSED_IMG + our Image[16:] + our DTB   ← 内核区
原样保留 header / page size / AVB salt / props ← 其余
```

想换回干净的原厂模板（不带 Magisk），按下面任一方法取：

### 方法 1：MIUI 线刷包

下载与手机版本一致的 raphael 线刷包（`raphael_images_V12.5.6.0.RFKCNXM_*.tgz`，约 4.3 GB），解包后取 `images/boot.img`。

### 方法 2：已 root 直接 dd

```sh
adb shell su -c 'dd if=/dev/block/by-name/boot of=/sdcard/boot.img'
adb pull /sdcard/boot.img
```

### 方法 3：Magisk 备份

Magisk 安装时若保留了原厂镜像，通常在 `/data/magisk_backup_*/boot.img.gz`，root 后可取出。

> 注意：Magisk 补丁只改内核区与 AVB 哈希，header、地址、cmdline、salt 都不变，所以拿它当模板打出来的镜像与用原厂模板等价（`android-raphael.py` 会重算 hash 与 ID）。

---

## 五、`fastboot boot` 试启动

前提：bootloader 已解锁（小米官方解锁，绑定账号后等 168 小时）。**不要先刷分区**，用 `fastboot boot` 临时启动，断电即恢复。

```sh
adb reboot bootloader
fastboot devices
fastboot boot ~/raphael-out/boot.img     # 只加载到内存，不写 flash
fastboot reboot                          # 回 MIUI
```

确认能进系统后再写：

```sh
fastboot flash boot ~/raphael-out/boot.img
fastboot flash boot stock/raphael-boot.img   # 恢复原厂
```

注意：

- K20 Pro 的 ABL 对 `fastboot boot` 的支持随 MIUI/ABL 版本不同，部分版本会报 `Failed to load/authenticate boot image`。这时只能先备份再 `fastboot flash boot`；只要还能进 fastboot，刷回原厂镜像就能救。
- 主线内核 + Android 的 ramdisk 是**起不来**的：Android 的 init 找不到 `/system`，会直接 panic/重启。M0 阶段需要自己的 initramfs（busybox + `CONFIG_USB_CONFIGFS_ECM/ACM` + dropbear/ssh），用 `RAMDISK=` 传进去。
- 想看内核日志：有 initramfs 时走 USB 网卡 + SSH；没有就只能靠 `pstore`（重启后 `/sys/fs/pstore`，需要能进系统或恢复环境）或拆机接 UART（K20 Pro 的 UART 在主板测试点，不建议第一步做）。

---

## 六、失败怎么看日志

### 配置阶段（`config.log` / `devices-config.log`）

典型输出：

```
devices/config: CONFIG_PINCTRL_SM8150 is n, not y
```

含义：片断要求 `=y`，但 Kconfig 最终是 `n`——通常是 symbol 改名、依赖没满足，或者 7.3 树里根本没有这个驱动。处理方式：在 `arch/arm64/configs/sm8150.config` 或 `devices/raphael/kernel.config` 里改对 symbol，或补上依赖；**不要**直接把报错行删掉来让 CI 变绿。

其他常见：

- `scripts/kconfig/merge_config.sh: not found` → `LINUX_PERPETUA_DIR` 指错了，不是完整内核树。
- `devices/config: unknown device raphael` → overlay 没拷进去（`NO_OVERLAY=1` 但没手工拷）。

### 编译阶段（`build.log`）

- DTS 报错：`Error: ...sm8150-xiaomi-raphael.dtsi:NN`，按行号改设备树。第一次编译报 DTS 错误是预期内的。
- 明明配置没问题但没有 dtb：检查 `arch/arm64/boot/dts/qcom/Makefile` 里有没有 `dtb-$(CONFIG_ARCH_QCOM) += sm8150-xiaomi-raphael.dtb`（`Makefile.additions` 的内容）。
- `Image` 太大：android-v2 会报 `kernel does not fit with the ramdisk and DTB in N bytes`。K20 Pro 的 boot 分区约 64 MiB，压缩过的 initramfs 越小越好；也可以裁掉内置驱动。
- `ld.lld: error: unknown argument` → clang/lld 太旧，换 Ubuntu 24.04 或更新 LLVM。

### 打包阶段（`pack.log`）

| 报错 | 原因 |
|---|---|
| `not an Android boot image (no ANDROID! magic)` | 模板不是 boot.img（recovery、TWRP 备份、payload.bin） |
| `requires header v1` | 模板是 v2/v4；raphael 的 MIUI 镜像都是 v1，多半是拿错了文件 |
| `template kernel does not start with b'UNCOMPRESSED_IMG'` | 模板内核区不是小米的未压缩布局（比如刷了第三方内核）——换回官方 boot.img |
| `the template has no AVB footer` | 模板被改过/不是原厂；被打包脚本需要保留 AVB 属性 |
| `unsupported page size` | 模板 page size 不是 4096 |
| `avbtool: command not found` | `~/bin` 没进 `PATH` |
| `unpack_bootimg: command not found` | `sudo apt install mkbootimg` |
| `output: exists; refusing to replace it` | 输出 `boot.img` 已存在，删掉重跑 |

### GitHub Actions 专用

- 失败时先看 **Show configuration log on failure** 分组，再下载 artifact 里的 `config.log`、`build.log`、`pack.log`。
- checkout 失败：`kernel_ref` 写错，或仓库不是公开的（私有仓库需要 token，本工作流默认只读公开源码）。
- artifact 为空：构建在 `Collect artifacts` 之前就失败了，此时只有日志。

---

## 七、还没验证 / 已知不确定（CHECK）

1. `sm8150.config`、`kernel.config` 里的 symbol 名没有在 `perpetua/v7.3` 的 Kconfig 上核对过；`devices/config` 会在第一次 CI 里直接告诉你哪个不对。
2. `sm8150-xiaomi-raphael.dts*` 没有编译过，第一次 `make dtbs` 一定会有报错要修。
3. 模板自带的 ramdisk 是 Android init，改成主线内核后**不能启动**；`stock/initramfs.cpio.gz` 或 `RAMDISK=` 才是能启动的路径。
4. `fastboot boot` 是否可用取决于 ABL/MIUI 版本，不行就退回 `fastboot flash boot`（先备份）。
5. `avbtool` 用的是 LineageOS 镜像里的 AOSP 脚本；需要可复现构建的话，把它 vendored 进仓库或固定到某个 tag。
6. UI 上 CI 的 `ubuntu-latest` 目前是 24.04 / clang 18；如果 linux-perpetua 7.x 要求更新的 LLVM，在 workflow 里换 `clang-19`/`llvm-19` 包并设 `LLVM=-19`。
7. `devices/config` 的调用方式按 `devices/README` 的 `ARCH=arm64 LLVM=1 devices/config DEVICE OBJDIR`（脚本，不是 make 目标）实现；如果上游以后把它改成 make 目标，两个文件里的配置步骤都要跟着改。
8. ~~原厂 boot.img 的 `dtb` 字段是否非空~~ —— 已实测：header v1、内核区尾部带 4 个追加 DTB，模板自带设备树，`android-raphael.py` 用我们的 DTB 替换。
9. `devices/raphael/kernel.config` 只设了 `CONFIG_BUILTIN_DTB_NAME`，没有显式 `CONFIG_BUILTIN_DTB=y`；如果 `mobile.config` 没打开它，`Image` 不会内建设备树（`build-local.sh` 会 warn）。此时 boot.img 仍会用 `--dtb` 带上设备树，但内置 handoff 的预期是两者都开。

---

## 八、文件对应关系

| 本目录文件 | 拷贝到内核树 |
|---|---|
| `devices/raphael/device`、`kernel.config` | `devices/raphael/` |
| `arch/arm64/configs/sm8150.config` | `arch/arm64/configs/` |
| `arch/arm64/boot/dts/qcom/sm8150-xiaomi-raphael.dts` / `.dtsi` | `arch/arm64/boot/dts/qcom/` |
| `arch/arm64/boot/dts/qcom/Makefile.additions` | 追加到 `arch/arm64/boot/dts/qcom/Makefile` |
| `tools/android-raphael.py` | `devices/boot/`（`build-local.sh` 自动拷，workflow 直接引用本目录） |

总览与硬件背景见 [README.md](README.md)、[NOTES.md](NOTES.md)。
