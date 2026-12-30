#!/bin/sh
# Add PREINITDEVICE=userdata to an already Magisk-patched Android boot image
# and append the 4 KiB Appender block for the locked Mi 5s bootloader.
#
# Usage:
#   ./fix_magisk_boot.sh <magisk-boot.img> <out-appender.img> [Magisk.apk]
#
# Requirements: python3, unzip, xz/gzip; uses x86_64 magiskboot from the APK.
set -eu
IN="${1:?input magisk-patched boot image}"
OUT="${2:?output appender-patched boot image}"
KIT="$(cd "$(dirname "$0")/.." && pwd)"
APK="${3:-$KIT/boot_images/Magisk-v31.1.apk}"
MB_DIR="$(mktemp -d /tmp/magiskboot.XXXXXX)"
trap 'rm -rf "$MB_DIR"' EXIT

if [ ! -f "$APK" ]; then
    echo "error: Magisk APK not found: $APK" >&2
    exit 1
fi

# Trim trailing Appender/padding down to boot imagesize_actual.
python3 - "$IN" "$MB_DIR/boot.img" <<'PY'
import struct, sys
src, dst = sys.argv[1], sys.argv[2]
d = open(src, 'rb').read()
if d[:8] != b'ANDROID!':
    raise SystemExit('not an Android boot image')
ksize, kaddr, rsize, raddr, ssize, saddr, taddr, page = struct.unpack_from('<8I', d, 8)
if page < 2048 or page & (page - 1):
    raise SystemExit('unsupported page size')
align = lambda n: (n + page - 1) // page * page
hv = struct.unpack_from('<I', d, 40)[0]
size = page + align(ksize) + align(rsize) + align(ssize)
if hv >= 1:
    rec = struct.unpack_from('<I', d, 1632)[0]
    size += align(rec)
if hv >= 2:
    dtb = struct.unpack_from('<I', d, 1648)[0]
    size += align(dtb)
if size > len(d):
    raise SystemExit('truncated boot image')
open(dst, 'wb').write(d[:size])
print(f'input imagesize_actual={size:#x}')
PY

unzip -o -q "$APK" 'lib/x86_64/libmagiskboot.so' -d "$MB_DIR"
chmod +x "$MB_DIR/lib/x86_64/libmagiskboot.so"
MB="$MB_DIR/lib/x86_64/libmagiskboot.so"
cd "$MB_DIR"
"$MB" unpack boot.img >/dev/null
"$MB" cpio ramdisk.cpio 'extract .backup/.magisk cfg' >/dev/null
chmod u+rw cfg
python3 - <<'PY'
lines = [l for l in open('cfg').read().splitlines() if not l.startswith('PREINITDEVICE=')]
pos = next((i + 1 for i, l in enumerate(lines) if l.startswith('VENDORBOOT=')), len(lines))
lines.insert(pos, 'PREINITDEVICE=userdata')
open('cfg', 'w').write('\n'.join(lines) + '\n')
print(open('cfg').read())
PY
"$MB" cpio ramdisk.cpio 'add 000 .backup/.magisk cfg' >/dev/null
"$MB" repack boot.img boot-preinit.img >/dev/null
python3 "$KIT/scripts/bypass/make_appender.py" boot-preinit.img "$OUT"
python3 "$KIT/scripts/bypass/make_appender.py" --info "$OUT"
