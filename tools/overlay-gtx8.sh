#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
#
# Install the mainline goodix_gtx8 driver (GT9886 / GT9896, Normandy and
# Yellowstone) into a kernel tree that predates it. linux-perpetua 7.3
# ships goodix.c, goodix_berlin and goodix_gt9896 but not gtx8, and the
# K20 Pro's touch panel is a GT9886.
#
# Usage: overlay-gtx8.sh LINUX_PERPETUA_DIR
# Idempotent: re-running only checks.
set -eu

ksrc=${1:?usage: overlay-gtx8.sh LINUX_PERPETUA_DIR}
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
dts="$here/../drivers/goodix_gtx8"
d="$ksrc/drivers/input/touchscreen"

[ -d "$d" ] || { echo "overlay-gtx8: $d missing (not a kernel tree?)" >&2; exit 1; }
[ -f "$dts/goodix_gtx8.c" ] || { echo "overlay-gtx8: $dts/goodix_gtx8.c missing" >&2; exit 1; }

cp -f "$dts/goodix_gtx8.c" "$dts/goodix_gtx8.h" "$d/"

if ! grep -q 'TOUCHSCREEN_GOODIX_GTX8' "$d/Kconfig"; then
	cat >> "$d/Kconfig" <<'EOF'

config TOUCHSCREEN_GOODIX_GTX8
	tristate "Goodix GTX8 touchscreen"
	depends on I2C
	select REGMAP_I2C
	help
	  Say Y here if you have a Goodix GTX8 IC connected to
	  your system via I2C. This driver supports Normandy and
	  Yellowstone ICs like the GT9886 and GT9896.
	  They are commonly found in mobile phones.
EOF
fi

if ! grep -q 'goodix_gtx8\.o' "$d/Makefile"; then
	printf 'obj-$(CONFIG_TOUCHSCREEN_GOODIX_GTX8)\t+= goodix_gtx8.o\n' >> "$d/Makefile"
fi

echo "overlay-gtx8: installed into $d"
