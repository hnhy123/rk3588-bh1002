#!/system/bin/sh
# ============================================================
# 在 Android 设备上运行（终端 App 或 adb shell），抓取 runtime 信息
# 输出：/sdcard/bh1002-runtime/
# 用法：把本脚本 push 到设备后 sh /data/local/tmp/capture-runtime.sh
#       或直接复制命令到设备终端逐条执行
# ============================================================
OUT=/sdcard/bh1002-runtime
mkdir -p $OUT 2>/dev/null

echo "[1/10] runtime fdt"
cat /sys/firmware/fdt > $OUT/runtime_fdt.dtb 2>/dev/null

echo "[2/10] /proc/device-tree tree"
tar -cf $OUT/device-tree.tar -C /proc/device-tree . 2>/dev/null || \
  cp -r /proc/device-tree $OUT/device-tree 2>/dev/null

echo "[3/10] cmdline / dmesg / config"
cat /proc/cmdline > $OUT/cmdline.txt 2>/dev/null
dmesg > $OUT/dmesg.txt 2>/dev/null
zcat /proc/config.gz > $OUT/kernel.config 2>/dev/null

echo "[4/10] EDID / DRM"
mkdir -p $OUT/drm
for f in /sys/class/drm/*/edid; do
  [ -f "$f" ] && cat "$f" > "$OUT/drm/$(echo $f | tr '/' '_').edid" 2>/dev/null
done
ls -l /sys/class/drm > $OUT/drm/list.txt 2>/dev/null

echo "[5/10] getprop"
getprop > $OUT/getprop.txt 2>/dev/null

echo "[6/10] sysfs classes"
for d in /sys/class/input /sys/class/backlight /sys/class/leds /sys/class/display /sys/class/thermal; do
  [ -d "$d" ] && ls -l $d > "$OUT/sysfs_$(basename $d).txt" 2>/dev/null
done
ls -l /sys/bus/i2c/devices > $OUT/i2c_devices.txt 2>/dev/null

echo "[7/10] vendor/hw blobs"
ls -lR /vendor/lib64/hw /vendor/etc/firmware /vendor/bin /vendor/etc/init \
  > $OUT/vendor_listing.txt 2>/dev/null
ls -lR /system/etc/firmware >> $OUT/vendor_listing.txt 2>/dev/null

echo "[8/10] firmware copies (可选，较大)"
# mkdir -p $OUT/firmware && cp -a /vendor/etc/firmware/. $OUT/firmware/ 2>/dev/null
cp -a /vendor/etc/firmware $OUT/vendor-firmware 2>/dev/null

echo "[9/10] partitions / mounts"
cat /proc/partitions > $OUT/partitions.txt 2>/dev/null
mount > $OUT/mounts.txt 2>/dev/null

echo "[10/10] done"
ls -la $OUT

# 打包方便 adb pull
tar -czf /sdcard/bh1002-runtime.tar.gz -C /sdcard bh1002-runtime 2>/dev/null
echo "打包: /sdcard/bh1002-runtime.tar.gz"
echo "PC 端拉取: adb pull /sdcard/bh1002-runtime.tar.gz"
echo "反编译 runtime fdt: dtc -I dtb -O dts runtime_fdt.dtb > runtime.dts"
