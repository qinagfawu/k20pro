# raphael 分区备份（2026-12-13，实机 dd）

设备：Redmi K20 Pro Premium Edition（raphaelin，SM8150，SD855+）
系统：MIUI V12.5.6.0.RFKCNXM / Android 11 / build RKQ1.200826.002
序列号：5f0421c8　bootloader：已解锁（verifiedbootstate=orange）

所有文件由 `/dev/block/by-name/<分区>` 只读 dd 得到，未写入任何分区。
位于 `port/device-dump/backup/`，大小与 SHA256 前 16 位（与设备上一致）：

| 分区 | 大小 | 说明 |
|---|---|---|
| boot.img | 128 MiB | 内核+ramdisk（当前经 Magisk 补丁），也是 boot.img 打包模板 |
| dtbo.img | 32 MiB | device tree overlay，`androidboot.dtbo_idx=15` |
| vbmeta.img | 128 KiB | AVB 校验元数据 |
| persist.img | 64 MiB | **指纹模板/校准数据，最不可再生，务必保留** |
| modem.img | 320 MiB | 基带固件（含 NVRAM 相关） |
| xbl.img | 7 MiB | 二级 bootloader 主体（XBL） |
| aop.img | 512 KiB | Always-On Processor 固件 |
| abl.img | 2 MiB | Android bootloader（fastboot 实现） |

## 恢复方法（fastboot）

```sh
fastboot flash boot    boot.img
fastboot flash dtbo    dtbo.img
fastboot flash vbmeta  vbmeta.img
fastboot flash persist persist.img     # 只有指纹坏了才需要，平时别动
fastboot flash modem   modem.img
fastboot flash xbl     xbl.img
fastboot flash aop     aop.img
fastboot flash abl     abl.img
fastboot reboot
```

注意：
- `xbl`/`aop`/`abl` 是 bootloader 自己，刷错会**硬砖**（只能 EDL 救）。除非必要不要碰。
- `persist` 分区含指纹与传感器校准，写坏不可逆，恢复前先确认镜像来源。
- 移植阶段真正需要的是 `boot.img` 的反复刷写与回滚，其余分区只做备份留档。
