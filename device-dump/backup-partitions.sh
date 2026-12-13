#!/system/bin/sh
# Dump the partitions a raphael (K20 Pro) port must be able to restore.
# Run as root on the device; output goes to /sdcard/raphael-backup/.
set -e
OUT=/sdcard/raphael-backup
mkdir -p "$OUT"
for p in boot dtbo vbmeta persist modem xbl aop abl; do
    dev="/dev/block/by-name/$p"
    [ -e "$dev" ] || { echo "skip $p (no partition)"; continue; }
    size=$(blockdev --getsize64 "$dev" 2>/dev/null || echo 0)
    echo "$p size=$size"
    dd if="$dev" of="$OUT/$p.img" bs=1M 2>/dev/null
    sha256sum "$OUT/$p.img" 2>/dev/null || md5sum "$OUT/$p.img" 2>/dev/null
done
echo "--- done ---"
ls -l "$OUT"
