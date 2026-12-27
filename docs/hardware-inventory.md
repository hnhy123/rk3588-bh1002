# 硬件清单（boot dtb + 正常 Android 运行态 /proc/device-tree + dmesg）

> 来源：
> - `../android-dtb/kernel-evb7.dts`（boot.img 内 dtb）—— 通用 EVB7 参考板
> - `../android-dtb/runtime-android.dts`（**正常 Android 启动后** `/proc/device-tree`，2026-12-27 抓取）
> - `../reports/android-snapshot/dmesg.txt`、`getprop.txt`、`logcat.txt`、`sysfs_list.txt`
> - 用户确认（2026-12-27）：**本机没有接 eDP 屏，也没有触摸**（与运行态探测结果一致）
>
> 运行态 dt 共 1533 个节点 / 12765 行（含 `__symbols__`），root 带
> `model = "Rockchip RK3588 EVB7 LP4 V10 Board"`、`compatible = "rockchip,rk3588-evb7-lp4-v10","rockchip,rk3588"`，
> 是 **vendor 5.10 内核真实使用的设备树**（U-Boot 做过 fixup，见 `runtime-analysis.md`）。

## SoC / 内存 / 存储

| 项目 | 值 |
|------|-----|
| SoC | **Rockchip RK3588**（compatible: `rockchip,rk3588`；设备名 **BH1002**，产品 `rk3588_s_maidijie_bihuobox`） |
| DDR | LPDDR4X，2112 MHz，4 channel × 2GB = 8GB（U-Boot: DRAM 7.7 GiB；runtime memory reg 8GB） |
| eMMC | `mmc0` M30128 **117 GiB**（HS400 Enhanced strobe），mmcblk0p1~p15（15 个分区，动态分区 super） |
| 系统 | Android 12 userdebug（`ro.build.type=userdebug`，`ro.debuggable=0`，`ro.secure=1`，`ro.boot.flash.locked=1`，`verifiedbootstate=green`，`veritymode=enforcing`） |
| 内核 | Linux 5.10.110（Rockchip BSP，2024-05-10 编译） |

## 显示 —— 实际唯一输出：DP1 → IT6563FN → HDMI（无 eDP、无 MIPI-DSI 屏）

| 项目 | 值（来自 runtime dts + dmesg + 实测） |
|------|-----|
| 显示方式 | **外接 HDMI 显示**：`DP1 (fde60000.dp)` → **IT6563FN** DP→HDMI 桥接芯片 → HDMI 口 |
| 当前模式 | **1920×1080p60**，dclk 148.5 MHz（`route-dp1`: `video,hdisplay=1920 (0x780)`、`vdisplay=1080 (0x438)`、`vrefresh=60 (0x3c)`、`video,clock=0x24414=148500 kHz`） |
| 桥接芯片 | IT6563FN：pinctrl `dp2hdmi/it6563fn-reset-gpio`（GPIO0_D5=0x1d）；`dp2hdim-power-regulator` + `dp2hdim-power-en`；dmesg `debug_dp2hdmi out` |
| 显示控制器 | `vop@fdd90000`（rockchip-vop2）okay；`display-subsystem` 绑定 vop + `fde50000.dp`(DP0) + `fde60000.dp`(DP1) + `fde80000.hdmi`(HDMI0) |
| DRM 连接器（sysfs） | `card0-DP-1`、`card0-DP-2`、`card0-HDMI-A-1`、`card0-Writeback-1`（**没有 eDP 连接器**） |
| eDP / DSI | `edp@fdec0000`、`edp@fded0000`、`dsi@fde20000`、`dsi@fde30000` 全部 **disabled**（**本机没接 eDP/DSI 屏**，用户确认） |
| HDMI | `hdmi@fde80000`(hdmi0) okay（无连接）、`hdmi@fdea0000`(hdmi1)+`hdmiphy@fed70000` disabled；`hdmirx-controller@fdee0000` okay（HDMI-IN 采集，hdmirx-sound） |
| 背光 | `backlight`/`backlight1`/`backlight2` 三个 pwm-backlight 节点都 okay（0..255，default 200，pwm 25000ns）；但无内屏，实际状态 dummy regulator（可忽略） |
| 时序来源 | 由 **U-Boot 读显示端 EDID** 后 fixup 到 `route-dp1`（不是固定 panel timing） |

> 之前根据串口截图 OCR 写的“eDP 2736×1824”是**误读，作废**；实际是 HDMI 1080p 输出（DP1→IT6563FN）。
> 如需 EDID：应抓 `/sys/class/drm/card0-DP-1/edid`（`card0-eDP-1` 不存在，故之前 `edid.bin` 为 0 字节）。

## 触摸 / 传感器 / 摄像头

| 项目 | 运行时实际 |
|------|-----------|
| 触摸 | 驱动 `goodix,gt9xx` 存在，但 **本机没有接触摸**（用户确认）；dmesg：`goodix_ts_probe() start` → `Failed to get chip-type... GOODIX_GT9` → `I2C communication ERROR!` → `probe error`，无触摸输入设备 |
| 加速度计 | `gs_mxc6655xa` @ i2c-1 0x15（`gsensor` input2，probe 正常；校准数据未烧仅打印 warning） |
| 摄像头 | 无（`csi2-dphy0: No link between dphy and sensor`，rkisp 无 sensor 注册） |
| 按键 | `adc-keys`（input16）+ `rk805 pwrkey`（RK806 的 powerkey，input1）；`fd8b0030.pwm` input0；ES8388 headset-keys；HDMI0/DP0/DP1 sound 各建 input |
| 其他输入 | USB HID 键鼠（xhci-hcd.8.auto） |

## 电源 / 充电

| 项目 | 值 |
|------|-----|
| 主 PMIC | **RK806** @ SPI2.0（dmesg `rk806 spi2.0: chip id: RK806,ver:0x2,0x1`；powerkey 驱动名 `rk805 pwrkey`） |
| 额外 DCDC | `rockchip,rk8602` / `rockchip,rk8603`（rk860x-reg，i2c 上多颗） |
| USB PD/充电 | `hynetek,husb311` @ i2c@fec80000 (0x4e) + usb-c-connector；healthd `l=50 ... chg=au`（AC 充电） |
| RTC | `haoyu,hym8563`（i2c@fec80000） |

## 无线 / 音频 / 其它

| 项目 | 值 |
|------|-----|
| WiFi/BT | **AP6275P**，`wlan-platdata` → `wifi_chip_type = "ap6275pr3"`，**总线 = PCIe**（dmesg PCIe `0002:21:00.0`，vendor 14e4 dev 449d，chip 0xaae8 = BCM43752A2；`dhd` 驱动）；固件 `/vendor/etc/firmware/{fw_bcm43752a2_pcie_ag.bin, nvram_AP6275P.txt, clm_bcm43752a2_pcie_ag.blob}`；WIFI poweren **GPIO20**，OOB IRQ 148；BT = UART HCI（`bt-wake-gpio`/`bt-reg-on` 见 dt） |
| 音频 | **ES8388** @ i2c（`es8388@11`，`rockchip-es8388` card3 + headset-keys）、`spk-sd`/`hp-det`/`linein-det`；另有 `rockchip-hdmi0`(card0)、`rockchip,dp0`(card1)、`rockchip,dp1`(card2)、`rockchip,hdmiin-sound`(card5)、`rockchip,sound-micarray` |
| 以太网 | **GMAC1** `ethernet@fe1c0000`，RGMII-RXID，外置 **RTL8211F** PHY（MDIO 地址 1，复位 GPIO0_C5 active-low，tx_delay=0x39，MAC d2:5f:b0:e5:6c:68）；实测 1 Gbps 全双工。注：U-Boot 日志 `No ethernet found` 只是 U-Boot 自己的 DTS 没启用 GMAC（Armbian 已补） |
| M.2 B-key | 原厂配 **5G 模块**；硬件线索指向 **PCIe2.0 x1**（`pcie2x1l2@fe190000` 带 PERST 复位 GPIO0_D1、与 `sata0` 共用 `combphy0_ps`、供电 `pcie20_3v3_ssd`、选择脚 `pcie20_select` GPIO4_B4）；实测插 NGFF SATA SSD 冷启动 `ata1: SATA link down`（选择脚低/高均如此），槽位不走 SATA。原厂 Android 的 RIL 是 mock（libcdx-ril 里 mock.sim.*），Android 未见 5G USB/PCIe 设备 |
| USB | USB2/USB3 PHY、`rockchip,rk3588-usbdp-phy`、Type-C（husb311）；host 侧接键鼠（xhci-hcd.8.auto） |
| 串口 | serial2 `/serial@feb50000` @1500000 8N1（console=ttyFIQ0 + fiq-debugger） |

## 运行时 dt 与 boot dtb 的差别（摘要）

- 节点数：boot dtb 1532 → runtime 1533（新增 `/memory` 节点）
- 所有节点 `status` **完全一致**（U-Boot 未改 status；eDP/DSI 本来就 disabled）
- U-Boot fixup 主要是：
  - `/memory` 节点补全（8GB：reg 分段）
  - `/chosen`：`bootargs`（androidboot.* 完整命令行）、`linux,initrd-start/end`
  - root：`serial-number = "STRK552023100081"`
  - 两个网卡/蓝牙节点：`local-mac-address`（`ce:5f:b0:e5:6c:68`、`d2:5f:b0:e5:6c:68`）
  - `route-dp1` 写入 video/logo 属性（1920×1080p60）
  - `reserved-memory` drm-logo 等
- 详见 `runtime-analysis.md`

## 仍未确认

- [ ] IT6563FN 上电/初始化时序（reset GPIO0_D5、dp2hdim power en）—— mainline 移植 HDMI 输出关键
- [ ] 电池/充电（电量计、husb311 PD 能力）
- [ ] ADC 按键分压表
- [ ] 背光三路节点对应（无内屏，可能不用管）

## 原始抓取文件

`../reports/android-snapshot/`：`bh-runtime-dt.tar`（/proc/device-tree 10.5MB）、`dmesg.txt`、`getprop.txt`、`logcat.txt`、`sysfs_list.txt`、`抓资料日志.txt`、`edid.bin`（0 字节，原因见上）。
