# Board Delta Template (target vs BH1002 reference baseline)

Copy to `docs/en/BOARD-DELTA-<board>.md` and fill in. Every target value needs evidence
(runtime DTS path/line, dmesg, sysfs, photos/silkscreen, schematic). Write `UNKNOWN`
when evidence is missing — never guess. Status: `confirmed / unknown / N/A / to verify`.

## 0. Basic

| Item | BH1002 baseline | Target | Evidence | Status |
|---|---|---|---|---|
| Model / silkscreen | BH1002 |  |  |  |
| SoC | RK3588 |  |  |  |
| RAM | 8GB LPDDR4X-2112 |  |  |  |
| eMMC | 128GB eMMC HS400 |  |  |  |
| Panel / touch | none (no eDP/DSI, no touch) |  |  |  |
| Debug UART | uart2 m0 (GPIO0_B5/B6), 1500000 8N1 |  |  |  |

## 1. Boot & partitions

| Item | BH1002 baseline | Target | Evidence | Status |
|---|---|---|---|---|
| Boot medium | eMMC (spl boot order sdhci) |  |  |  |
| Vendor ATF/DDR | BL31 v1.48 + DDR lp4_2112MHz_lp5_2400MHz_v1.20_20250926 |  |  |  |
| Partition offsets | idb LBA 0x40, uboot 0x4000, rootfs 0x8000 |  |  |  |
| rootfs UUID / label | `1e6a19a7-...` / `armbi_root` |  |  |  |
| U-Boot params | load addr `0xc00800`, see reference defconfig |  |  |  |

## 2. Power tree

| Item | BH1002 baseline | Target | Evidence | Status |
|---|---|---|---|---|
| Main PMIC | RK806 @ SPI2 (21 rails) |  |  |  |
| Aux PMIC | RK8602 @ i2c0 0x42, RK8603 @ i2c0 0x43 |  |  |  |
| CPU/GPU/VPU rails | see `rk3588-bh1002.dts` |  |  |  |
| always-on / enable GPIOs | see DTS regulators |  |  |  |
| Added/removed rails | — |  |  |  |

## 3. Interfaces

| Item | BH1002 baseline | Target | Evidence | Status |
|---|---|---|---|---|
| eMMC | sdhci, bus-width=8, HS400, no-sd |  |  |  |
| SD card | check |  |  |  |
| M.2 B-key / PCIe / SATA | vendor 5G module; `pcie2x1l2` (`combphy0_ps`); DTS currently SATA mode |  |  |  |
| Other PCIe/SATA | WiFi `pcie2x1l0`, USB3.1 hub, etc. |  |  |  |
| HDMI outputs | ① native HDMI0 TX ② DP1→IT6563FN→HDMI |  |  |  |
| HDMI IN | hdmirx `fdee0000` (no mainline driver) |  |  |  |
| Ethernet | GMAC1 `fe1c0000`, RGMII-RXID, RTL8211F PHY@1, 1Gbps |  |  |  |
| WiFi / BT | AP6275P (`pcie2x1l0`), BT UART9 |  |  |  |
| Type-C | OTG0 `usb@fc000000`, HUSB311 @ i2c6 0x4e, USB2 works / USB3 not yet |  |  |  |
| USB-A / hub | `usb_host1_xhci` USB3.1 hub |  |  |  |
| Audio | ES8388 @ i2c7 + i2s0_8ch |  |  |  |
| RTC / sensors / keys | HYM8563 @ i2c6; mxc6655xa @ i2c1; ADC keys |  |  |  |

## 4. GPIO / reset / enable details

| Purpose | BH1002 baseline | Target | Evidence | Status |
|---|---|---|---|---|
| Ethernet PHY reset | GPIO0_C5 (active low, 0/20ms/100ms) |  |  |  |
| Ethernet PHY addr / tx_delay | PHY@1 / 0x39 |  |  |  |
| WiFi power / reset | GPIO0_C4 / GPIO1_B4 |  |  |  |
| BT wake / reset | see DTS |  |  |  |
| HDMI0 FRL enable | GPIO4_B1 (active low) |  |  |  |
| DP/bridge power / reset | see DTS |  |  |  |
| Type-C VBUS / CC | see DTS / HUSB311 |  |  |  |
| Other |  |  |  |  |

## 5. Change log

| File/node | Before (BH1002) | After (target) | Evidence | Verification |
|---|---|---|---|---|
|  |  |  |  |  |

## 6. Unknowns / risks

| # | Question | Impact | Evidence needed | Status |
|---|---|---|---|---|
| 1 |  |  |  |  |

## 7. Verification

| Item | Command/method | Result | Notes |
|---|---|---|---|
| UART U-Boot / kernel boot | serial 1500000, dmesg |  |  |
| eMMC / rootfs | lsblk, df -h |  |  |
| Dual HDMI out | /sys/class/drm, modetest |  |  |
| Ethernet 1G / DHCP | ip -br addr, ethtool end0 |  |  |
| WiFi / BT | nmcli, bluetoothctl |  |  |
| USB2/USB3 / Type-C | lsusb -t, dmesg |  |  |
| Audio / RTC / sensors | aplay -l, hwclock |  |  |
| GPU / Vulkan | vulkaninfo --summary |  |  |
