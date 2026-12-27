# BH1002 (RK3588) 移植 Armbian 步骤指南

> 前提：备份齐全（`../BH1002-img/`、`../quanpan/firmware_no_userdata.img`），
> 串口（1500000 8N1，serial2）与 `rkdeveloptool`（Maskrom）可用。
> 本文按"先能进系统、再逐项外设"的顺序，避免一次性全改导致定位困难。

---

## 第 0 步：摸清现状（已完成的部分 + 待采集）

已完成（见 `00-hardware/`、`01-analysis/`）：
- SoC Rockchip RK3588（dtb compatible: `rockchip,rk3588`），8GB LPDDR4X，116.5GiB eMMC，Android 12，内核 5.10.110（BSP）
- 启动链：Maskrom → idb_front → uboot(FIT) → trust → boot.img(kernel 5.10.110 + dtb EVB7) → super
- dtbo 只有一个 reboot-mode overlay，**没有硬件 overlay**；主 dtb 是通用 EVB7（显示节点 disabled）
- 原厂 U-Boot 2017.09：串口 console 关闭、`Cmd interface: disabled`、`bootdelay=0`，但支持 Android boot.img

待采集（必须做，`04-runtime-capture/capture-runtime.sh`）：
1. Android 起来后抓 `/sys/firmware/fdt`（或 `/proc/device-tree`）→ `runtime.dts`
2. 抓 `dmesg`、`/proc/config.gz`、`/sys/class/drm/*/edid`
3. 抓 `/vendor/etc/firmware`、`/vendor/bin`、`/vendor/lib64/hw`
4. 解 `super.img`（lpunpack）看 vendor 下有哪些 blob / 服务

为什么必须：主 dtb 是 EVB7 通用版，不能反映整机（eDP 面板 disabled、触摸坐标不匹配）；
runtime dt 才是真正生效的树，也是写 Armbian dts 的唯一权威参考。

---

## 第 1 步：选路线（先定内核与 U-Boot）

### 路线 A（推荐先做）：保留原厂 U-Boot + vendor 5.10 内核

- **U-Boot**：保留原厂 IDB + uboot.img（SPL + U-Boot FIT 不动）
- **内核**：vendor 5.10.110（与 Android 同源，Rockchip BSP 驱动最全：显示、GPU、NPU、视频编解码、电源域、PMIC）
- **怎么启动**：把 Armbian 内核 Image + initramfs + 你的 dtb 用 `mkbootimg` 打成 Android boot v2 镜像，刷到 boot 分区（LBA 0xC800）。
  原厂 U-Boot 会按 header 加载 kernel/ramdisk/dtb，并用 bootconfig/cmdline 传参
- **rootfs**：放 `userdata`（108GiB，格 ext4）或 `extra`（2GiB，空间小，适合做试验）
- **优点**：改动最小、失败可直接 `rkdeveloptool wl` 刷回原版 boot.img，串口/日志沿用原厂
- **缺点**：没有 U-Boot 交互命令行；启动参数只能在 boot.img 的 bootconfig/cmdline 里改

关键点：
- cmdline 用 `androidboot.*` 或 bootconfig 传 `init=/sbin/init`、`root=/dev/mmcblk0pXX`、`rootwait` 等
  （vendor 5.10 内核支持 Android bootconfig，用 `mkbootimg --header_version 2` 的方式）
- 若 vendor 内核不支持 ext4 root 直接挂？5.10 BSP 支持；可用 initramfs 过渡
- dtb 用**你自己改的**：从 EVB7 dts 出发，按 runtime.dts 修 eDP/触摸/WiFi/PMIC 等

### 路线 B（之后再做）：Armbian 标准流程（mainline U-Boot + extlinux）

- 用 Armbian build 编译 `idbloader.img` + `u-boot.itb`（mainline U-Boot）替换
  `LBA 64 起` 的 IDB 与 `0x4000` 的 uboot 分区（4MiB 放得下）；trust 分区可保留原厂或刷 mainline BL31
- 风险：mainline rkbin 的 DDR 初始化需支持本机 LPDDR4X 2112MHz；不匹配会卡在 DDR 初始化
  （先保留原厂 uboot.img 备份，随时可刷回）
- 之后按标准 Armbian：boot 分区放 ext4/FAT + extlinux.conf + Image + dtb + initrd
- 优点：U-Boot 串口控制台可用、可改 bootargs、易升级内核

**建议顺序：路线 A 跑通 Armbian 桌面/串口 → 再评估换 mainline U-Boot。**

---

## 第 2 步：搭建 Armbian 编译环境

1. 准备 Ubuntu 22.04/24.04 x86_64 机器（或容器）
2. `git clone https://github.com/armbian/build`
3. 参考同系板（orangepi-5、rock-5b 等）的 board 配置：`config/boards/*.conf`
   - 板族：`rockchip-rk3588`
   - 内核目标：主线 `current/edge`，或厂商 5.10 变体（若你选路线 A，在 `config/sources` 里指定 vendor 源码/分支）
4. 新建板级配置（模板见 `board-config-template.conf`），把内核 dtb 名改成你的（如 `rk3588-bh1002.dtb`）
5. 先编一个最小镜像（`./compile.sh BOARD=bh1002 BRANCH=...`），目标：Image + dtb + rootfs

> 若路线 A 用原厂 U-Boot 引导：不一定走 Armbian 的 u-boot 构建，只需拿到内核 Image、模块、rootfs、你的 dtb 即可。

---

## 第 3 步：整理 Armbian 的设备树（核心工作量）

输入：
- `runtime.dts`（Android 运行态，权威）
- `02-dts/kernel-evb7.dts`（Rockchip 参考底稿）
- 厂商 BSP rk3588 dts（如果有）

步骤：
1. 用 runtime.dts 生成"硬件属性清单"：实际启用的节点（status=okay）+ 引脚/GPIO/中断/供电
2. 以 EVB7 或 mainline rk3588 dts 为骨架，逐块移植：
   - **eDP 面板**：从 runtime.dts / EDID 拿时序（2736×1824，325980 kHz）；补 `panel-simple` 或面板节点、背光 PWM、电源时序；
     dts 里 `edp0` 要 enable、`route-edp0` enable、`display-subsystem` 指向正确 VP
   - **触摸 GT9xx**：mainline 有 `goodix` 驱动（兼容 gt9xx），把 i2c 地址 0x14、reset/int gpio、touch-gpio 搬过去；核对坐标上限
   - **WiFi/BT AP6275P**：确认总线（SDIO/PCIe，看 runtime.dts 与原理图）；用 mainline brcmfmac/rockchip 驱动或 vendor 模块 + firmware
   - **PMIC RK806**：mainline 有 rk806 驱动；核对 regulator 数量/电压、DVS 脚；板级 regulator 树照 runtime.dts 配
   - **音频 ES8388**：mainline 有 es8388 驱动 + simple-audio-card；核对 i2s/spdif 通路、功放使能 gpio
   - **USB/PD HUSB311**：mainline 有 husb311/tcpm 驱动
   - **RTC HYM8563**、**加速度计 mxc6655xa**、**ADC 按键**、**LED/背光** 逐项按 runtime.dts 补
   - **摄像头 OV50C40/AW8601**：先放后面，不必首次启动就通
3. **控制台选择**（重要，结合之前踩过的坑）：
   - vendor 5.10 内核：沿用 `fiq-debugger`(serial2) + `earlycon=uart8250,mmio32,0xfeb50000` + `console=ttyFIQ0`；
     不要在 fiq-debugger 开着时改 `console=ttyS2`（会冲突/起不来）
   - mainline 内核：禁用 fiq-debugger，用标准 uart2（0xfeb50000）→ `earlycon=uart8250,mmio32,0xfeb50000 console=ttyS2,1500000`
4. 删除 Android 私有节点：`androidboot.*` 属性、`firmware/android`、`avb`、`dm-verity`、`fstab` 等
5. 用 `dtc -I dts -O dtb` 编译，检查无 warning/冲突

---

## 第 4 步：首启（先串口，后显示）

目标：串口能看到内核日志 + 挂到 rootfs。

1. 准备：Armbian rootfs（或最小 busybox initramfs 试验）
2. 路线 A：`mkbootimg --kernel Image --ramdisk initrd --dtb your.dtb --header_version 2 --cmdline "..."`
   → `rkdeveloptool wl 0xC800 boot_new.img`
3. 分区：把 `userdata`（或 `extra`）格式化 ext4，rootfs 解到里面；
   注意 GPT 分区号 → 内核里 `/dev/mmcblk0p<编号>` 需实测（GPT 第 15 个分区 = p15 userdata）
4. 串口观察：看能否过 DDR→BL31→U-Boot→kernel→init；卡在哪一步（显示/root/电源）
5. 第一次尽量用**最小 config**（无 GPU/显示/网络），先确认串口、eMMC、init 能起来
6. 逐项打开：eMMC root → USB → 串口 → 显示（eDP）→ 触摸 → WiFi/BT → 音频 → 电源/电池 → GPU/NPU

---

## 第 5 步：打包成正式 Armbian 镜像

- 用 Armbian build 生成 `Armbian_..._rk3588-bh1002_....img`
- 分区建议（二选一）：
  - 保留现有 GPT，把 rootfs 放 userdata（最简单，不动分区表）
  - 或换 mainline U-Boot 后按 Armbian 标准分区（boot+rootfs），重写 GPT
- 发布前验证：冷启动 10 次、USB 供电/插拔、重启、断电恢复
- 保留原厂还原路径：`rkdeveloptool wl 0 ../quanpan/firmware_no_userdata.img`（再加 userdata 区或首次启动重建）

---

## 第 6 步：常见坑（提前避雷）

| 坑 | 说明 |
|----|------|
| 串口 console | Android 内核硬依赖 `console=ttyFIQ0`；换 ttyS2 必须同时禁用 fiq-debugger |
| dtb 改错位置 | kernel dtb 在 boot.img 偏移 0x30ce000；0x24a1e00 是 RSCE 里的同名副本 |
| dtbo 不用管 | 本机 dtbo 只有 reboot-mode，不要往里加东西 |
| 触摸坐标不对 | 参考 dtb 的 1536×2048 与 2736×1824 不符，以 runtime.dts 为准 |
| 改 boot 后起不来 | 先刷回原版 boot.img 验证硬件正常，再二分排查（cmdline/dt/dtb） |
| AVB/验签 | 已确认无融丝、boot 内嵌 vbmeta alg=0；但若刷了含 AVB 的镜像，注意 vbmeta 分区 |
| 9-10 | `wlan-platdata`/`fiq-debugger`/`androidboot` 等均为 vendor 私有节点，mainline 下不存在，不要照抄 |

---

## 附：当前环境可用的回滚

```bash
# 刷回原版 boot（原厂 Android 启动）
rkdeveloptool wl 0xC800 ../BH1002-img/boot.img
# 整包还原（LBA 0 起 8.5GiB）
rkdeveloptool wl 0 ../quanpan/firmware_no_userdata.img
```
（Maskrom 模式下需先载入 loader；详见 00-hardware/partition-table.txt）
