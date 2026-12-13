#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
#
# One-shot environment for building the raphael kernel on an Ubuntu box.
# Tested against Ubuntu 24.04. Safe to re-run: everything is idempotent.
#
# Usage:
#   ./tools/server-setup.sh            # install deps, clone, build once
#   ./tools/server-setup.sh --no-build # environment only
#
# Environment:
#   LP=$HOME/linux-perpetua    kernel tree location
#   OUT=$HOME/raphael-out      build output
#   JOBS=$(nproc)              parallel make
#
# Afterwards, everyday iterations are just:
#   ./build-local.sh "$LP" "" "$OUT"      # incremental, tens of seconds
set -eu

build=1
[ "${1-}" = "--no-build" ] && build=0

LP=${LP:-$HOME/linux-perpetua}
OUT=${OUT:-$HOME/raphael-out}
JOBS=${JOBS:-$(nproc)}
here=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

say() { printf '\n== %s\n' "$*"; }

say "dependencies (Ubuntu 24.04)"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
	clang lld llvm device-tree-compiler python3 bc bison flex \
	libssl-dev libelf-dev dwarves cpio ccache git mkbootimg \
	rsync

say "ccache"
export CCACHE_DIR=${CCACHE_DIR:-$HOME/.ccache}
ccache --max-size=20G >/dev/null
ccache --zero-stats >/dev/null || true

say "kernel tree: $LP"
if [ -d "$LP/.git" ]; then
	echo "already cloned, fetching $LP"
	git -C "$LP" fetch --depth 1 origin perpetua/v7.3
	git -C "$LP" reset --hard FETCH_HEAD
else
	git clone --depth 1 -b perpetua/v7.3 \
		https://github.com/denialwm/linux-perpetua "$LP"
fi
echo "at $(git -C "$LP" rev-parse --short HEAD)"

# The same overlay build-local.sh applies; done here so --no-build still
# leaves a tree that is ready to build.
say "overlay raphael device files"
install -d "$LP/devices/raphael" "$LP/arch/arm64/configs" "$LP/arch/arm64/boot/dts/qcom"
cp -f "$here/devices/raphael/device" "$here/devices/raphael/kernel.config" "$LP/devices/raphael/"
cp -f "$here/arch/arm64/configs/sm8150.config" "$LP/arch/arm64/configs/"
cp -f "$here"/arch/arm64/boot/dts/qcom/sm8150-xiaomi-raphael.dts "$LP/arch/arm64/boot/dts/qcom/"
cp -f "$here"/arch/arm64/boot/dts/qcom/pm8150.dtsi \
	"$here"/arch/arm64/boot/dts/qcom/pm8150b.dtsi \
	"$here"/arch/arm64/boot/dts/qcom/pm8150l.dtsi \
	"$LP/arch/arm64/boot/dts/qcom/"

MAKE="$LP/arch/arm64/boot/dts/qcom/Makefile"
LINE='dtb-$(CONFIG_ARCH_QCOM) += sm8150-xiaomi-raphael.dtb'
if ! grep -qF "$LINE" "$MAKE"; then
	if grep -q 'sm8150-mtp\.dtb' "$MAKE"; then
		sed -i "\|sm8150-mtp\.dtb|a $LINE" "$MAKE"
	else
		printf '%s\n' "$LINE" >> "$MAKE"
	fi
fi
grep -n 'sm8150-xiaomi-raphael' "$MAKE"

# linux-perpetua 7.3 predates the GTX8 touch driver the GT9886 needs.
sh "$here/tools/overlay-gtx8.sh" "$LP"

if [ "$build" = 0 ]; then
	say "environment ready (no build requested)"
	exit 0
fi

say "first build: Image.gz + dtbs, $JOBS jobs"
mkdir -p "$OUT"
OBJDIR=${OBJDIR:-$OUT/obj}
mkdir -p "$OBJDIR"
(
	cd "$LP"
	ARCH=arm64 LLVM=1 sh ./devices/config raphael "$OBJDIR"
	make -j"$JOBS" ARCH=arm64 LLVM=1 O="$OBJDIR" CC="ccache clang" Image.gz dtbs
)

ls -l "$OBJDIR/arch/arm64/boot/Image.gz"
say "done. next iterations: ./build-local.sh $LP \"\" $OUT"
ccache --show-stats | sed -n '1,12p'
