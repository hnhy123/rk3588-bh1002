# Armbian rootfs 与整包镜像

BH1002 运行 **Armbian 26.11.3 resolute**（Ubuntu 26.04 用户态，GNOME 桌面）。本目录记录 rootfs 的定制内容、
整包固件 img 的制作方式与当前镜像信息；其余硬件/移植资料见 `../docs/`。

## 基础 rootfs

- 来源：Armbian 官方 unofficial 镜像（26.11.3 resolute / kernel 7.3.6-edge-rockchip64 / GNOME，RK3588）。
- 改造成 BH1002 的内容：
  - `/boot/vmlinuz-7.3.6-edge-rockchip64`（含两路 HDMI OUT 音频修复的定稿内核，sha256 `30d9ef05…`）
  - `/boot/dtb-7.3.6-edge-rockchip64/rockchip/rk3588-bh1002.dtb`（含音频节点的定稿 dtb，sha256 `f2806201…`）
  - `/boot/armbianEnv.txt`：`fdtfile=rockchip/rk3588-bh1002.dtb`、`rootdev=UUID=1e6a19a7-3428-48e6-8174-214f05b44acf`、
    `rootfstype=ext4`、`extraargs=cma=256M cfg80211.ieee80211_regdom=CN`、`usbstoragequirks=0x2537:0x1066:u,0x2537:0x1068:u`
  - `/etc/fstab`：`UUID=1e6a19a7-… / ext4 defaults,errors=remount-ro,commit=15 0 1`
  - hostname/board：`bh1002`；root 密码 `123456`；用户 `bh1002`（uid 1000，密码 `123456`，组
    adm,dialout,cdrom,floppy,sudo,audio,video,plugdev,input,render,netdev,scanner,bluetooth）
  - 清理预装镜像中不属于本板的专属服务；SSH + serial-getty@ttyS2 正常；rootfs 单分区 `armbi_root` 首启自动扩容到 115G
- 收尾改动（已包含在整包 img 中）：
  - **首次开机向导**：`/root/.not_logged_in_yet` 存在；`default.target → multi-user.target`；
    `armbian-local-firstlogin-gdm.timer` 已启用。下次启动时 GDM 因 `ConditionPathExists=!/root/.not_logged_in_yet`
    跳过，tty1 自动登录 root → 运行 `/usr/lib/armbian/armbian-firstlogin` 文本向导；完成后向导启动 gdm3，
    timer 服务把默认目标切回 graphical 并禁用自己
  - **Vulkan / PanVK**：安装 `mesa-vulkan-drivers` 26.2.4-1ubuntu1~26.04.1（连带 mesa 栈升到 26.2.4）；
    ICD `/usr/share/vulkan/icd.d/panfrost_icd.json`（`libvulkan_panfrost.so`）；
    `vulkaninfo --summary` → `Mali-G610 MC4` / `panvk` / Vulkan 1.4.354
  - **卸载不需要的预装包**：`apt-get purge gpsd-clients`（xgps / xgpsspeed / gpsmon / gpspipe 等）；gpsd/gpsd-tools 保留
  - **两路 HDMI OUT 音频与手动切换**：PipeWire 配置 `/etc/wireplumber/wireplumber.conf.d/60-bh1002-hdmi-audio.conf`
    （匹配 `platform-hdmi0-sound` / `platform-dp1-sound`，优先级 2000）；手动脚本 `/usr/local/bin/bh1002-audio-switch.sh`
    （普通用户直接运行，不常驻、不监听热插拔），换 HDMI 口、等画面出来后执行一次即可切默认输出；自动切换
    （轮询守护 / udev 规则）因与内核 HPD 冲突导致卡死已全部停用。详见 `../docs/HDMI-OUT-AUDIO.md`
  - **预装 3 个桌面工具图标**：`/usr/local/share/applications/` 下 `cpu_perf.desktop`（CPU性能模式）、
    `rotate-screen.desktop`（旋转屏幕）、`bh1002-audio-switch.desktop`（HDMI音频切换），对应脚本在 `/usr/local/bin/`；
    刷完整包进桌面菜单即可见，`/etc/polkit-1/rules.d/` 下的免密规则仅对 `cpu_perf.sh` 放行

## 通用收尾 rootfs 基线（可复用到其它 RK3588 板）

- 产物（本地，不入库）：`armbian-26.11.3-generic-rootfs.img`
  - 纯 ext4 分区镜像，7,536,115,712 字节（7.02 GiB，1839872 个 4K 块），volume name `armbi_root`，
    sha256 `19fd9e9890aff3067a18f53bbd5681c3a796add823e26a6d1b9f03e382700147`
  - 内容 = Armbian 26.11.3 resolute 官方 rootfs + **通用收尾**：还原首次开机向导
    （`/root/.not_logged_in_yet`、`default.target → multi-user.target`、firstlogin timer）、
    安装 `mesa-vulkan-drivers`（PanVK）、`apt purge gpsd-clients`（无 xgps / xgpsspeed / gpsmon / gpspipe）、
    `/etc/fstab` 加 `commit=15`、预装 2 个通用桌面工具图标（`cpu_perf`、`rotate-screen` + polkit 免密规则）
  - **不含**任何板级专属内容：无 BH1002 的 DTB / 音频内核 / WirePlumber HDMI 配置 / HDMI 音频切换图标；
    `/boot` 保留上游默认内核与 dtb，复用时按目标板替换 DTB、内核、`armbianEnv.txt` 中的 `fdtfile`/`rootdev` 即可

## 整包固件镜像（单文件，可整盘烧写）

- 产物（本地，不入库）：`bh1002-armbian-26.11.3-full-7g.img`
  - 大小：7,553,941,504 字节（7.04 GiB，与官方 Armbian RK3588 整包规格一致）
  - SHA256：`58950159cdc13154b4b3adc04b2c1bf409c66587ccf2ce71d7272173d01fde8c`
  - 布局：GPT（LBA 0）+ 16MiB 引导间隙（LBA 0x40 idbloader + LBA 0x4000 U-Boot 2026.07 FIT/BL31 v1.48）
    + 分区 1 `armbi_root` LBA 32768、7GiB（14,718,976 扇区），ext4 UUID `1e6a19a7-…` + 末尾备份 GPT
  - 内含：纯音频定稿内核/DTB、WirePlumber HDMI 音频配置、3 个桌面工具图标、首次开机向导、PanVK
- 首次启动行为：
  1. `armbian-resize-filesystem.service`（已启用）把 7G 分区/文件系统扩到 eMMC 约 99%（~115G）
  2. tty1 自动登录 root 进入 `armbian-firstlogin` 官方文本向导（HDMI 屏幕 / 串口）
  3. 向导完成后自动启动 GDM 进入图形登录，桌面菜单含 3 个预装工具图标

### 如何重做这份整包 img

1. 取已收尾的旧整包 rootfs 分区（含首次向导、PanVK、已清 `gpsd-clients`、BH1002 用户）作为底，
   或取通用收尾基线 `armbian-26.11.3-generic-rootfs.img`（7.02GiB ext4 分区镜像，含通用收尾但不带板级文件）后在 chroot 内加板级内容。
2. 挂载 loop 后 chroot 进 rootfs（宿主需同为 arm64，或配 qemu-user-static + binfmt）：
   - 写入纯音频定稿内核 `vmlinuz-7.3.6-edge-rockchip64` 与 `rk3588-bh1002.dtb`（见 `../kernel-7.3/`）
   - 写入 `/etc/wireplumber/wireplumber.conf.d/60-bh1002-hdmi-audio.conf`
   - 拷入桌面工具脚本目录并在 chroot 内执行 `install.sh`（部署 3 个图标 + polkit 规则）
   - `touch /root/.not_logged_in_yet`；`default.target → /usr/lib/systemd/system/multi-user.target`；
     确保 `/etc/systemd/system/timers.target.wants/armbian-local-firstlogin-gdm.timer` 链接存在
   - 恢复 `/etc/resolv.conf → /run/systemd/resolve/stub-resolv.conf`；`umount` 后 `e2fsck -f`
3. 缩分区并组装整盘（示例）：
   ```bash
   e2fsck -f -y "$LO"; resize2fs "$LO" 1839872        # 7GiB 分区 = 1839872 个 4K 块
   truncate -s $((14753792*512)) out.img               # 总长 14753792 扇区
   printf 'label: gpt\nunit: sectors\n\nstart=32768, size=14718976, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="armbi_root"\n' \
     | sfdisk --force --no-reread out.img
   ```
   （引导间隙 16MiB 与 GPT 头保留自旧整包，不必重刷）
4. 烧写：`rkdeveloptool wl 0 out.img`（Maskrom/Loader 模式）或板内 `dd if=out.img of=/dev/mmcblk0 bs=4M conv=fsync`

## 与其他目录的关系

- 硬件事实：`../docs/hardware-inventory.md`、`../android-dtb/runtime-android.dts`
- 内核/U-Boot 板级文件：`../kernel-7.3/`、`../u-boot-2026.07/`
- 状态/历史：`../docs/STATUS.md`、`../docs/PORTING-HISTORY.md`
- 原厂备份（不入库）：`firmware_no_userdata.img`（≈8.5GiB，整盘还原）、`BH1002-img/`（14 分区散装）
