#!/usr/bin/env python3
"""Prepare the vulnerable Mi 5S (capricorn) aboot partition image.

Takes emmc_appsboot.mbn from the MIUI V8.0.10.0.MAGCNDH fastboot ROM and pads
it with zeroes to the 2 MiB aboot partition size.  Only the known vulnerable
2016 build is accepted by default.

Known hashes (verified on Mi 5S capricorn):
  emmc_appsboot.mbn:
    b87d0c5f344a03834333b2e6af31e068870b8726f162b0606603fd566dec8de2
  padded 2 MiB aboot image:
    dec0ec826c93d00f1c2406be9cc00d6e78824af39f03e26245f02b55587deaed

Usage:
    ./prepare_aboot.py emmc_appsboot.mbn aboot_2016_2MB.bin
    ./prepare_aboot.py --allow-unknown emmc_appsboot.mbn out.bin
"""
from __future__ import annotations

import hashlib
import sys

ABOOT_PARTITION_SIZE = 2 * 1024 * 1024  # 2 MiB
KNOWN_MBN_SHA256 = (
    "b87d0c5f344a03834333b2e6af31e068870b8726f162b0606603fd566dec8de2"
)
KNOWN_PADDED_SHA256 = (
    "dec0ec826c93d00f1c2406be9cc00d6e78824af39f03e26245f02b55587deaed"
)


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0

    args = argv[1:]
    allow_unknown = False
    if "--allow-unknown" in args:
        allow_unknown = True
        args.remove("--allow-unknown")
    if len(args) != 2:
        print(__doc__, file=sys.stderr)
        return 2

    src, dst = args
    with open(src, "rb") as f:
        data = f.read()

    if data[:4] != b"\x7fELF":
        print(f"error: {src} is not an ELF image (bad magic)", file=sys.stderr)
        return 1
    if len(data) > ABOOT_PARTITION_SIZE:
        print(
            f"error: {src} is {len(data)} bytes, larger than "
            f"{ABOOT_PARTITION_SIZE} byte aboot partition",
            file=sys.stderr,
        )
        return 1

    mbn_hash = hashlib.sha256(data).hexdigest()
    print(f"input:  {src} ({len(data)} bytes)")
    print(f"sha256: {mbn_hash}")
    if not allow_unknown and mbn_hash != KNOWN_MBN_SHA256:
        print(
            "error: this is not the known vulnerable MIUI V8.0.10.0.MAGCNDH "
            "emmc_appsboot.mbn.\n"
            f"expected sha256: {KNOWN_MBN_SHA256}\n"
            "Use --allow-unknown only if you know your aboot contains the bug.",
            file=sys.stderr,
        )
        return 1

    out = data + b"\x00" * (ABOOT_PARTITION_SIZE - len(data))
    out_hash = hashlib.sha256(out).hexdigest()
    with open(dst, "wb") as f:
        f.write(out)
    print(
        f"{dst}: {len(out)} bytes, sha256 {out_hash}"
        + (" (known expected hash)" if out_hash == KNOWN_PADDED_SHA256 else "")
    )
    if out_hash != KNOWN_PADDED_SHA256 and not allow_unknown:
        print("error: padded image hash mismatch", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
