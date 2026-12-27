# BH1002 vs really TVI2340R — 板级差异对照

数据来源：
- really：`really-rk3588.dts`（mainline 7.3.6 内核，从 `/boot/dtb/rockchip/rk3588-really.dtb` 反编译）
- BH1002：`../../android-dtb/runtime-android.dts`（Android 5.10 vendor 内核运行态，真实硬件）

## 1. 可直接对齐的部分（U-Boot 已对齐）

| 项 | 两者 | 说明 |
|----|------|------|
| SoC / DDR | RK3588 / LPDDR4X 2112MHz 8GB | 同一 ROCKCHIP_TPL（lp4_2112MHz） |
| PMIC | RK806 @ `spi@feb20000` | 同一总线（BH1002 节点名 `rk806single@0`，really `pmic@0`） |
| 串口 | uart2 `serial@feb50000`，pinctrl `uart2m1_xfer`（GPIO4_C0/C1），1500000 8N1 | 一致 |
| 存储 | eMMC `sdhci@fe2e0000` 8bit | 一致 |
| U-Boot | v2026.07 + BL31 v1.48 + DDR v1.20_20250926 | defconfig 直接沿用 really（仅改 DEVICE_TREE/FDT_FILE/LOCALVERSION） |

## 2. 硬件接线差异（内核 dts 必须按 BH1002 自己写）

| 外设 | BH1002（按运行态 dts） | really TVI2340R | 备注 |
|------|------------------------|-----------------|------|
| 显示输出 | **DP1 `dp@fde60000` → IT6563FN(DP→HDMI) → HDMI**，1080p60；eDP/DSI 全 disabled；HDMI0/DP0/hdmi1 不用 | **MIPI-DSI `dsi@fde30000` + LVDS/DSI 屏**、`dp@fde50000`(DP0)、`hdmi@fdea0000`(HDMI1) okay；`dp@fde60000` disabled | ⚠️ 完全不同的显示链；mainline 是否自带 IT6563FN 驱动需确认（可能需移植 vendor `dp2hdmi`） |
| 触摸 | 无硬件（dts 有 `gt9xx@14` @ `i2c@feab0000`，驱动 probe 失败） | GT9110 `touchscreen@14` @ `i2c@feac0000`，okay | BH1002 内核 dts 应删除/禁用 |
| 摄像头 | `ov50c40@36`、`aw8601@c` @ `i2c@feac0000`（无 sensor link） | 无（really 无摄像头节点） | BH1002 可先禁用 ISP/CSI |
| WiFi | **AP6275P (BCM43752A2, 14e4:449d) 走 `pcie@fe170000`**（vendor 用 `wireless-wlan` platdata 描述，电源 GPIO20、OOB IRQ 148） | 同芯片但挂 **`pcie@fe190000`**（节点 `wifi@0,0`，14e4,449d） | ⚠️ 控制器不同：BH1002 需启用 `pcie@fe170000` + `pcie30phy`/`combphy` 对应项并核对 reset/power GPIO |
| 音频 codec | ES8388 `@0x11` 在 **`i2c@fec90000`** | ES8388 `audio-codec@11` 在 **`i2c@feab0000`** | 总线不同；codec 地址同 0x11 |
| RTC | HYM8563 `@0x51` 在 **`i2c@fec80000`** | `rtc@51` 在 **`i2c@feac0000`** | 总线不同 |
| Type-C PD | HUSB311 `@0x4e` 在 `i2c@fec80000` | `usb-typec@4e` 在 `i2c@fec80000` | 总线相同；really 还有 `bridge@2b` |
| 加速度计 | mxc6655xa `@0x15` 在 `i2c@fea90000` | `accelerometer@18` 在 `i2c@fec80000`（地址也不同） | 器件/地址/总线都不同 |
| PMIC | RK806 @ `spi@feb20000` | RK806 @ `spi@feb20000` | 同上 |
| 风扇 | 无（未在运行态 dts 见到 pwm-fan） | `pwm-fan` @ pwm3，okay | 需在 BH1002 运行态再确认 |
| 其它 | 有 hdmirx（HDMI-IN）、声卡 hdmi0/dp0/dp1/hdmiin/micarray | 有 hdmi1-sound、Really-PDM-Mics、Really-ES8388、hdmi0-sound disabled | 按 BH1002 实际保留 |

> 结论：**U-Boot 层 100% 对齐 really**（已完成，产物见 `../../u-boot-2026.07/`）；
> **内核 dts 不能照抄 really**，以 really 的 mainline 写法（graph/endpoint、rk806、es8388、pcie wifi）
> 为结构模板，逐节点按 `../../android-dtb/runtime-android.dts` 里 BH1002 的总线/GPIO/中断重写。

## 3. 下一步（建议顺序）

1. 先把 `../../u-boot-2026.07/u-boot-rockchip.bin` 刷到 BH1002（LBA 0x40），串口确认 `U-Boot 2026.07_armbian-2026.07-bh1002` + `=>` 命令行、`mmc list` 能看到 eMMC；
2. 内核：先让 `pcie@fe170000`(WiFi) + `i2c@fec90000`(ES8388) + `i2c@fec80000`(HUSB311/HYM8563) + RS485/串口这些基础节点与 BH1002 对上，用最小 initramfs 启动；
3. 显示（DP1→IT6563FN）单独攻：先在 mainline 里查 IT6563/IT6563FN 驱动支持，没有再移植 vendor `drivers/gpu/drm/bridge/dp2hdmi`；
4. 无线固件直接用 really 的 `armbian-firmware`（fw_bcm43752a2_pcie_ag.bin / nvram_AP6275P.txt / clm blob）。
