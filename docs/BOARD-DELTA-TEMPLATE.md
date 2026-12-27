# 板级差异表模板（目标板 vs BH1002 参考基线）

复制本文件为 `docs/BOARD-DELTA-<board>.md` 后逐项填写。
规则：**“目标板值”必须有证据来源**（runtime DTS 行号、dmesg、sysfs、丝印/照片、原理图）；
没有证据的写 `未知`，不要留猜测值。状态列用：`确认 / 未知 / 不适用 / 待验证`。

## 0. 基本信息

| 项 | BH1002 参考基线 | 目标板 | 证据来源 | 状态 |
|---|---|---|---|---|
| 商业/板名、丝印 | BH1002 |  |  |  |
| SoC / 封装 | RK3588 |  |  |  |
| RAM 容量/颗粒/频率 | 8GB LPDDR4X-2112 |  |  |  |
| eMMC 容量/总线 | 128GB eMMC HS400 |  |  |  |
| 屏幕/触摸 | 无 eDP/DSI 屏，无触摸 |  |  |  |
| 电源适配器 | 待填（原厂规格） |  |  |  |
| 串口调试口 | uart2 m0（GPIO0_B5/B6），1500000 8N1 |  |  |  |

## 1. 启动与分区

| 项 | BH1002 参考基线 | 目标板 | 证据来源 | 状态 |
|---|---|---|---|---|
| 启动介质顺序 | eMMC（SPL boot order sdhci） |  |  |  |
| 原厂 loader/ATF | BL31 v1.48 + DDR lp4_2112MHz_lp5_2400MHz_v1.20_20250926 |  |  |  |
| 分区表 / idb 偏移 | idb LBA 0x40，uboot 0x4000，rootfs 0x8000 |  |  |  |
| rootfs UUID / 分区名 | `1e6a19a7-...` / `armbi_root` |  |  |  |
| U-Boot 串口/加载地址 | `0xc00800`，`bzenv`（见参考 defconfig） |  |  |  |

## 2. 电源树（PMIC / regulator）

| 项 | BH1002 参考基线 | 目标板 | 证据来源 | 状态 |
|---|---|---|---|---|
| 主 PMIC | RK806 @ SPI2（21 路） |  |  |  |
| 辅 PMIC | RK8602 @ i2c0 0x42、RK8603 @ i2c0 0x43 |  |  |  |
| CPU/GPU/VPU 供电映射 | 见 `rk3588-bh1002.dts` |  |  |  |
| always-on / 使能 GPIO | 见 DTS regulator 节点 |  |  |  |
| 新增/删除电源轨 | — |  |  |  |

## 3. 存储与外设接口

| 项 | BH1002 参考基线 | 目标板 | 证据来源 | 状态 |
|---|---|---|---|---|
| eMMC 控制器/属性 | sdhci，bus-width=8，HS400，no-sd |  |  |  |
| SD 卡 | 待核对（有无卡座） |  |  |  |
| M.2 B-key / PCIe / SATA 复用 | 原厂插 5G 模块；`pcie2x1l2`（`combphy0_ps`），当前 DTS 为 SATA 模式 |  |  |  |
| 其它 PCIe/SATA | WiFi `pcie2x1l0`，USB3.1 hub 等 |  |  |  |
| HDMI OUT 路数与方案 | ① HDMI0 原生 TX ② DP1→IT6563FN→HDMI |  |  |  |
| HDMI IN | hdmirx `fdee0000`（主线无驱动） |  |  |  |
| 有线网 | GMAC1 `fe1c0000`，RGMII-RXID，RTL8211F PHY@1，1Gbps |  |  |  |
| WiFi / BT | AP6275P（`pcie2x1l0`），BT UART9 |  |  |  |
| USB Type-C | OTG0 `usb@fc000000`，HUSB311 @ i2c6 0x4e，USB2 通/ USB3 未通 |  |  |  |
| USB-A / Hub | `usb_host1_xhci` USB3.1 Hub |  |  |  |
| 音频 codec | ES8388 @ i2c7 + i2s0_8ch |  |  |  |
| RTC / 传感器 / 按键 | HYM8563 @ i2c6；mxc6655xa @ i2c1；ADC 按键 等 |  |  |  |

## 4. GPIO / 复位 / 使能 明细

> 注意 runtime DTS 里的 `<0xNN ...>` 是 phandle，必须对照 `gpio@...` 节点换算成 `gpioN RK_PxY`。

| 用途 | BH1002 参考值 | 目标板值 | 证据来源 | 状态 |
|---|---|---|---|---|
| 有线 PHY reset | GPIO0_C5（active low，延时 0/20ms/100ms） |  |  |  |
| 有线 PHY 地址 / tx_delay | PHY@1 / 0x39 |  |  |  |
| WiFi 供电 / 复位 | GPIO0_C4 / GPIO1_B4 |  |  |  |
| 蓝牙 wake/reset | 见 DTS |  |  |  |
| HDMI0 FRL enable | GPIO4_B1（active low） |  |  |  |
| DP/桥 供电 / 复位 | 见 DTS |  |  |  |
| Type-C VBUS / CC | 见 DTS / HUSB311 |  |  |  |
| 其它 |  |  |  |  |

## 5. 移植改动记录

| 文件/节点 | 改动前（BH1002） | 改动后（目标板） | 依据 | 验证结果 |
|---|---|---|---|---|
|  |  |  |  |  |
|  |  |  |  |  |

## 6. 未确认/风险项

| 编号 | 问题 | 影响 | 需要什么证据 | 负责人/状态 |
|---|---|---|---|---|
| 1 |  |  |  |  |
| 2 |  |  |  |  |

## 7. 验证结果

| 项目 | 命令/方法 | 结果 | 备注 |
|---|---|---|---|
| 串口 U-Boot / 内核启动 | 串口 1500000，`dmesg` |  |  |
| eMMC / rootfs | `lsblk`、`df -h` |  |  |
| 双 HDMI 输出 | `ls /sys/class/drm/`、`modetest` |  |  |
| 有线 1Gbps / DHCP | `ip -br addr`、`ethtool end0` |  |  |
| WiFi / 蓝牙 | `nmcli`、`bluetoothctl` |  |  |
| USB2/USB3 / Type-C | `lsusb -t`、`dmesg` |  |  |
| 音频 / RTC / 传感器 | `aplay -l`、`hwclock` |  |  |
| GPU / Vulkan | `vulkaninfo --summary` |  |  |
