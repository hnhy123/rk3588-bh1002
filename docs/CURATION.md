# CURATION：这个仓库是怎么整理出来的

整理时间：2026-12-27。来源是本地 `rk3588-BH1002/` 工程目录（`armbian/` 下按 00~09 编号的资料）与工作日志。

## 目的

把 BH1002（RK3588）移植 Armbian 主线过程中的**可复用源码、配置、脚本和文档**收进公开仓库：
板级 DTS（Android runtime / Linux 主线 / U-Boot）、构建说明、硬件与排障记录。大体积二进制和第三方完整源码树不放入 git。

## 来源对照

| 本仓库位置 | 本地来源 | 处理 |
| --- | --- | --- |
| `android-dtb/runtime-android.dts`、`runtime-recovery-fdt.dts/dtb`、`kernel-evb7.dts/dtb`、`uboot-fit-fdt.dts/dtb`、`dtbo-overlay0.dts/dtb` | `armbian/02-dts/` | 原样收录；README 里的本机绝对路径改说明 |
| `android-dtb/extract-dts-from-backup.py` | `armbian/02-dts/` | 原样 |
| `kernel-7.3/dts/rk3588-bh1002.dts` + `.dtb` | `armbian/07-kernel/linux-7.3.6/arch/arm64/boot/dts/rockchip/` 与 `build-7.3.6/` | 原样；dtb 为当前板上运行版本（sha256 `e0d72359…`） |
| `kernel-7.3/config/config-7.3.6-edge-rockchip64` | `armbian/07-kernel/build-7.3.6/.config` | 原样 |
| `kernel-7.3/README.md` | `armbian/07-kernel/README.md` | 修改路径引用 |
| `kernel-7.3/build-dtb.sh` | 新写 | 封装 README 的 dtb 构建命令 |
| `u-boot-2026.07/configs/bh1002-rk3588_defconfig` | `armbian/05-uboot/src/u-boot-2026.07/configs/` | 原样 |
| `u-boot-2026.07/dts/rk3588-bh1002.dts` | `armbian/05-uboot/src/.../dts/upstream/src/arm64/rockchip/` | 原样（已含 uart2m0 修正） |
| `u-boot-2026.07/dts/rk3588-bh1002-u-boot.dtsi` | `armbian/05-uboot/src/.../arch/arm/dts/` | 原样 |
| `u-boot-2026.07/README.md` | `armbian/05-uboot/README.md` | 修改路径引用；二进制不在库内 |
| `u-boot-2026.07/build.sh` | `armbian/05-uboot/build.sh` | 改为仓库相对路径 + 传入源码树/ rkbin 路径 |
| `armbian/README.md` | `armbian/README.md` | 修改路径引用、去除不随库分发的大文件路径 |
| `docs/hardware-inventory.md` | `armbian/00-hardware/hardware-inventory.md` | 修改路径引用 |
| `docs/partition-table.txt`、`docs/backup-hashes.txt` | `armbian/00-hardware/` | 原样 |
| `docs/boot-chain-and-layout.md`、`docs/dtb-dtbo-runtime-dts.md` | `armbian/01-analysis/` | 修改路径引用 |
| `docs/runtime-analysis.md` | `armbian/04-runtime-capture/RUNTIME-ANALYSIS.md` | 修改路径引用 |
| `docs/porting-guide.md`、`mainline-uboot-plan.md`、`materials-checklist.md`、`board-config-template.conf` | `armbian/03-porting/` | 原样/改引用（保留历史文档面貌） |
| `docs/really-ref/` | `armbian/06-really-ref/` 的文本部分（BOARD-DIFF、README、armbianEnv、boot.cmd） | 未收录 9.6MB 的 really u-boot 二进制与 dts/dtb 大文件 |
| `reports/android-snapshot/` | `armbian/资料/` 的文本（dmesg/getprop/logcat/sysfs/抓资料日志） | 未收录 10MB 的 `bh-runtime-dt.tar` 与 0 字节 `edid.bin` |
| `docs/USAGE.md`、`STATUS.md`、`PORTING-HISTORY.md`、`CURATION.md`、`README.md` | 新写（依据各文档与 `.workbuddy/memory/` 工作日志） | |
| `scripts/capture/` | `armbian/04-runtime-capture/` 的 2 个脚本 | 原样 |

## 不入库的内容与原因

| 内容 | 大小 | 原因 / 如何获取 |
| --- | --- | --- |
| Linux 7.3.6 完整源码树（`linux-7.3.6/` 或 tar.xz 162MB） | GB 级 | 第三方源码巨大；已打包为 `linux-7.3.6-bh1002.tar.xz`（含板级 DTS）挂在 [Releases](https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002)，也可从上游取 7.3.6 后应用 `patches/linux-7.3.6-bh1002.patch` |
| U-Boot v2026.07 源码树（tar.gz 46MB） | 数百 MB | 已打包为 `u-boot-2026.07-bh1002.tar.xz`（含 defconfig/DTS/dtsi）挂在 Releases，也可从上游取 v2026.07 后应用 `patches/u-boot-2026.07-bh1002.patch` |
| rkbin BL31 v1.48 / DDR blob（505KB） | 小但为第三方二进制 | 从 `armbian/rkbin` 对应版本获取；`u-boot-2026.07/build.sh` 会用到路径 |
| rootfs 基础镜像 `official-rootfs.img`（7.02GiB）与 `bh1002-armbian-26.11.3-full.img`（8.02GiB） | > 7GB | GitHub 单文件 100MB 限制；基础 rootfs 来自 Armbian 26.11.3 resolute（Really 参考镜像或官方构建），整包由 `armbian/README.md` 的步骤生成 |
| 原厂 Android 备份 `BH1002-img/`（8.5GB）、`firmware_no_userdata.img`（8.5GB）、`super.img` 等 | > 8GB | 原厂固件版权与体积原因不入库；sha256 见 `docs/backup-hashes.txt` |
| `.workbuddy/memory/` 工作日志 | — | 已提炼为 `docs/PORTING-HISTORY.md` |
| `06-really-ref` 的二进制（really u-boot 9.6MB、dts/dtb 等） | ~11MB | 参考机资料，非本机源码；只保留文本对照 |

## 已知的链接/内容调整

- 原文档里的 `../00-hardware/`、`../02-dts/`、`../05-uboot/out/`、`../资料/` 等相对路径按本仓库结构改写；
  `armbian/` 内提到的 `../quanpan/…`、`../BH1002-img/…` 为原厂备份，本仓库不含。
- `docs/porting-guide.md`、`docs/mainline-uboot-plan.md`、`docs/materials-checklist.md` 是移植早期写的指南，
  保留历史内容，与最终做法不一致处以 `docs/STATUS.md` / `docs/PORTING-HISTORY.md` 为准。
