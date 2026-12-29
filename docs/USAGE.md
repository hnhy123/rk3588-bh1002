# 使用说明

这份说明讲怎么用本仓库维护 BH1002（RK3588）的 Armbian 主线系统：设备树修改、U-Boot / 内核 dtb 编译、
刷写与救砖，以及常用路径对照。设备当前状态见 [STATUS.md](STATUS.md)。

## 想做什么，去哪找

| 想做的事 | 看这里 |
| --- | --- |
| 改内核设备树并编译 dtb | [kernel-7.3/README.md](../kernel-7.3/README.md)、[`kernel-7.3/build-dtb.sh`](../kernel-7.3/build-dtb.sh) |
| 编译 U-Boot 2026.07 | [u-boot-2026.07/README.md](../u-boot-2026.07/README.md)、[`u-boot-2026.07/build.sh`](../u-boot-2026.07/build.sh) |
| 看懂原厂 Android 的硬件配置 | [`android-dtb/runtime-android.dts`](../android-dtb/runtime-android.dts)、[hardware.md](hardware-inventory.md) |
| 刷写 / 救砖 / 回滚 | 本文"刷写"与"救砖" |
| 看排障历史 | [PORTING-HISTORY.md](PORTING-HISTORY.md) |
| 做整包 Armbian 固件 img | [armbian/README.md](../armbian/README.md) |
| 移植另一块 RK3588 板 | [PORTING-PLAYBOOK.md](PORTING-PLAYBOOK.md)、[BOARD-DELTA-TEMPLATE.md](BOARD-DELTA-TEMPLATE.md)、[AI-PORTING-PROMPT.md](AI-PORTING-PROMPT.md) |
| 原厂整包恢复 | 本文"原厂备份" |

## 硬件准备

| 物品 | 用途 |
| --- | --- |
| USB-A 转 USB-C **数据线** | Maskrom 刷机（Type-C 口） |
| 串口 / FTDI（可选） | `ttyUSB0` @1500000 8N1，连板载 `serial@feb50000`（uart2m0） |
| HDMI 显示器（可选） | 看显示输出 / 桌面 |
| 网线（可选） | 有线 `end0` DHCP；或 WiFi（AP6275P） |

板子调试串口参数：**1500000 8N1**，`console=ttyS2,1500000n8`，`earlycon=uart8250,mmio32,0xfeb50000`（不要带波特率）。

## 编译内核 dtb

> 完整源码可直接取 Release 附件 `linux-7.3.6-bh1002.tar.xz`（已含 BH1002 dts 与 Makefile 条目）；
> 或对上游 7.3.6 源码应用 `patches/linux-7.3.6-bh1002.patch`。
> Release：https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002

```bash
# 需要先准备 Linux 7.3.6 源码树（见 kernel-7.3/README.md）
cd kernel-7.3
./build-dtb.sh /path/to/linux-7.3.6
# 产物: out/rk3588-bh1002.dtb
```

部署到板子：

```bash
scp out/rk3588-bh1002.dtb root@<板子IP>:/boot/dtb-7.3.6-edge-rockchip64/rockchip/
ssh root@<板子IP> 'reboot'
```

> 注意：`/boot/armbianEnv.txt` 里 `fdtfile=rockchip/rk3588-bh1002.dtb`，根分区 `rootdev=UUID=1e6a19a7-3428-48e6-8174-214f05b44acf`。
> 改动 DTB 前建议备份：`cp rk3588-bh1002.dtb rk3588-bh1002.dtb.bak`。

## 编译 U-Boot

> 完整源码可直接取 Release 附件 `u-boot-2026.07-bh1002.tar.xz`（已含 BH1002 defconfig/DTS/dtsi）；
> 或对上游 v2026.07 源码应用 `patches/u-boot-2026.07-bh1002.patch`。

```bash
cd u-boot-2026.07
./build.sh /path/to/u-boot-2026.07   # 源码基线 v2026.07
# 需要 rkbin: rk3588_bl31_v1.48.elf + rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin
# 产物: out/{idbloader.img, u-boot.itb, u-boot-rockchip.bin}
```

## 刷写（Maskrom / Loader 模式）

```bash
# 1. 进入下载模式（Maskrom）后先下 loader（MiniLoaderAll.bin）
rkdeveloptool db MiniLoaderAll.bin

# 2A. 整包 Armbian 镜像（7.04GiB，GPT + 引导 + rootfs 一体）
rkdeveloptool wl 0 bh1002-armbian-26.11.3-full-7g.img

# 2B. 分开刷（等价，注意偏移）
rkdeveloptool wl 0x40   out/idbloader.img          # LBA 0x40 (32KiB)
rkdeveloptool wl 0x4000 out/u-boot.itb             # LBA 0x4000 (512KiB)
#    rootfs 分区从 LBA 0x8000 (16MiB) 起
# 或板子系统内：
dd if=bh1002-armbian-26.11.3-full-7g.img of=/dev/mmcblk0 bs=4M conv=fsync

# 3. 复位
rkdeveloptool rd
```

## 救砖 / 回滚

| 症状 | 处理 |
| --- | --- |
| 改 DTB 后内核起不来、串口无输出 | U-Boot 阶段打断（持续发 `\r`，即使 bootdelay=0 也能命中 `=>`），然后可加载原 DTB 或修改启动参数；或直接 Maskrom 重刷 rootfs 里的旧 dtb / 整包 img |
| U-Boot 坏了（无 `=>`） | 进 Maskrom（Type-C），`rkdeveloptool db MiniLoaderAll.bin` 后用 `wl 0x40` 重刷 `u-boot-rockchip.bin` 或 `idbloader.img + u-boot.itb` |
| 回原厂 Android | 用原厂全盘备份：`rkdeveloptool wl 0 firmware_no_userdata.img`（LBA 0 起 8.5GiB，含 security…super；userdata 不含，首次启动重建） |

## 原厂备份（不入库，需要自备）

| 文件 | 说明 |
| --- | --- |
| `firmware_no_userdata.img` | 9,124,708,352 B（≈8.5GiB），LBA 0 到 super 末尾，sha256 `8ae9f62559c5c6ec915d83105fbc6114b156c754ba43d94bd67803f5d9d31849` |
| `BH1002-img/*.img` | 14 个分区散装备份（super.img 5.96GB、boot.img 64MB、recovery.img …） |
| `bh1002-armbian-26.11.3-full-7g.img` | Armbian 整包（7.04GiB，sha256 `58950159…`），内容 = 定稿系统状态（含两路 HDMI OUT 音频修复内核/DTB、首次向导标志、PanVK、无 gpsd-clients、3 个桌面工具图标） |

原厂分区布局：`security/uboot/trust/misc/dtbo/vbmeta/boot/recovery/backup/cache/metadata/extra/baseparameter/super/userdata`；
boot 分区 LBA `0xC800`（64MiB），uboot 分区 LBA `0x4000`（4MiB），idb 起始 LBA `0x40`。
