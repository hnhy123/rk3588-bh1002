# Armbian 移植所需的资料清单

> 打勾为已有/已提取，空框为还需要收集的。

## 一、已有（本工作区内）

- [x] 全部分区备份：`../BH1002-img/`（boot、uboot、trust、dtbo、vbmeta、super、misc、security、recovery、backup、cache、metadata、extra、baseparameter、idb_front）
- [x] 跳过 userdata 的连续全盘前端镜像：`../quanpan/firmware_no_userdata.img`（8.5GiB）
- [x] GPT 分区表：`00-hardware/partition-table.txt`
- [x] 备份 SHA256：`00-hardware/backup-hashes.txt`
- [x] kernel dtb / uboot fdt / dtbo overlay 的 dtb+dts：`02-dts/`
- [x] 启动链、镜像布局分析：`01-analysis/boot-chain-and-layout.md`
- [x] 硬件清单（dtb 版）：`00-hardware/hardware-inventory.md`
- [x] 串口接法：serial2(`/serial@feb50000`, 0xfeb50000)，1500000 8N1；rkdeveloptool 刷写工具

## 二、还需要补的资料

### A. 硬件资料（最能少踩坑）

- [ ] 原理图 / PCB 点位图 / BOM（至少：电源树、GPIO 分配、各 IC 型号）
- [ ] 屏幕面板规格书：型号、分辨率 2736×1824、初始化序列、背光 PWM 通道、供电时序
- [ ] 触摸规格书：GT9xx 具体型号、坐标映射（当前 dtb 的 1536×2048 与屏不符）
- [ ] WiFi/BT 模组：AP6275P 规格书（SDIO 还是 PCIe、供电/使能/唤醒 GPIO、固件文件）
- [ ] 电源：RK806 的 DVS/供电配置、HUSB311 Type-C/PD 配置、电池/充电与电量计（若有）
- [ ] 按键：adc-keys 分压表、vol+/vol-/home 按键
- [ ] 音频：ES8388 接法、功放/扬声器/耳机检测
- [ ] 传感器/摄像头是否实装（加速度计 mxc6655xa、OV50C40、AW8601）

### B. 软件 / 源码

- [ ] **厂商 BSP 内核源码**：Rockchip Android12 / Linux 5.10.110 源码（与设备同版本，含本机 board dts）
      —— 若拿不到，至少要有正常的 Rockchip `rk3588_linux5.10` release 源码
- [ ] Armbian build 框架：https://github.com/armbian/build
- [ ] mainline 内核（6.1/6.6）与 mainline U-Boot（2024.04+，rk3588 支持）
- [ ] Rockchip rkbin（DDR init / BL31 / TPL/SPL 二进制，确认支持 LPDDR4X 2112MHz）
- [ ] 设备内核配置：`/proc/config.gz`（Android 运行态）
- [ ] 厂商固件文件：`/vendor/etc/firmware`、`/system/etc/firmware`（WiFi/BT、可能还有 DSP/ADSP 等）
- [ ] `super.img` 解包所需工具：`lpunpack`（AOSP），可提前解出 vendor/system 参考

### C. 运行态采集（必须，见 `04-runtime-capture/`）

- [ ] `/sys/firmware/fdt`（或 `/proc/device-tree` 打包）→ runtime.dts
- [ ] `/sys/class/drm/card0-eDP-1/edid`
- [ ] `dmesg`、`/proc/cmdline`、`getprop`
- [ ] `/sys/class/leds`、`/sys/class/backlight`、`/sys/class/input`、`/sys/bus/i2c/devices` 列表
- [ ] `ls -l /vendor/lib64/hw/`、`/vendor/bin/`、`/vendor/etc/init/`

### D. 工具

- [x] `dtc`、`fdtdump`、`rkdeveloptool`、Minicom/串口
- [ ] `mkbootimg` / `mkbootfs`（Android boot v2 打包，用于原厂 U-Boot 路线）
- [ ] `lpunpack` / `lpdump`（解 super.img）
- [ ] Armbian 编译环境（Ubuntu 22.04/24.04 x86_64，或本机交叉编译）
- [ ] `adb`（授权后用于抓运行态；未授权时用设备终端 App 代替）

## 三、优先级

1. **runtime device-tree + dmesg + EDID**（决定你 dts 对不对）
2. **厂商 5.10 BSP 源码 + board dts**（决定驱动全不全）
3. **原理图/BOM**（决定 GPIO/供电是否对得上）
4. Armbian build 环境搭建（决定打包上线）
