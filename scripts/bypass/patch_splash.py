#!/usr/bin/env python3
"""Patch a Xiaomi Mi 5S (capricorn) splash image for the locked-bootloader bypass.

The bypass needs splash_screen_mmc() to fail, so that aboot does not shut the
device down after the signature check is skipped.  Changing the first 8 bytes
of the splash image from "SPLASH!!" to "19890604" makes the splash parser fail
and lets aboot continue booting.

The Mi 5S splash partition is 32 MiB (33,554,432 bytes, 4096-byte sectors).
The splash.img found in fastboot ROMs is shorter (~155 KiB), so this tool pads
it with zeroes to the full partition size when asked.

Usage:
    ./patch_splash.py splash.img splash-patched-32m.bin --pad-to 33554432
    ./patch_splash.py --info splash-patched-32m.bin
"""
from __future__ import annotations

import sys

ORIGINAL_MAGIC = b"SPLASH!!"
PATCHED_MAGIC = b"19890604"
MI5S_SPLASH_PARTITION_SIZE = 33554432  # 32 MiB


def patch_splash(data: bytes, pad_to: int | None = None) -> bytes:
    if len(data) < 8:
        raise ValueError("splash image is too small")
    magic = data[:8]
    if magic not in (ORIGINAL_MAGIC, PATCHED_MAGIC):
        raise ValueError(
            f"unexpected splash magic {magic!r} (expected {ORIGINAL_MAGIC!r})"
        )
    if pad_to is not None:
        if len(data) > pad_to:
            raise ValueError(
                f"input is {len(data)} bytes, larger than --pad-to {pad_to}"
            )
        if len(data) < pad_to:
            data = data + b"\x00" * (pad_to - len(data))
    return PATCHED_MAGIC + data[8:]


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0

    if len(argv) == 3 and argv[1] == "--info":
        path = argv[2]
        with open(path, "rb") as f:
            data = f.read()
        magic = data[:8]
        print(f"file: {path}")
        print(f"size: {len(data)} bytes ({len(data):#x})")
        print(f"magic: {magic!r}")
        print(f"patched: {magic == PATCHED_MAGIC}")
        return 0

    args = argv[1:]
    pad_to = None
    if "--pad-to" in args:
        idx = args.index("--pad-to")
        if idx + 1 >= len(args):
            print("error: --pad-to requires a value", file=sys.stderr)
            return 2
        try:
            pad_to = int(args[idx + 1], 0)
        except ValueError:
            print("error: invalid --pad-to value", file=sys.stderr)
            return 2
        del args[idx : idx + 2]

    if len(args) != 2:
        print(__doc__, file=sys.stderr)
        return 2

    src, dst = args
    with open(src, "rb") as f:
        data = f.read()
    try:
        out = patch_splash(data, pad_to)
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    with open(dst, "wb") as f:
        f.write(out)
    print(
        f"{dst}: {len(out)} bytes ({len(out):#x}), magic={out[:8]!r}, "
        f"partition_size_ok={len(out) == MI5S_SPLASH_PARTITION_SIZE}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
