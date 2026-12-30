#!/usr/bin/env python3
"""Append the Xiaomi locked-bootloader "Appender" block to an Android boot/recovery image.

Based on the bypass discovered by xaacnz and the Appender method popularized by
saurabh6377 for Redmi 5A (riva).  Adapted for Xiaomi Mi 5S (capricorn).

The block is a 4 KiB DER-looking blob:
    30 83 19 89 64 00 00 ... 00
placed at the exact end of the Android boot image as calculated from the boot
image header ("imagesize_actual").  Trailing bytes after imagesize_actual
(which can include AVB footers) are removed before appending the block.

Usage:
    python3 tools/make_appender.py input.img output.img
    python3 tools/make_appender.py --info input.img

Examples:
    # Inspect a boot/recovery image (shows imagesize_actual and whether the
    # Appender block is already present)
    python3 tools/make_appender.py --info work/boot.img

    # Patch a custom ROM's boot.img
    python3 tools/make_appender.py work/boot.img work/boot-appended.img

    # Patch a TWRP recovery image before flashing it to recovery
    python3 tools/make_appender.py twrp-3.7.0_9-0-capricorn.img work/twrp-appended.img

    # Patch the boot partition dumped from TWRP (Magisk-patched boot)
    adb shell 'dd if=/dev/block/bootdevice/by-name/boot of=/tmp/boot.img bs=4096; sync'
    adb pull /tmp/boot.img work/boot-current.img
    python3 tools/make_appender.py work/boot-current.img work/boot-appended.img
    adb push work/boot-appended.img /tmp/boot-appended.img
    adb shell 'dd if=/tmp/boot-appended.img of=/dev/block/bootdevice/by-name/boot bs=4096 conv=fsync; sync'
    adb reboot

    # Re-running on an already-patched image is idempotent (the old 4 KiB
    # block at imagesize_actual is replaced with an identical block)
    python3 tools/make_appender.py work/boot-appended.img work/boot-appended-2.img

For the full-ROM/TWRP workflow use tools/patch_boot_after_flash.sh, which
also backs up the current boot partition and verifies the readback.
"""
from __future__ import annotations

import struct
import sys

BOOT_MAGIC = b"ANDROID!"
APPENDER_PREFIX = b"\x30\x83\x19\x89\x64"
APPENDER_SIZE = 4096
APPENDER_BLOCK = APPENDER_PREFIX + b"\x00" * (APPENDER_SIZE - len(APPENDER_PREFIX))


def _align(value: int, page_size: int) -> int:
    return (value + page_size - 1) // page_size * page_size


def image_info(data: bytes) -> dict:
    """Parse a boot image header and return layout information."""
    if len(data) < 64 or data[:8] != BOOT_MAGIC:
        raise ValueError("not an Android boot image (missing ANDROID! magic)")

    (
        kernel_size,
        kernel_addr,
        ramdisk_size,
        ramdisk_addr,
        second_size,
        second_addr,
        tags_addr,
        page_size,
    ) = struct.unpack_from("<8I", data, 8)

    if page_size == 0 or (page_size & (page_size - 1)) != 0:
        raise ValueError(f"invalid page size in header: {page_size:#x}")
    if page_size < 2048 or page_size > 65536:
        raise ValueError(f"unreasonable page size in header: {page_size:#x}")

    header_version = struct.unpack_from("<I", data, 40)[0]

    kernel_actual = _align(kernel_size, page_size)
    ramdisk_actual = _align(ramdisk_size, page_size)
    second_actual = _align(second_size, page_size)

    recovery_dtbo_actual = 0
    dtb_actual = 0
    if header_version == 1:
        if len(data) < 1648:
            raise ValueError("truncated boot image header (v1)")
        recovery_dtbo_size = struct.unpack_from("<I", data, 1632)[0]
        recovery_dtbo_actual = _align(recovery_dtbo_size, page_size)
    elif header_version == 2:
        if len(data) < 1660:
            raise ValueError("truncated boot image header (v2)")
        recovery_dtbo_size = struct.unpack_from("<I", data, 1632)[0]
        dtb_size = struct.unpack_from("<I", data, 1648)[0]
        recovery_dtbo_actual = _align(recovery_dtbo_size, page_size)
        dtb_actual = _align(dtb_size, page_size)
    elif header_version != 0:
        raise ValueError(
            f"unsupported boot image header version {header_version} "
            "(supported: v0, v1, v2)"
        )

    # Header v0 is what Mi 5S / capricorn images use.  v1/v2 support is
    # provided for newer images, but only v0 has been tested with this aboot.
    imagesize = (
        page_size
        + kernel_actual
        + ramdisk_actual
        + second_actual
        + recovery_dtbo_actual
        + dtb_actual
    )

    return {
        "header_version": header_version,
        "page_size": page_size,
        "kernel_size": kernel_size,
        "ramdisk_size": ramdisk_size,
        "second_size": second_size,
        "imagesize": imagesize,
    }


def append_appender(data: bytes) -> tuple[bytes, int, int]:
    """Return (appended_image, imagesize_actual, trailing_bytes_dropped)."""
    info = image_info(data)
    imagesize = info["imagesize"]
    if imagesize > len(data):
        raise ValueError(
            f"header image size {imagesize:#x} is larger than file size {len(data):#x}"
        )
    trailing = len(data) - imagesize
    out = data[:imagesize] + APPENDER_BLOCK
    return out, imagesize, trailing


def has_appender_at_end(data: bytes) -> bool:
    try:
        info = image_info(data)
    except ValueError:
        return False
    imagesize = info["imagesize"]
    return (
        len(data) >= imagesize + APPENDER_SIZE
        and data[imagesize : imagesize + APPENDER_SIZE] == APPENDER_BLOCK
    )


def cmd_patch(src: str, dst: str) -> int:
    with open(src, "rb") as f:
        data = f.read()
    try:
        info = image_info(data)
        out, imagesize, trailing = append_appender(data)
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1

    if trailing:
        print(
            f"warning: trailing {trailing} bytes after imagesize_actual; "
            "they will be dropped",
            file=sys.stderr,
        )
    with open(dst, "wb") as f:
        f.write(out)
    print(
        f"{dst}: header_v{info['header_version']} "
        f"imagesize_actual={imagesize:#x}, total={len(out):#x}, "
        f"block@+{imagesize:#x}"
    )
    return 0


def cmd_info(path: str) -> int:
    with open(path, "rb") as f:
        data = f.read()
    try:
        info = image_info(data)
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    print(f"file:             {path}")
    print(f"file_size:        {len(data):#x} ({len(data)} bytes)")
    print(f"header_version:   {info['header_version']}")
    print(f"page_size:        {info['page_size']:#x}")
    print(f"kernel_size:      {info['kernel_size']}")
    print(f"ramdisk_size:     {info['ramdisk_size']}")
    print(f"second_size:      {info['second_size']}")
    print(f"imagesize_actual: {info['imagesize']:#x} ({info['imagesize']} bytes)")
    print(f"trailing_bytes:   {max(0, len(data) - info['imagesize'])}")
    print(f"appender_at_end:  {has_appender_at_end(data)}")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0
    if len(argv) == 3 and argv[1] == "--info":
        return cmd_info(argv[2])
    if len(argv) == 3:
        return cmd_patch(argv[1], argv[2])
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
