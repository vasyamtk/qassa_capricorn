#!/usr/bin/env python3
"""Create a copy of a custom ROM zip with its boot.img already Appender-patched.

This is the offline alternative to flashing the ROM and then running
patch_boot_after_flash.sh in TWRP.  It:
  - extracts boot.img from the ROM zip,
  - appends the 4 KiB Appender block at imagesize_actual,
  - rewrites the zip with the patched boot.img.

IMPORTANT:
  * Modifying the zip invalidates its zip signature.  TWRP installs unsigned
    zips by default (leave "Zip signature verification" unchecked).
  * If you flash Magisk or a custom kernel AFTER this ROM, those modify boot
    again and remove the Appender.  In that case do NOT rely on this tool;
    flash everything first and then run patch_boot_after_flash.sh in TWRP.
  * The ROM's updater-script must write the root-level boot.img (most custom
    ROMs do).  If your ROM stores boot in another path, use the post-flash
    method instead.

Usage:
    ./patch_rom_zip.py rom.zip rom-appended.zip
"""
from __future__ import annotations

import shutil
import sys
import zipfile

from make_appender import append_appender, has_appender_at_end, image_info


def clone_info(info: zipfile.ZipInfo, new_size: int | None = None) -> zipfile.ZipInfo:
    zi = zipfile.ZipInfo(info.filename, info.date_time)
    zi.compress_type = (
        info.compress_type
        if info.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED)
        else zipfile.ZIP_DEFLATED
    )
    zi.comment = info.comment
    zi.extra = info.extra
    zi.create_system = info.create_system
    zi.external_attr = info.external_attr
    zi.internal_attr = info.internal_attr
    if new_size is not None:
        zi.file_size = new_size
    return zi


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2

    src_path, dst_path = argv[1], argv[2]
    if src_path == dst_path:
        print("error: output must be a different file from input", file=sys.stderr)
        return 1

    with zipfile.ZipFile(src_path, "r") as src:
        names = src.namelist()
        if "boot.img" not in names:
            print("error: no boot.img at the root of the ROM zip", file=sys.stderr)
            return 1
        boot = src.read("boot.img")
        try:
            info = image_info(boot)
            patched_boot, imagesize, trailing = append_appender(boot)
        except ValueError as exc:
            print(f"error: {exc}", file=sys.stderr)
            return 1
        if trailing:
            print(
                f"notice: dropped {trailing} trailing bytes after boot imagesize "
                f"({imagesize:#x}) before appending",
                file=sys.stderr,
            )
        if has_appender_at_end(boot):
            print("notice: input boot.img already ends with Appender; re-appending", file=sys.stderr)

        with zipfile.ZipFile(
            dst_path, "w", compression=zipfile.ZIP_DEFLATED, allowZip64=True
        ) as out:
            total = len(names)
            for idx, name in enumerate(names, 1):
                orig = src.getinfo(name)
                if name == "boot.img":
                    # Use DEFLATED for boot.img if original was deflated,
                    # otherwise preserve stored.
                    new_info = clone_info(orig, new_size=len(patched_boot))
                    with out.open(new_info, "w") as fout:
                        fout.write(patched_boot)
                    print(
                        f"[{idx}/{total}] boot.img -> Appender-patched "
                        f"({len(boot)} -> {len(patched_boot)} bytes)"
                    )
                else:
                    new_info = clone_info(orig)
                    if orig.is_dir():
                        with out.open(new_info, "w"):
                            pass
                    else:
                        with src.open(orig, "r") as fin, out.open(new_info, "w") as fout:
                            shutil.copyfileobj(fin, fout, length=1024 * 1024)
                    if idx % 20 == 0 or idx == total:
                        print(f"[{idx}/{total}] copied {name}")

    print(f"wrote {dst_path}")
    print(
        "Reminder: zip signature is now invalid; TWRP zip signature verification "
        "must be OFF.  If you flash Magisk/kernel after this ROM, run "
        "patch_boot_after_flash.sh in TWRP before reboot."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
