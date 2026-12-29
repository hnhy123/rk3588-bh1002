# 当前实际进展

记录时间：2026-12-29（截至 00:35 手动切换方案收尾）。依据：各目录文档、板子实测串口/SSH 日志与备份镜像。

证据等级：
- **实测**：有板子上的寄存器读数、串口日志、SSH 输出或枚举记录。
- **产物**：有代码 / 构建产物，未单独复验。
- **未知**：没有记录。

## 一句话结论

BH1002 已能稳定运行 **U-Boot 2026.07 + Linux 7.3.6 主线 + Armbian 26.11.3 (resolute / GNOME)**：
两路 HDMI OUT 出图且**两路音频均可用**（手动脚本切换默认输出）、GPU panthor/PanVK、WiFi+蓝牙、
有线千兆、eMMC、ES8388 音频、RTC、电源/温控/调频等都已工作，
并制作了 7.04GiB 的一体化整包固件镜像。遗留问题集中在 **HDMI IN、Type-C USB3、M.2 B-key（5G/NVMe 槽）**。

## 功能矩阵

| 项目 | 状态 | 证据 |
| --- | --- | --- |
| 启动链 | ✅ | **实测**：U-Boot 2026.07_armbian-2026.07-bh1002（uart2m0 修正后串口有 `=>`），bootflow scan 自动找 `/boot/boot.scr` 启动 rootfs；systemd 正常 |
| eMMC | ✅ | **实测**：HS400 Enhanced Strobe，`/dev/mmcblk0p1` ext4 `armbi_root`，首启自动扩到 115G |
| HDMI OUT #1 | ✅ | **实测**：原生 HDMI0（`fde80000` dw_hdmi_qp），`card0-HDMI-A-1` connected/enabled，EDID 256B，1920×1080@60，fb0 1920×1080 |
| HDMI OUT #2 | ✅ | **实测**：DP1（`fde60000`）→ IT6563FN → HDMI，`card0-DP-1` connected/enabled，1920×1080；IT6563 自带 MCU/Flash，用 mainline dw-dp 自带 connector 即可 |
| GPU / 3D | ✅ | **实测**：panthor 驱动启用（Mali-G610 MC4），GNOME 桌面正常 |
| Vulkan (PanVK) | ✅ | **实测**：`mesa-vulkan-drivers` 26.2.4，`vulkaninfo --summary` 显示 GPU0 = Mali-G610 MC4，driverName=panvk，API 1.4.354 |
| 有线网 | ✅ | **实测**：GMAC1 + RTL8211F，接口 `end0`，1 Gbps Full，DHCP 192.168.31.171/24，可 ping 外网 |
| WiFi | ✅ | **实测**：AP6275P PCIe（`pcie2x1l0`，14e4:449d），NM 连接成功 192.168.31.12 |
| 蓝牙 | ✅ | **实测**：UART9，hci0 UP |
| 音频（ES8388） | ✅ | **实测**：ES8388 @i2c7 + i2s0_8ch 声卡注册，headphone 检测可用 |
| HDMI OUT #1 音频 | ✅ | **实测**：`card0 hdmi0`（I2S5 → dw-hdmi-qp codec），`aplay -D hw:0,0` rc=0、ELD 正常 |
| HDMI OUT #2 音频 | ✅ | **实测**：`card2 RK3588 DP1`（SPDIF5 → dw-dp codec），`aplay -D hw:2,0` 10s 音频 10.008s rc=0；根因为 `CLKSEL_CON(126)` 硬件复位选错 SPDIF5 MCLK fracmux，详见 [HDMI-OUT-AUDIO.md](HDMI-OUT-AUDIO.md) |
| 双 HDMI 默认输出切换 | ✅ 手动 | **实测**：自动切换（轮询守护 / udev 事件）与内核 HPD 冲突导致卡死，已全部停用；采用手动脚本 `bh1002-audio-switch`（不常驻/不监听热插拔），换口等画面出来后执行一次，`pw-play` rc=0 |
| RTC / 加速度计 | ✅ | **实测**：HYM8563 @i2c6 0x51；mxc6655xa @i2c1 0x15 |
| 电源 / 调频 / 温控 | ✅ | **实测**：RK806 + RK8602/8603，49 路 regulator，三簇 cpufreq/thermal 正常 |
| USB-A (USB3.1 Hub) | ✅ | **实测**：`usb_host1_xhci`（fc400000）带 USB3.1 Hub，5000M 设备（AX88179 等）可枚举 5G |
| USB 键鼠 HID | ✅ | **实测**：Hub 下级 USB HID 键鼠工作 |
| Type-C USB2 | ✅ | **实测**：`usb_host0_xhci`（fc000000）USB2 480M 枚举正常（热插拔后） |
| Type-C USB3 | ❌ | **实测**：NVMe 盒 / U 盘均只 480M，xHCI port02（SS）停在 RxDetect。已加 lane mux `<2 3>` + parkmode quirk；正反插都试过；HUSB311（i2c6 0x4e）在位但 mainline 无驱动，CC 方向/role 未接管；疑与 lane 方向/硬件走线有关，未解决 |
| HDMI IN | ❌ 未做 | 无 mainline `rk3588-hdmirx` 驱动（`hdmirx@fdee0000` 未启用） |
| M.2 B-key | ❌ 待定 | NGFF SATA SSD 不识别（`ata1: SATA link down`，高/低选择脚都试过）；原厂配 5G 模块，槽位应走 PCIe2.0 x1（`pcie2x1l2` / `combphy0_ps`）。试过切 PCIe DTB 但 reset-gpios 写错（GPIO0_D1 ≠ 实际 GPIO3_PD1）导致挂死，已回滚 SATA 模式；未重新测试 |
| 首次开机向导 | ✅ 已还原 | **实测(配置)**：创建 `/root/.not_logged_in_yet`、`default.target→multi-user`、启用 firstlogin-gdm.timer；下次启动生效（待重启验证屏幕向导） |
| xgps/xgpsspeed | ✅ 已卸载 | **实测**：`apt purge gpsd-clients`，`which xgps` 无 |
| AX88179A 网卡 | ⚠️ 未用 | 被 `cdc_ncm` 占用 / NO-CARRIER（另一路 USB 网卡，不影响板载网口；未处理） |

## 版本与产物

| 组件 | 值 / 路径 |
| --- | --- |
| U-Boot | v2026.07，`2026.07_armbian-2026.07-bh1002`；FIT 含 BL31 v1.48、DDR v1.20_20250926、BH1002 板级 DT；产物不入库，见 [u-boot-2026.07/README.md](../u-boot-2026.07/README.md) |
| 内核 | Linux 7.3.6-edge-rockchip64（Armbian 源）；dtb `rk3588-bh1002.dtb`（sha256 `e0d72359…`） |
| rootfs | Armbian 26.11.3 resolute（Ubuntu 26.04）+ GNOME；`armbi_root` UUID `1e6a19a7-3428-48e6-8174-214f05b44acf` |
| 板子账号 | `root` / `bh1002`，密码均 `123456`（`bh1002` 在 adm/sudo/video/render 等组） |
| 整包 img | 本地 `bh1002-armbian-26.11.3-full-7g.img`（7.04 GiB，sha256 `58950159cdc13154b4b3adc04b2c1bf409c66587ccf2ce71d7272173d01fde8c`），布局：GPT + 16MiB 引导间隙 + 7GiB ext4 根分区，首启自动扩满 eMMC |

## 下一步可选项

1. **Type-C USB3**：补 mainline 的 HUSB311/TCPM 驱动 + DTS 的 typec connector / orientation-switch / role-switch 图；
   或先用 U-Boot 主机枚举 / 硬件走线确认 Type-C SS 是否真的连通。若硬件只接 USB2 则到此为止。
2. **HDMI IN**：移植 Rockchip `rk3588-hdmirx` 驱动并启用 `hdmirx@fdee0000`。
3. **M.2 B-key**：若插 5G 模块（PCIe），切 DTS 到 `pcie2x1l2`（正确复位 `<&gpio3 RK_PD1 GPIO_ACTIVE_HIGH>`），
   测试 `lspci` / MHI / QMI；若插 NVMe SSD 需先确认供电与 lane 是否支持。
4. **日常使用**：装 mesa-vulkan-drivers（已做）、时区/输入法/apt 源、备份 eMMC 镜像等。
