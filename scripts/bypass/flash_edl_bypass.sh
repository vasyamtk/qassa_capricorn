#!/usr/bin/env bash
# Install the locked-bootloader bypass on a Xiaomi Mi 5S (capricorn) over EDL:
#   - vulnerable MIUI V8.0.10.0.MAGCNDH aboot -> LUN4 aboot + abootbak
#   - splash with magic changed to "19890604"  -> LUN4 splash
#   - Appender-patched TWRP recovery image      -> LUN0 recovery
#   - power off via EDL
#
# It does NOT touch misc, boot, modem, dsp or any other partition.  Run this
# AFTER flashing the full MIUI 8 V8.0.10.0.MAGCNDH base ROM (required on a
# phone that does not boot without a full ROM); this script only installs the
# bypass partitions on top of that base.  After the bypass is installed, do
# not flash later full firmware packages (for example V11), which overwrite
# aboot/abootbak and break the bypass.
#
# Usage:
#   ./flash_edl_bypass.sh [--twrp path/to/twrp.img] [--dry-run] [--yes]
#
# Default paths (override with env vars LOADER= ABOOT= SPLASH= RECOVERY=):
#   work/loader.elf                  prog_ufs_firehose_8996_ddr.elf
#   work/aboot_2016_2MB.bin          padded V8.0.10.0.MAGCNDH aboot
#   work/splash-patched-32m.bin      patched 32 MiB splash
#   work/twrp.img                    TWRP image for capricorn
#
# Requires: bkerler/edl (`edl` command), python3, device in EDL/Firehose mode.
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

LOADER="${LOADER:-$REPO_ROOT/work/loader.elf}"
ABOOT="${ABOOT:-$REPO_ROOT/work/aboot_2016_2MB.bin}"
SPLASH="${SPLASH:-$REPO_ROOT/work/splash-patched-32m.bin}"
RECOVERY="${RECOVERY:-$REPO_ROOT/work/twrp.img}"

DRY_RUN=0
ASSUME_YES=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --twrp|--recovery)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a path" >&2; exit 2; }
            RECOVERY="$2"; shift 2 ;;
        --loader)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a path" >&2; exit 2; }
            LOADER="$2"; shift 2 ;;
        --aboot)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a path" >&2; exit 2; }
            ABOOT="$2"; shift 2 ;;
        --splash)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a path" >&2; exit 2; }
            SPLASH="$2"; shift 2 ;;
        --dry-run) DRY_RUN=1; shift ;;
        --yes|-y) ASSUME_YES=1; shift ;;
        -h|--help)
            awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "$0"
            exit 0 ;;
        *)
            echo "error: unknown argument: $1" >&2
            exit 2 ;;
    esac
done

EXPECTED_LOADER_SHA="2dde12f09b1217dbbd53860dd9145326a394bf6942131e440c161d9a13dc43dd"
EXPECTED_ABOOT_SHA="dec0ec826c93d00f1c2406be9cc00d6e78824af39f03e26245f02b55587deaed"

for f in "$LOADER" "$ABOOT" "$SPLASH" "$RECOVERY"; do
    [[ -f "$f" ]] || { echo "error: missing file: $f" >&2; exit 1; }
done

if ! command -v edl >/dev/null 2>&1 && [[ "$DRY_RUN" == "0" ]]; then
    echo "error: 'edl' command not found. Install https://github.com/bkerler/edl" >&2
    exit 1
fi

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

die() { echo "error: $*" >&2; exit 1; }

[[ "$(stat -c%s "$LOADER")" == "456188" ]] || die "unexpected loader size: $LOADER"
[[ "$(sha256_file "$LOADER")" == "$EXPECTED_LOADER_SHA" ]] || die "loader SHA-256 mismatch: $LOADER"
[[ "$(stat -c%s "$ABOOT")" == "2097152" ]] || die "aboot image must be 2,097,152 bytes: $ABOOT"
[[ "$(sha256_file "$ABOOT")" == "$EXPECTED_ABOOT_SHA" ]] || die "aboot SHA-256 mismatch (expected known V8.0.10.0.MAGCNDH build): $ABOOT"
[[ "$(stat -c%s "$SPLASH")" == "33554432" ]] || die "splash image must be 33,554,432 bytes (32 MiB): $SPLASH"
[[ "$(head -c 8 "$SPLASH")" == "19890604" ]] || die "splash magic is not 19890604 (run patch_splash.py first): $SPLASH"
[[ "$(head -c 8 "$RECOVERY")" == "ANDROID!" ]] || die "recovery image does not start with ANDROID!: $RECOVERY"

TMP_DIR="$(mktemp -d /tmp/mi5s-edl.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT
RECOVERY_APP="$TMP_DIR/recovery-appender.img"
python3 "$SCRIPT_DIR/make_appender.py" "$RECOVERY" "$RECOVERY_APP"

cat <<EOF

WARNING: This writes directly to the bootloader (aboot/abootbak) and splash
partitions of a Xiaomi Mi 5S (capricorn) over EDL.  Make EDL backups first.
It does NOT need an unlocked bootloader and does NOT simulate unlocking; it
relies on the vulnerable 2016 aboot and an Appender-patched boot/recovery.

  loader:   $LOADER
  aboot:    $ABOOT  (LUN4 aboot + abootbak)
  splash:   $SPLASH  (LUN4 splash)
  recovery: $RECOVERY -> Appender-patched (LUN0 recovery)
  misc:     NOT TOUCHED

EOF

if [[ "$DRY_RUN" == "1" ]]; then
    echo "[dry-run] Would run:"
    echo "  edl w aboot \"$ABOOT\" --memory=ufs --lun=4 --sectorsize=4096 --loader=\"$LOADER\""
    echo "  edl w abootbak \"$ABOOT\" --memory=ufs --lun=4 --sectorsize=4096 --loader=\"$LOADER\""
    echo "  edl w splash \"$SPLASH\" --memory=ufs --lun=4 --sectorsize=4096 --loader=\"$LOADER\""
    echo "  edl w recovery \"<appender-patched TWRP>\" --memory=ufs --lun=0 --sectorsize=4096 --loader=\"$LOADER\""
    echo "  edl rawxml '<?xml version=\"1.0\" ?><data><power value=\"off\" /></data>' --skipstorageinit --loader=\"$LOADER\""
    exit 0
fi

if [[ "$ASSUME_YES" != "1" ]]; then
    read -r -p "Type YES to continue: " answer
    [[ "$answer" == "YES" ]] || { echo "Aborted."; exit 1; }
fi

echo "[1/5] Writing vulnerable aboot (LUN4 aboot)..."
edl w aboot "$ABOOT" --memory=ufs --lun=4 --sectorsize=4096 --loader="$LOADER"

echo "[2/5] Writing vulnerable aboot backup (LUN4 abootbak)..."
edl w abootbak "$ABOOT" --memory=ufs --lun=4 --sectorsize=4096 --loader="$LOADER"

echo "[3/5] Writing patched splash (LUN4 splash)..."
edl w splash "$SPLASH" --memory=ufs --lun=4 --sectorsize=4096 --loader="$LOADER"

echo "[4/5] Writing Appender TWRP (LUN0 recovery)..."
edl w recovery "$RECOVERY_APP" --memory=ufs --lun=0 --sectorsize=4096 --loader="$LOADER"

echo "[5/5] Powering off device via EDL..."
edl rawxml '<?xml version="1.0" ?><data><power value="off" /></data>' --skipstorageinit --loader="$LOADER"

echo
echo "Done. Device is powered off.  Boot TWRP with Volume Up + Power, then"
echo "continue with the README (flash ROM, Magisk/kernel, then apply Appender"
echo "to the boot partition before rebooting to system)."
