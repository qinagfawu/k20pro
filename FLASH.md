# K20 Pro 刷 Denial 内核（M0 验证）操作手册

> 目标：**不写分区**，用 `fastboot boot` 临时启动我们编的内核，从 USB 串口看日志。
> 断电重启就回到 MIUI，随时可退。

## 零、先确认三件事

1. **bootloader 已解锁**——你这台是 `verifiedbootstate=orange`，✅ 已解锁
2. **分区已备份**——`port/device-dump/backup/` 里有 boot/dtbo/persist/modem 等，✅ 已备份
3. **手上有一份原厂 boot.img**——`port/device-dump/backup/boot.img` ✅

## 一、拿到 boot.img

GitHub Actions 跑完后，在 run 页面底部 **Artifacts → raphael-<N>** 下载，解压得到：

```
out/
├── artifacts/Image          # 内核
├── artifacts/raphael.dtb    # 设备树
├── artifacts/kernel.config  # 配置
├── boot.img                 # ← 要刷的
└── initramfs.cpio.gz        # 救援 initramfs
```

## 二、擦除 dtbo（关键！）

Nura（原 postmarketOS）的 raphael 移植明确要求：**启动前擦掉 dtbo 分区**。

原因：raphael 的 bootloader（ABL）会把 `dtbo` 分区里的 overlay 合并到内核设备树上，我们的设备树会被小米的 overlay 覆盖，导致屏幕/触摸按小米的旧配置初始化而失败。

```sh
adb reboot bootloader
fastboot devices              # 确认能看到设备
fastboot erase dtbo           # 先擦（备份在 port/device-dump/backup/dtbo.img）
```

> ⚠️ **实测确认**：擦掉 dtbo 之后，**MIUI 自己也起不来**（它依赖 dtbo 里的 overlay，重启会直接落回 fastboot）。
> 所以顺序是：擦 → 试启动我们的镜像 → **回 MIUI 前先把 dtbo 刷回去**：
> ```sh
> fastboot flash dtbo port/device-dump/backup/raphael-backup/dtbo.img
> fastboot reboot
> ```

为什么必须擦：raphael 的 ABL 会把 `dtbo` 分区的 overlay 合并进内核的设备树，不擦的话我们的树会被小米的覆盖。

恢复：`fastboot flash dtbo port/device-dump/backup/dtbo.img`

## 三、临时启动（不写分区）

```sh
fastboot boot boot.img
```

- 成功：手机震一下、屏幕可能亮（或黑），**电脑上多出一个 COM 口**
- 失败：`Failed to load/authenticate boot image` 或直接回 fastboot

**ABL 对 `fastboot boot` 的支持随版本不同**。如果这条命令不行，只能 `fastboot flash boot boot.img`（可恢复，见第六节）。

## 四、连串口看日志

1. 设备管理器里找新出现的 **COM 口**（名称类似 `USB 串行设备`）
2. 用串口工具（PuTTY / Termius / `picocom`）连接，波特率 **115200**
3. 应该看到：

```
rescue: bound a600000.dwc3
rescue: usb0 ecm0 at 10.77.71.2
rescue: shell on ttyGS0; dmesg to see the kernel
/ #
```

4. 然后就可以查了：

```sh
dmesg | head -50              # 内核启动日志
dmesg | grep -i ufs           # 存储控制器
dmesg | grep -i pm8150        # PMIC
dmesg | grep -i dsi           # 显示链路
dmesg | grep -i goodix        # 触摸
cat /proc/cmdline             # 启动参数
ls /sys/class/drm/            # 显示设备
```

## 五、判断 M0 是否通过

| 现象 | 结论 |
|---|---|
| 出现 `rescue:` 日志 + shell | ✅ **内核启动成功**，M0 达成 |
| 内核日志停在某处 panic | 看 panic 内容，多半是内存布局/UFS/中断 |
| 完全没有输出、手机自动重启 | 内核根本没起来（打包格式或 DTB 问题） |
| 直接回 fastboot | 镜像校验失败，ABL 拒绝 |

## 六、恢复

```sh
# 如果是 fastboot boot 试的：直接断电重启就是 MIUI
fastboot reboot

# 如果 flash 了 boot 分区：
fastboot flash boot   port/device-dump/backup/boot.img
fastboot flash dtbo   port/device-dump/backup/dtbo.img
fastboot reboot

# 彻底救砖（能进 fastboot 就没事）：
# 刷回完整 MIUI 线刷包
```

> ⚠️ `xbl`/`aop`/`abl` 是 bootloader 本体，刷错只能 EDL 救。我们全程不碰它们。

## 七、M0 通过之后

1. 准备 Arch Linux ARM rootfs（userdata 分区）
2. 装 Denial 手机包（`packages.denialwm.org/phone/aarch64`）
3. 点亮屏幕（EA8076 驱动 + Stagecraft）
4. 触摸、Wi-Fi、基带（固件从 `/vendor/firmware` 提取）

到时候 initramfs 的 `switch_root` 要把 root 换成已安装的系统，那一步复用 Phonewave 的 `image/initramfs/init` 逻辑。
