# BH1002 (RK3588) Armbian Mainline Port

[简体中文](README.md) | English

This repository documents the Linux mainline port of a **BH1002 / RK3588 TV box**
(8 GB LPDDR4X + 128 GB eMMC, no panel / no touch): the vendor Android 12 runtime
device tree and hardware data extracted from the device, the Linux 7.3.6 board
device tree, U-Boot 2026.07 board files, the Armbian rootfs customisation and
full-image build notes, and the complete troubleshooting history.

- How to use this repo: [docs/USAGE.md](docs/USAGE.md) (Chinese)
- Current status: [docs/STATUS.md](docs/STATUS.md) (Chinese)
- Full porting / debugging history: [docs/PORTING-HISTORY.md](docs/PORTING-HISTORY.md) (Chinese)
- How this repo was curated: [docs/CURATION.md](docs/CURATION.md) (Chinese)

> Most detailed documents under `docs/` are written in Simplified Chinese; this
> README and the `en` branch give the English overview.

## AI-assisted porting kit (for another RK3588 board)

- **Playbook**: [docs/en/PORTING-PLAYBOOK.md](docs/en/PORTING-PLAYBOOK.md) — evidence capture, DTS diff, kernel/U-Boot changes, verification, rollback
- **Delta template**: [docs/en/BOARD-DELTA-TEMPLATE.md](docs/en/BOARD-DELTA-TEMPLATE.md)
- **Prompt template**: [docs/en/AI-PORTING-PROMPT.md](docs/en/AI-PORTING-PROMPT.md)
- **DTS diff tool**: [`scripts/compare-runtime-dts.py`](scripts/compare-runtime-dts.py) — structural diff of two runtime DTS files with phandle resolution
- Chinese versions: [docs/PORTING-PLAYBOOK.md](docs/PORTING-PLAYBOOK.md), [docs/BOARD-DELTA-TEMPLATE.md](docs/BOARD-DELTA-TEMPLATE.md), [docs/AI-PORTING-PROMPT.md](docs/AI-PORTING-PROMPT.md)

> Rule: this repo is the BH1002 reference baseline. Any target GPIO/PHY/power/reset/lane
> value without target-board evidence must be marked UNKNOWN — never guessed.

## Releases

Full source archives (patched with the BH1002 board files) and clean patch sets
are attached to the GitHub release:

**https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002**

| Asset | Description |
| --- | --- |
| `linux-7.3.6-bh1002.tar.xz` | Complete Linux 7.3.6 source tree with `rk3588-bh1002.dts` + `Makefile` entry (161 MB) |
| `u-boot-2026.07-bh1002.tar.xz` | Complete U-Boot v2026.07 source tree with BH1002 defconfig, DTS and U-Boot dtsi (29 MB) |
| `linux-7.3.6-bh1002.patch` | Standalone git-format patch for Linux 7.3.6 (also in [`patches/`](patches/)) |
| `u-boot-2026.07-bh1002.patch` | Standalone git-format patch for U-Boot v2026.07 (also in [`patches/`](patches/)) |

Apply the patches to a pristine upstream tree with `git apply` or
`patch -p1`; the tarballs already contain the board files and can be built
directly with [`kernel-7.3/build-dtb.sh`](kernel-7.3/build-dtb.sh) and
[`u-boot-2026.07/build.sh`](u-boot-2026.07/build.sh).

## Repository layout

| Directory | Contents |
| --- | --- |
| `android-dtb/` | Vendor Android 12 runtime device tree (normal boot / recovery / boot.img EVB7 / U-Boot FIT FDT / dtbo overlay) and extraction scripts |
| `kernel-7.3/` | Linux 7.3.6 board DTS `rk3588-bh1002.dts` (+ compiled dtb), kernel config, DTB build notes and script |
| `u-boot-2026.07/` | Mainline U-Boot 2026.07 (commit `ece349a`) BH1002 DTS/defconfig/dtsi, build script and notes |
| `armbian/` | BH1002 Armbian 26.11.3 (resolute) rootfs customisation, full-image build notes and package list |
| `patches/` | Git-format board support patches for Linux 7.3.6 and U-Boot v2026.07 |
| `docs/` | Hardware inventory, partition table, boot chain analysis, runtime DTS analysis, porting guide, etc. |
| `reports/` | dmesg/getprop/logcat/sysfs snapshots captured on vendor Android |
| `scripts/` | Runtime capture scripts (Android side / host side) |

> Large binaries are not committed: full kernel/U-Boot source is available from
> the release above; rootfs images and vendor firmware backups are described in
> [docs/CURATION.md](docs/CURATION.md).

## Hardware summary

| Item | Configuration |
| --- | --- |
| Model | BH1002, RK3588 (4× Cortex-A76 + 4× Cortex-A55, Mali-G610 MC4) |
| RAM | 8 GB LPDDR4X-2112 |
| Storage | eMMC 116.5 GiB (`/dev/mmcblk0`, single partition `armbi_root`, HS400) |
| Display | Two HDMI outputs: ① native HDMI0 TX (`fde80000`, `dw_hdmi_qp`) ② DP1 (`fde60000`) → IT6563FN → HDMI; plus HDMI IN (`hdmirx@fdee0000`, no mainline driver). **No eDP/DSI panel, no touch** |
| Ethernet | GMAC1 (`ethernet@fe1c0000`), RGMII-RXID, external RTL8211F @ MDIO1, 1 Gbps (interface `end0`) |
| Wireless | AP6275P (BCM43752A2, PCIe `pcie2x1l0`, power enable GPIO0_C4 / reset GPIO1_B4) + Bluetooth (UART9) |
| Audio | ES8388 @ i2c7 + both HDMI OUT audio paths (HDMI0 `card0` I2S5→dw-hdmi-qp; DP1 `card2` SPDIF5→dw-dp), both verified working |
| Power | RK806 (SPI2) + RK8602/RK8603 (i2c0), 49 regulators total; cpufreq/thermal working |
| Other | RTC HYM8563 @ i2c6; accelerometer mxc6655xa @ i2c1; HUSB311 Type-C CC/PD @ i2c6 0x4e; ADC keys; eMMC; USB3.1 Hub (`usb_host1_xhci`); HID keyboard/mouse |
| M.2 B-key | Populated with a 5G module on the stock unit; the slot uses PCIe 2.0 x1 (`pcie2x1l2`, shares `combphy0_ps` with SATA0). An NGFF SATA SSD was tested and does not enumerate (slot is not wired to SATA0) |
| Type-C | OTG0 `usb@fc000000`; USB2 works under mainline, USB3 SuperSpeed is not working yet (enumerates at 480 Mbps, see STATUS) |

## Current status (summary)

- **Boot**: self-built U-Boot 2026.07 + Linux 7.3.6-edge-rockchip64 (Armbian 26.11.3 resolute / GNOME) booting from eMMC.
- **Working**: dual HDMI output (1920×1080) with **both HDMI OUT audio paths working** (manual default-sink switch script, see `docs/HDMI-OUT-AUDIO.md`), GPU panthor (+ PanVK Vulkan 1.4, Mesa 26.2.4), eMMC HS400, gigabit Ethernet + WiFi + Bluetooth, ES8388 audio, RTC, accelerometer, 49 regulators, cpufreq/thermal, USB-A (USB3.1 hub), Type-C USB2, HID input.
- **Not finished / known issues**: HDMI IN (no mainline `rk3588-hdmirx` driver), Type-C USB3 (no mainline HUSB311 driver + SS path stays in RxDetect), M.2 B-key (DTS currently SATA mode; PCIe test needs correct GPIO3_PD1 reset; earlier trial caused a boot hang and was rolled back), USB AX88179A NIC (claimed by `cdc_ncm`, NO-CARRIER; ignored).
- **Final touches done**: first-boot wizard restored (`.not_logged_in_yet` flow), `mesa-vulkan-drivers` installed (PanVK available), unnecessary `gpsd-clients` (xgps / xgpsspeed etc.) purged, both HDMI OUT audio paths fixed with a manual default-output switch script.
- **Full disk image**: 7.04 GiB single-file bootable image built (see `armbian/README.md`, not committed).

See [docs/STATUS.md](docs/STATUS.md) for per-item status and evidence.

## Boot chain and storage layout

```text
BootROM → MiniLoader (vendor loader for Maskrom flashing)
        → LBA 0x40    idbloader.img (TPL DDR blob + SPL)
        → LBA 0x4000  u-boot.itb (FIT: U-Boot + BL31 v1.48 + BH1002 board DT)
        → GPT (at LBA0; main partition starts at LBA 0x8000 = 16 MiB)
            p1  ext4 "armbi_root"  UUID 1e6a19a7-3428-48e6-8174-214f05b44acf
                /boot/boot.scr  (script bootmeth, standard Armbian layout)
                /boot/armbianEnv.txt  fdtfile=rockchip/rk3588-bh1002.dtb  rootdev=UUID=1e6a19a7-...
        → Linux 7.3.6-edge-rockchip64 + GDM (GNOME) / ttyS2 at 1500000
```

Serial console: `uart2m0` (GPIO0_B5/B6, `serial@feb50000`), 1500000 8N1,
`console=ttyS2,1500000n8`; `earlycon=uart8250,mmio32,0xfeb50000` (without baud rate).

## Version baseline

| Component | Version / source |
| --- | --- |
| U-Boot | mainline v2026.07 (commit `ece349ade2973e220f524ce59e59711cc919263f`), `2026.07_armbian-2026.07-bh1002` |
| ATF / DDR | rkbin BL31 v1.48; DDR `rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin` |
| Kernel | Linux 7.3.6 mainline (`7.3.6-edge-rockchip64`), board DTS `rk3588-bh1002.dts` |
| rootfs | Armbian 26.11.3 resolute (Ubuntu 26.04 userland) GNOME, customised from the official Armbian unofficial image |
| GPU / Vulkan | panthor kernel driver + Mesa 26.2.4 `mesa-vulkan-drivers` (`driverName=panvk`) |
| Full image | `bh1002-armbian-26.11.3-full-7g.img`, 7.04 GiB, sha256 `58950159…` (local only, not committed) |

## License and credits

- Board DTS, scripts and documentation in this repository were produced for this
  port and may be freely referenced and reused.
- Linux and U-Boot source are licensed under GPL-2.0; Rockchip rkbin binaries
  come from `armbian/rkbin`.
- Board DTS and configuration are derived from the BH1002 vendor Android runtime
  device tree and mainline RK3588 reference boards, prepared independently.
