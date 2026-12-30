#!/usr/bin/env python3
"""Build an aboot-safe Mi 5S (capricorn) firmware subset zip from a full
Xiaomi Flashable Firmware Creator package.

The full MIUI V11 firmware package writes emmc_appsboot.mbn to aboot and
abootbak (plus xbl, tz, hyp, devcfg, keymaster, cmnlib, etc.).  Flashing it on
a bypassed phone overwrites the vulnerable 2016 aboot and breaks the bypass.

This script keeps only:
  firmware-update/NON-HLOS.bin -> modem
  firmware-update/adspso.bin   -> dsp
  firmware-update/BTFM.bin     -> bluetooth

and rewrites updater-script so it touches nothing else.  The update-binary is
copied from the input zip so the flashable zip works in TWRP.

Usage:
    ./make_fw_subset.py full-firmware.zip fw-modem-dsp-bt-only.zip
"""
from __future__ import annotations

import shutil
import sys
import zipfile

SAFE_FILES = {
    "firmware-update/NON-HLOS.bin": "modem",
    "firmware-update/adspso.bin": "dsp",
    "firmware-update/BTFM.bin": "bluetooth",
}

SAFE_UPDATER_SCRIPT = """show_progress(0.200000, 10);
ui_print("Flashing modem/dsp/bluetooth only (bootloader/aboot untouched)...");
getprop("ro.product.device") == "capricorn" || abort("E3004: This package is for \\"capricorn\\" devices; this is a \\"" + getprop("ro.product.device") + "\\".");
ui_print("Target: Xiaomi/capricorn/capricorn:8.0.0/OPR1.170623.032/V11.0.2.0.OAGCNXM:user/release-keys");
package_extract_file("firmware-update/NON-HLOS.bin", "/dev/block/bootdevice/by-name/modem");
package_extract_file("firmware-update/adspso.bin", "/dev/block/bootdevice/by-name/dsp");
package_extract_file("firmware-update/BTFM.bin", "/dev/block/bootdevice/by-name/bluetooth");
show_progress(0.100000, 2);
set_progress(1.000000);
"""


def info_for(name: str, compress_type: int) -> zipfile.ZipInfo:
    zi = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
    zi.compress_type = compress_type
    zi.external_attr = 0o644 << 16
    return zi


def add_bytes(zf: zipfile.ZipFile, name: str, data: bytes, compress_type: int) -> None:
    zf.writestr(info_for(name, compress_type), data)


def add_stream(
    src: zipfile.ZipFile, out: zipfile.ZipFile, info: zipfile.ZipInfo
) -> None:
    out_info = info_for(info.filename, info.compress_type)
    with src.open(info, "r") as fin, out.open(out_info, "w") as fout:
        shutil.copyfileobj(fin, fout, length=1024 * 1024)


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2

    src_path, dst_path = argv[1], argv[2]
    with zipfile.ZipFile(src_path, "r") as src:
        names = set(src.namelist())
        missing = [n for n in SAFE_FILES if n not in names]
        if missing:
            print("error: input zip is missing: " + ", ".join(missing), file=sys.stderr)
            return 1
        updater = "META-INF/com/google/android/update-binary"
        if updater not in names:
            print(f"error: input zip is missing {updater}", file=sys.stderr)
            return 1
        update_binary = src.read(updater)
        if update_binary[:4] != b"\x7fELF":
            print("error: update-binary is not an ELF file", file=sys.stderr)
            return 1

        with zipfile.ZipFile(
            dst_path, "w", compression=zipfile.ZIP_DEFLATED, allowZip64=True
        ) as out:
            add_bytes(
                out,
                "META-INF/com/google/android/update-binary",
                update_binary,
                zipfile.ZIP_DEFLATED,
            )
            add_bytes(
                out,
                "META-INF/com/google/android/updater-script",
                SAFE_UPDATER_SCRIPT.encode(),
                zipfile.ZIP_DEFLATED,
            )
            for name in SAFE_FILES:
                info = src.getinfo(name)
                # Store large firmware blobs uncompressed, like the original
                # flashable firmware packages.
                out_zi = info_for(name, zipfile.ZIP_STORED)
                with src.open(info, "r") as fin, out.open(out_zi, "w") as fout:
                    shutil.copyfileobj(fin, fout, length=1024 * 1024)
                print(f"added {name} -> /dev/block/bootdevice/by-name/{SAFE_FILES[name]}")

    print(f"wrote {dst_path}")
    print(
        "Only modem, dsp and bluetooth will be written. aboot/abootbak/xbl/tz/etc. "
        "are NOT present in this zip."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
