# BH1002（RK3588）Armbian 主线化移植

简体中文 | [English](README.en.md)（`en` 分支为英文入口）

本仓库保存一台 **BH1002 / RK3588 电视盒**（8GB LPDDR4X + 128GB eMMC，无屏无触摸）的 Linux 主线化移植成果：
从原厂 Android 12（vendor 5.10 内核）提取的 runtime 设备树与硬件资料、Linux 7.3.6 主线板级设备树、
U-Boot 2026.07 板级文件、Armbian rootfs 定制层与整包镜像制作说明，以及完整的排障记录。

- 怎么用这个仓库：[docs/USAGE.md](docs/USAGE.md)
- 现在做到哪一步：[docs/STATUS.md](docs/STATUS.md)
- 完整移植/排障史：[docs/PORTING-HISTORY.md](docs/PORTING-HISTORY.md)
- 两路 HDMI OUT 音频与手动切换：[docs/HDMI-OUT-AUDIO.md](docs/HDMI-OUT-AUDIO.md)
- 这个仓库是怎么整理出来的：[docs/CURATION.md](docs/CURATION.md)

## AI 辅助移植下一块板

- **移植手册**：[docs/PORTING-PLAYBOOK.md](docs/PORTING-PLAYBOOK.md) — 取证、DTS 差异、内核/U-Boot 改造、验证、回退
- **板级差异表模板**：[docs/BOARD-DELTA-TEMPLATE.md](docs/BOARD-DELTA-TEMPLATE.md) — 逐项证据化记录目标板与参考基线差异
- **AI 任务提示词**：[docs/AI-PORTING-PROMPT.md](docs/AI-PORTING-PROMPT.md) — 直接复制填空使用
- **DTS 对比工具**：[`scripts/compare-runtime-dts.py`](scripts/compare-runtime-dts.py) — 两份 runtime DTS 结构化 diff（解析 phandle）
- 英文版：[docs/en/PORTING-PLAYBOOK.md](docs/en/PORTING-PLAYBOOK.md)、[docs/en/BOARD-DELTA-TEMPLATE.md](docs/en/BOARD-DELTA-TEMPLATE.md)、[docs/en/AI-PORTING-PROMPT.md](docs/en/AI-PORTING-PROMPT.md)

> 规则：本仓库是 BH1002 参考基线；目标板没有证据的 GPIO/PHY/电源/复位/lane 参数必须标“未知”，不得猜测。

## 目录

| 目录 | 内容 |
| --- | --- |
| `android-dtb/` | 原厂 Android 12 runtime device-tree（正常启动 / recovery / boot.img EVB7 / U-Boot FIT FDT / dtbo overlay）及提取脚本 |
| `kernel-7.3/` | Linux 7.3.6 主线板级设备树 `rk3588-bh1002.dts`（含 dtb）、内核配置、dtb 构建说明与脚本 |
| `u-boot-2026.07/` | 主线 U-Boot 2026.07（commit `ece349a`）的 BH1002 板级 dts/defconfig、构建脚本与说明 |
| `armbian/` | BH1002 的 Armbian 26.11.3 (resolute) rootfs 修改说明、整包固件镜像制作与内容清单 |
| `patches/` | Linux 7.3.6 / U-Boot v2026.07 的 BH1002 板级 git-format 补丁 |
| `docs/` | 硬件清单、分区表、启动链分析、runtime DTS 分析、新板移植手册/差异表/AI 提示词、移植指南等 |
| `reports/` | 原厂 Android 运行态抓取的 dmesg/getprop/logcat/sysfs 快照 |
| `scripts/` | 运行时资料抓取脚本、`compare-runtime-dts.py` runtime DTS 对比工具 |

> 大文件不入库：内核/U-Boot 完整源码见 [Releases](#releases)，rootfs 镜像与整包固件 img、原厂分区备份等
> 见 [docs/CURATION.md](docs/CURATION.md) 的说明与获取方式。

## Releases

完整源码 tarball（已含 BH1002 板级文件，可直接编译）与补丁挂在 Releases：

**https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002**

| 附件 | 说明 |
| --- | --- |
| `linux-7.3.6-bh1002.tar.xz` | Linux 7.3.6 完整源码树 + `rk3588-bh1002.dts` + Makefile 条目（161 MB） |
| `u-boot-2026.07-bh1002.tar.xz` | U-Boot v2026.07 完整源码树 + BH1002 defconfig / DTS / u-boot dtsi（29 MB） |
| `linux-7.3.6-bh1002.patch` | Linux 7.3.6 独立 git-format 补丁（同 [`patches/`](patches/)） |
| `u-boot-2026.07-bh1002.patch` | U-Boot v2026.07 独立 git-format 补丁（同 [`patches/`](patches/)） |

补丁可对上游原版源码 `git apply` / `patch -p1`；tarball 已内置板级文件，解压后直接用
[`kernel-7.3/build-dtb.sh`](kernel-7.3/build-dtb.sh) / [`u-boot-2026.07/build.sh`](u-boot-2026.07/build.sh) 编译。

## 板级硬件

| 项 | 配置 |
| --- | --- |
| 型号 | BH1002，RK3588（4×Cortex-A76 + 4×Cortex-A55，Mali-G610 MC4） |
| 内存 | 8 GB LPDDR4X-2112 |
| 存储 | eMMC 116.5 GiB（`/dev/mmcblk0`，单分区 `armbi_root`，HS400） |
| 显示 | 两路 HDMI 输出：① 原生 HDMI0 TX（`fde80000`，dw_hdmi_qp）② DP1（`fde60000`）→ IT6563FN → HDMI；另有 HDMI IN（`hdmirx@fdee0000`，主线无驱动）。**无 eDP/DSI 屏、无触摸** |
| 有线网 | GMAC1（`ethernet@fe1c0000`），RGMII-RXID，外置 RTL8211F @MDIO1，1 Gbps（Armbian 接口名 `end0`） |
| 无线 | AP6275P（BCM43752A2，PCIe `pcie2x1l0`，GPIO0_C4 供电使能 / GPIO1_B4 复位）+ 蓝牙（UART9） |
| 音频 | ES8388 @ i2c7 + 两路 HDMI OUT 音频（HDMI0 `card0` I2S5→dw-hdmi-qp；DP1 `card2` SPDIF5→dw-dp），两路均实测可用 |
| 电源 | RK806（SPI2）+ RK8602/RK8603（i2c0），共 49 路 regulator；cpufreq/thermal 正常 |
| 其它 | RTC HYM8563 @ i2c6；加速度计 mxc6655xa @ i2c1；HUSB311 Type-C CC/PD @ i2c6 0x4e；ADC 按键；eMMC；USB3.1 Hub（`usb_host1_xhci`）；门铃/键鼠 HID |
| M.2 B-key | 原厂配 5G 模块，插槽走 PCIe2.0 x1（`pcie2x1l2`，与 SATA0 共用 `combphy0_ps`）；实测 NGFF SATA SSD 不识别（不走 SATA0） |
| Type-C | OTG0 `usb@fc000000`，mainline 下 USB2 可用；USB3 SuperSpeed 未通（枚举 480M，见 STATUS） |

## 当前状态（简要）

- **启动**：自编 U-Boot 2026.07 + Linux 7.3.6-edge-rockchip64（Armbian 26.11.3 resolute / GNOME），从 eMMC 正常启动
- **已通**：两路 HDMI 输出（1920×1080）及**两路 HDMI OUT 音频**（手动脚本切换默认输出，见 [docs/HDMI-OUT-AUDIO.md](docs/HDMI-OUT-AUDIO.md)）、
  GPU panthor（+ PanVK Vulkan 1.4，Mesa 26.2.4）、eMMC HS400、有线千兆 + WiFi + 蓝牙、
  音频 ES8388、RTC、加速度计、49 路 regulator、cpufreq/thermal、USB-A（USB3.1 Hub）、Type-C USB2、键鼠 HID
- **未完成/已知问题**：HDMI IN（无主线 rk3588-hdmirx 驱动）、Type-C USB3（HUSB311 无主线驱动 + SS 通路仍 RxDetect）、
  M.2 B-key（当前 DTS 为 SATA 模式；测 PCIe 需要正确 GPIO3_PD1 复位，之前试错导致挂死已回滚）、
  USB AX88179A 网卡（被 cdc_ncm 占用 NO-CARRIER，未使用可忽略）
- **收尾项已完成**：首次开机向导已还原（`.not_logged_in_yet` 流程）、已安装 `mesa-vulkan-drivers`（PanVK 可用）、
  已卸载预装镜像中不需要的 `gpsd-clients`（xgps / xgpsspeed 等）、两路 HDMI OUT 音频已修通并以手动脚本切换默认输出
- **整包固件 img**：已制作 7.04 GiB 单文件可启动镜像（见 `armbian/README.md`，不入库）

逐项状态、证据与后续见 [docs/STATUS.md](docs/STATUS.md)。

## 启动链与存储布局

```text
BootROM → MiniLoader（厂商 loader，Maskrom 刷写用）
        → LBA 0x40    idbloader.img（TPL DDR blob + SPL）
        → LBA 0x4000  u-boot.itb（FIT：U-Boot + BL31 v1.48 + BH1002 板级 DT）
        → GPT（LBA0 起，LBA 0x8000 = 16 MiB 起为主分区）
            p1  ext4 "armbi_root"  UUID 1e6a19a7-3428-48e6-8174-214f05b44acf
                /boot/boot.scr  (script bootmeth, 标准 Armbian 布局)
                /boot/armbianEnv.txt  fdtfile=rockchip/rk3588-bh1002.dtb  rootdev=UUID=1e6a19a7-...
        → Linux 7.3.6-edge-rockchip64 + GDM (GNOME) / ttyS2 1500000
```

串口：`uart2m0`（GPIO0_B5/B6，`serial@feb50000`），1500000 8N1，`console=ttyS2,1500000n8`；
`earlycon=uart8250,mmio32,0xfeb50000`（不能带波特率）。

## 版本基线

| 组件 | 版本 / 来源 |
| --- | --- |
| U-Boot | mainline v2026.07（commit `ece349ade2973e220f524ce59e59711cc919263f`），`2026.07_armbian-2026.07-bh1002` |
| ATF / DDR | rkbin BL31 v1.48；DDR `rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin` |
| 内核 | Linux 7.3.6 mainline（`7.3.6-edge-rockchip64`），板级 dts `rk3588-bh1002.dts` |
| rootfs | Armbian 26.11.3 resolute（Ubuntu 26.04 用户态）GNOME 桌面，基于 Armbian 官方 unofficial 镜像二次配置 |
| GPU / Vulkan | panthor 内核驱动 + Mesa 26.2.4 `mesa-vulkan-drivers`（driverName=panvk） |
| 整包 img | `bh1002-armbian-26.11.3-full-7g.img`，7.04 GiB，sha256 `58950159…`（本地 `armbian/09-rootfs/`，未入库） |

## 许可与致谢

- 本仓库中的板级 dts / 脚本 / 文档为本项目整理，可自由参考复用；
- Linux/U-Boot 源码分别遵循 GPL-2.0，Rockchip rkbin 二进制来自 armbian/rkbin；
- 板级 DTS 与配置以 BH1002 原厂 Android runtime 设备树与 RK3588 主线参考板为事实来源，独立整理。
