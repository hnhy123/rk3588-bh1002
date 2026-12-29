# 移植与排障记录（BH1002 / RK3588）

按时间记录从原厂 Android 12 到 Armbian 主线系统的关键步骤、坑与结论，细节指向各目录文档。
日期为 2026-12-26 / 12-27，音频收尾延续至 12-29 00:35。

## 0. 设备识别与备份

- 确认 SoC 为 **RK3588**（不是 RK3588S；boot.img dtb compatible `rockchip,rk3588-evb7-lp4-v10`，U-Boot 日志 `Model: Rockchip RK3588 Evaluation Board`），产品名 **BH1002**（Android `pre-device=rk3588_s_maidijie_bihuobox`）。
- 原厂 Android 12（userdebug，内核 5.10.110，2024-05 编译），eMMC M30128 116.5 GiB，**单 boot 槽、无 A/B**。
- 分区表（GPT，LBA/大小）：`security 0x2000/4M`、`uboot 0x4000/4M`、`trust 0x6000/4M`、`misc 0x8000/4M`、`dtbo 0xA000/4M`、`vbmeta 0xC000/1M`、`boot 0xC800/64M`、`recovery 0x2C800/108M`、`backup 0x62800/372M`、`cache 0x11C800/384M`、`metadata 0x1DC800/16M`、`extra 0x1E4800/2G`、`baseparameter 0x5E4800/1M`、`super 0x5E5000/5.5G`、`userdata 0x10FF000`。
- 用 `rkdeveloptool`（备好 MiniLoaderAll.bin 进 loader 模式）备份 14 个分区到 `BH1002-img/`（super 5.96GB 等），并整段 dump LBA 0 至 super 末尾得到 `firmware_no_userdata.img`（9,124,708,352 B，≈8.5GiB，sha256 `8ae9f625…`），作为原厂整包回滚镜像。
- 补备份前端 IDB：`rl 0x0 0x2000` → `idb_front.img`（4MB）；确认 `uboot.img` 是 FIT（u-boot@0x1000、atf-1/2/3、optee、fdt@0x1eac00），改 U-Boot 必须重算 FIT hash。

## 1. 原厂 Android 资料与 runtime DTS

- boot.img 内有 **两个相同 FDT**（0x24a1e00 的 RSCE/second 副本与 0x30ce000 的 kernel dtb，272,309B）；`dtbo.img` 只有 1 个 379B overlay（仅 reboot-mode），**无硬件 overlay**。
- 主 dtb 是通用 EVB7（eDP/DSI 全 disabled，触摸 GT9xx —— 与实机不符）→ 不能直接用；编译/调试曾走弯路（改 dtb 位置改错到 RSCE 副本）。
- 在正常 Android 运行态抓到 `/proc/device-tree` 全量（11231 条目）→ `dtc -I fs` 转成 **`android-dtb/runtime-android.dts`**（1533 节点 / 12765 行），这是硬件事实来源。
- 关键更正：**本机无 eDP 屏、无触摸**；显示实际是 **DP1 → IT6563FN → HDMI**，以及另一路原生 HDMI0；之前"eDP 2736×1824"是误读。
- 抓到 recovery 分支运行时 fdt（274,560B）与正常系统不同（U-Boot fixup 差异），留档 `android-dtb/runtime-recovery-fdt.dts`。
- Android 侧 Magisk 修补 boot 的尝试（25.2 / 28.1 / Kitsune）记录了若干坑：AVB/vbmeta、fstab avb 项、`console=ttyS2` 会破坏原厂内核启动（原厂硬依赖 `console=ttyFIQ0` + fiq-debugger）、ramoops 等；最终放弃 Android 路线，转 mainline。

## 2. 串口与 U-Boot 2026.07

- 调试串口是 **uart2**（`serial@feb50000`），原厂 fiq-debugger 用 `uart2m0_xfer`（GPIO0_B5/B6）；最初板级 dts 误配 m1（GPIO4_C0/C1）导致 U-Boot 起来后串口无输出。修正为 `uart2m0_xfer` 后 1500000 8N1 正常出现 `=>`。
- 采用 mainline U-Boot v2026.07（commit `ece349a…`）+ rkbin **BL31 v1.48**、DDR **lp4 2112MHz / lp5 2400MHz v1.20_20250926**：
  - 板级 defconfig `bh1002-rk3588_defconfig` 基于通用 `TARGET_EVB_RK3588` 配置按 BH1002 硬件裁剪（设 `DEFAULT_DEVICE_TREE/FDT_FILE/LOCALVERSION`）；
  - 新增 `dts/upstream/src/arm64/rockchip/rk3588-bh1002.dts`（uart2m0 + sdhci eMMC + 固定供电）与 `arch/arm/dts/rk3588-bh1002-u-boot.dtsi`；
  - 产物：`u-boot-rockchip.bin` 9,630,720 B（idbloader@0x0 + u-boot.itb@0x7f8000）；从 LBA 0x40 写入时 FIT 正好落 LBA 0x4000，与原厂 uboot 分区对齐。
- 构建依赖绕过：本机 python3 默认版本与 libfdt ABI 不匹配，使用 `/tmp/ubpy` 指向系统 python3、`/tmp/ubdeps` 提供 libfdt/gnutls 头；`DTC=/usr/bin/dtc` 跳过 scripts/dtc（缺 swig）。
- 刷写验证：Maskrom → `db MiniLoaderAll.bin` → `wl 0x40 idbloader.img` + `wl 0x4000 u-boot.itb` → 复位；串口 `version` 显示 `U-Boot 2026.07_armbian-2026.07-bh1002`，`mmc list/dev 0` 正常。

## 3. 内核 7.3.6 板级 DTS 与首次启动

- 下载 linux-7.3.6（kernel.org / tuna 镜像），在 `arch/arm64/boot/dts/rockchip/` 新建 `rk3588-bh1002.dts`（加入 Makefile），以 runtime-android.dts 为准 + evb1 结构重写。
- 首启卡点：`earlycon=uart8250,mmio32,0xfeb50000,1500000` 不生效（无输出）；改为不带波特率的 earlycon + `console=ttyS2,1500000n8` 后完整启动。
- 自动启动路径：U-Boot `bootflow scan` 的 extlinux bootmeth 会把前缀 `/` 拼成 `//extlinux/extlinux.conf` 找不到；标准 Armbian 布局 `/boot/boot.scr`（script bootmeth）可用。
- 首启验证到（busybox initramfs）：eMMC HS400 enhanced strobe、RK806/RK8602/RK8603 49 路 regulator、WiFi PCIe（`pcie2x1l0`→14e4:449d）、ES8388、HYM8563、mxc6655xa、cpufreq/thermal、adc-keys 等。

## 4. Armbian rootfs 与刷机

- rootfs 基于 Armbian 官方 unofficial 镜像（26.11.3 resolute / GNOME），按 BH1002 改配置后写入 eMMC：
  - 装 `rk3588-bh1002.dtb`；`armbianEnv.txt` 设 `fdtfile=rockchip/rk3588-bh1002.dtb`、`extraargs=cma=256M cfg80211.ieee80211_regdom=CN`、`rootdev=UUID=1e6a19a7-…`；
  - hostname/Board=bh1002；root 密码 `123456`；建用户 `bh1002/123456`（GDM 禁止 root 图形登录）；
  - 清理预装镜像中不属于本板的专属脚本/服务；rootfs 首启自动扩到 115G。
- GPT：单分区 `armbi_root` @ LBA `0x8000`（16MiB 起），到 eMMC 末尾；刷写 = GPT 头(34 扇区@0) + `official-rootfs.img`(7GiB@0x8000) + GPT 尾(33 扇区@尾部) → 自动启动进入 Armbian。

## 5. 显示：两路 HDMI OUT

- **HDMI OUT #1（原生 HDMI0，`fde80000`）**：mainline `dw_hdmi_qp-rockchip` + `hdptxphy0`；
  Android 用 `enable-gpios GPIO4_PB1 GPIO_ACTIVE_HIGH`（tx_on），mainline 用 `frl-enable-gpios` active-low（物理同为高）。
  启用 hdmi0-con、hdmi0、hdmi0_in_vp0、vp0/EP_HDMI0、vop/vop_mmu、hdmim0_tx0_* pinctrl 后 `card0-HDMI-A-1` 出图（1920×1080）。
- **HDMI OUT #2（DP1 `fde60000` → IT6563FN → HDMI）**：IT6563FN 自带 MCU/Flash 固件，完成 DP→HDMI 转换，
  mainline dw-dp 自带 bridge/connector（EDID/HPD）即可；需启用 dp1（`dp1m2_pins`、`dp1_in`、vp1 EP_DP1）+
  `usbdp_phy1 dp-lane-mux=<2 3>` + dp2hdmi 供电/复位 GPIO（GPIO3_PD5 / GPIO0_PD5）。
  实测 `card0-DP-1` 1920×1080、EDID 256B。两路 HDMI OUT 均出图。
- HDMI IN（`hdmirx@fdee0000`）mainline 无驱动，未做。

## 6. 有线网络（GMAC1 + RTL8211F）

- 初始被 U-Boot "No ethernet found" 误导，DTS 漏了 GMAC；实际 runtime DT 有 `ethernet@fe1c0000`（GMAC1，RGMII-RXID，PHY RTL8211F@1，tx_delay=0x39，reset GPIO0_C5 active-low，reset-delays 0/20000/100000）。
- 补 `aliases ethernet0=&gmac1`、`&gmac1`、`&mdio1` 后接口 `end0` 千兆链路、DHCP 获取 IP 正常。

## 7. M.2 B-key 与 PCIe 试探

- 用户插 NGFF SATA SSD 不识别：dmesg `ata1: SATA link down`，选择脚 `pcie20_select` 拉高/拉低都一样 → 槽位不走 SATA0。
- 用户指出原厂插的是 5G 模块；vendor `libcdx-ril.so` 为 mock RIL，Android 未见 5G 设备。推断槽位走 **PCIe2.0 x1**（`pcie2x1l2@fe190000`，`combphy0_ps` 与 SATA0 共用）。
- 尝试切 PCIe 模式 DTB 时把 `reset-gpios` 误写 `<&gpio0 RK_PD1>`（实际的 phandle 指向 GPIO3，即 `GPIO3_PD1`），重启后内核挂死。
- 救回：U-Boot `=>` 下 `fdt set` 临时禁用 `pcie@fe190000`、恢复 `sata@fe210000` 后 `booti` 进系统；还原 DTS 并重新部署，板子恢复。正确参数应 `<&gpio3 RK_PD1 GPIO_ACTIVE_HIGH>`（尚未重试）。

## 8. Type-C / USB3 排查

- Type-C（OTG0 `usb@fc000000`，`usb_host0_xhci`，dr_mode=host）USB2 可用（480M），但插 USB3 盘/ASM2362 NVMe 盒只枚举 480M。
- 确认：PHY `phy-rockchip-usbdp` 初始化正常（lane mux 寄存器 0xc0 → lane0/1=USB、lane2/3=DP；init 序列值写入；U3 port 使能），
  已按 vendor DTB 加 `rockchip,dp-lane-mux=<2 3>`、`snps,parkmode-disable-ss-quirk`；但 xHCI SS 端口一直 `RxDetect`，正反插都试过仍是 480M。
- 发现 HUSB311 芯片在 i2c6@0x4e 有应答，但 mainline 7.3.6 无 `hynetek,husb311`/TCPM 驱动 → CC 方向检测/角色切换未接管，
  PHY 固定在默认方向映射。板子其它 USB3 控制器（`usb_host1_xhci` fc400000）带 USB3.1 Hub 可跑 5000M，说明控制器本身正常。
- 结论：未修好；下一步需补 HUSB311/TCPM 驱动 + DTS typec 连接图，或确认 Type-C SS 走线（U 盘、转接线、反插均排除后仍疑硬件通路）。

## 9. 收尾与整包镜像

- 恢复 Armbian 官方首次开机向导：`touch /root/.not_logged_in_yet`、`default.target → multi-user.target`、启用 `armbian-local-firstlogin-gdm.timer`；
  重启后 tty1（root 自动登录）进入 `armbian-firstlogin` 文本向导，完成后向导自动起 gdm3，timer 服务切 graphical。
- Vulkan：`apt update && apt install -y mesa-vulkan-drivers`（26.2.4，连带升级 mesa 26.0.8→26.2.4、libllvm 等）；
  `vulkaninfo --summary` 确认 `Mali-G610 MC4 / panvk`，Vulkan 1.4.354。
- 移除不需要的预装包：`apt-get purge -y gpsd-clients`（移走 xgps、xgpsspeed、gpsmon、gpspipe 等）。
- 整包固件 img：以已收尾的 rootfs 为底，在宿主 chroot（宿主机同为 aarch64/resolute）中完成上面三项 +
  更新当前音频内核/DTB / armbianEnv / fstab / bh1002 用户 + 预装 3 个桌面工具图标；保留前 16MiB 引导间隙
  （含 idbloader + U-Boot 2026.07 FIT/BL31 v1.48），`resize2fs` 缩到 7GiB 分区后用 `sfdisk` 重建 GPT，
  得到 `bh1002-armbian-26.11.3-full-7g.img`（7.04GiB，sha256 `58950159…`）；
  首启由 `armbian-resize-filesystem` 自动扩满 eMMC，然后进 tty1 首次向导。

## 10. 两路 HDMI OUT 音频与手动切换定案（2026-12-28 晚 ~ 12-29 00:35）

两路 HDMI 输出在出图之后进一步补齐了音频，最终均实测出声，默认输出采用手动脚本切换。
完整根因、内核/DTS 改动与验证见 [HDMI-OUT-AUDIO.md](HDMI-OUT-AUDIO.md)。

- **HDMI OUT #2（DP1 → IT6563FN）音频根因**：RK3588 `CLKSEL_CON(126)` bits[1:0] 硬件复位值为 1，
  使 `clk_spdif5_dp1` 选中被门控关闭的 frac 时钟，SPDIF5 无 MCLK → DP 音频发射器不消耗 DMA（`aplay` EIO、`hw_ptr` 卡住）。
  内核 `clk_mux` 缓存父时钟为 index0，令 DT `assigned-clock-parents` 的 `clk_set_parent` 成为空操作，`clk_summary` 谎报 24.576MHz。
- **三处最小改动**（回退到干净基线后按「一次只改一个变量」重修定案）：
  1. `drivers/gpu/drm/bridge/synopsys/dw-dp.c`：移植 DP 音频支持（v13，SPDIF 播放 + ELD/HPD/audio ops）；
  2. 板级 DTS：`&dp1` 加 `#sound-dai-cells = <1>`、`&spdif_tx5` 置 `okay`、新增 `dp1-sound` simple-audio-card
     （mclk-fs=512，cpu=`&spdif_tx5`，codec=`&dp1 1`）；同时补齐 HDMI0 音频 `&i2s5_8ch` / `&hdmi0_sound`；
  3. `drivers/clk/rockchip/clk-rk3588.c`：`clk_rk3588_probe()` 末尾强制
     `writel((0x3<<16)|0x0, RK3588_CLKSEL_CON(126))`，日志 `SPDIF5_DP1: CON126=00000000`。
- **验证**：`aplay -D hw:2,0 t10.wav` 10.008s rc=0、ELD GoBigger/DisplayPort/LPCM 2ch 48k、用户实测第二个 HDMI 口播放视频出声；
  HDMI0 音频 `aplay -D hw:0,0` rc=0。
- **双 HDMI 默认输出切换（放弃自动、定案手动）**：
  - 轮询守护（每 1.5s 读 DRM `status`）与 udev 事件驱动（监听 `SUBSYSTEM=drm ACTION=change`）两种自动方案，
    均因用户态操作 WirePlumber/ALSA 与内核 HPD（读 EDID/ELD、更新 connector）形成竞态导致板子卡死而停用；
    延迟 4 秒再切仍卡死，证实不是时机问题。
  - 停用项：`bh1002-hdmi-autoswitch.service` = inactive；`/etc/udev/rules.d/99-bh1002-hdmi-audio.rules` 改名 `.disabled`。
  - 定案手动脚本 `/usr/local/bin/bh1002-audio-switch`（root 执行，不常驻、不监听热插拔）：检测当前连接的 HDMI/DP 口 →
    找对应 sink（缺则延后重启 wireplumber 补建）→ `wpctl set-default`；`env -u DBUS_SESSION_BUS_ADDRESS` 消除 RTKit 警告；
    PipeWire 配置 `/etc/wireplumber/wireplumber.conf.d/60-bh1002-hdmi-audio.conf` 匹配 `platform-dp1-sound`（优先级 2000）。
  - 用法：换 HDMI 口、等画面出来后执行一次 `bh1002-audio-switch`，零竞态、不卡死；实测切到 `alsa_output.platform-dp1-sound`，`pw-play` rc=0。
- **并入整包固件（2026-12-29 16:00）**：从干净源码重编「纯音频定稿内核+DTB」（只含 `dw-dp.c`/`clk-rk3588.c`/`rockchip_i2s_tdm.c` 三处音频改动，
  关掉 HDMI RX 实验配置并剔除对应 DTS 节点，`LOCALVERSION=-edge-rockchip64`），连同 WirePlumber
  `60-bh1002-hdmi-audio.conf` 与 `bh1002-audio-switch.sh` 桌面图标一起做进 7GiB 整包
  `bh1002-armbian-26.11.3-full-7g.img`（见 [armbian/README.md](../armbian/README.md)）；刷写完桌面菜单即含 3 个工具图标。
