#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Pack an Android v1 boot image whose kernel area is uncompressed.

Xiaomi's SM8150 bootloader (raphael / Mi 9T Pro) expects the boot.img kernel
area to be

    b"UNCOMPRESSED_IMG" + raw arm64 Image[16:] + appended vendor DTB(s)

i.e. the 16-byte marker overwrites the Image's code0/code1 words and the
bootloader does the rest. This is what the stock MIUI V12.5.6.0.RFKCNXM image
carries; verify with `xxd -l 64` on /dev/block/by-name/boot.

Usage: android-raphael TEMPLATE IMAGE RAMDISK OUTPUT [EVIDENCE]

  TEMPLATE  stock boot.img, used for the header, page size and AVB salt
  IMAGE     the raw arm64 Image built by the kernel; its first 16 bytes are
            replaced by the marker, the rest is used as-is
  DTB       the board .dtb, appended after the Image. The bootloader passes
            its address in x0, so the kernel uses this tree (CONFIG_BUILTIN_DTB
            stays optional).
  RAMDISK   gzip newc initramfs

No device access. OUTPUT must not exist. Needs avbtool and unpack_bootimg.
"""
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile

MARKER = b"UNCOMPRESSED_IMG"
ARM64_MAGIC = b"ARM\x64"


def run(*args):
    return subprocess.check_output(list(map(str, args)))


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    if len(sys.argv) not in (5, 6):
        sys.exit(__doc__)
    template, image_path, ramdisk_path, output = map(Path, sys.argv[1:5])
    evidence = Path(sys.argv[5]) if len(sys.argv) == 6 else None
    assert not output.exists(), "refusing to replace an existing image"

    stock = template.read_bytes()
    assert stock[:8] == b"ANDROID!", "not an Android boot image"
    assert struct.unpack_from("<I", stock, 40)[0] == 1, "requires header v1"
    page = struct.unpack_from("<I", stock, 36)[0]
    assert page == 4096, "requires 4096-byte pages"
    assert struct.unpack_from("<I", stock, 24)[0] == 0, "second payload unsupported"
    assert struct.unpack_from("<I", stock, 1632)[0] == 0, "recovery DTBO unsupported"

    old_size = struct.unpack_from("<I", stock, 8)[0]
    stock_kernel = stock[page:page + old_size]
    assert stock_kernel[:len(MARKER)] == MARKER, (
        f"template kernel does not start with {MARKER!r}: "
        f"{stock_kernel[:16]!r}")

    image = image_path.read_bytes()
    # A stock arm64 Image carries "ARM\x64" at 0x38. Some vendor kernels add a
    # header word and put it at 0x40; accept either and remember the offset so
    # the marker still overwrites exactly the bytes the stock image overwrote.
    magic_off = [o for o in (56, 64) if image[o:o + 4] == ARM64_MAGIC]
    if not magic_off:
        raise SystemExit(f"{image_path}: no arm64 magic at 0x38/0x40")

    # Keep the vendor DTBs appended to the stock kernel area. The ABL hands
    # that tree to the kernel, and ARM64_FDT_HANDOFF only swaps in our
    # built-in tree when the arriving one says compatible "qcom,sm8150-cdp" /
    # model "RAPHAEL". Appending our own tree here would defeat the handoff.
    appended = b""
    pos = 0
    while True:
        hit = stock_kernel.find(b"\xd0\x0d\xfe\xed", pos)
        if hit < 0:
            break
        total = int.from_bytes(stock_kernel[hit + 4:hit + 8], "big")
        if 40 <= total <= len(stock_kernel) - hit:
            appended = stock_kernel[hit:]
            break
        pos = hit + 4
    if not appended:
        raise SystemExit(
            f"{template}: no vendor DTB after the kernel; the ABL needs one "
            "for the fdt-handoff match")

    # Keep the marker, drop the Image's first 16 bytes (the two instructions
    # the stock image also overwrote), keep the vendor DTBs.
    payload = MARKER + image[16:] + appended

    initrd = ramdisk_path.read_bytes()
    # Stock raphael ships an *uncompressed* newc cpio ramdisk; an initramfs we
    # build ourselves may be gzipped. Accept both, refuse anything else.
    if initrd[:6] not in (b"070701", b"070702"):
        import gzip
        try:
            unpacked = gzip.decompress(initrd)
        except OSError as exc:
            raise SystemExit(f"{ramdisk_path}: not a cpio or gzip cpio: {exc}")
        assert unpacked[:6] in (b"070701", b"070702"), (
            f"{ramdisk_path}: gzip stream does not hold a newc cpio")

    header = bytearray(stock[:page])
    struct.pack_into("<I", header, 8, len(payload))
    struct.pack_into("<I", header, 16, len(initrd))

    # v1 header: 32-byte SHA1 of (kernel, ramdisk, second, recovery_dtbo)
    ident = hashlib.sha1()
    for data in (payload, initrd, b"", b""):
        ident.update(data)
        ident.update(struct.pack("<I", len(data)))
    header[576:608] = ident.digest() + bytes(12)

    info = run("avbtool", "info_image", "--image", template).decode()
    assert re.search(r"^Algorithm:\s+NONE$", info, re.M), "signed template unsupported"
    salt = re.search(r"^\s*Salt:\s*([0-9a-f]+)\s*$", info, re.M).group(1)
    props = re.findall(r"^\s*Prop: (\S+) -> '(.*)'$", info, re.M)

    packed = bytes(header) + payload + bytes(-len(payload) % page)
    packed += initrd + bytes(-len(initrd) % page)
    assert len(packed) + 65536 < len(stock), "image exceeds boot partition"
    output.write_bytes(packed)

    run("avbtool", "add_hash_footer", "--image", output,
        "--partition_size", len(stock), "--partition_name", "boot",
        "--hash_algorithm", "sha256", "--algorithm", "NONE", "--salt", salt,
        *[a for key, value in props for a in ("--prop", f"{key}:{value}")])

    with tempfile.TemporaryDirectory(prefix="raphael-boot-") as tmp:
        named = Path(tmp) / "boot.img"
        named.symlink_to(output.resolve())
        verified = run("avbtool", "verify_image", "--image", named)
        unpacked = Path(tmp) / "unpacked"
        described = run("unpack_bootimg", "--boot_img", output, "--out", unpacked)
        assert (unpacked / "kernel").read_bytes() == payload
        assert (unpacked / "ramdisk").read_bytes() == initrd

    generated = output.read_bytes()
    assert len(generated) == len(stock)

    restored = bytearray(header)
    for start, end in ((8, 12), (16, 20), (576, 608)):
        restored[start:end] = stock[start:end]
    assert restored == stock[:page]

    record = dict(bytes=len(generated), sha256=sha(generated),
                  template_sha256=sha(stock), image_sha256=sha(image),
                  vendor_dtbs_sha256=sha(appended), ramdisk_sha256=sha(initrd),
                  kernel_area=dict(marker=MARKER.decode(),
                                   image_bytes=len(image) - 16,
                                   vendor_dtbs_bytes=len(appended),
                                   total=len(payload)),
                  header_version=1, page_size=page)
    if evidence:
        evidence.mkdir(parents=True, exist_ok=True)
        (evidence / "boot-verification.txt").write_bytes(verified)
        (evidence / "boot-header.txt").write_bytes(described)
        (evidence / "boot-format.json").write_text(
            json.dumps(record, indent=2) + "\n")
    print(json.dumps(record))


if __name__ == "__main__":
    main()
