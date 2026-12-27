# 给 AI 的移植任务提示词模板

下次把本仓库链接和目标板资料交给 AI 时，直接复制下面模板并填空。
原则：**仓库只是 BH1002 参考基线；没有证据的参数必须标记为未知，不能猜。**

## 中文提示词（复制用）

```text
任务：把 RK3588 目标板 <BOARD_NAME> 移植到本仓库的 Armbian 主线基线。

基线仓库：https://github.com/hnhy123/rk3588-bh1002
参考基线板：BH1002（本仓库中的 rk3588-bh1002.dts / bh1002-rk3588_defconfig），
版本：Linux 7.3.6-edge-rockchip64（Armbian 26.11.3 resolute / GNOME）+ U-Boot 2026.07。
完整源码 tarball 和补丁在 Releases：https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002

目标板资料（必须提供/指定路径）：
1. 原厂运行态 DTS：<路径/runtime-target.dts 或 runtime_fdt.dtb>
2. 原厂 dmesg、getprop、cmdline、分区表/分区偏移、sysfs/i2c/gpio 信息：<路径>
3. 与 BH1002 的硬件差异说明/照片/丝印/原理图：<说明>
4. 串口参数与能否 U-Boot 打断：<uart 引脚、波特率、是否可中断>
5. 可用的恢复方式/原厂备份：<说明>

请严格按以下顺序工作，并把结果写入新文件（不要覆盖参考板 BH1002 的文件）：
1. 先读 docs/PORTING-PLAYBOOK.md、docs/BOARD-DELTA-TEMPLATE.md、android-dtb/runtime-android.dts；
   用 scripts/compare-runtime-dts.py 把目标板 runtime DTS 与参考 runtime DTS 做结构化比较。
2. 输出填好的差异表 docs/BOARD-DELTA-<BOARD_NAME>.md：逐项列出确认/未知/不适用，
   每项给出证据（DTS 路径或行号、dmesg 关键字等）。
3. 对任何未知的 GPIO、bank/引脚、PHY 地址、复位极性/延时、regulator、lane mux、时钟/供电，
   必须标为“未知”并说明需要什么资料；禁止猜测或用“通常/可能”直接写进 DTS。
4. 生成新板文件：
   - kernel-7.3/dts/rk3588-<board>.dts（+ 编译出的 dtb；修改 Makefile 条目）
   - u-boot-2026.07/configs/<board>-rk3588_defconfig、板级 dts/dtsi
   - docs/STATUS-<BOARD_NAME>.md（逐项状态、未完成项、风险）
   只对差异表中有证据的节点做最小改动。
5. 给出编译命令与产物校验（sha256、dtc 回读关键属性），以及串口/回退步骤。
   涉及刷写、覆盖分区、修改正在运行系统的操作必须先说明风险并等待用户确认。

硬性禁止：
- 不要假设目标板与 BH1002 完全相同；不要凭经验填写 GPIO/PHY/电源/复位 参数
- 不要修改或覆盖 android-dtb/、kernel-7.3/dts/rk3588-bh1002.dts、u-boot 参考配置
- 不要把厂商固件、大镜像、个人/设备敏感信息提交到仓库或 Release
- 不要在未确认备份和串口可用前做刷写/重启等破坏性操作
- 如果资料不足，先列出缺口并停下，不要硬编一个“看起来能跑”的版本

完成后请回复：改动的文件列表、差异表摘要、仍未确认的项、下一步需要用户做什么。
```

## English prompt (copy & fill)

```text
Task: port RK3588 target board <BOARD_NAME> to the Armbian mainline baseline in this repo.

Baseline repo: https://github.com/hnhy123/rk3588-bh1002
Reference board: BH1002 (rk3588-bh1002.dts / bh1002-rk3588_defconfig in this repo),
baseline: Linux 7.3.6-edge-rockchip64 (Armbian 26.11.3 resolute / GNOME) + U-Boot 2026.07.
Full source tarballs and patches: https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002

Target-board inputs (attach or give paths):
1. Vendor runtime DTS: <runtime-target.dts or runtime_fdt.dtb>
2. Vendor dmesg, getprop, cmdline, partition table/offsets, sysfs/i2c/gpio info: <paths>
3. Hardware differences vs BH1002 / photos / silkscreen / schematics: <notes>
4. Serial console parameters and whether U-Boot can be interrupted: <uart pins, baud, yes/no>
5. Recovery method / vendor backups available: <notes>

Work in this order, writing new files (never overwrite the BH1002 reference files):
1. Read docs/PORTING-PLAYBOOK.md, docs/BOARD-DELTA-TEMPLATE.md and
   android-dtb/runtime-android.dts. Run scripts/compare-runtime-dts.py between the
   target runtime DTS and the reference runtime DTS.
2. Produce docs/BOARD-DELTA-<BOARD_NAME>.md: mark every item confirmed / unknown / N/A
   with evidence (DTS path/line, dmesg keyword, etc.).
3. For any unknown GPIO, bank/pin, PHY address, reset polarity/delay, regulator, lane mux,
   clock or power rail: mark it UNKNOWN and state what evidence is needed. Do not guess.
4. Generate:
   - kernel-7.3/dts/rk3588-<board>.dts (+ built dtb and Makefile entry)
   - u-boot-2026.07/configs/<board>-rk3588_defconfig, board dts/dtsi
   - docs/STATUS-<BOARD_NAME>.md (per-item status, open issues, risks)
   Make minimal changes only for items backed by evidence.
5. Give build commands and verification (sha256, dtc read-back), plus serial/recovery steps.
   Any flashing/partition overwrite/reboot action must be explained and confirmed by the user first.

Hard rules:
- Never assume the target is identical to BH1002; never invent GPIO/PHY/power/reset values.
- Never modify android-dtb/ or the BH1002 kernel/U-Boot reference board files.
- Never commit vendor firmware, large images, or personal/device-sensitive info.
- No destructive flashing/reboot before backups and serial recovery are confirmed.
- If evidence is insufficient, list the gaps and stop instead of producing a guessed DTS.

Reply with: changed files, delta summary, unresolved items, and what the user should do next.
```
