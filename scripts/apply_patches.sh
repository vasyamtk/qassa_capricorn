#!/bin/sh
# Apply rebuild-kit patches to a freshly synced QASSA source tree.
# Usage: ./apply_patches.sh [/path/to/qassa/source]
set -eu
SRC="${1:-$PWD}"
KIT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$SRC"

git -C device/xiaomi/capricorn am "$KIT/patches/device_xiaomi_capricorn_adapt_for_qassa.patch"
mkdir -p device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values
cp "$KIT/patches/device_xiaomi_capricorn_settings_xd_strings.xml" \
   device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values/xd_strings.xml
git -C kernel/xiaomi/msm8996 apply "$KIT/patches/kernel_xiaomi_msm8996_dt_miui8_layout.patch"
git -C packages/apps/Settings apply "$KIT/patches/packages_apps_Settings_maintainer_vasyomtk.patch"
echo "patches applied in $SRC"
