#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Build raphael on the server, without depending on how the caller quotes.
#
# Usage: ./run-build.sh [logfile]
#   LINUX_PERPETUA_DIR / OUT_DIR / JOBS are read from the environment.
set -eu
cd "$(dirname "$0")"

: "${LINUX_PERPETUA_DIR:=linux-perpetua}"
: "${OUT_DIR:=out}"
: "${JOBS:=20}"
export LINUX_PERPETUA_DIR OUT_DIR JOBS

log=${1:-build.log}
echo "building: LP=$LINUX_PERPETUA_DIR OUT=$OUT_DIR JOBS=$JOBS" | tee "$log"
if JOBS="$JOBS" bash ./build-local.sh "$LINUX_PERPETUA_DIR" "" "$OUT_DIR" >> "$log" 2>&1; then
	echo "BUILD_OK" | tee -a "$log"
else
	rc=$?
	echo "BUILD_FAIL rc=$rc" | tee -a "$log"
fi
tail -25 "$log"
