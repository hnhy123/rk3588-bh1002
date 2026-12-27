# RK3588 新板移植手册（以本仓库为基线）

把本仓库当作**参考基线**，把另一块 RK3588 板（下称“目标板”）移植到同样的
Armbian 26.11.3 resolute + Linux 7.3.6-edge-rockchip64 + U-Boot 2026.07。
本手册与 [AI-PORTING-PROMPT.md](AI-PORTING-PROMPT.md)、[BOARD-DELTA-TEMPLATE.md](BOARD-DELTA-TEMPLATE.md)
配套使用；目标板资料模板见 `../scripts/` 与 `../android-dtb/`。

> 核心原则：**先取证，后改树；最小差异；每一步可回退；串口先可见。**
> 目标板与 BH1002 相同的节点的才可直接沿用；不同节点的参数（GPIO/PHY/电源/复位/lane）必须来自目标板证据，不得猜测。

## 0. 前提与输入

开始前应具备：

- [ ] 目标板可进 Android / 可进 Maskrom 或 Loader 模式，且能恢复原厂固件
- [ ] 串口（1500000 8N1，引脚以目标板为准）可用，U-Boot 可按中断
- [ ] 原始备份：至少 `uboot`、`boot`、`recovery`、`super`/`dtbo` 分区或整盘镜像（放仓库外，记 sha256）
- [ ] 目标板运行时资料：`runtime_fdt.dtb`（`/sys/firmware/fdt` 或 `/proc/device-tree`）、
      `dmesg`、`getprop`、`cmdline`、`/proc/partitions`、`ls -l /sys/bus/*/devices`、`/sys/kernel/debug/gpio`
- [ ] 硬件信息：板号/丝印/座子照片、与参考板的功能差异、改动过的接口/PHY/电源/GPIO

如果只有仓库链接、没有目标板资料：**只能产出“待确认的候选配置”**，不能当作可刷写结果。

## 1. 资料采集

1. 在原厂系统上抓运行时信息（Android 侧脚本见 `../scripts/capture/`）：
   ```bash
   # 设备端（root 或 adb shell 均可，按脚本说明）
   sh capture-runtime.sh      # 输出 /sdcard/*-runtime/ 或自定目录
   ```
   关键产物：
   - `runtime_fdt.dtb` → 解成文本：`dtc -I dtb -O dts -o runtime-target.dts runtime_fdt.dtb`
   - `dmesg.txt`、`getprop.txt`、`cmdline.txt`、`i2c_devices.txt`、`sysfs_*.txt`
   - `/proc/partitions`、`by-name` 映射、分区表（`rkdeveloptool ppt` 或 `sfdisk -l`）
2. 若只有 boot.img / 分区备份：参考 `../android-dtb/extract-dts-from-backup.py` 提取；
   注意 boot.img 里可能有 EVB 参考 dtb 与 RSCE 副本，**以运行态 runtime DTS 为准**。
3. 备份放到仓库外（例如项目 `quanpan/`、`*-img/`），仓库只保留文本摘要与 sha256；不要提交厂商固件与镜像。
4. 记录原厂启动日志（串口/U-Boot 版本/分区偏移），供后续对齐 `idbloader` / `u-boot.itb` 位置。

## 2. 结构对比：目标板 vs 参考板

```bash
# 1) 把两份运行态 DTS 做结构化比较（忽略 phandle 编号差异，解析引用的节点路径）
python3 scripts/compare-runtime-dts.py \
    android-dtb/runtime-android.dts \
    /path/to/runtime-target.dts > delta.txt
# 或与参考内核 DTS 对比（仅参考，格式不同时看原始 diff）
```

重点核对（逐项填 [BOARD-DELTA-TEMPLATE.md](BOARD-DELTA-TEMPLATE.md)）：

- `/model`、`compatible`、根节点 `#address-cells` 等
- 串口调试口：`stdout-path`、`fiq-debugger`、对应 pinctrl（`uart2m0_xfer` vs `uart2m1_xfer`）
- PMIC / 电源树：RK806/RK8602/RK8603、`*-supply`、`regulator-always-on`、使能 GPIO
- eMMC：`sdhci`、bus-width、HS400 属性、`vmmc/vqmmc-supply`、`cd-gpios`（若有）
- 显示：两路输出是原生 HDMI0 还是 DP→桥（桥型号/供电/复位/DP lane mux）、`hdmi*-con`、HPD、pinctrl
- 有线网：GMAC 节点、`phy-mode`、PHY 地址、复位 GPIO 与延时、`tx_delay`、PHY 供电
- WiFi/BT：PCIe 控制器/复位/供电 GPIO、蓝牙 UART 与 wake/reset GPIO
- USB：DWC3 实例、`dr_mode`、`usbdp_phy` lane mux、Type-C CC 芯片、供电/限流 GPIO
- M.2/PCIe/SATA：`combphy` 复用、`reset-gpios`、`vpcie3v3-supply`、选择脚
- 音频/I2C：codec 型号与地址、I2S 路由、RTC/传感器/按键/IR
- GPIO 数字换算：DTS 写 `&gpioN RK_PxY` 时，注意 runtime 里是 `<phandle bank pin flags>`；
  不要把 phandle 编号（如 0xfd）当成 GPIO bank（曾因此把 GPIO3_PD1 写成 gpio0）

把每个“确认/未知”写入差异表，并附证据（`runtime-target.dts:行号`、dmesg 关键字、照片/丝印）。

## 3. 内核设备树

1. 复制基线 DTS 为新板名（例如 `rk3588-<board>.dts`），改根 `model/compatible`。
2. **只改差异表里已确认的节点**；未确认的先保留基线或标 `status = "disabled"`，不要猜 GPIO/PHY。
3. 在 `arch/arm64/boot/dts/rockchip/Makefile` 添加新 dtb 条目。
4. 编译（使用 Release 的 `linux-7.3.6-bh1002.tar.xz` 或上游 7.3.6 + 补丁）：
   ```bash
   make -C linux-7.3.6 O=$PWD/build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
        rockchip/rk3588-<board>.dtb
   ```
   可选检查：`make ... dtbs_check` 或 `dtc -I dtb -O dts` 回读关键节点，确认属性确实写入。
5. 部署前**备份板上当前 dtb**（`cp rk3588-<board>.dtb{,.bak}`），先只替换 dtb 重启验证；
   挂死则 U-Boot 打断（即使 `bootdelay=0` 也持续发 `\r`）后用 `fdt set ... status = "disabled"` 或恢复备份。

## 4. U-Boot

1. 复制基线板级文件：
   - `u-boot-2026.07/configs/<board>-rk3588_defconfig`（改 `CONFIG_DEFAULT_DEVICE_TREE`、`CONFIG_DEFAULT_FDT_FILE`、`CONFIG_LOCALVERSION`）
   - `u-boot-2026.07/dts/upstream/src/arm64/rockchip/rk3588-<board>.dts`（最小 U-Boot dts：串口 + eMMC + 启动介质）
   - `u-boot-2026.07/arch/arm/dts/rk3588-<board>-u-boot.dtsi`（如 binman FIT 布局需要）
2. 串口：确认 `u-boot.dtsi/board dts` 的 `stdout-path`、pinctrl（uart2m0/m1）、`DEBUG_UART_BASE`、
   `CONFIG_BAUDRATE` 与 bootargs 一致。
3. 构建（需 `rkbin` 里的 BL31 + DDR blob；**版本以原厂 loader 对应版本为准，先核对，不要套错 DDR 频率**）：
   ```bash
   ./u-boot-2026.07/build.sh /path/to/u-boot-2026.07 /path/to/rkbin
   ```
4. 烧写位置（LBA）以目标板原厂分区表为准；先记录 `uboot`/`idb` 起始，Maskrom 救砖路径先验证。
5. 原厂 U-Boot 有 `TARGET_EVB_RK3588` 等可复用配置时，优先最小化改 defconfig。

## 5. rootfs / 启动配置

- `armbianEnv.txt`：`fdtfile=rockchip/rk3588-<board>.dtb`、`rootdev=UUID=<rootfs uuid>`、`extraargs`（cma/regdom 按需）
- `/etc/fstab`：UUID 与 rootdev 一致；`/boot/boot.scr` 保持标准 Armbian 布局
- 账号/主机名/首次向导/PanVK/卸载厂商残留等收尾：参考 `../armbian/README.md`
- 整包 img 制作与烧写：参考 `../armbian/README.md`

## 6. 验证顺序（从底层到外设）

1. 串口 U-Boot 输出、能中断；内核启动日志无 panic
2. eMMC 可读写、rootfs 正常挂载（UUID 正确）；重启 3 次稳定
3. 电源/温控：`cat /sys/class/thermal/thermal_zone*/temp`、`cpufreq` 调频
4. 显示：`ls /sys/class/drm/`、`modetest`/`cat edid`、两路分别出图（HDMI0 / DP→桥）
5. 有线：`ip -br addr` 出现 `end0`，link up 1000M，DHCP 获取 IP
6. WiFi/BT：扫描/连接、`hciconfig`/`bluetoothctl`
7. USB：USB2 枚举、USB3 速率（`lsusb -t`）、Type-C 正反插
8. 音频：`aplay -l`、`aplay` 测试；RTC/传感器/按键/IR
9. GPU/Vulkan：`vulkaninfo --summary` 看到 `panvk`
10. 每个改动过的地方，记录命令与输出到 `docs/STATUS.md` / 工作日志

## 7. 回退与救砖

| 场景 | 处理 |
|---|---|
| 改 DTB 后起不来 | U-Boot 打断 → 恢复 `.bak` dtb / `fdt set` 临时禁用可疑节点；或 Maskrom 重刷 |
| U-Boot 变砖 | Type-C Maskrom + `rkdeveloptool db MiniLoaderAll.bin`，按原厂 LBA 刷回备份 |
| 内核/rootfs 改坏 | 保留旧分区备份；或重新烧写 rootfs / 整包 img |
| 电源/lane 配置错误可能挂死 | 每次只改一类节点并保留上一版可启动 dtb；不要同时改电源、PHY、显示 |

## 8. 高频坑

- **phandle 当 GPIO bank**：runtime DTS 里 `<0xfd 0x19 0>` 的 `0xfd` 是 phandle，不是 GPIO3；必须查 phandle 指向的 `gpio@...` 节点。
- **串口 m0/m1**：`uart2m0_xfer` 与 `uart2m1_xfer` 引脚不同；`earlycon=uart8250,mmio32,0xfeb50000` 不要带波特率。
- **GMAC/PHY**：`phy-mode`、`tx_delay`、reset GPIO 极性/延时、PHY 地址错误会导致无接口或 link down；GFMAC 时钟方向（`clock_in_out`）常是坑。
- **HDMI/DP**：DP→HDMI 桥（如 IT6563FN）需供电与复位；DP lane mux 与 USBDP 共用时不能冲突。
- **USBDP/USB3**：`rockchip,dp-lane-mux` 与 Type-C 方向检测（CC 芯片驱动是否在主线）决定 USB3 SS 是否通；主线无驱动时可能只 USB2。
- **combphy/PCIe/SATA**：M.2 座与 SATA/PCIe 复用需同时改 PHY、`status`、供电与 reset GPIO；reset 写错 bank 会让启动挂死。
- **regulator**：漏 `always-on` 或使能 GPIO 错 → 外设不工作；电源树改动后用 `regulator_summary` 核对。
- **运行时 unbind**：远端调试不要随便 unbind dwc3/xhci 等核心控制器，可能挂死系统；优先改 DTB + 正常重启。

## 9. 交付清单

- [ ] `kernel-7.3/dts/rk3588-<board>.dts`（+ dtb）+ Makefile 变更
- [ ] `u-boot-2026.07/configs/<board>-rk3588_defconfig` + board dts/dtsi
- [ ] `docs/BOARD-DELTA-<board>.md`（填好的差异表 + 证据）
- [ ] `docs/STATUS-<board>.md`（逐项状态/未完成项）
- [ ] 构建脚本用法、刷写偏移、回退方法更新
- [ ] 不含厂商固件/大镜像/个人信息；敏感信息清空
