#!/system/bin/sh
# ============================================================
# 无 adb 也能用：在设备终端 App（uid u0_aXX 普通用户）里运行
# 作用：先探测权限，再尝试导出 runtime device-tree 等
# 输出目录：/sdcard/Download/bh1002-runtime/  （可用文件管理器/终端拷出）
# 用法：把本脚本内容贴进终端逐段执行，或
#       sh /sdcard/Download/capture-on-device.sh
# ============================================================
OUT=/sdcard/Download/bh1002-runtime
mkdir -p "$OUT" 2>/dev/null

echo "=== 0. 身份/系统 ==="
id
uname -a
getprop ro.product.device
getprop ro.soc.model
getprop ro.board.platform
getprop ro.build.version.release

echo "=== 1. 探测 device-tree 权限 ==="
ls -ld /proc/device-tree /sys/firmware/devicetree/base /sys/firmware/fdt 2>&1
ls /proc/device-tree 2>&1 | head -5
echo "model: $(cat /proc/device-tree/model 2>&1)"

echo "=== 2. 尝试导出 runtime dt ==="
# 2a. /proc/device-tree 打包
if [ -d /proc/device-tree ]; then
  tar -cf "$OUT/device-tree.tar" -C /proc/device-tree . 2>"$OUT/err_tar.txt" \
    && echo "OK device-tree.tar $(ls -l $OUT/device-tree.tar)" \
    || echo "FAIL tar（看 err_tar.txt；可能是 SELinux）"
fi
# 2b. /sys/firmware/fdt 原始二进制
cat /sys/firmware/fdt > "$OUT/runtime_fdt.dtb" 2>"$OUT/err_fdt.txt" \
  && [ -s "$OUT/runtime_fdt.dtb" ] && echo "OK runtime_fdt.dtb $(ls -l $OUT/runtime_fdt.dtb)" \
  || echo "FAIL /sys/firmware/fdt（通常 0400 root，普通 App 读不到）"

echo "=== 3. 其它可读信息 ==="
cat /proc/cmdline > "$OUT/cmdline.txt" 2>&1
dmesg > "$OUT/dmesg.txt" 2>"$OUT/err_dmesg.txt" && echo "OK dmesg" || echo "FAIL dmesg"
zcat /proc/config.gz > "$OUT/kernel.config" 2>"$OUT/err_config.txt" \
  && echo "OK kernel.config" || echo "FAIL /proc/config.gz"

getprop > "$OUT/getprop.txt" 2>/dev/null
cat /proc/cpuinfo > "$OUT/cpuinfo.txt" 2>/dev/null

# DRM / EDID（显示节点）
ls -l /sys/class/drm > "$OUT/drm_list.txt" 2>&1
for f in /sys/class/drm/*/edid; do
  [ -r "$f" ] && cat "$f" > "$OUT/$(basename $(dirname $f))_edid.bin" 2>/dev/null
done

# i2c / input / backlight / leds
ls -l /sys/bus/i2c/devices > "$OUT/i2c_devices.txt" 2>&1
for d in /sys/class/input /sys/class/backlight /sys/class/leds /sys/class/thermal; do
  [ -d "$d" ] && ls -l "$d" > "$OUT/sysfs_$(basename $d).txt" 2>&1
done
for i in /sys/bus/i2c/devices/*/name; do
  [ -r "$i" ] && echo "$(dirname $i): $(cat $i 2>/dev/null)" >> "$OUT/i2c_names.txt"
done 2>/dev/null

echo "=== 4. vendor 目录列表（可能被 SELinux 限制）==="
ls -lR /vendor/lib64/hw /vendor/etc/firmware /vendor/bin /vendor/etc/init \
  > "$OUT/vendor_listing.txt" 2>"$OUT/err_vendor.txt"

echo "=== 5. 打包结果 ==="
ls -la "$OUT"
tar -czf /sdcard/Download/bh1002-runtime.tar.gz -C /sdcard/Download bh1002-runtime 2>/dev/null
echo "打包: /sdcard/Download/bh1002-runtime.tar.gz"
