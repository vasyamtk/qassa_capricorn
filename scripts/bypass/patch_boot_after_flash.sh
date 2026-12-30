#!/bin/sh
# Pull the current boot partition from a phone booted in TWRP, append the
# Xiaomi locked-bootloader Appender block, write it back and verify the
# readback.  Run this AFTER flashing the ROM, Magisk and/or a custom kernel,
# while still in TWRP (do not reboot to system first).
#
# Usage:
#   ./patch_boot_after_flash.sh
#   ./patch_boot_after_flash.sh --reboot
#   sh tools/patch_boot_after_flash.sh
#
# Requirements: adb, python3, phone in TWRP with ADB enabled.
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ADB="${ADB:-adb}"
BOOT_PART="${BOOT_PART:-/dev/block/bootdevice/by-name/boot}"
BACKUP_ROOT="${BACKUP_ROOT:-$REPO_ROOT/backups}"
MAKE_APPENDER="$SCRIPT_DIR/make_appender.py"

REBOOT=0
for arg in "$@"; do
    case "$arg" in
        --reboot) REBOOT=1 ;;
        -h|--help)
            awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "$0"
            exit 0
            ;;
        *)
            echo "error: unknown argument: $arg" >&2
            exit 2
            ;;
    esac
done

if ! command -v "$ADB" >/dev/null 2>&1; then
    echo "error: adb not found in PATH" >&2
    exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
    echo "error: python3 not found in PATH" >&2
    exit 1
fi

# Refuse to run against a booted Android system; only TWRP should be touched.
RECOVERY_SERIAL="$("$ADB" devices 2>/dev/null | awk '$2 == "recovery" {print $1; exit}')"
if [ -z "$RECOVERY_SERIAL" ]; then
    echo "error: no device in 'recovery' state found by adb." >&2
    echo "Boot into TWRP (Volume Up + Power), enable ADB if needed, and retry." >&2
    echo "Do NOT run this from Android or fastboot." >&2
    "$ADB" devices -l >&2 || true
    exit 1
fi

echo "Using recovery device: $RECOVERY_SERIAL"
if [ "$("$ADB" shell "[ -e '$BOOT_PART' ] && echo yes || echo no" 2>/dev/null | tr -d '\r')" != "yes" ]; then
    echo "error: boot partition $BOOT_PART not found on device" >&2
    exit 1
fi

WORK_DIR="$(mktemp -d /tmp/boot-appender.XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "[1/5] Dumping current boot partition (64 MiB partition, this can take a few seconds)..."
"$ADB" shell "rm -f /tmp/boot-current.img /tmp/boot-appended.img /tmp/boot-readback.img /tmp/dd-read.log /tmp/dd-write.log /tmp/dd-verify.log"
"$ADB" shell "dd if='$BOOT_PART' of=/tmp/boot-current.img bs=4096 2>/tmp/dd-read.log; sync"
"$ADB" pull /tmp/boot-current.img "$WORK_DIR/boot-before.img" >/dev/null

if [ "$(head -c 8 "$WORK_DIR/boot-before.img")" != "ANDROID!" ]; then
    echo "error: pulled boot partition does not start with ANDROID!; refusing to patch" >&2
    exit 1
fi

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$BACKUP_ROOT/$TIMESTAMP"
mkdir -p "$BACKUP_DIR"
cp "$WORK_DIR/boot-before.img" "$BACKUP_DIR/boot-before.img"

echo "[2/5] Appending 4 KiB Appender block..."
python3 "$MAKE_APPENDER" "$WORK_DIR/boot-before.img" "$BACKUP_DIR/boot-after.img"
cp "$BACKUP_DIR/boot-after.img" "$WORK_DIR/boot-after.img"

if ! python3 "$MAKE_APPENDER" --info "$WORK_DIR/boot-after.img" | grep -q 'appender_at_end:  True'; then
    echo "error: Appender verification failed on host" >&2
    exit 1
fi

AFTER_BYTES="$(stat -c%s "$WORK_DIR/boot-after.img")"
BLOCKS=$(( AFTER_BYTES / 4096 ))

echo "[3/5] Writing patched boot image to $BOOT_PART..."
"$ADB" push "$WORK_DIR/boot-after.img" /tmp/boot-appended.img >/dev/null
WRITE_OUT="$("$ADB" shell "dd if=/tmp/boot-appended.img of='$BOOT_PART' bs=4096 conv=fsync 2>/tmp/dd-write.log; rc=\$?; sync; echo RC=\$rc; cat /tmp/dd-write.log")"
echo "$WRITE_OUT" | tr -d '\r' | sed 's/^/  device: /'
if ! echo "$WRITE_OUT" | tr -d '\r' | grep -q '^RC=0$'; then
    echo "error: dd write failed" >&2
    exit 1
fi

echo "[4/5] Reading back boot partition for verification..."
"$ADB" shell "dd if='$BOOT_PART' of=/tmp/boot-readback.img bs=4096 count=$BLOCKS 2>/tmp/dd-verify.log; sync"
"$ADB" pull /tmp/boot-readback.img "$BACKUP_DIR/boot-readback.img" >/dev/null

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

EXPECTED="$(sha256_file "$WORK_DIR/boot-after.img")"
ACTUAL="$(sha256_file "$BACKUP_DIR/boot-readback.img")"

if [ "$EXPECTED" != "$ACTUAL" ]; then
    echo "error: readback SHA-256 mismatch!" >&2
    echo "  expected: $EXPECTED" >&2
    echo "  actual:   $ACTUAL" >&2
    echo "  The boot partition was written but could not be verified." >&2
    echo "  Do NOT reboot; restore a backup or re-flash the boot image." >&2
    exit 1
fi

echo "[5/5] Verified readback matches patched image."
echo "  image:  $BACKUP_DIR/boot-after.img"
echo "  sha256: $EXPECTED"
echo "  backup: $BACKUP_DIR/boot-before.img"
echo
echo "You can now reboot to system.  If you flash Magisk, a custom kernel or"
echo "another ROM later, you MUST run this script again before rebooting."

if [ "$REBOOT" = "1" ]; then
    echo "Rebooting to system..."
    "$ADB" reboot
else
    echo "Run 'adb reboot' when ready (or rerun with --reboot)."
fi
