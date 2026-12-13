#!/usr/bin/env python3
"""Pack an Android header-v0 boot image with no external dependencies.

Ubuntu's mkbootimg package ships a script that imports the AOSP ``gki``
module, which the package does not install, so this replaces it. The header
layout is the classic 1632-byte one (magic, sizes, addresses, page size,
name, 512-byte cmdline, 32-byte id, 1024-byte extra cmdline).

    mkbootimg_v0.py --kernel K --ramdisk R --output OUT
                    [--cmdline C] [--page-size 4096]
                    [--kernel-offset 0x8000] [--ramdisk-offset 0x1000000]
                    [--tags-offset 0x100] [--second S]
"""
import argparse
import os
import struct
import sys

MAGIC = b"ANDROID!"
HEADER_SIZE = 1632


def pad(data, page):
    return data + b"\0" * (-len(data) % page)


def build(kernel, ramdisk, cmdline, page, koff, roff, toff, second=b""):
    header = bytearray(HEADER_SIZE)
    header[0:8] = MAGIC
    struct.pack_into("<I", header, 8, len(kernel))
    struct.pack_into("<I", header, 12, koff)
    struct.pack_into("<I", header, 16, len(ramdisk))
    struct.pack_into("<I", header, 20, roff)
    struct.pack_into("<I", header, 24, len(second))
    struct.pack_into("<I", header, 28, 0x0F000000 if second else 0)
    struct.pack_into("<I", header, 32, toff)
    struct.pack_into("<I", header, 36, page)
    # v0: these two are header_version (unused) and os_version
    struct.pack_into("<I", header, 40, 0)
    struct.pack_into("<I", header, 44, 0)
    name = b""
    header[48:48 + len(name)] = name
    raw_cmd = cmdline.encode()
    assert len(raw_cmd) < 512, "cmdline longer than the 512-byte field"
    header[64:64 + len(raw_cmd)] = raw_cmd
    # id[8] * 4 stays zero; extra_cmdline stays zero.

    out = bytearray()
    out += pad(bytes(header), page)
    out += pad(kernel, page)
    out += pad(ramdisk, page)
    if second:
        out += pad(second, page)
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--kernel", required=True)
    ap.add_argument("--ramdisk", required=True)
    ap.add_argument("--second", default=None)
    ap.add_argument("--output", required=True)
    ap.add_argument("--cmdline", default="")
    ap.add_argument("--page-size", type=lambda s: int(s, 0), default=4096)
    ap.add_argument("--kernel-offset", type=lambda s: int(s, 0), default=0x8000)
    ap.add_argument("--ramdisk-offset", type=lambda s: int(s, 0), default=0x1000000)
    ap.add_argument("--tags-offset", type=lambda s: int(s, 0), default=0x100)
    args = ap.parse_args()

    kernel = open(args.kernel, "rb").read()
    ramdisk = open(args.ramdisk, "rb").read()
    second = open(args.second, "rb").read() if args.second else b""
    image = build(kernel, ramdisk, args.cmdline, args.page_size,
                  args.kernel_offset, args.ramdisk_offset, args.tags_offset,
                  second)
    if os.path.exists(args.output):
        raise SystemExit(f"{args.output}: exists")
    with open(args.output, "wb") as f:
        f.write(image)
    print(f"{args.output}: {len(image)} bytes "
          f"(kernel {len(kernel)}, ramdisk {len(ramdisk)}, "
          f"second {len(second)}, page {args.page_size})")


if __name__ == "__main__":
    main()
