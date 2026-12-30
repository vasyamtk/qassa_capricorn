#!/usr/bin/env bash
# Prepare all EDL image files from an extracted MIUI V8.0.10.0.MAGCNDH
# fastboot ROM (the directory containing images/emmc_appsboot.mbn,
# images/prog_ufs_firehose_8996_ddr.elf and images/splash.img).
#
# Usage:
#   ./prepare_from_fastboot_rom.sh /path/to/capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn [output_dir]
#
# Outputs (default output_dir: <repo>/work):
#   loader.elf                prog_ufs_firehose_8996_ddr.elf
#   aboot_2016_2MB.bin        padded V8.0.10.0.MAGCNDH aboot (2 MiB)
#   splash-patched-32m.bin    splash with 19890604 magic, padded to 32 MiB
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "$0"
    exit 0
fi

if [[ $# -lt 1 || $# -gt 2 ]]; then
    awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "$0"
    exit 2
fi

ROM_DIR="$1"
OUT_DIR="${2:-$REPO_ROOT/work}"

if [[ -d "$ROM_DIR/images" ]]; then
    IMAGES="$ROM_DIR/images"
elif [[ -d "$ROM_DIR" && -f "$ROM_DIR/emmc_appsboot.mbn" ]]; then
    IMAGES="$ROM_DIR"
else
    echo "error: cannot find images/ under $ROM_DIR" >&2
    exit 1
fi

for f in emmc_appsboot.mbn prog_ufs_firehose_8996_ddr.elf splash.img; do
    [[ -f "$IMAGES/$f" ]] || { echo "error: missing $IMAGES/$f" >&2; exit 1; }
done

mkdir -p "$OUT_DIR"

echo "[1/3] Copying Firehose loader..."
cp "$IMAGES/prog_ufs_firehose_8996_ddr.elf" "$OUT_DIR/loader.elf"
LOADER_SHA="$(sha256sum "$OUT_DIR/loader.elf" | awk '{print $1}')"
if [[ "$LOADER_SHA" != "2dde12f09b1217dbbd53860dd9145326a394bf6942131e440c161d9a13dc43dd" ]]; then
    echo "error: unexpected loader hash: $LOADER_SHA" >&2
    exit 1
fi
echo "  loader.elf sha256: $LOADER_SHA"

echo "[2/3] Preparing padded vulnerable aboot..."
python3 "$SCRIPT_DIR/prepare_aboot.py" "$IMAGES/emmc_appsboot.mbn" "$OUT_DIR/aboot_2016_2MB.bin"

echo "[3/3] Patching and padding splash image..."
python3 "$SCRIPT_DIR/patch_splash.py" "$IMAGES/splash.img" "$OUT_DIR/splash-patched-32m.bin" --pad-to 33554432

echo
echo "Done.  Next steps:"
echo "  1. If the phone has no working full MIUI 8 base ROM, flash the full"
echo "     V8.0.10.0.MAGCNDH ROM over EDL first (tools/flash_full_miui8.sh)."
echo "  2. Copy your TWRP image to $OUT_DIR/twrp.img, then run:"
echo "       $SCRIPT_DIR/flash_edl_bypass.sh --dry-run"
echo "       $SCRIPT_DIR/flash_edl_bypass.sh"
echo "  3. Boot TWRP, flash ROM/Magisk/kernel, then apply Appender to boot"
echo "     with tools/patch_boot_after_flash.sh before rebooting."
