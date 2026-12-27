# RK3588 New-Board Porting Playbook (using this repo as baseline)

Use this repository as a **reference baseline** to port another RK3588 board
("target board") to the same stack: Armbian 26.11.3 resolute + Linux
7.3.6-edge-rockchip64 + U-Boot 2026.07. Use it together with
[AI-PORTING-PROMPT.md](AI-PORTING-PROMPT.md),
[BOARD-DELTA-TEMPLATE.md](BOARD-DELTA-TEMPLATE.md), `scripts/` and `android-dtb/`.

> Core rules: **evidence first, minimal deltas, always reversible, serial console first.**
> Only nodes proven identical to BH1002 may be reused. GPIO/PHY/power/reset/lane
> values for changed parts must come from target-board evidence, never guesses.

## 0. Inputs

- [ ] Target board boots Android, and can enter Maskrom/Loader; vendor firmware backup exists
- [ ] Serial console works (1500000 8N1, pins per board); U-Boot prompt reachable
- [ ] Backups of `uboot`, `boot`, `recovery`, `super`/`dtbo` or full disk image (outside git, with sha256)
- [ ] Runtime data: `runtime_fdt.dtb`, `dmesg`, `getprop`, `cmdline`, `/proc/partitions`,
      `sysfs`/i2c/gpio dumps
- [ ] Hardware delta notes: photos/silkscreen/schematics, changed interfaces/PHYs/power/GPIOs

Without target-board evidence you can only produce a **candidate config with open questions**,
not a flashable result.

## 1. Capture

1. Run the Android-side scripts in `scripts/capture/` (`capture-runtime.sh`).
   Convert the runtime FDT: `dtc -I dtb -O dts -o runtime-target.dts runtime_fdt.dtb`.
2. If only boot.img/partition dumps exist, see `android-dtb/extract-dts-from-backup.py`;
   note that boot.img may contain an EVB reference DTB and an RSCE copy — the **runtime DTS** is authoritative.
3. Keep vendor backups and large images outside the repo; only text summaries + sha256 belong here.
4. Record the vendor boot log (U-Boot version, partition offsets) to align `idbloader`/`u-boot.itb`.

## 2. Structural diff (target vs reference)

```bash
python3 scripts/compare-runtime-dts.py \
    android-dtb/runtime-android.dts \
    /path/to/runtime-target.dts > delta.txt
```

Fill in [BOARD-DELTA-TEMPLATE.md](BOARD-DELTA-TEMPLATE.md) for: root model/compatible;
debug UART + pinctrl; PMIC/regulators/always-on GPIOs; eMMC bus/HS400/supplies; display outputs
(native HDMI0 vs DP→bridge, bridge power/reset/lane mux, HPD, pinctrl); Ethernet GMAC/phy-mode/
PHY address/reset/delay/tx_delay; WiFi/BT power/reset/UART; USB DWC3 dr_mode/USBDP lane mux/
Type-C CC chip; M.2/PCIe/SATA combphy/reset/supply/select; audio/I2C/RTC/sensors/keys/IR.

Beware: runtime DTS `<0xNN ...>` cells are phandles, not GPIO bank numbers. Resolve the
`gpio@...` node to get the real `gpioN RK_PxY` reference.

## 3. Kernel DTS

1. Copy the baseline `rk3588-bh1002.dts` to `rk3588-<board>.dts`; update root model/compatible.
2. Change only evidence-backed nodes; leave unconfirmed nodes at baseline or `disabled`.
3. Add the dtb entry to `arch/arm64/boot/dts/rockchip/Makefile`.
4. Build (using the release `linux-7.3.6-bh1002.tar.xz` or upstream 7.3.6 + patch):
   ```bash
   make -C linux-7.3.6 O=$PWD/build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
        rockchip/rk3588-<board>.dtb
   ```
5. Back up the board's current dtb (`cp ...{,.bak}`); replace dtb only first. If it hangs,
   interrupt U-Boot (spam `\r` even with `bootdelay=0`), disable nodes with `fdt set`, or restore `.bak`.

## 4. U-Boot

1. Copy baseline files:
   - `u-boot-2026.07/configs/<board>-rk3588_defconfig` (update `DEFAULT_DEVICE_TREE`, `DEFAULT_FDT_FILE`, `LOCALVERSION`)
   - `u-boot-2026.07/dts/upstream/src/arm64/rockchip/rk3588-<board>.dts` (UART + eMMC + boot medium)
   - `u-boot-2026.07/arch/arm/dts/rk3588-<board>-u-boot.dtsi` if binman layout needs it
2. Verify console (stdout-path, uart2m0/m1 pinctrl, `DEBUG_UART_BASE`, baud) matches bootargs.
3. Build with `rkbin` BL31 + DDR blob matching the vendor loader (check, don't guess):
   `./u-boot-2026.07/build.sh /path/to/u-boot-2026.07 /path/to/rkbin`
4. Flash offsets per target partition table; verify Maskrom recovery path first.

## 5. rootfs / boot config

- `armbianEnv.txt`: `fdtfile=rockchip/rk3588-<board>.dtb`, `rootdev=UUID=<rootfs uuid>`, `extraargs`
- `/etc/fstab` matches UUID; standard Armbian `/boot/boot.scr`
- Users/hostname/first-login wizard/PanVK/vendor leftovers: see `armbian/README.md`
- Full disk image build/flash: see `armbian/README.md`

## 6. Verification order

1. Serial U-Boot prompt + kernel boot without panic
2. eMMC read/write, rootfs mount, 3 stable reboots
3. Thermal/cpufreq (`thermal_zone*/temp`)
4. Display (`/sys/class/drm/`, modetest/EDID, both outputs)
5. Ethernet (`end0`, 1 Gbps link, DHCP)
6. WiFi/BT scan/connect
7. USB2, USB3 rate (`lsusb -t`), Type-C flip
8. Audio, RTC, sensors, keys
9. Vulkan (`vulkaninfo --summary` shows panvk)
10. Record commands/outputs in `docs/STATUS.md` and notes

## 7. Rollback & recovery

| Situation | Action |
|---|---|
| DTB regression / hang | Interrupt U-Boot → restore `.bak` DTB or `fdt set` suspicious node disabled; Maskrom reflash |
| Bad U-Boot | Type-C Maskrom + `rkdeveloptool db MiniLoaderAll.bin`; flash backups at vendor LBA |
| Bad kernel/rootfs | Keep partition backups; reflash rootfs/full image |
| Risky power/lane changes | Change one subsystem at a time, keep last bootable dtb |

## 8. Common pitfalls

- Runtime DTS phandle mistaken for GPIO bank number
- uart2m0 vs uart2m1 pinctrl mismatch; `earlycon` must not include baud rate
- Ethernet phy-mode / tx_delay / reset GPIO polarity and delays / PHY address
- DP→HDMI bridge power/reset; DP lane mux vs USBDP
- USBDP lane mux + Type-C orientation (CC chip mainline driver support)
- combphy/PCIe/SATA mux, wrong reset GPIO bank can hang boot
- Missing `regulator-always-on` or wrong enable GPIO
- Do not unbind core controllers remotely during debug; prefer DTB + reboot

## 9. Deliverables

- [ ] `kernel-7.3/dts/rk3588-<board>.dts` (+ dtb, Makefile entry)
- [ ] `u-boot-2026.07/configs/<board>-rk3588_defconfig` + board dts/dtsi
- [ ] `docs/BOARD-DELTA-<board>.md` (filled with evidence)
- [ ] `docs/STATUS-<board>.md`
- [ ] Build/flash/rollback docs updated; no vendor blobs, large images, or personal data committed
