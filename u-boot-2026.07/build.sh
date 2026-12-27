#!/bin/bash
# Build mainline U-Boot 2026.07 for BH1002 (RK3588).
#
# Usage: ./build.sh <u-boot-v2026.07 source dir> [rkbin dir] [jobs]
#   <u-boot source> : checkout of upstream v2026.07 (commit ece349ade2973e220f524ce59e59711cc919263f)
#   [rkbin dir]     : dir containing rk3588_bl31_v1.48.elf and
#                     rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin
#                     (from armbian/rkbin; default: ./rkbin)
#
# The script installs configs/bh1002-rk3588_defconfig, the board dts and
# arch/arm/dts/rk3588-bh1002-u-boot.dtsi into the source tree, builds and
# copies results to ./out/.
set -e
SRC=${1:?usage: $0 <u-boot-v2026.07 source dir> [rkbin dir] [jobs]}
HERE=$(cd "$(dirname "$0")" && pwd)
RKBIN=${2:-$HERE/rkbin}
JOBS=${3:-$(nproc)}
CROSS=${CROSS_COMPILE:-aarch64-linux-gnu-}
DTC=${DTC:-/usr/bin/dtc}

BL31=$RKBIN/rk3588_bl31_v1.48.elf
TPL=$RKBIN/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin
[ -f "$BL31" ] && [ -f "$TPL" ] || { echo "missing rkbin blobs in $RKBIN" >&2; exit 1; }
[ -d "$SRC/configs" ] || { echo "not a u-boot source tree: $SRC" >&2; exit 1; }

cp -f "$HERE/configs/bh1002-rk3588_defconfig" "$SRC/configs/"
mkdir -p "$SRC/arch/arm/dts" "$SRC/dts/upstream/src/arm64/rockchip"
cp -f "$HERE/dts/rk3588-bh1002-u-boot.dtsi" "$SRC/arch/arm/dts/"
cp -f "$HERE/dts/rk3588-bh1002.dts" "$SRC/dts/upstream/src/arm64/rockchip/"

cd "$SRC"
make bh1002-rk3588_defconfig
make -j"$JOBS" \
    CROSS_COMPILE="$CROSS" \
    DTC="$DTC" \
    BL31="$BL31" \
    ROCKCHIP_TPL="$TPL"

mkdir -p "$HERE/out"
cp -f u-boot-rockchip.bin idbloader.img u-boot.itb "$HERE/out/"
sha256sum "$HERE/out/"*
