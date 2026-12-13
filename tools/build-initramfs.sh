#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
#
# Pack port/initramfs/ into a gzip newc cpio for the raphael boot image.
#
# Usage: tools/build-initramfs.sh OUTPUT
#
# The only binary is busybox (static aarch64, from Alpine's busybox-static);
# it is committed under initramfs/bin/. Needs cpio and gzip on the host.
set -eu

out=${1:?usage: build-initramfs.sh OUTPUT}
here=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
src="$here/initramfs"

[ -f "$src/bin/busybox" ] || { echo "build-initramfs: $src/bin/busybox missing" >&2; exit 1; }
[ -x "$src/init" ] || chmod 755 "$src/init"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root="$work/root"
mkdir -p "$root"
cp -a "$src/." "$root/"
chmod 755 "$root/init"
chmod 755 "$root/bin/busybox"
mkdir -p "$root"/{dev,proc,sys,run,tmp}

(cd "$root" && find . -print0 | LC_ALL=C sort -z |
	cpio --null -o -H newc --quiet --reproducible -R 0:0) |
	gzip -9 > "$out"

echo "build-initramfs: $out ($(stat -c %s "$out") bytes)"
