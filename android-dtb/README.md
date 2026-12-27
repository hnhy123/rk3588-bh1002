# 02-dts 文件说明

| 文件 | 说明 |
|------|------|
| `kernel-evb7.dtb` / `.dts` | boot.img header 声明的 kernel dtb（偏移 0x30ce000，272309 字节）。`rockchip,rk3588-evb7-lp4-v10`，**通用 EVB7 参考板**，非整机真实配置 |
| `uboot-fit-fdt.dtb` / `.dts` | `uboot.img` FIT 内的 fdt（0x1eac00，10901 字节），`rockchip,rk3588-evb`，U-Boot 控制用 |
| `dtbo-overlay0.dtb` / `.dts` | `dtbo.img` 唯一 overlay（379 字节），仅 reboot-mode 节点 |
| `extract-dts-from-backup.py` | 从 `BH1002-img/` 重新提取以上全部文件的脚本 |

> boot.img 里还有一份等长的 dtb 在 second(RSCE) 内（0x24a1e00），内容与 kernel dtb 相同，
> 仅资源用途，不要误当 kernel dtb 去改。

## 重新提取

```bash
cd /home/hnhy123/arm_project/rk3588-BH1002/armbian/02-dts
python3 extract-dts-from-backup.py
# 输出到 ./extracted/
```

## 使用注意

这些只是**参考底稿**：真实硬件的 runtime device-tree 需从 Android 运行态抓取
（见 `../docs/dtb-dtbo-runtime-dts.md` 与 `../scripts/`）。
