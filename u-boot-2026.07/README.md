# BH1002 mainline U-Boot — 已按 really 机器对齐

> 对齐对象：另一台 RK3588 盒子 **Really TVI2340R**（Armbian 26.11.3 / kernel 7.3.6-edge-rockchip64 /
> U-Boot 2026.07），资料见 `../docs/`。
> 这台 really 机器的 U-Boot 构建参数来自其 `/usr/lib/linux-u-boot-edge-really/u-boot-metadata.sh`：
> U-Boot `v2026.07`（commit `ece349ade2973e220f524ce59e59711cc919263f`）、
> `rk3588_bl31_v1.48.elf`、`rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin`。

## 产物（`out/`）

| 文件 | 大小 | SHA256 | 说明 |
|------|------|--------|------|
| `u-boot-rockchip.bin` | 9,630,720 B | `f594958e1df218b6e11a650916c58a46115a4a02d0512d94345045f67677d4bc` | 合一镜像（TPL+SPL @0x0，u-boot.itb @0x7f8000） |
| `idbloader.img` | 215,040 B | `d317db5a68a28ef2a5bc61b9fbc60912a3648c2c0ac8d494593732904d77552a` | TPL(DDR blob)+SPL，rksd 格式 |
| `u-boot.itb` | 1,274,880 B | `0d2f623ea7e65c334dd79a5f157ff4e63e230ad8cbff0d272ad6a800b4c9819b` | FIT：U-Boot + BL31(atf-1/2/3) + fdt(rk3588-bh1002) |

> **2026-12-27 修正**：串口引脚从 `uart2m1_xfer`(GPIO4_C0/C1) 改为 `uart2m0_xfer`(GPIO0_B5/B6)。
> 依据：原厂 `runtime-android.dts` 的 `fiq-debugger`（serial-id=2, 1500000）使用 `pinctrl-0=<0x1f8>`
> 即 `&uart2m0_xfer`；之前 m1 配错，导致 U-Boot 起来后串口 0 输出。

版本串：`U-Boot 2026.07_armbian-2026.07-bh1002 (Dec 27 2026 - 14:02:00 +0800)`

FIT 内容：u-boot @0x800000（826,976 B，sha256）、atf-1 @0x40000、atf-2 @0xf0000、
atf-3 @0xff100000、fdt `rockchip/rk3588-bh1002`。未含 OP-TEE（与 really 一样可选缺省）。

## 对齐细节（与 really 一致的地方）

| 项 | 值 |
|----|----|
| U-Boot 版本 | v2026.07，commit `ece349a…` |
| 构建方式 | 同 really：`TARGET_EVB_RK3588` + `BOARD/` 通用板目录 |
| defconfig | 直接复制 really 的 `u-boot-defconfig-target-1`，仅改 `DEFAULT_DEVICE_TREE/FDT_FILE/LOCALVERSION` |
| 关键选项 | `BOOTDELAY=1`、`SPL_FIT_SIGNATURE`、`SPL_MMC_WRITE`、`PMIC_RK8XX`、`REGULATOR_RK8XX`、`GPIO_HOG`、`OF_SYSTEM_SETUP`、`CMD_MEMINFO/KASLRSEED/RNG/REGULATOR`、`AHCI/SATA/SCSI`、`USB/XHCI/EHCI/OHCI/DWC3/ROCKUSB`、`EFI_LOADER`（均同 really） |
| rkbin | BL31 v1.48 + DDR v1.20_20250926（与 really metadata 完全相同，取自 armbian/rkbin） |
| DTB | `dts/upstream/src/arm64/rockchip/rk3588-bh1002.dts`（最小 U-Boot dts，uart2 + sdhci eMMC） + `arch/arm/dts/rk3588-bh1002-u-boot.dtsi` |
| 大小 | 9,635,328 B（really） vs 9,630,720 B（BH1002），差 4.6KB 为版本串/dts 内容差异 |

> BH1002 与 really 同为 RK806 + ES8388 + AP6275P + HYM8563 + HUSB311 参考设计；
> 显示/触摸不同（really 为 MIPI-DSI 屏+GT9110 触摸+HDMI1；BH1002 无屏无触摸、DP1→IT6563FN→HDMI）。
> 所以 U-Boot 配置完全对齐，Linux dts 需以 really 为模板改显示/触摸部分（见 `../docs/BOARD-DIFF.md`）。

## 与 really 的 U-Boot 镜像逐项对照（SSH 拉取 `../docs/really-u-boot-rockchip.bin`）

| 项 | really | BH1002 | 结果 |
|----|--------|--------|------|
| 镜像大小 | 9,635,328 B | 9,630,720 B | 差 4,608 B |
| FDT 位置 | 0x7f8000 | 0x7f8000 | 一致 |
| atf-1 hash（BL31 @0x40000） | `7612223b…912d` | `7612223b…912d` | **完全相同**（同一 BL31 v1.48） |
| atf-2 hash（@0xf0000） | `b2af21b5…7e0d` | `b2af21b5…7e0d` | **完全相同** |
| atf-3 hash（@0xff100000） | `70505bb7…1c50` | `70505bb7…1c50` | **完全相同** |
| u-boot 本体 | 829,872 B | 826,976 B | 差 2,896 B（版本串 `bh1002` vs 长哈希 + 板级差异） |
| fdt-1 | rk3588-really (179,736 B) | rk3588-bh1002 (177,736 B) | 各自板级 dtb |
| TPL 头 | `RKNS` | `RKNS` | 一致（同一 DDR v1.20_20250926 blob） |

## 刷写（与原厂分区布局完全兼容）

`u-boot-rockchip.bin` 从 LBA `0x40` 写入时，FIT 恰好落在 LBA `0x4000`（`0x40 + 0x7f8000/512`），
即原厂 GPT 的 `uboot` 分区起始位置，**不需要改分区表**。

```bash
# Maskrom，载入 loader 进入 Loader 模式
rkdeveloptool db MiniLoaderAll.bin
# 方案 A（推荐）：整包写（idb + FIT 一次完成，覆盖 LBA 0x40 ~ 0x4000+1.27MB）
rkdeveloptool wl 0x40 ./u-boot-rockchip.bin
# 方案 B：分开写（等价）
rkdeveloptool wl 0x40   ./idbloader.img
rkdeveloptool wl 0x4000 ./u-boot.itb
```

回滚（原厂备份，`BH1002-img/`）：`idb_front.img` 从 LBA 0 开始的 4MB 含 LBA0x40 的 IDB，
`uboot.img` 是 LBA 0x4000 的 4MB FIT；最稳仍是整包 `quanpan/firmware_no_userdata.img`。

刷前确认：`rkdeveloptool ppt` 看 `uboot` 分区起始是否 `0x4000`、`idb` 是否 `0x40`。

## 构建复现

依赖（免 root，全部在 `/tmp`，重启后如丢失按此重建）：

```bash
# python3 默认指向 WorkBuddy 自带 3.13，需切到系统 3.14（匹配 armbian 的 libfdt .so）
mkdir -p /tmp/ubpy/bin && ln -sf /usr/bin/python3 /tmp/ubpy/bin/python3
# python 包（pylibfdt / pyelftools / gnutls 头文件）解包到 /tmp/ubdeps/root
apt-get download python3-libfdt python3-pyelftools libgnutls28-dev
for d in *.deb; do dpkg-deb -x "$d" /tmp/ubdeps/root; done
# pkg-config 包装（gnutls 指向 /tmp/ubdeps）
```

然后：`./build.sh`

- `DTC=/usr/bin/dtc` 用主机 dtc 1.7.2，跳过 U-Boot 需要 swig 的 scripts/dtc 编译
- `gnutls` 仅用于 host 工具 `mkeficapsule`（really 配置里开了 `CONFIG_TOOLS_MKEFICAPSULE=y`），
  解包的 `libgnutls.a` 需删掉并让 `libgnutls.so` 指向系统的 `libgnutls.so.30.41.1`，否则会去连静态库缺 asn1/nettle 符号

## 下一步

1. 刷 `u-boot-rockchip.bin` 到板子，串口 1500000 看是否出现 `U-Boot 2026.07_…` 和 `=>` 提示符（BOOTDELAY=1，1 秒内按回车打断）
2. 对齐内核：用 Armbian `edge-rockchip64`（7.3.6）或本地编 7.3.x；板级 dts 以 `../docs/really-rk3588.dts` 为模板改 BH1002（见 BOARD-DIFF.md）
