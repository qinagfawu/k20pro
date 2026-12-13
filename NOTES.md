# Redmi K20 Pro / Mi 9T Pro / K20 Pro 至尊版（raphael / raphaelin）移植底稿

> 目标：把 Denial（Wayland 合成器 + 手机 shell）跑在这台骁龙 855/855+ 的小米旗舰上。
> 路线：linux-perpetua（mainline Linux 7.x）内核 + Arch Linux ARM 用户态 + Denial 手机包。
> 状态：**移植工程脚手架**。设备树/配置已按下游 MIUI 源码整理，未经编译验证（本机无 Linux 构建环境，编译走 GitHub Actions 或任意 Ubuntu 机器）。

## 一、机型事实

| 项 | 值 |
|---|---|
| 代号 | `raphael`（K20 Pro / Mi 9T Pro，SD855）、`raphaelin`（K20 Pro 至尊版，SD855+） |
| SoC | Qualcomm SM8150（Kryo 485，Adreno 640） |
| 屏幕 | 6.39" AMOLED 1080x2340（19.5:9），屏下光学指纹 |
| 触摸 | Goodix GT9889（gt9886 系列），i2c 地址 0x5d |
| 指纹 | Goodix 光学屏下，SPI/GPIO 供电 |
| 电池 | 4000mAh（F11 sun / gyu 两种电芯） |
| 启动链 | XBL/ABL，Android boot image（header v1/v2，随 ROM 而定），无 A/B |
| 分区 | 传统 A-only：boot / system / vendor / userdata / persist / modem / dsp 等 |

## 二、下游硬件事实（来源：UtsavBalar1231/kernel_xiaomi_raphael，android11 分支）

### 触摸（GT9889，qupv3_se19_i2c）
```
compatible = "goodix,gt9889"; reg = <0x5d>;
interrupts = <122>;            reset = tlmm 54;  irq = tlmm 122
vdd  = tlmm 98 (3v3);          avdd = tlmm 100 (1v8)
panel-max-x/y = 1079/2339;  panel-max-fod = 127   // 屏下指纹区域
cfg: goodix_gt9886_cfg_f11.bin
```

### 指纹
```
compatible = "goodix,fingerprint";
reset = tlmm 37;  irq = tlmm 118;  pwr = tlmm 125
```

### 显示
```
面板：Samsung EA8076（AMS639RQ08 模组），6.39" 1080x2340 AMOLED，DSI command mode
证据：cmdline msm_drm.dsi_display0=dsi_ss_fhd_ea8076_cmd_display（实机读取）
主线驱动：drivers/gpu/drm/panel/panel-samsung-ams639rq08.c（CONFIG_DRM_PANEL_SAMSUNG_AMS639RQ08）
```
- 电源：vddio 1.88V（vreg_l14a_1p8）、vcie 3.0V（disp_vci_vreg，TLMM99）、vci 2.7V（vreg_l13a_2p7）
- 复位：TLMM 6（低有效）；TE：TLMM 8；panel-mode：TLMM 7
- **结论：不需要移植面板驱动**，主线已有 EA8076/AMS639RQ08 驱动，省掉最大的一块工作量

### 显示电源（下游原始记录）
```
disp_vci_vreg  : regulator-fixed 3.0V, gpio tlmm 99（vci）
touch_vddio    : 1.88V, boot-on
panel vddio    : 1.88V, vcie: 3.0V（qcom,panel-supply-entry 0/1）
```

### 振动器
```
motor,gpio-mode0 = tlmm 21 ; mode1 = tlmm 33 ; sleep = tlmm 35
motor,gpio-dir   = tlmm 9  ; pwren = tlmm 130
pwm: pm8150l gpio10
```

### 其他
- USB：SM8150 dwc3 + QUSB2 PHY（下游 `usb2_phy0` 启用、`usb2_phy1`/`usb_qmp_phy` 禁用）
- 基带：SM8150 内置 X24 modem（PAS remoteproc），用户态由 Phonewave 的 dmail 驱动
- WiFi/BT：WCN3990（ath10k WCN3990 + BT over serial）
- 音频：WCD9340 codec，SLIMbus
- 充电：PM8150B（5V/9V QC 快充，最高约 5.1A 双电芯方案由 SMB1390 分压）

## 三、主线（linux-perpetua）侧的对应关系

主线已有 `arch/arm64/boot/dts/qcom/sm8150.dtsi`，提供：
- SoC 总线/USB/PCIe/UFS/PMIC（pm8150 / pm8150b / pm8150l）、rpmh、tlmm、mdss + dsi0/dsi1、gpu（Adreno 6xx via msm）、venus、camss 等。
- 参考板：`sm8150-mtp.dts`、`sm8150-hdk.dts`、`sm8150-microsoft-surface-duo.dts`。

需要新写的：`sm8150-xiaomi-raphael.dtsi/.dts`（本目录已给骨架）。

## 四、移植待办（按依赖顺序）

- [x] **机型确认**：`raphael`（K20 Pro / Mi 9T Pro，SD855）、`raphaelin`（至尊版，SD855+），同一套板级文件
- [x] **面板确认**：Samsung EA8076（AMS639RQ08），cmdline 实证
- [x] **面板驱动**：主线 `panel-samsung-ams639rq08.c` 现成
- [x] **触摸驱动**：主线 `goodix_gtx8.c` 原生支持 `goodix,gt9886`（`CONFIG_TOUCHSCREEN_GOODIX_GTX8`），**无需移植下游驱动**
- [x] **设备树**：直接采用 pmOS/Nura 社区实机验证过的 `sm8150-xiaomi-raphael.dts`（1086 行，含 reserved-memory/framebuffer/IPA/modem）
- [x] **boot.img 模板**：实机 dd 导出，header v1 + UNCOMPRESSED_IMG 布局，打包脚本 `tools/android-raphael.py`
- [ ] **第一次编译**：CI 验证 Kconfig/DTS（进行中）
- [ ] **initramfs**：带 USB ECM + SSH 的最小 rootfs（M0 验收）
- [ ] **凭据存储**：persist 分区里的指纹模板，Denial 的用户态服务需要对接 Goodix 光学传感器（Phonewave `services/fingerprint`）
- [ ] **haptics**：Phonewave `services/haptics/hapticd`，需要 raphael 的 GPIO/PWM 映射
- [ ] **基带**：dmail + ModemManager，先跑通 SIM 识别/数据，再谈通话
- [ ] **固件**：GPU/WiFi/modem 固件需从 Android 分区提取（pmOS 的 pmaports firmware 包是同源参考）
- [ ] **相机**：camss 主线支持有限，K20 Pro 的三摄（IMX586 + 超广角 + 长焦）大概率不可用，先不做

## 四之二、社区参考（重要）

- **Nura（原 postmarketOS）xiaomi-raphael**：屏幕/触摸/USB/3D/蓝牙/自动亮度均已 works，主线 6.16.9
  - 设备包：https://gitlab.nura.eco/nura/pmaports/-/tree/main/device/archived/device-xiaomi-raphael
  - 内核包：https://gitlab.nura.eco/nura/pmaports/-/tree/main/device/archived/linux-xiaomi-raphael
  - **注意：启动前需擦除 dtbo 分区**（Nura 官方说明）
- **SM8150 主线内核树**：https://gitlab.nura.eco/soc/qualcomm-sm8150/linux（分支 `sm8150/6.17`）
  - 本目录 `mainline/pmos-sm8150-xiaomi-raphael.dts` 即从中提取

## 五、调试与验证方式

屏幕没点亮之前**只能靠 USB**：
1. 内核开 `CONFIG_USB_CONFIGFS_ECM` + `CONFIG_USB_CONFIGFS_ACM`，用 initramfs 起 USB 网卡（192.168.42.x）+ SSH。
2. 需要串口的话，K20 Pro 的 UART 在主板测试点上（需要拆后盖），不建议第一步就做。
3. 每次刷机前用 `fastboot boot` 先试，不写分区——K20 Pro 支持 fastboot boot 临时启动（bootloader 未锁）。

## 六、风险

1. **面板/触摸驱动不存在于主线**，这是整个移植 60% 的工作量。
2. 老 SoC（2019）的主线支持远不如 sm7250/sm8450 系列，DSI/camss/venus 坑多。
3. 没有 A/B 分区，刷坏 boot 分区可以用 fastboot 恢复（保留原厂 boot.img 备份）。
