#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
#
# Build the linux-perpetua kernel for the Xiaomi Redmi K20 Pro / Mi 9T Pro
# (raphael, SM8150) and, when the device's stock boot.img is available, pack a
# flashable boot.img with the tree's own devices/boot/android-v2 tool.
#
# Usage:
#   ./build-local.sh [LINUX_PERPETUA_DIR] [BOOT_IMG] [OUT_DIR]
#
#   ./build-local.sh ~/linux-perpetua
#   ./build-local.sh ~/linux-perpetua ~/raphael/stock-boot.img ~/raphael/out
#
# Like .github/workflows/build-raphael.yml, the script copies this port's
# device files into the checkout, so a fresh clone is enough:
#
#   git clone --depth 1 -b perpetua/v7.3 \
#       https://github.com/denialwm/linux-perpetua ~/linux-perpetua
#   ./build-local.sh ~/linux-perpetua stock-boot.img out
#
# Environment:
#   LINUX_PERPETUA_DIR  kernel checkout          (default: ./linux-perpetua)
#   BOOT_IMG            stock boot.img template  (default: none: kernel only)
#   OUT_DIR             output directory         (default: ./out)
#   DEVICE              device codename          (default: raphael)
#   RAMDISK             initramfs to embed instead of the template's ramdisk
#   JOBS                parallel make jobs       (default: nproc)
#   OBJDIR              kernel object directory  (default: $OUT_DIR/obj)
#   NO_OVERLAY=1        do not copy this port's files into the checkout
#
# Output:
#   $OUT_DIR/artifacts/Image            kernel with the device tree built in
#   $OUT_DIR/artifacts/<device>.dtb     the device tree, for inspection
#   $OUT_DIR/artifacts/kernel.config    merged .config
#   $OUT_DIR/artifacts/System.map
#   $OUT_DIR/boot.img                   only when BOOT_IMG is given
#   $OUT_DIR/config.log build.log pack.log
#   $OUT_DIR/evidence/                  android-v2 verification records
#   $OUT_DIR/sha256sums.txt
set -euo pipefail

say()  { printf '\n== %s\n' "$*"; }
warn() { printf 'build-local: warning: %s\n' "$*" >&2; }
die()  { printf 'build-local: error: %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "missing tool '$1' ($2)"; }

usage() {
	cat <<'EOF'
usage: ./build-local.sh [LINUX_PERPETUA_DIR] [BOOT_IMG] [OUT_DIR]

  LINUX_PERPETUA_DIR  linux-perpetua checkout (default: ./linux-perpetua)
  BOOT_IMG            stock boot.img; when given, boot.img is packed too
  OUT_DIR             output directory (default: ./out)

environment: DEVICE=raphael RAMDISK= JOBS= OBJDIR= NO_OVERLAY=1
EOF
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEVICE="${DEVICE:-raphael}"

case "${1-}" in
	-h|--help) usage; exit 0 ;;
esac
[ "$#" -le 3 ] || { usage >&2; exit 2; }

LINUX_PERPETUA_DIR="${LINUX_PERPETUA_DIR:-}"
BOOT_IMG="${BOOT_IMG:-}"
OUT_DIR="${OUT_DIR:-}"
if [ "$#" -ge 1 ]; then LINUX_PERPETUA_DIR="$1"; fi
if [ "$#" -ge 2 ]; then BOOT_IMG="$2"; fi
if [ "$#" -ge 3 ]; then OUT_DIR="$3"; fi

if [ -z "$LINUX_PERPETUA_DIR" ]; then
	if [ -f "$PWD/devices/config" ]; then
		LINUX_PERPETUA_DIR="$PWD"
	elif [ -d "$PWD/linux-perpetua" ]; then
		LINUX_PERPETUA_DIR="$PWD/linux-perpetua"
	else
		die "no linux-perpetua checkout; usage: $0 LINUX_PERPETUA_DIR [BOOT_IMG] [OUT_DIR]"
	fi
fi
[ -d "$LINUX_PERPETUA_DIR" ] || die "$LINUX_PERPETUA_DIR: not a directory"
KSRC="$(cd -- "$LINUX_PERPETUA_DIR" && pwd)"
[ -f "$KSRC/devices/config" ] || die "$KSRC does not look like linux-perpetua (devices/config is missing)"

OUT_DIR="${OUT_DIR:-$PWD/out}"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd -- "$OUT_DIR" && pwd)"
OBJDIR="${OBJDIR:-$OUT_DIR/obj}"
mkdir -p "$OBJDIR"
OBJDIR="$(cd -- "$OBJDIR" && pwd)"
JOBS="${JOBS:-$( (nproc 2>/dev/null || echo 4) )}"

say "raphael build"
printf '    kernel: %s\n    device: %s\n    objdir: %s\n    output: %s\n' \
	"$KSRC" "$DEVICE" "$OBJDIR" "$OUT_DIR"

# --- overlay ---------------------------------------------------------------
# Same files the GitHub Actions workflow copies: the device entry, its
# configuration fragments, the device tree and the DTS Makefile line.
overlay() {
	[ -f "$SCRIPT_DIR/devices/$DEVICE/device" ] ||
		die "$SCRIPT_DIR/devices/$DEVICE/device: missing (run this script from the port tree)"

	say "overlay: $SCRIPT_DIR -> $KSRC"
	mkdir -p "$KSRC/devices/$DEVICE" "$KSRC/arch/arm64/configs" \
		"$KSRC/arch/arm64/boot/dts/qcom"
	cp -f "$SCRIPT_DIR/devices/$DEVICE/device" "$SCRIPT_DIR/devices/$DEVICE/kernel.config" \
		"$KSRC/devices/$DEVICE/"
	cp -f "$SCRIPT_DIR/arch/arm64/configs/sm8150.config" "$KSRC/arch/arm64/configs/"
	cp -f "$SCRIPT_DIR"/arch/arm64/boot/dts/qcom/sm8150-xiaomi-raphael.dts* \
		"$KSRC/arch/arm64/boot/dts/qcom/"
	# The tree's pm8150*.dtsi lack charger/fuel-gauge/RTC/SDAM nodes; the
	# copies here are newer supersets.
	cp -f "$SCRIPT_DIR/arch/arm64/boot/dts/qcom/pm8150.dtsi" \
		"$SCRIPT_DIR/arch/arm64/boot/dts/qcom/pm8150b.dtsi" \
		"$SCRIPT_DIR/arch/arm64/boot/dts/qcom/pm8150l.dtsi" \
		"$KSRC/arch/arm64/boot/dts/qcom/"
	# The raphael packer: header v1 with an UNCOMPRESSED_IMG kernel area.
	mkdir -p "$KSRC/devices/boot"
	cp -f "$SCRIPT_DIR/tools/android-raphael.py" "$KSRC/devices/boot/"

	# linux-perpetua 7.3 lacks the GTX8 touch driver the GT9886 needs.
	sh "$SCRIPT_DIR/tools/overlay-gtx8.sh" "$KSRC"

	# Register the DTB, or CONFIG_BUILTIN_DTB_NAME has nothing to embed.
	local additions="$SCRIPT_DIR/arch/arm64/boot/dts/qcom/Makefile.additions"
	local makefile="$KSRC/arch/arm64/boot/dts/qcom/Makefile"
	local line
	[ -f "$additions" ] || return 0
	line="$(grep -E 'sm8150-xiaomi-raphael\.dtb' "$additions" | tail -n1 |
		sed 's/^[[:space:]]*//')"
	[ -n "$line" ] || return 0
	if grep -qF "$line" "$makefile"; then
		return 0
	fi
	if grep -q 'sm8150-mtp\.dtb' "$makefile"; then
		sed -i "\|sm8150-mtp\.dtb|a $line" "$makefile"
	else
		printf '%s\n' "$line" >> "$makefile"
	fi
	grep -n 'sm8150-xiaomi-raphael' "$makefile" | sed 's/^/    /'
}
if [ "${NO_OVERLAY:-0}" = 1 ]; then
	say "overlay skipped (NO_OVERLAY=1)"
elif [ "$SCRIPT_DIR" = "$KSRC" ]; then
	say "overlay skipped: the script already lives in the kernel tree"
else
	overlay
fi

# --- stock boot.img probe --------------------------------------------------
# Reads the fields devices/boot/android-v2 keeps: page size, header version,
# kernel/ramdisk/DTB sizes, AVB footer and the kernel compression format.
probe() {
	python3 - "$1" <<'PY'
import struct, sys

path = sys.argv[1]
data = open(path, 'rb').read()
if len(data) < 4096:
    sys.exit(f'{path}: only {len(data)} bytes, shorter than a boot image page')
if data[:8] != b'ANDROID!':
    sys.exit(f'{path}: no ANDROID! magic; not an Android boot image')

page = struct.unpack_from('<I', data, 36)[0]
header_version = struct.unpack_from('<I', data, 40)[0]
kernel_size = struct.unpack_from('<I', data, 8)[0]
ramdisk_size = struct.unpack_from('<I', data, 16)[0]
dtb_size = struct.unpack_from('<I', data, 1648)[0] if header_version >= 2 and len(data) >= 1652 else 0
avb = 'yes' if data[-64:-60] == b'AVBf' else 'no'

if page < 512 or page > 65536 or len(data) < page + kernel_size:
    sys.exit(f'{path}: truncated or unsupported page size {page}')
kernel = data[page:page + kernel_size]
if kernel[:16] == b'UNCOMPRESSED_IMG':
    fmt = 'raw-marker'
elif kernel[:4] == b'\x04\x22\x4d\x18':
    fmt = 'lz4'
elif kernel[:2] == b'\x1f\x8b':
    fmt = 'gzip'
elif kernel[0x38:0x3c] == b'ARM\x64':
    fmt = 'raw-image'
else:
    fmt = 'unknown'

ramdisk_offset = page + ((kernel_size + page - 1) // page) * page
print(f'bytes={len(data)}')
print(f'pagesize={page}')
print(f'header_version={header_version}')
print(f'kernel_size={kernel_size}')
print(f'ramdisk_offset={ramdisk_offset}')
print(f'ramdisk_size={ramdisk_size}')
print(f'dtb_size={dtb_size}')
print(f'avb_footer={avb}')
print(f'kernel_format={fmt}')
PY
}

TEMPLATE_PROBE=""
template_probe() {
	if [ -z "$TEMPLATE_PROBE" ]; then
		TEMPLATE_PROBE="$(probe "$1")" ||
			die "$1: cannot read it as an Android boot image (message above)"
	fi
	printf '%s\n' "$TEMPLATE_PROBE"
}
tfield() { template_probe "$1" | sed -n "s/^$2=//p"; }

check_template() {
	local template="$1" hv page avb dtb

	say "stock boot.img: $template"
	template_probe "$template" | sed 's/^/    /'

	hv="$(tfield "$template" header_version)"
	[ "$hv" = 1 ] || die "template header version is $hv; raphael needs header v1 (devices/boot/android-raphael.py)"

	page="$(tfield "$template" pagesize)"
	[ "$page" = 4096 ] || die "template page size is $page; android-raphael.py handles 4096"

	[ "$(tfield "$template" kernel_format)" = raw-marker ] ||
		die "template kernel area is not UNCOMPRESSED_IMG + raw Image; android-raphael.py expects the Xiaomi layout (see port/NOTES.md)"

	avb="$(tfield "$template" avb_footer)"
	[ "$avb" = yes ] || die "template has no AVB footer; android-raphael.py keeps the template's AVB properties and needs one"

	if [ -z "${RAMDISK:-}" ]; then
		[ "$(tfield "$template" ramdisk_size)" -gt 0 ] ||
			die "template carries no ramdisk; pass RAMDISK=<initramfs.cpio.gz>"
	fi
}

extract_ramdisk() {
	local template="$1" dest="$2"
	python3 - "$template" "$dest" "$(tfield "$template" ramdisk_offset)" \
		"$(tfield "$template" ramdisk_size)" <<'PY'
import sys

src, dst, offset, size = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
with open(src, 'rb') as f:
    f.seek(offset)
    data = f.read(size)
with open(dst, 'wb') as f:
    f.write(data)
print(f'{dst}: {len(data)} bytes')
PY
}

# CHECK: devices/README documents the configuration step as
#   ARCH=arm64 LLVM=1 devices/config DEVICE OBJDIR
# i.e. the tree's own shell script, not a make target. It must run from the
# top of the source tree; OBJDIR may be absolute.
say "configuration"
set +e
( cd "$KSRC" && ARCH=arm64 LLVM=1 sh ./devices/config "$DEVICE" "$OBJDIR" ) 2>&1 |
	tee "$OUT_DIR/config.log"
CONFIG_RC="${PIPESTATUS[0]}"
set -e
if [ "$CONFIG_RC" -ne 0 ]; then
	sed 's/^/    /' "$OUT_DIR/config.log" >&2
	die "devices/config failed (see $OUT_DIR/config.log). The tree rejects any fragment value Kconfig drops; fix the fragment or the Kconfig dependency."
fi
[ -f "$OBJDIR/.config" ] || die "devices/config produced no $OBJDIR/.config"

DTB_NAME="$(sed -n 's/^CONFIG_BUILTIN_DTB_NAME="\(.*\)"$/\1/p' "$OBJDIR/.config" | tail -n1)"
[ -n "$DTB_NAME" ] || die "CONFIG_BUILTIN_DTB_NAME is not set in the merged .config; the device tree would not be built in"
say "built-in device tree: $DTB_NAME"
if ! grep -q '^CONFIG_BUILTIN_DTB=y' "$OBJDIR/.config"; then
	warn "CONFIG_BUILTIN_DTB is not y: Image will not carry the device tree."
	warn "android-raphael.py appends the DTB separately, so the bootloader tree is still ours."
fi

# --- build -----------------------------------------------------------------
say "build: Image.gz dtbs (JOBS=$JOBS)"
if ! ( cd "$KSRC" && make -j"$JOBS" ARCH=arm64 LLVM=1 O="$OBJDIR" CC="${CC:-clang}" Image.gz dtbs ) 2>&1 |
	tee "$OUT_DIR/build.log"; then
	die "make failed (see $OUT_DIR/build.log); the first build of a new device tree normally needs DTS fixes"
fi

IMAGE="$OBJDIR/arch/arm64/boot/Image"
IMAGE_GZ="$OBJDIR/arch/arm64/boot/Image.gz"
DTB="$OBJDIR/arch/arm64/boot/dts/$DTB_NAME.dtb"
[ -f "$IMAGE_GZ" ] || die "no $IMAGE_GZ after the build"
if [ ! -f "$DTB" ]; then
	die "no $DTB: is the DTB registered in arch/arm64/boot/dts/qcom/Makefile? (Makefile.additions)"
fi

# --- artifacts -------------------------------------------------------------
say "artifacts -> $OUT_DIR/artifacts"
mkdir -p "$OUT_DIR/artifacts"
[ -f "$IMAGE" ] && cp -f "$IMAGE" "$OUT_DIR/artifacts/Image"
cp -f "$IMAGE_GZ" "$OUT_DIR/artifacts/Image.gz"
cp -f "$DTB" "$OUT_DIR/artifacts/$DEVICE.dtb"
cp -f "$OBJDIR/.config" "$OUT_DIR/artifacts/kernel.config"
cp -f "$OBJDIR/devices-config.log" "$OUT_DIR/artifacts/devices-config.log" 2>/dev/null || true
if [ -f "$OBJDIR/System.map" ]; then
	cp -f "$OBJDIR/System.map" "$OUT_DIR/artifacts/System.map"
fi

# --- pack ------------------------------------------------------------------
# The image that boots is a header-v0 mkbootimg image whose kernel area is
# gzip(Image) followed by the board DTB; that is exactly what the pmOS
# raphael image carries. No stock template and no AVB footer are involved.
if [ -z "${RAMDISK:-}" ] && [ -f "$OUT_DIR/initramfs.cpio.gz" ]; then
	RAMDISK="$OUT_DIR/initramfs.cpio.gz"
fi
if [ -z "${RAMDISK:-}" ] && [ -f "$SCRIPT_DIR/initramfs/init" ]; then
	say "ramdisk: building the rescue initramfs"
	sh "$SCRIPT_DIR/tools/build-initramfs.sh" "$OUT_DIR/initramfs.cpio.gz"
	RAMDISK="$OUT_DIR/initramfs.cpio.gz"
fi

if [ -n "${RAMDISK:-}" ]; then
	[ -f "$RAMDISK" ] || die "$RAMDISK: missing"
	need mkbootimg "the boot image is built with mkbootimg"
	need unpack_bootimg "the result is verified with unpack_bootimg"

	say "packing boot.img (header v0, kernel area = Image.gz + DTB)"
	cat "$IMAGE_GZ" "$DTB" > "$OUT_DIR/kernel-with-dtb"
	rm -f "$OUT_DIR/boot.img"
	# console=tty0 as well, so the framebuffer shows the kernel log: without
	# it everything goes to the hardware UART and a hung boot looks like a
	# blank screen.
	python3 "$SCRIPT_DIR/tools/mkbootimg_v0.py" \
		--kernel "$OUT_DIR/kernel-with-dtb" \
		--ramdisk "$RAMDISK" \
		--kernel-offset 0x8000 \
		--ramdisk-offset 0x1000000 \
		--tags-offset 0x100 \
		--page-size 4096 \
		--cmdline "console=ttyMSM0,115200 earlycon=msm_geni_serial,0xa90000 console=tty0" \
		--output "$OUT_DIR/boot.img" 2>&1 | tee "$OUT_DIR/pack.log"
	unpack_bootimg --boot_img "$OUT_DIR/boot.img" --out "$OUT_DIR/packed" >/dev/null
	ls -l "$OUT_DIR/packed" | sed 's/^/    /'
else
	warn "no RAMDISK given and none built: artifacts only (boot.img needs one)"
fi

# --- checksums / summary ---------------------------------------------------
(
	cd "$OUT_DIR"
	{
		find artifacts -maxdepth 1 -type f -print
		[ -f boot.img ] && printf 'boot.img\n'
		[ -f pack.log ] && printf 'pack.log\n'
	} | sort | xargs -r sha256sum > sha256sums.txt
)
say "done"
find "$OUT_DIR" -maxdepth 2 -type f \( -path '*/artifacts/*' -o -name 'boot.img' \) \
	-printf '    %p (%s bytes)\n' | sort

cat <<EOF

Next:
  fastboot erase dtbo                  # the ABL overlay would override our tree
  fastboot boot $OUT_DIR/boot.img      # try without writing a partition
  fastboot flash boot $OUT_DIR/boot.img
  fastboot flash dtbo <backup/dtbo.img> && fastboot reboot   # back to MIUI
EOF
