# 运行态资料分析（2026-12-27，正常 Android 启动，用户抓取）

> 来源目录：`../reports/`（用户用终端 APK 以 u0_a82 身份抓取，无 adb / 无 root）。
> 数据：`bh-runtime-dt.tar`（/proc/device-tree 打包）、`dmesg.txt`（232KB）、`getprop.txt`（764 行）、`logcat.txt`（113 行）、`sysfs_list.txt`、`抓资料日志.txt`、`edid.bin`(0B)。

## 1. 拿到了什么

| 文件 | 结果 |
|------|------|
| `bh-runtime-dt.tar` | ✅ 正常 Android 运行态 `/proc/device-tree` 全量（11231 条目，10.5MB）→ 转出 **`../android-dtb/runtime-android.dts`**（1533 节点，12765 行，含 `__symbols__`） |
| `dmesg.txt` | ✅ 正常启动完整内核日志（Linux 5.10.110 #163，2024-05-10） |
| `getprop.txt` / `logcat.txt` | ✅ |
| `edid.bin` | ❌ 0 字节：`/sys/class/drm/card0-eDP-1` **不存在**（本机没接 eDP，连接器只有 DP-1/DP-2/HDMI-A-1/Writeback-1）；要 EDID 应读 `card0-DP-1/edid` |

## 2. 运行态 dt 与 boot.img 内 dtb 的差异（U-Boot fixup）

- 节点数：boot dtb 1532 → runtime 1533（+ `/memory`）
- **所有节点 `status` 完全一致**（U-Boot 只补属性，没改 status；eDP/DSI 从一开始就是 disabled）
- 主要 fixup（详见 `diff` / 下文）：
  - `/memory`：8GB reg（192 字节：`0x200000+0x8200000`、`0x9400000+0xe6c00000`、`0x100000000+0x100000000`，尾部补零）
  - `/chosen`：`bootargs`（完整 `androidboot.*`，`console=ttyFIQ0`，`androidboot.veritymode=enforcing`、`verifiedbootstate=green`、`avb_unlocked=0`、`selinux=permissive`、`console.silent=yes`）、`linux,initrd-start=0xa200000` / `initrd-end=0xa34b9bb`
  - root：`serial-number = "STRK552023100081"`、`model = "Rockchip RK3588 EVB7 LP4 V10 Board"`
  - 网卡/蓝牙节点：`local-mac-address`（`ce 5f b0 e5 6c 68`、`d2 5f b0 e5 6c 68`）
  - `backlight/route/route-dp1`：U-Boot 读 EDID 后写入 `video,hdisplay=1920`、`vdisplay=1080`、`vrefresh=60`、`clock=148500`、`flags=0x05`、`aspect_ratio=2`、logo 相关字段
  - `reserved-memory/drm-logo@00000000`（`drm_logo` 别名指向它）
- `__symbols__` 节点存在（Android dtb 带符号，做 overlay 时可用）

## 3. 关键硬件事实（来自 dmesg + runtime dt，覆盖之前的猜测）

### 显示：DP1 → IT6563FN → HDMI，1920×1080p60（**无 eDP、无 DSI 屏**）

- 活跃输出：`dw-dp fde60000.dp`（DP1），2 lanes @ 5400MHz link-training 成功；`vop2` 在 vp1 设模式 1920×1080p60，dclk 148.5MHz
- `card0-DP-2` 无模式；HDMI0 无连接；eDP/DSI 全 disabled
- 桥接：**IT6563FN** DP→HDMI（`pinctrl/dp2hdmi/it6563fn-reset-gpio` = GPIO0_D5；`dp2hdim-power-regulator`；dmesg `debug_dp2hdmi out`）
- 用户确认：**没接 eDP 屏，也没接触摸**
- 背光三个 pwm-backlight 节点存在但无内屏；dmesg 提示 supply 用 dummy regulator

### 触摸：本机无（goodix 驱动探测 I2C 失败）

```
goodix_ts_probe() start
<<-GTP-ERROR->> Failed to get chip-type, set chip type default: GOODIX_GT9
<goodix_ts_probe>_2858 I2C communication ERROR!
<goodix_ts_probe>_2933 prob error !!!!!!!!!!!!!!!
```

### WiFi/BT：AP6275P，**PCIe**（不是 SDIO）

- `0002:21:00.0`（14e4:449d / chip 0xaae8 = BCM43752A2），`dhd` 驱动，fw：
  `/vendor/etc/firmware/fw_bcm43752a2_pcie_ag.bin`(936074B)、`nvram_AP6275P.txt`(7335B)、`clm_bcm43752a2_pcie_ag.blob`(30993B)
- MAC 由固件生成 `70:f7:54:e0:58:19`；WIFI poweren GPIO20；OOB irq 148
- BT：UART HCI（`Bluetooth: HCI UART driver`）

### 其它

- PMIC：**RK806** @ SPI2.0（`chip id: RK806, ver:0x2, 0x1`）
- gsensor：`mxc6655xa` @ i2c-1 0x15 正常 probe（`gsensor_mxc6655 1-0015`）；校准数据未烧（warning，无妨）
- 音频：ES8388（`rockchip-es8388`）+ headset keys；`rockchip-hdmi0`/`dp0`/`dp1`/`hdmiin-sound`/`sound-micarray` 声卡都在
- eMMC：`mmc0:0001 M30128 117 GiB`，HS400 Enhanced strobe，p1~p15
- 摄像头：无（`csi2-dphy0: No link between dphy and sensor`）
- 内核 cmdline（dmesg 第 1.84s 一行）含 `androidboot.veritymode=enforcing`、`verifiedbootstate=green`、`avb_unlocked=0`、`ro.boot.flash.locked=1`
- `ro.build.type=userdebug`、`ro.debuggable=0`、`ro.secure=1`；getprop 里**没有 `ro.adb.secure`**（但 adb 仍要授权 → adbd 默认行为）

## 4. 对移植的意义

1. **显示**：Armbian/mainline 要把 HDMI 输出跑起来，关键是 **DP1 + IT6563FN**（不是 eDP panel）；mainline 里可能需要给 IT6563 写/找桥接驱动，或先只做串口/网络。U-Boot 的 `route-dp1` video 字段可作为 EDID 结果参考（1920×1080p60）。
2. **触摸可以完全不做**（本机无）。
3. **WiFi/BT 走 PCIe**，参考 dhd 驱动/firmware；BT 走 UART。
4. 运行态 dt 已是最终依据（1533 节点），写 Armbian dts 时以 `runtime-android.dts` 为准 + 对照 mainline rk3588（rock-5b 等同 SoC 参考，不要用 RK3588S 板）。
5. EDID 目前没抓到（路径不对）；需要时在设备终端 `cat /sys/class/drm/card0-DP-1/edid > /sdcard/edid.bin` 即可（可选）。

## 5. 数据文件位置

- 原始：`../reports/`
- 反编译 dts：`../android-dtb/runtime-android.dts`（本目录的 `RUNTIME-ANALYSIS.md` 即本文）
- 旧版 recovery 分支运行态 fdt：`../android-dtb/runtime-recovery-fdt.dtb/.dts`（1920×1080 logo 由 recovery 分支 U-Boot fixup；不是正常系统）
