# DTB / DTBO 分析与 Runtime DTS 获取

## 1. 结论：DTB 不能直接用于 Armbian

### 1.1 `dtbo.img` 几乎是空的

解析 `dtbo partition`（4MiB，`dt_table_header`: magic 0xd7b7ab1e，entry_count=1，page_size=2048）：

| idx | size | id/rev/cust | 内容 |
|-----|------|-------------|------|
| 0 | 379 B | 0/0/0 | 只有 `fragment@0` 给 `reboot_mode` 节点加 `mode-bootloader/charge/fastboot/loader/normal/recovery`，属于 **reboot-mode 的 DT overlay** |

**没有任何背光/触摸/面板/GPIO 等硬件 overlay。** 说明这块板没有走"多层 dtbo 叠加"，
硬件定义全在 boot.img 的主 dtb 里（和很多 RK 平板不同，那些才会在 dtbo 里套多层）。

### 1.2 主 dtb 是通用 EVB7 参考板

`kernel-evb7.dts`（12738 行）：

```
compatible = "rockchip,rk3588-evb7-lp4-v10", "rockchip,rk3588";
model = "Rockchip RK3588 EVB7 LP4 V10 Board";
```

其中：
- `edp@fdec0000` / `edp@fded0000` / `dsi@fde20000` / `dsi@fde30000` 均 `status = "disabled"`，路由 `route-edp0` 也 disabled
- `dp@fde50000`、`hdmi@fde80000` 为 `okay`（EVB 的 Type-C DP/HDMI）
- 而实机启动日志明确是 **eDP 面板 2736×1824**（U-Boot 通过 eDP EDID 读出）
- `gt9xx@14` 的 `max-x=0x600(1536) / max-y=0x800(2048)` 与 2736×1824 也不匹配

→ 结论：**这份 dtb 只是 Rockchip 公版 EVB 配置，并非整机真实硬件描述**；
实际硬件配置可能来自厂商改过的 vendor 内核 dts 或其它来源（U-Boot 显示走 EDID 自动识别）。
因此 **千万不要直接把这个 dtb 改成 Armbian 的 dts**，只能当参考。

### 1.3 U-Boot FIT 里的 fdt

`uboot.img` FIT 内的 fdt（10901 字节，`02-dts/uboot-fit-fdt.dts`）：
`compatible = "rockchip,rk3588-evb"`，`Model = Rockchip RK3588 Evaluation Board`，
只有 serial2/spi5/mmc0/mmc1 等控制节点，**不含显示/触摸等外设**。

## 2. Runtime DTS 才是权威来源

### 2.1 从 Android 运行态抓（最推荐）

Android 启动到系统后（原版 boot.img），设备树在：

- `/proc/device-tree/`（目录树，或 `/sys/firmware/devicetree/base/`）
- `/sys/firmware/fdt`（合并后的完整二进制 dtb，最省事）

抓取命令（adb 或设备上的终端 App，普通权限通常可读）：

```sh
# 方式 A：直接拿合并后的 dtb（推荐）
cat /sys/firmware/fdt > /sdcard/runtime_fdt.dtb

# 方式 B：打包目录树
tar -cf /sdcard/dt.tar -C /proc/device-tree .

# 方式 C：显示文本（若设备上有 dtc）
dtc -I fs -O dts /proc/device-tree > /sdcard/runtime.dts
```

拿回 PC 后：

```sh
dtc -I dtb -O dts runtime_fdt.dtb > runtime.dts
# 或
mkdir dt && tar -xf dt.tar -C dt && dtc -I fs -O dts dt > runtime.dts
```

### 2.2 其它运行态信息（一起抓，定位外设必用）

```sh
cat /sys/class/drm/card0-eDP-1/edid > /sdcard/edid.bin        # 面板 EDID
dmesg > /sdcard/dmesg.txt                                     # 驱动 probe 结果
zcat /proc/config.gz > /sdcard/kernel.config                  # 内核配置(若开启)
ls -l /sys/class/display /sys/class/backlight /sys/class/input  # 设备
cat /proc/cmdline
getprop > /sdcard/getprop.txt
ls -l /vendor/lib64/hw/ /vendor/etc/firmware/ /system/etc/firmware/
ls /vendor/bin/ /vendor/etc/init/                             # 厂商 init 脚本
cat /d/dts 2>/dev/null                                        # RK 调试节点
```

脚本见 `../scripts/capture-runtime.sh`。

### 2.3 若无法进 Android

- 之前装过终端 APK，可在终端里执行上面的 tar/cat 到 /sdcard；
- 或进 recovery 挂载 /system、/vendor 查看 overlay 配置（recovery 内不一定有 /proc/device-tree 的完整树）；
- 或分析 `super.img` 里的 vendor 分区：解包后可看到厂商的 dtbo/overlay、firmware、init 脚本，反推硬件与 GPIO。

## 3. 给 Armbian 的 dts 怎么来（两条路）

| 路线 | 做法 | 适用 |
|------|------|------|
| A. 用厂商 BSP 源码 | 拿 Rockchip `rk3588_linux5.10` / android12 源码，找本机 board dts（可能叫 rk3588-f12 / rk3588-tablet / evb7 变体），与 runtime.dts 对比确认实际节点 | 有厂商 SDK/源码时最优 |
| B. 从 runtime.dts 反推 | 以 runtime.dts 为准，删除 Android 专属节点（fiq-debugger 需按内核配置处理、androidboot、vendor 私有属性等），与 mainline rk3588 参考 dts（如 rock-5b、orangepi-5，注意 orangepi-5 是 RK3588S，节点/引脚需按本机 RK3588 核对）合并整理 | 无源码时兜底 |

## 4. 重要提醒（结合之前诊断）

- Android 内核里 `console=ttyFIQ0` 是硬依赖（改 ttyS2 直接起不来），因为 `fiq-debugger` 占了 serial2。
  **这是 Android 内核的坑，不是硬件限制**；换到 mainline 内核后要用标准 8250 uart2（ttyS2）并禁用 fiq-debugger。
- 若用 vendor 5.10 内核做 Armbian，可沿用 fiq-debugger + console=ttyFIQ0，保证串口日志可见。
- 触摸 max-x/max-y 与面板分辨率不匹配的问题，需以 runtime.dts 为准。
- dtbo 无需移植（唯一内容 reboot-mode 与 Linux 无关）。
