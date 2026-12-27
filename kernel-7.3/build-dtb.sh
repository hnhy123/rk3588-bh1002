#!/bin/bash
# Build rk3588-bh1002.dtb for Linux 7.3.6 (mainline)
# Usage: ./build-dtb.sh /path/to/linux-7.3.6 [build-dir] [jobs]
set -e
SRC=${1:?usage: $0 <linux-7.3.6 source dir> [build-dir] [jobs]}
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${2:-$HERE/out}
JOBS=${3:-$(nproc)}
CROSS=${CROSS_COMPILE:-aarch64-linux-gnu-}

[ -f "$SRC/arch/arm64/boot/dts/rockchip/Makefile" ] || { echo "not a linux source tree: $SRC" >&2; exit 1; }
# install board dts into the kernel tree (and register in Makefile if missing)
cp -f "$HERE/dts/rk3588-bh1002.dts" "$SRC/arch/arm64/boot/dts/rockchip/rk3588-bh1002.dts"
grep -q "rk3588-bh1002.dtb" "$SRC/arch/arm64/boot/dts/rockchip/Makefile" || \
    echo "dtb-\$(CONFIG_ARCH_ROCKCHIP) += rk3588-bh1002.dtb" >> "$SRC/arch/arm64/boot/dts/rockchip/Makefile"

mkdir -p "$OUT"
make -C "$SRC" O="$OUT" ARCH=arm64 CROSS_COMPILE="$CROSS" rockchip/rk3588-bh1002.dtb -j"$JOBS"
cp -f "$OUT/arch/arm64/boot/dts/rockchip/rk3588-bh1002.dtb" "$HERE/dts/rk3588-bh1002.dtb"
echo "built: $HERE/dts/rk3588-bh1002.dtb"
sha256sum "$HERE/dts/rk3588-bh1002.dtb"
