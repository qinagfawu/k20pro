# Denial on Redmi K20 Pro（raphael / raphaelin）移植包

这是把 Denial 移植到骁龙 855/855+ 小米旗舰的**工程脚手架**。包含设备树、内核配置片段、Phonewave 设备元数据、构建流水线和路线图。

> 诚实前提：本机是 Windows 且无管理员权限（WSL 组件未启用），**所有产物都还没有编译验证**。设备树按上游主线写法 + 小米下游源码对照写成，第一次编译必然会有 Kconfig/DTS 报错需要逐个修——这是移植的正常工作量，不是打包错误。

## 一、为什么不是"一键刷机"

K20 Pro 不在 Denial 官方支持列表里，没有现成镜像，必须自己完成内核 bring-up。移植的难点不在于把 Denial 装上（用户态是一条 pacman 安装命令），而在于让**内核认识这块屏幕和这只触摸屏**：

| 组件 | 状态 | 说明 |
|---|---|---|
| SoC（SM8150）核心 | ✅ 主线基本可用 | CPU/PMIC/UFS/USB/GPU 主线都有，`sm8150.dtsi` 现成 |
| 电池/充电 | ✅ 基本可用 | PM8150B 主线有驱动，需按下游调电压 |
| 显示（AMOLED 面板） | ✅ **已解决** | Samsung EA8076（AMS639RQ08），主线有现成驱动，DTS 已接好 |
| 触摸（GT9889） | ❌ 需移植 | 主线 goodix.c 不含 GT9886/9889 系列，实测 IC 是 GTP9886 |
| 屏下指纹 | ⚠️ 用户态工程 | 需要 Phonewave 的 fingerprint 服务 + Goodix 光学传感器对接 |
| 振动 | ⚠️ 用户态工程 | hapticd + GPIO/PWM 映射 |
| 基带（通话/数据） | ⚠️ 用户态工程 | dmail + ModemManager，主线 modem remoteproc 可用 |
| 相机 | ❌ 暂不做 | camss 对 IMX586 三摄支持不足 |

**初版目标不是"能打电话的日用机"，而是"能亮屏、能触摸、跑起 Denial 桌面"**。这是可验证的第一里程碑。

## 二、文件清单

```
port/
├── NOTES.md                                    硬件事实与待办（先读这个）
├── README.md                                   本文件
├── arch/arm64/configs/sm8150.config            SoC 配置片段（放 kernel 同路径）
├── arch/arm64/boot/dts/qcom/
│   ├── sm8150-xiaomi-raphael.dts               板级入口
│   ├── sm8150-xiaomi-raphael.dtsi              板级设备树（主体，含 EA8076 面板）
│   └── Makefile.additions                      要加进 dts 的 Makefile 行
├── devices/raphael/device                      linux-perpetua 设备描述
├── devices/raphael/kernel.config               设备配置片段
├── phonewave/devices/raphael/device.toml       Phonewave 设备元数据
├── tools/android-raphael.py                    boot.img 打包脚本（header v1 + UNCOMPRESSED_IMG）
├── tools/fdtread.py                            看 DTB 内容的小工具
├── stock/raphael-boot.img                      从实机 dd 出的 boot.img（打包模板，128 MiB）
├── device-dump/                                实机抓下来的信息（getprop/分区表/cmdline/DTB）
├── .github/workflows/                          内核+镜像构建 CI
├── build-local.sh                              本地（任意 Linux）构建脚本
└── README-BUILD.md                             构建与刷机说明
```

## 三、落地步骤（把本目录合进 linux-perpetua）

```sh
git clone --depth 1 -b perpetua/v7.3 https://github.com/denialwm/linux-perpetua
cd linux-perpetua

# 1. 拷设备描述与配置
cp -r ../port/devices/raphael devices/
cp ../port/arch/arm64/configs/sm8150.config arch/arm64/configs/

# 2. 拷设备树并注册到 Makefile
cp ../port/arch/arm64/boot/dts/qcom/sm8150-xiaomi-raphael.dts* \
   arch/arm64/boot/dts/qcom/
sed -i '/sm8150-mtp.dtb/a dtb-$(CONFIG_ARCH_QCOM) += sm8150-xiaomi-raphael.dtb' \
   arch/arm64/boot/dts/qcom/Makefile

# 3. 配好并编译（需要 clang/lld/dtc/python3）
make -j$(nproc) ARCH=arm64 LLVM=1 devices/config raphael out
```

构建细节见 [README-BUILD.md](README-BUILD.md)。

## 四、你需要准备两样东西

1. **原厂 boot.img**（关键）。linux-perpetua 的 `devices/boot/android-v2` 以手机自己的 boot 镜像为模板（保住地址、cmdline、AVB salt），只替换 kernel/ramdisk/dtb。获取方式任选：
   - 从 MIUI 官方线刷包（tgz）里解出 `boot.img`；
   - 已 root 的话：`dd if=/dev/block/by-name/boot of=/sdcard/boot.img`；
   - 网上对应版本的 boot.img（注意与当前 MIUI 版本匹配）。
2. **解锁的 bootloader**。K20 Pro 走小米官方解锁（解锁工具 + 绑定账号 + 等待 168 小时），这是硬性门槛。

## 五、里程碑

- **M0 — 内核启动（headless）**：用 `fastboot boot boot.img` 临时启动，靠 USB Ethernet + SSH 进 initramfs。串口可选（需拆机）。验收：`dmesg` 能打印 UFS/PMIC/USB 正常。
- **M1 — 显示**：面板驱动就位，`modetest` 能出画面。
- **M2 — 触摸**：GT9889 上报坐标，`evtest` 能看到。
- **M3 — Denial 桌面**：Arch Linux ARM 装到 userdata，装 Denial 手机包，手机壳起来。

每一阶段都可用 `fastboot flash boot` 回原厂镜像恢复，风险可控（不要动 persist/modem/aboot 分区）。

## 六、剩余未知（需要设备在手迭代）

1. 面板型号与 DSI 初始化序列；主线上是否有可用的等效面板时序。
2. GT9889 的固件/配置下发（goodix 需要 cfg 二进制）。
3. 小米的 `project_gpio6`/`hw_version_gpio5` 硬件版本检测（影响 als/ps、充电策略）。
4. 双电芯充电（SMB1390 分压）主线是否有等效驱动。
