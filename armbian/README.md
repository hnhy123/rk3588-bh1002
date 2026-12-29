# Armbian rootfs 与整包镜像

BH1002 运行 **Armbian 26.11.3 resolute**（Ubuntu 26.04 用户态，GNOME 桌面）。本目录记录 rootfs 的定制内容、
整包固件 img 的制作方式与当前镜像信息；其余硬件/移植资料见 `../docs/`。

## 基础 rootfs

- 来源：Armbian 官方 unofficial 镜像（26.11.3 resolute / kernel 7.3.6-edge-rockchip64 / GNOME，RK3588）。
- 改造成 BH1002 的内容：
  - `/boot/dtb-7.3.6-edge-rockchip64/rockchip/rk3588-bh1002.dtb`（当前版本 sha256 `e0d72359…`）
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
    （匹配 `platform-dp1-sound`，优先级 2000）；手动脚本 `/usr/local/bin/bh1002-audio-switch`（root 执行，不常驻、
    不监听热插拔），换 HDMI 口、等画面出来后执行一次即可切默认输出；自动切换（轮询守护 / udev 规则）因与内核
    HPD 冲突导致卡死已全部停用。详见 `../docs/HDMI-OUT-AUDIO.md`

## 整包固件镜像（单文件，可整盘烧写）

- 产物（本地，不入库）：`bh1002-armbian-26.11.3-full.img`
  - 大小：8,607,760,384 字节（8.02 GiB）
  - SHA256：`e5bb66379f579ba6fdccc57ea350f2cc128cab1daac5108576d55b0a04da482a`
  - 布局：GPT（LBA 0）+ 16MiB 引导间隙（LBA 0x8000 起 idbloader + U-Boot，取自板上可启动 eMMC 前 16MiB）
    + 分区 1 `armbi_root` LBA 32768、8GiB（16,777,216 扇区），ext4 UUID `1e6a19a7-…` + 末尾备份 GPT
- 首次启动行为：
  1. `armbian-resize-filesystem.service`（已启用）把 8G 分区/文件系统扩到 eMMC 约 99%
  2. tty1 自动登录 root 进入 `armbian-firstlogin` 官方文本向导（HDMI 屏幕 / 串口）
  3. 向导完成后自动启动 GDM 进入图形登录

### 如何重做这份整包 img

1. 取 `official-rootfs.img`（该 rootfs 的 7.02GiB ext4 分区镜像），复制一份并扩到 8GiB：
   `cp official-rootfs.img work.img; truncate -s 8G work.img; e2fsck -f -y work.img; resize2fs work.img 8G`
2. 挂载 loop 后 chroot 进 rootfs（宿主需同为 arm64，或配 qemu-user-static + binfmt）：
   - `apt-get update && apt-get install -y mesa-vulkan-drivers && apt-get purge -y gpsd-clients && apt-get clean`
   - 写入当前 `rk3588-bh1002.dtb`、`armbianEnv.txt`、`fstab`；创建/设置 `bh1002` 用户
   - `touch /root/.not_logged_in_yet`；`default.target → /usr/lib/systemd/system/multi-user.target`；
     确保 `/etc/systemd/system/timers.target.wants/armbian-local-firstlogin-gdm.timer` 链接存在
   - 恢复 `/etc/resolv.conf → /run/systemd/resolve/stub-resolv.conf`；`umount` 后 `e2fsck -f`
3. 组装整盘（示例）：
   ```bash
   truncate -s $((8209*1024*1024)) out.img
   dd if=emmc_head_16m.bin of=out.img bs=1M count=16 conv=notrunc   # 板上 eMMC 前 16MiB（含 idbloader/u-boot）
   dd if=work.img of=out.img bs=1M seek=16 conv=notrunc
   printf 'label: gpt\nunit: sectors\n\nstart=32768, size=16777216, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="armbi_root"\n' \
     | sfdisk --force --no-reread out.img
   ```
4. 烧写：`rkdeveloptool wl 0 out.img`（Maskrom/Loader 模式）或板内 `dd if=out.img of=/dev/mmcblk0 bs=4M conv=fsync`

## 与其他目录的关系

- 硬件事实：`../docs/hardware-inventory.md`、`../android-dtb/runtime-android.dts`
- 内核/U-Boot 板级文件：`../kernel-7.3/`、`../u-boot-2026.07/`
- 状态/历史：`../docs/STATUS.md`、`../docs/PORTING-HISTORY.md`
- 原厂备份（不入库）：`firmware_no_userdata.img`（≈8.5GiB，整盘还原）、`BH1002-img/`（14 分区散装）
