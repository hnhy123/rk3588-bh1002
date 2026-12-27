# really (Really TVI2340R) 参考机资料——从串口抓取

来源机器：`hnhy123@really`，Armbian 26.11.3 resolute，kernel `7.3.6-edge-rockchip64`，
root 在 `/dev/sda1`（USB SSD 236G ext4），eMMC `mmcblk0p1` 114G ext4 未挂载。
串口 `/dev/ttyUSB0` 1500000 + SSH（`hnhy123@192.168.31.110`，密码 123456；注意 DHPC 地址会变，原 .122 已失效）。

## 文件清单

| 文件 | 原路径 | 大小 | 说明 |
|------|--------|------|------|
| `uboot-defconfig-target-1` | `/usr/lib/linux-u-boot-edge-really/u-boot-defconfig-target-1` | 2,379 B | really 的 U-Boot defconfig（已用于生成 BH1002 defconfig） |
| `uboot-config-target-1` / `really-rk3588_defconfig` | `/usr/lib/linux-u-boot-edge-really/u-boot-config-target-1`、`/usr/lib/u-boot/really-rk3588_defconfig` | 55,497 B | really 的完整 U-Boot .config（两文件内容相同） |
| `uboot-metadata.sh` | `/usr/lib/linux-u-boot-edge-really/u-boot-metadata.sh` | 642 B | 构建元数据：U-Boot v2026.07 commit `ece349ade2973e220f524ce59e59711cc919263f`、BL31 v1.48、DDR v1.20_20250926 |
| `uboot-metadata-target-1.sh` | 同目录 | 397 B | 目标 1 元数据（同上 + `u-boot-rockchip.bin`） |
| `really-rk3588.dtb` / `.dts` | `/boot/dtb/rockchip/rk3588-really.dtb` | 212,753 B / 10,233 行 | really 的内核设备树（mainline 7.3.6，TVI2340R） |
| `kernel-config-7.3.6` | `/boot/config-7.3.6-edge-rockchip64` | 264,511 B | really 内核 config |
| `armbianEnv.txt` | `/boot/armbianEnv.txt` | 316 B | `fdtfile=rockchip/rk3588-really.dtb` 等 |
| `boot.cmd` | `/boot/boot.cmd` | 5,115 B | Armbian boot script（boot.scr 源） |
| `really-u-boot-rockchip.bin` | `/usr/lib/linux-u-boot-edge-really/u-boot-rockchip.bin` | 9,635,328 B | really 实际使用的 U-Boot 镜像（FIT@0x7f8000），作结构对照 |

## really 关键识别信息

- model：`Really TVI2340R RK3588 Live Streaming Box`，compatible `rockchip,rk3588-tvi2340r`, `rockchip,rk3588`
- kernel cmdline（`/proc/cmdline`）：`console=ttyS2,1500000 console=tty1 ... cma=512M cfg80211.ieee80211_regdom=CN fbcon=rotate:3`
- 内核：`Linux really 7.3.6-edge-rockchip64 #110 SMP PREEMPT ... aarch64`（Ubuntu 26.04 用户态）
- U-Boot：`2026.07_armbian-2026.07-Sece3-Pe992-Hae08-V6f98-Bd800-R448a`（/chosen `u-boot,version`）
- 启动方式：`boot.scr`（非 extlinux），U-Boot 默认 `fdtfile=rockchip/rk3588-really.dtb`
- 无线：BCM43752A2 / AP6275P 走 PCIe（`pcie@fe190000` → `wifi@0,0` 14e4:449d）
- 音频：ES8388（`simple-audio-card,name = "Really-ES8388"`）
- PMIC：RK806 @ spi@feb20000；RTC：HYM8563；Type-C PD：HUSB311

## really 与 BH1002 的硬件差异（据两边 dts 对比）

| 项 | really TVI2340R | BH1002 |
|----|-----------------|--------|
| 显示输出 | MIPI-DSI (`dsi@fde30000`)+LVDS 屏、DP0 (`dp@fde50000`)、HDMI1 (`hdmi@fdea0000`) | 无屏；DP1 (`fde60000`) → IT6563FN → HDMI（1080p60），DP0/HDMI0 待机 |
| 触摸 | GT9110 @ I2C，okay | 无触摸（驱动 probe 失败） |
| eDP/HDMI0 | disabled | 不使用（eDP/DSI 全 disabled） |
| 共同 | RK806 PMIC、ES8388、AP6275P PCIe、HYM8563、HUSB311、LPDDR4X 2112MHz、4×2GB | 同左 |

详见 `BOARD-DIFF.md`（已补全）。

## SSH 复核（14:07）

really 的 IP 是 DHCP 分配的，当前为 **192.168.31.110**（192.168.31.122 已失效）。
通过 `ssh hnhy123@192.168.31.110`（密码 123456）用 tar over ssh 重新拉取了以上全部 9 个文件，
用 SHA256/cmp 与串口 base64+gzip 抓取的版本逐一对比：**9/9 完全一致（MATCH）**，串口传输无丢包/无损。

| 文件 | SHA256（前16位） | 串口 vs SSH |
|------|------------------|-------------|
| uboot-defconfig-target-1 | `7a56b14169623e91` | MATCH |
| uboot-config-target-1 / really-rk3588_defconfig | `7e63688a7f112eb8` | MATCH |
| uboot-metadata.sh | `f4da2460918e77df` | MATCH |
| uboot-metadata-target-1.sh | `ca44313c0345c626` | MATCH |
| really-rk3588.dtb | `75cc91b62c17c9f3` | MATCH |
| kernel-config-7.3.6 | `21d2735bfc2a7558` | MATCH |
| armbianEnv.txt | `63bd1c182a117e7e` | MATCH |
| boot.cmd | `5c29b9a4d0e2414d` | MATCH |

另：`really-u-boot-rockchip.bin` sha256 `764c64cc786b81f9d1ca8607dff13c1cecf0b52128276caed9fe04722cba4ac1`（9,635,328 B，
FIT@0x7f8000，含 u-boot 829,872 B / atf×3 / fdt `rockchip/rk3588-really` 179,736 B）。
与 BH1002 编译产物对比：atf-1/2/3 的 FIT hash 三项**完全相同**（同一 BL31 v1.48），
u-boot 本体 826,976 B（差 2,896 B，为版本串/板级 dts 差异），FDT 为各自板级 dtb。
