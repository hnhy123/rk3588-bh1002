# AI Porting Prompt Template

Copy the prompt below and fill in the placeholders when handing this repo + target
board data to an AI. The Chinese template is in [../AI-PORTING-PROMPT.md](../AI-PORTING-PROMPT.md).

> Rule of thumb: this repo is the BH1002 reference baseline; anything without
> target evidence must be marked UNKNOWN, never guessed.

```text
Task: port RK3588 target board <BOARD_NAME> to the Armbian mainline baseline in this repo.

Baseline repo: https://github.com/hnhy123/rk3588-bh1002
Reference board: BH1002 (rk3588-bh1002.dts / bh1002-rk3588_defconfig),
baseline: Linux 7.3.6-edge-rockchip64 (Armbian 26.11.3 resolute / GNOME) + U-Boot 2026.07.
Full sources and patches: https://github.com/hnhy123/rk3588-bh1002/releases/tag/v26.11.3-bh1002

Target-board inputs (attach or give paths):
1. Vendor runtime DTS: <runtime-target.dts or runtime_fdt.dtb>
2. Vendor dmesg, getprop, cmdline, partition table/offsets, sysfs/i2c/gpio dumps: <paths>
3. Hardware differences vs BH1002 / photos / silkscreen / schematics: <notes>
4. Serial console params and whether U-Boot can be interrupted: <uart pins, baud, yes/no>
5. Recovery method / vendor backups: <notes>

Work in this order, writing new files (never overwrite BH1002 reference files):
1. Read docs/en/PORTING-PLAYBOOK.md, docs/en/BOARD-DELTA-TEMPLATE.md and
   android-dtb/runtime-android.dts. Run scripts/compare-runtime-dts.py between the
   target runtime DTS and the reference runtime DTS.
2. Produce docs/en/BOARD-DELTA-<BOARD_NAME>.md with confirmed / unknown / N/A and evidence.
3. For unknown GPIO, bank/pin, PHY address, reset polarity/delay, regulator, lane mux,
   clock or power rail: mark UNKNOWN and state what evidence is needed. No guessing.
4. Generate:
   - kernel-7.3/dts/rk3588-<board>.dts (+ built dtb, Makefile entry)
   - u-boot-2026.07/configs/<board>-rk3588_defconfig, board dts/dtsi
   - docs/en/STATUS-<BOARD_NAME>.md
   Minimal changes only for evidence-backed items.
5. Provide build commands, verification (sha256, dtc read-back), and serial/recovery steps.
   Flashing/partition overwrite/reboot requires explanation and user confirmation first.

Hard rules:
- Never assume the target equals BH1002; never invent GPIO/PHY/power/reset values.
- Never modify android-dtb/ or BH1002 reference DTS/defconfig.
- Never commit vendor firmware, large images, or personal/device-sensitive info.
- No destructive flashing/reboot before backups and serial recovery are confirmed.
- If evidence is insufficient, list gaps and stop instead of producing a guessed DTS.

Reply with: changed files, delta summary, unresolved items, next steps for the user.
```
