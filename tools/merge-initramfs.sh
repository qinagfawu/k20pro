#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Merge our init into the pmOS initramfs (which carries the firmware and
# modules the kernel needs) and repack it as zstd cpio.
#
# Usage: ./merge-initramfs.sh <pmos-ramdisk.zst> <our-init> <output.zst>
set -eu
src=${1:?pmos ramdisk}
ourinit=${2:?our init}
out=${3:?output}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/root"
zstd -d -c "$src" | (cd "$work/root" && cpio -idm --quiet)
echo "pmOS initramfs unpacked: $(find "$work/root" -type f | wc -l) files"

# Keep everything (firmware, modules, their busybox) and replace only /init.
if [ ! -d "$work/root/bin" ]; then
	echo "no /bin in the pmOS initramfs" >&2
	exit 1
fi
cp "$ourinit" "$work/root/init"
chmod 755 "$work/root/init"
echo "init replaced with ours"

(cd "$work/root" && find . -print0 | LC_ALL=C sort -z |
	cpio --null -o -H newc --quiet --reproducible -R 0:0) |
	zstd -19 --quiet -o "$out"
echo "wrote $out ($(stat -c %s "$out") bytes)"
