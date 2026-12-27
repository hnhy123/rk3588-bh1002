> **2026-12-27 更新（已对齐 really 参考机并完成编译）**
> - U-Boot 已改用 really 同款 **v2026.07**（commit ece349a…）+ BL31 v1.48 + DDR v1.20_20250926，
>   defconfig 直接沿用 really 的 `u-boot-defconfig-target-1`（仅改 DEVICE_TREE/FDT_FILE/LOCALVERSION）。
> - 产物在 `../u-boot-2026.07/`：`u-boot-rockchip.bin` / `idbloader.img` / `u-boot.itb`。
> - 刷写改为：`rkdeveloptool wl 0x40 ../u-boot-2026.07/u-boot-rockchip.bin`（FIT 自动落在 LBA 0x4000，与原厂分区吻合）。
> - 板级差异与内核 dts 对齐方法见 `./BOARD-DIFF.md`。

# 换 mainline U-Boot 方案（BH1002 / RK3588）

> 目标：摆脱原厂 U-Boot 2017.09 的 `disable console` / `Cmd interface: disabled` / 无命令行限制，
> 用 mainline U-Boot + extlinux 启动 Armbian，恢复串口调试与正常启动流程。

## 0. 先澄清：原厂 U-Boot 不是"有锁"

之前串口停在 `disable console` 是**编译期行为**（RK 量产固件关掉了 console 和命令接口，`bootdelay=0`），
不是安全锁/融丝（已确认 `sha256,rsa2048:dev`、`Verified-boot: 0`、可自由 Maskrom 刷写）。
所以换 mainline U-Boot 是为了**拿到串口控制台和标准启动流程**，不是绕过锁。

## 1. 要替换的组件（eMMC 偏移）

| 位置 | 原厂内容 | mainline 替换为 |
|------|----------|-----------------|
| LBA 64 (0x40) 起 | IDB: RKSS + RK3 loader（MiniLoader/SPL，在 idb_front.img 内） | `idbloader.img`（TPL+SPL，含 LPDDR4X 初始化） |
| LBA 0x4000 (8MiB) | uboot 分区 4MiB（FIT: U-Boot 2017.09 + atf + optee） | `u-boot.itb`（mainline U-Boot + BL31，FIT） |
| LBA 0x6000 | trust 分区（ATF BL31 v2.3） | 保持原样即可（mainline 的 BL31 打包在 u-boot.itb 中；也可不动） |

- **保留备份**：原厂 `idb_front.img`、`uboot.img`、`trust.img`（在 `BH1002-img/`），随时可刷回。
- LBA 0~0x1FFF 的上层（MBR/GPT/其他）不动。

## 2. 需要准备的源码/二进制

1. **mainline U-Boot**（2024.04+ 已支持 RK3588，建议 2025.x）
   - 参考 `configs/rock5b-rk3588_defconfig`（同为 RK3588，不是 RK3588S 的 orangepi-5）
   - 新建 `configs/bh1002-rk3588_defconfig`，`CONFIG_DEFAULT_DEVICE_TREE="rockchip/rk3588-bh1002"`
   - 板级 dts `arch/arm/dts/rk3588-bh1002.dts`：先最小化（serial2、eMMC、SD、PMIC regulator）——
     U-Boot 阶段不需要 eDP/触摸/WiFi
2. **rkbin**（`https://github.com/rockchip-linux/rkbin`）
   - DDR 初始化 blob：`bin/rk35/rk3588_ddr_lp4_2112MHz_*.bin`（**按本机 LPDDR4X 2112MHz 4ch 选**，
     `ls bin/rk35 | grep ddr | grep lp4` 确认，选 2112MHz 的那份）
   - BL31：`bin/rk35/rk3588_bl31_v*.elf`（或 `bl31_v*.bin`）
   - 说明：mainline RK3588 构建需要 `ROCKCHIP_TPL=<ddr bin>`、`BL31=<bl31>`；
     Armbian build 的 `rk3588` 板族里已封装这套流程
3. **Armbian build**（已记录在 `03-porting/porting-guide.md`）
   - 设置 `BOARDFAMILY="rockchip-rk3588"`、板级配置、`BOOTCONFIG=bh1002-rk3588_defconfig`
   - 构建产物：`idbloader.img` + `u-boot.itb`（或 `u-boot-rockchip.bin` 拆分）

## 3. 刷写（Maskrom，rkdeveloptool）

```bash
# 板子进 Maskrom（0x2207:0x350b），载入 loader
rkdeveloptool db MiniLoaderAll.bin

# 写 TPL/SPL（LBA 64 = 0x40）
rkdeveloptool wl 0x40 idbloader.img

# 写 mainline U-Boot FIT（LBA 0x4000，8MiB 处，分区大小 4MiB）
rkdeveloptool wl 0x4000 u-boot.itb
```

回滚：

```bash
rkdeveloptool wl 0x40  BH1002-img/idb_front.img        # 注意：idb_front 是从 LBA0 开始的 4MB，
                                                      # 实际应取 LBA64 起的 IDB 部分，详见 00-hardware
rkdeveloptool wl 0x4000 BH1002-img/uboot.img
```

> 更稳的回滚方式是 `wl 0 ../quanpan/firmware_no_userdata.img` 整包还原（但会覆盖其它分区）。

## 4. 串口验证

- 串口：serial2 (`/serial@feb50000`)，**1500000 8N1**
- mainline U-Boot 默认在 serial2 输出控制台，应能看到 `U-Boot 20xx.xx ...` 和命令提示符
- 若仅看到 TPL/SPL 打印就停 → DDR blob 不匹配（换 `rk3588_ddr_lp4_2112MHz_*` 对应版本重编）
- 进 U-Boot 命令后：`mmc list`、`mmc dev 0` / `1`、`part list mmc 1`、`printenv`、`env set`、`bootflow scan`

## 5. 启动 Armbian（extlinux 路线）

- 与 mainline U-Boot 配套：**不再用 Android boot.img**，改为标准 Armbian 布局：
  - boot 分区（原 boot 64MiB 可格成 ext4/FAT）放 `extlinux/extlinux.conf` + `Image` + `rk3588-bh1002.dtb` + `initrd`
  - rootfs 放 `userdata`（108GiB，ext4）或 `extra`（2GiB 仅试验）
- `extlinux.conf` 示例：
  ```
  label Armbian
    kernel /Image
    fdt /rk3588-bh1002.dtb
    initrd /uInitrd
    append root=/dev/mmcblk0p15 rootwait rw console=ttyS2,1500000 earlycon=uart8250,mmio32,0xfeb50000
  ```
  （分区号需实测；`mmcblk0p15` 对应 GPT 第 15 项 userdata，刷前后用 `part list` 核对）
- 内核：先 mainline 6.1/6.6（Armbian current/edge）；若要显示/GPU 全功能，后续可换 vendor 5.10 内核
  （但 vendor 内核的 console 是 `ttyFIQ0` + fiq-debugger，注意与 mainline 的 `ttyS2` 不同）
- 注意：**mainline 内核的 dts 需要用运行时 dt 信息重写**（原厂 boot dtb 是 EVB7 通用版）

## 6. 风险与顺序

1. 先只刷 mainline `idbloader` + `u-boot.itb`，**boot 分区保持原厂**，只验证串口 U-Boot 控制台能进、能读 eMMC
   （U-Boot 跑起来后即使不启动系统也能救回）
2. 再准备 extlinux 启动最小 mainline 内核/initramfs
3. 最后逐项加 dts（eDP 面板 → 触摸 → WiFi → 音频 → PMIC/电池）
4. 任何一步失败：Maskrom 重新刷回原厂 `idb_front` / `uboot.img` / `boot.img`
