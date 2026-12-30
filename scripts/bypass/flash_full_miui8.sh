#!/usr/bin/env bash
# Flash the complete MIUI 8 V8.0.10.0.MAGCNDH fastboot ROM to a Xiaomi Mi 5S
# (capricorn) over EDL using Linaro qdl (tested with qdl 2.9.1).
#
# This is the required base-ROM step.  It writes the complete MIUI 8 ROM
# (all LUNs 0-5, including the vulnerable 2016 aboot, boot, recovery, system,
# cust and userdata).  It ERASES ALL USER DATA on the phone.
#
# The phone must already be in EDL mode (USB ID 05c6:9008).
#
# Usage:
#   ./flash_full_miui8.sh /path/to/capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn
#   ./flash_full_miui8.sh --dry-run /path/to/capricorn_images_..._6.0_cn
#   ./flash_full_miui8.sh --yes     /path/to/capricorn_images_..._6.0_cn
#
# Options:
#   --dry-run   Validate the ROM and parse all rawprogram/patch XMLs with
#               "qdl -n" without writing anything to the phone.
#   --yes, -y   Do not ask for interactive confirmation.
#   -h, --help  Show this help.
#
# Requirements: qdl in PATH (or set QDL=/path/to/qdl), phone in EDL mode,
# and the exact extracted V8.0.10.0.MAGCNDH fastboot ROM folder.
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi
set -euo pipefail

DRY_RUN=0
ASSUME_YES=0
ROM_DIR=""

usage() {
    awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "$0"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --yes|-y) ASSUME_YES=1; shift ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "error: unknown argument: $1" >&2; exit 2 ;;
        *)
            if [[ -n "$ROM_DIR" ]]; then
                echo "error: unexpected extra argument: $1" >&2
                exit 2
            fi
            ROM_DIR="$1"; shift ;;
    esac
done

if [[ -z "$ROM_DIR" ]]; then
    usage >&2
    exit 2
fi

if [[ -d "$ROM_DIR/images" ]]; then
    IMAGES="$ROM_DIR/images"
elif [[ -f "$ROM_DIR/rawprogram0.xml" && -f "$ROM_DIR/emmc_appsboot.mbn" ]]; then
    IMAGES="$ROM_DIR"
else
    echo "error: cannot find images/ under $ROM_DIR" >&2
    exit 1
fi

QDL="${QDL:-qdl}"
if ! command -v "$QDL" >/dev/null 2>&1; then
    echo "error: 'qdl' not found in PATH (or set QDL=/path/to/qdl)." >&2
    echo "Install Linaro qdl, e.g. https://git.linaro.org/landing-teams/working/qualcomm/qdl.git" >&2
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

for f in prog_ufs_firehose_8996_ddr.elf emmc_appsboot.mbn splash.img; do
    [[ -f "$IMAGES/$f" ]] || die "missing $IMAGES/$f"
done
for i in 0 1 2 3 4 5; do
    [[ -f "$IMAGES/rawprogram$i.xml" ]] || die "missing $IMAGES/rawprogram$i.xml"
    [[ -f "$IMAGES/patch$i.xml" ]] || die "missing $IMAGES/patch$i.xml"
done

EXPECTED_LOADER_SHA="2dde12f09b1217dbbd53860dd9145326a394bf6942131e440c161d9a13dc43dd"
EXPECTED_ABOOT_SHA="b87d0c5f344a03834333b2e6af31e068870b8726f162b0606603fd566dec8de2"
EXPECTED_SPLASH_SHA="6f7e445abd9fca033a9d45fc81db7b0f51fd2eb6aa0b25ba1d8ad4503948b68b"

[[ "$(sha256_file "$IMAGES/prog_ufs_firehose_8996_ddr.elf")" == "$EXPECTED_LOADER_SHA" ]] \
    || die "unexpected Firehose loader SHA-256 in $IMAGES/prog_ufs_firehose_8996_ddr.elf"
[[ "$(sha256_file "$IMAGES/emmc_appsboot.mbn")" == "$EXPECTED_ABOOT_SHA" ]] \
    || die "unexpected emmc_appsboot.mbn SHA-256 (need MIUI V8.0.10.0.MAGCNDH 2016 fastboot ROM): $IMAGES/emmc_appsboot.mbn"
[[ "$(sha256_file "$IMAGES/splash.img")" == "$EXPECTED_SPLASH_SHA" ]] \
    || die "unexpected splash.img SHA-256 in $IMAGES/splash.img"

QDL_ARGS=(
    --storage ufs
    --include "$IMAGES"
    "$IMAGES/prog_ufs_firehose_8996_ddr.elf"
    "$IMAGES/rawprogram0.xml" "$IMAGES/rawprogram1.xml" "$IMAGES/rawprogram2.xml"
    "$IMAGES/rawprogram3.xml" "$IMAGES/rawprogram4.xml" "$IMAGES/rawprogram5.xml"
    "$IMAGES/patch0.xml" "$IMAGES/patch1.xml" "$IMAGES/patch2.xml"
    "$IMAGES/patch3.xml" "$IMAGES/patch4.xml" "$IMAGES/patch5.xml"
)

DRY_LOG="$(mktemp /tmp/mi5s-qdl-dry.XXXXXX)"
trap 'rm -f "$DRY_LOG"' EXIT

echo "Validating full MIUI 8 ROM with qdl dry-run..."
if ! "$QDL" -n "${QDL_ARGS[@]}" >"$DRY_LOG" 2>&1; then
    echo "error: qdl dry-run failed:" >&2
    tail -n 40 "$DRY_LOG" >&2
    exit 1
fi
tail -n 3 "$DRY_LOG"

if [[ "$DRY_RUN" == "1" ]]; then
    echo "[dry-run] ROM is valid. Would flash all LUNs 0-5 using:"
    echo "  qdl ${QDL_ARGS[*]}"
    exit 0
fi

cat <<EOF

WARNING: This flashes the COMPLETE MIUI 8 V8.0.10.0.MAGCNDH ROM over EDL.
It writes bootloader, firmware, boot, recovery, system, cust and userdata on
LUNs 0-5 and ERASES ALL DATA on the phone.  The phone must be in EDL mode
(USB 05c6:9008).  Do not disconnect USB while flashing.

  ROM images: $IMAGES
  tool:       $QDL

EOF

if [[ "$ASSUME_YES" != "1" ]]; then
    read -r -p "Type YES to flash the full MIUI 8 ROM: " answer
    [[ "$answer" == "YES" ]] || { echo "Aborted."; exit 1; }
fi

echo "Flashing full MIUI 8 V8.0.10.0.MAGCNDH ROM (this can take several minutes)..."
"$QDL" "${QDL_ARGS[@]}"

echo
echo "Full MIUI 8 ROM flash finished.  qdl should reset the phone; let it boot"
echo "MIUI 8 once (first boot can take several minutes).  Then enter EDL again"
echo "and run tools/flash_edl_bypass.sh to install the bypass on top of this ROM."
