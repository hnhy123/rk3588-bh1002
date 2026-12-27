# 启动链与镜像布局分析（实测）

## 1. 启动链

```
Maskrom (USB 0x2207:0x350b)
  └─ idb_front.img (LBA 0~0x1FFF, 4MiB): MBR + GPT + RKSS 签名 + MiniLoader/SPL(RK3)
       └─ uboot 分区 (LBA 0x4000, 4MiB): uboot.img = FIT 镜像
            ├─ FIT 描述头 DTB @0x0 (0xC00)
            ├─ U-Boot 2017.09 本体 @0x1000 (size 0x13f940, load 0x200000, arm64)
            ├─ atf-1/2/3、optee、fdt
            └─ 校验: sha256,rsa2048:dev（开发密钥，eFuse 未锁定，无融丝）
       └─ trust 分区 (LBA 0x6000, 4MiB): ATF BL31 (v2.3)
       └─ boot 分区 (LBA 0xC800, 64MiB): Android boot v2 (ANDROID!)
            ├─ @0x800      kernel  37042184 B  (Linux 5.10.110+, load 0x10008000)
            ├─ @0x2354800  ramdisk 1358267 B   (load 0x11000000)
            ├─ @0x24a0800  second  12767744 B  (RSCE resource, load 0x10f00000)
            └─ @0x30ce000  dtb     272309 B    (load 0x11f00000)  ← kernel dtb
       └─ dtbo 分区 (LBA 0xA000, 4MiB): 仅 1 个 overlay (379B, reboot-mode)
       └─ super 分区 (LBA 0x5E5000, 5.5GiB): 动态分区 system/vendor/product/odm...
       └─ userdata (LBA 0x10FF000, ~108GiB)
```

## 2. 内核

- `Linux version 5.10.110+ (root@compileserver) ... clang 12.0.5 ... #163 SMP PREEMPT Fri May 10 12:03:53 HKT 2024`
- 属 Rockchip Android 12 BSP 5.10 内核（非 mainline）。
- `chosen.bootargs`：`earlycon=uart8250,mmio32,0xfeb50000 console=ttyFIQ0 irqchip.gicv3_pseudo_nmi=0`

## 3. boot.img 内两个 FDT 的区别（容易搞混）

| 偏移 | 大小 | 归属 | 说明 |
|------|------|------|------|
| 0x24a1e00 | 272309 | 在 `second`(RSCE) 里的 dtb | 与 0x30ce000 内容一致，仅供 RSCE/loader 资源用 |
| **0x30ce000** | 272309 | **header 声明的 kernel dtb** (dtb_size@0x670, dtb_addr@0x674) | 真正传给内核 |

> 之前诊断时曾误改 RSCE 里的 dtb → 无效果，改 dtb 请改 0x30ce000 这一份。

## 4. 分区 / 镜像要点

- 单 boot 槽，无 A/B；GPT 表在 LBA 1；分区起点从 LBA 0x2000 开始（前 4MB 为 IDB）。
- 没有 `dtb` 独立分区，内核 dtb 只存在于 boot.img 内。
- `super.img` 5.5GiB（动态分区），`extra` 2GiB，`userdata` 108GiB。
- 完整备份：`../BH1002-img/*.img`（分区散装）+ `../quanpan/firmware_no_userdata.img`（LBA 0 起 8.5GiB 连续）。

## 5. 对 Armbian 移植的直接影响

1. 原厂 U-Boot 2017.09 支持 Android boot.img（可 mkbootimg 封装 Armbian 内核/dtb/initrd 刷到 boot 分区），
   但 U-Boot 串口控制台被禁用（`Cmd interface: disabled`、`disable console`、`bootdelay=0`），且无 extlinux。
2. Armbian 标准流程（mainline U-Boot + extlinux）需要替换 IDB + uboot（可选 trust），
   需确认 mainline rkbin 的 DDR blobs 支持 LPDDR4X 2112MHz；不行就保留原厂 IDB/loader。
3. dtbo 分区只有一个 reboot-mode overlay，改 dtb 不用动 dtbo。
4. 刷写/回滚工具：`rkdeveloptool`（Maskrom），命令见 00-hardware/partition-table.txt。
