# Xiaomi Mi 5S (capricorn) locked-bootloader bypass

Boot TWRP, custom ROMs, Magisk and custom kernels on a **locked** Xiaomi Mi 5S
(`capricorn`, MSM8996) without unlocking the bootloader.

This is a Mi 5S port of the `xaacnz` / `saurabh6377` **Appender** bypass
originally published for the Redmi 5A (`riva`). It was tested end-to-end on a
Mi 5S using:

- **full MIUI 8 `V8.0.10.0.MAGCNDH` (2016) fastboot ROM** as the base ROM,
  flashed over EDL first
- vulnerable MIUI `V8.0.10.0.MAGCNDH` `aboot`
- TWRP `3.7.0_9-0` with the 4 KiB Appender block
- SyberiaOS v2.6 (Android 9) + Magisk v31.1
- MIUI V11.0.2.0.OAGCNXM modem/dsp/bluetooth firmware subset

> **Important:** This Mi 5S does **not** boot with only the bypass partitions
> written. The tested install starts by flashing the **complete MIUI 8
> `V8.0.10.0.MAGCNDH` ROM** over EDL (all LUNs 0-5), then installs the bypass on
> top of that working base. Flashing the full `V8.0.10.0.MAGCNDH` ROM is a
> required main step of this guide, not an optional or forbidden step.
>
> **Warning:** This writes directly to bootloader, firmware and splash
> partitions over EDL and erases all user data during the full-ROM flash. It can
> brick your phone if you write the wrong files or partitions. Make EDL backups
> first, read every step, and use at your own risk. This is **not** an official
> unlock: the bootloader remains locked, fastboot remains unavailable, and the
> Appender block must be re-applied after **every** change to the `boot` or
> `recovery` image.

## How it works (short version)

Xiaomi's 2016 `aboot` contains two bugs that `xaacnz` documented for the
Redmi 5A:

1. The boot-image signature parser reads a DER length from the image. By
   appending a 4 KiB block beginning with `30 83 19 89 64` at the calculated
   end of the boot/recovery image, the parser reads a signature length far
   larger than the available signature data and skips signature verification,
   leaving the boot state as `GREEN`.
2. After a failed signature check `aboot` calls `splash_screen_mmc()` to show
   "The system has been destroyed" and shut down. Changing the first 8 bytes of
   the splash image from `SPLASH!!` to `19890604` makes the splash parser fail,
   so `aboot` continues booting instead of shutting down.

EDL mode uses Qualcomm's signed Firehose programmer, which accepts partition
writes even when the bootloader is locked. That lets us flash a complete MIUI 8
base ROM, then install the vulnerable 2016 `aboot` into both `aboot` and
`abootbak`, patch `splash`, and install an Appender-patched TWRP into
`recovery`.

See [`docs/bypass-explained.md`](docs/bypass-explained.md) for the full
mechanism, partition layout and image-size calculation.

**Important rule:** Every ROM, Magisk, custom kernel or recovery image writes a
new `boot`/`recovery` image without the Appender block. You must append the
block **after the last boot-modifying step and before rebooting to system**.

```
full MIUI 8 base (EDL)  ->  EDL bypass (aboot/splash/TWRP)  ->  TWRP
  ->  custom ROM  ->  Magisk (optional)  ->  custom kernel (optional)
  ->  Appender  ->  reboot
```

## What is in this repo

```
tools/
  flash_full_miui8.sh           flash the complete MIUI 8 V8.0.10.0.MAGCNDH ROM over EDL with qdl
  prepare_from_fastboot_rom.sh  extract+verify loader/aboot/splash from the V8.0.10 ROM
  prepare_aboot.py              pad V8.0.10 emmc_appsboot.mbn to 2 MiB
  patch_splash.py               change splash magic to 19890604 + pad to 32 MiB
  make_appender.py              append the 4 KiB Appender block to boot/recovery images
  flash_edl_bypass.sh           write aboot/abootbak/splash/Appender-TWRP over EDL
  patch_boot_after_flash.sh     pull boot in TWRP, apply Appender, write back, verify
  patch_rom_zip.py              offline: replace boot.img in a custom ROM zip with Appender
  make_fw_subset.py             build modem/dsp/bluetooth-only firmware zip from V11
docs/
  bypass-explained.md           why the bypass works and the exact byte layout
  troubleshooting.md            recovery and common issues
  tested-artifacts.md           SHA-256 hashes of the files used for testing
research/el3-firehose/          optional EDL Firehose EL3 code-exec research (not needed)
```

## Requirements

- Xiaomi Mi 5S (`capricorn`), charged battery, and a USB cable.
- Linux, WSL or another Unix-like host with `bash`, `python3`, `adb` and
  `sha256sum`.
- [`bkerler/edl`](https://github.com/bkerler/edl) (`edl` in `PATH`) for EDL
  backups, reading partitions and installing the bypass:
  ```bash
  git clone https://github.com/bkerler/edl.git
  cd edl
  git submodule update --init --recursive
  sudo ./autoinstall.sh
  ```
- [Linaro `qdl`](https://git.linaro.org/landing-teams/working/qualcomm/qdl.git)
  (`qdl` in `PATH`, tested with **qdl 2.9.1**) for the full MIUI 8 ROM flash.
  Install it from your distribution (`qdl` package) or build it from source.
  On Windows, Xiaomi **MiFlash** with the extracted fastboot ROM folder
  (`flash_all`) is the equivalent GUI option for Step 2.
- Official **MIUI 8 `V8.0.10.0.MAGCNDH` full fastboot ROM** for `capricorn`
  (Android 6.0, China): archive
  `capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn_49ab3a5120.tgz`,
  which extracts to
  `capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn/`
  (not included in this repo; download from a Xiaomi firmware mirror).
  Verify the archive first:
  ```bash
  sha256sum capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn_49ab3a5120.tgz
  # must be:
  # 76b8589c4a842d26e2fe87b4d6a0fcf4b3a17177567114cd1ed42069255ff34b
  ```
  Expected key files inside `images/`:
  - `images/emmc_appsboot.mbn`:
    `b87d0c5f344a03834333b2e6af31e068870b8726f162b0606603fd566dec8de2`
  - `images/splash.img`:
    `6f7e445abd9fca033a9d45fc81db7b0f51fd2eb6aa0b25ba1d8ad4503948b68b`
  - `images/prog_ufs_firehose_8996_ddr.elf`:
    `2dde12f09b1217dbbd53860dd9145326a394bf6942131e440c161d9a13dc43dd`
  - padded 2 MiB aboot:
    `dec0ec826c93d00f1c2406be9cc00d6e78824af39f03e26245f02b55587deaed`

  A second archive, `capricorn_images_6.10.13_20160805.0000.29_6.0_cn_c2f653b1fb.tgz`
  (SHA-256 `affb59a7f130410535baa02ed6aebba781e206ace0ed295756a876a70921e645`),
  is a different weekly/developer MIUI 8 build with different image sizes and
  hashes. **Do not use it as the tested base** unless you verify the files
  yourself; the scripts here expect the exact V8.0.10 hashes above.
- A TWRP image for `capricorn`. Tested with **TWRP 3.7.0_9-0**
  (21,803,008 bytes before Appender).
- A custom ROM zip; tested with **SyberiaOS v2.6 (Android 9)**:
  `syberia_capricorn-v2.6-20190622-2001-OFFICIAL.zip`
  (564,604,590 bytes, SHA-256
  `b97d73a7139acc3f93761cc86069b378aa2efee3d5955849015255ca0e61b5c0`).
  Flash the **complete zip** in TWRP — do not extract it or replace its
  `boot.img` unless you use `tools/patch_rom_zip.py`.
- Optional Magisk (tested v31.1 APK renamed `.zip`), optional custom kernel zip
  (flash it **before** the Appender step), and optional modem/dsp/bluetooth
  firmware subset built from a newer Xiaomi firmware zip.
- A way to boot the phone into EDL (`05c6:9008`): EDL test points, or
  `adb reboot edl` if MIUI 8/Android is booted with ADB debugging enabled.
  After the bypass is installed, use TWRP normally; EDL remains your recovery
  fallback.

## Step-by-step install

All commands below assume you are in the repo root and place prepared files in
`work/` (git-ignored). Set the extracted ROM folder once:

```bash
ROM=/path/to/capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn
```

### 0. Prepare the full MIUI 8 ROM and bypass images (host only)

Extract the verified fastboot ROM archive if you have not done so:

```bash
tar -xzf capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn_49ab3a5120.tgz
```

Prepare the EDL loader, padded vulnerable aboot and patched splash, and copy
your TWRP image:

```bash
tools/prepare_from_fastboot_rom.sh "$ROM"
cp /path/to/twrp-3.7.0_9-0-capricorn.img work/twrp.img
```

This creates and verifies:

- `work/loader.elf` — Firehose programmer
- `work/aboot_2016_2MB.bin` — known vulnerable 2016 aboot padded to 2 MiB
- `work/splash-patched-32m.bin` — `splash.img` with magic `19890604`, padded to
  the 32 MiB Mi 5S splash partition

**Only the exact known V8.0.10.0.MAGCNDH aboot is accepted by default.** Do
not substitute a newer `emmc_appsboot.mbn`: newer builds may not contain the
bugs (and later builds assert/panic instead), and the scripts abort on a hash
mismatch.

Validate the complete full-ROM flash set without writing to the phone:

```bash
cd "$ROM/images"
qdl -n --storage ufs --include "$PWD" \
  prog_ufs_firehose_8996_ddr.elf rawprogram*.xml patch*.xml
cd - >/dev/null
```

This dry run should finish with `flashed 6035 partitions ... applied 78
patches` and `rc=0` for the exact V8.0.10 archive.

### 1. Back up your current partitions over EDL first

Boot the phone into EDL (`05c6:9008`) and back up your current partitions. This
is strongly recommended **before** flashing the full ROM, because the full ROM
erases userdata and overwrites firmware. At minimum save `aboot`, `abootbak`,
`splash`, `recovery`, `boot`, `misc`, `modem`, `dsp`, `bluetooth`. A full dump
(note: this includes the ~58 GB `userdata` partition if present, so make sure
you have disk space):

```bash
edl rl dumps --memory=ufs --genxml --loader=work/loader.elf
```

Or read selected partitions:

```bash
mkdir -p dumps
edl r recovery  dumps/recovery.bin  --memory=ufs --lun=0 --sectorsize=4096 --loader=work/loader.elf
edl r misc      dumps/misc.bin      --memory=ufs --lun=0 --sectorsize=4096 --loader=work/loader.elf
edl r aboot     dumps/aboot.bin     --memory=ufs --lun=4 --sectorsize=4096 --loader=work/loader.elf
edl r abootbak  dumps/abootbak.bin  --memory=ufs --lun=4 --sectorsize=4096 --loader=work/loader.elf
edl r splash    dumps/splash.bin    --memory=ufs --lun=4 --sectorsize=4096 --loader=work/loader.elf
edl r boot      dumps/boot.bin      --memory=ufs --lun=4 --sectorsize=4096 --loader=work/loader.elf
```

If `edl` has trouble initialising UFS storage, add `--skipstorageinit` as
noted in [`docs/troubleshooting.md`](docs/troubleshooting.md). Keep these
backups safe.

### 2. Flash the complete MIUI 8 `V8.0.10.0.MAGCNDH` ROM (required base)

Keep or put the phone in EDL mode (`lsusb` must show `05c6:9008`). Flash the
**whole** MIUI 8 ROM — not just `aboot`/`splash`. This gives the phone a
complete working Android 6 base, including `boot`, `recovery`, `system`, `cust`
and all matching LUN 0-5 firmware, and writes the vulnerable 2016 `aboot` into
`aboot`/`abootbak`.

The tested Linux command uses `qdl` and the complete `rawprogram*.xml` +
`patch*.xml` set from the V8.0.10 ROM:

```bash
tools/flash_full_miui8.sh --dry-run "$ROM"   # validate only, writes nothing
tools/flash_full_miui8.sh "$ROM"             # type YES to flash all LUNs 0-5
```

Equivalently, run `qdl` directly from the `images/` folder:

```bash
cd "$ROM/images"
qdl --debug --storage ufs --include "$PWD" \
  prog_ufs_firehose_8996_ddr.elf rawprogram*.xml patch*.xml
cd - >/dev/null
```

`qdl` writes all six UFS LUNs (GPT/main/backup, firmware, `aboot`, `splash`,
`recovery`, `boot`, `modem`, `dsp`, `bluetooth`, `logo`, `system`, `cust`,
`userdata`, etc.), applies the 78 GPT patches, and resets the phone when done.
On Windows, MiFlash can flash the same extracted fastboot ROM folder using
`flash_all` / `flash_all.bat`.

> **Why this step is required:** This Mi 5S does not boot without the full ROM.
> Writing only the bypass partitions (`aboot`, `abootbak`, `splash`, `recovery`)
> is not enough if the phone has no complete compatible MIUI 8 base. Do not
> skip this step.

Wait for MIUI 8 to boot at least once (the first boot can take several
minutes). If MIUI 8 does not boot, stop and fix the full-ROM flash before
continuing — TWRP/custom ROM comes after the base is working.

> **Note:** The full V8.0.10 MIUI 8 ROM is the one exception to the "do not
> flash full packages after the bypass" rule: it is flashed **before** the
> bypass as the required base. Later full firmware packages such as the
> complete **V11** zip overwrite `aboot` with a patched bootloader and break the
> bypass; only use the filtered modem/dsp/bluetooth subset from Step 5.

### 3. Flash the bypass over EDL

Enter EDL again: if MIUI 8 is booted and USB debugging is enabled, run
`adb reboot edl`; otherwise use EDL test points. `lsusb` should show
`05c6:9008`. Preview first, then run:

```bash
tools/flash_edl_bypass.sh --dry-run
tools/flash_edl_bypass.sh
```

The script writes, and only writes:

| Partition | LUN | Content |
|-----------|-----|---------|
| `aboot` | 4 | vulnerable V8.0.10.0.MAGCNDH aboot (2 MiB) |
| `abootbak` | 4 | same vulnerable aboot |
| `splash` | 4 | magic patched to `19890604` (32 MiB) |
| `recovery` | 0 | TWRP + 4 KiB Appender block |

It does **not** touch `misc`, `boot`, `modem`, `dsp`, `bluetooth`, `system`,
`cust`, `userdata` or any bootloader partition other than `aboot`/`abootbak`.
When done it requests power-off via EDL. It never flashes a full ROM itself.

> **After the bypass is installed, do not flash full firmware packages**
> (including the V11 zip you may use for the modem update). Full packages
> overwrite `aboot`/`abootbak` and other firmware partitions and break the
> bypass. See Step 5 for an aboot-safe firmware subset.

### 4. Boot TWRP and back up boot

Power on with **Volume Up + Power** to enter recovery. The splash is blank/
non-standard because its magic was changed; that is expected. Check on the host:

```bash
adb devices -l        # should show state: recovery
adb shell getprop ro.twrp.version
```

TWRP can be used normally. (If you use an SD card, copy the custom ROM, Magisk,
kernel and firmware zips there before formatting data.)

### 5. (Optional) Safe modem/dsp/bluetooth firmware update

SyberiaOS/custom Android 9 ROMs expect newer firmware than MIUI 8. To build a
TWRP-flashable package that writes **only** `modem`, `dsp` and `bluetooth`
from a full Xiaomi Flashable Firmware Creator package (tested with
`fw_capricorn_V11.0.2.0.OAGCNXM.zip`):

```bash
python3 tools/make_fw_subset.py \
  /path/to/fw_capricorn_V11.0.2.0.OAGCNXM.zip \
  work/fw-modem-dsp-bt-only.zip
adb push work/fw-modem-dsp-bt-only.zip /sdcard/
```

The generated zip contains only `NON-HLOS.bin`, `adspso.bin`, `BTFM.bin` and an
updater-script that maps them to `modem`, `dsp`, `bluetooth`. Verify with
`unzip -l work/fw-modem-dsp-bt-only.zip` before flashing. Flash it in TWRP
from Step 6. Never flash the whole V11 firmware zip on a bypassed phone.

### 6. Clean flash custom ROM, Magisk, kernel

In TWRP:

1. *(If using the firmware subset)* Flash `fw-modem-dsp-bt-only.zip` first.
2. **Wipe -> Format Data -> type `yes`** (erases internal storage, removes old
   encryption; back up anything important first).
3. Flash the **whole custom ROM zip** (tested:
   `syberia_capricorn-v2.6-20190622-2001-OFFICIAL.zip`). Do not extract it and
   do not flash a full MIUI firmware zip here.
4. *(Optional)* Flash Magisk zip (`Magisk-v31.1.apk` renamed to `.zip`).
5. *(Optional)* Flash a custom kernel zip. Do this **before** the Appender
   step, because kernels repack `boot`.

> **Do not reboot to system yet.** The ROM/Magisk/kernel just wrote a `boot`
> image without the Appender block; booting to system now will fail the locked
> bootloader check.
>
> **Observed on this Mi 5S:** if Magisk shows **"Requires Additional Setup"**
> and you reflash `Magisk-v31.1.zip` from TWRP, that reflash rewrites `boot`
> and removes the Appender block again. You must re-run
> `tools/patch_boot_after_flash.sh` **after every Magisk reflash and before
> rebooting**. In the tested recovery case, the camera stack also broke after
> the Magisk reflash; **Wipe -> Format Data -> type `yes`** in TWRP fixed the
> camera stack. Do not use Magisk's in-app "additional setup" reboot on this
> locked-bootloader bypass.

### 7. Apply Appender to boot (required)

Keep the phone in TWRP and connected over USB, then run from the host:

```bash
tools/patch_boot_after_flash.sh
```

What it does:

1. Checks `adb` sees the device in `recovery` state (refuses to run on Android).
2. Dumps `/dev/block/bootdevice/by-name/boot` to `/tmp` on the device.
3. Computes `imagesize_actual` from the boot image header and appends the 4 KiB
   block `30 83 19 89 64 00 00 ... 00` at exactly that offset.
4. Saves the original boot image under `backups/<timestamp>/boot-before.img`.
5. Writes the patched image back to `boot` with `dd conv=fsync`.
6. Reads the partition back and verifies the SHA-256 against the patched image.

Only if it reports **Verified readback matches patched image**, reboot:

```bash
adb reboot
```

(Or run `tools/patch_boot_after_flash.sh --reboot`.)

To verify after booting:

```bash
adb shell getprop ro.build.version.release
adb shell getprop ro.build.display.id
adb shell su -v                  # after Magisk: 31.1:MAGISKSU
adb install -r /path/to/Magisk-v31.1.apk
```

#### Manual alternative (no host Python script)

If you prefer doing it through TWRP's UI:

1. TWRP -> Backup -> select **Boot** -> save backup.
2. Connect USB, pull `boot.emmc.win` from the backup folder to the host.
3. `python3 tools/make_appender.py boot.emmc.win boot-appended.img`
4. Push `boot-appended.img` to `/sdcard/`.
5. TWRP -> Install -> Install Image -> select `boot-appended.img` -> target
   **Boot**.
6. Reboot to system.

Or via shell:

```bash
adb shell 'dd if=/dev/block/bootdevice/by-name/boot of=/tmp/boot.img bs=4096; sync'
adb pull /tmp/boot.img boot.img
python3 tools/make_appender.py boot.img boot-appended.img
adb push boot-appended.img /tmp/boot-appended.img
adb shell 'dd if=/tmp/boot-appended.img of=/dev/block/bootdevice/by-name/boot bs=4096 conv=fsync; sync'
adb reboot
```

## Appender script — usage and examples

`tools/make_appender.py` is the host-side Appender tool. It reads the Android
boot image header (`ANDROID!`), calculates `imagesize_actual`, removes any
trailing bytes after that offset, and writes a copy with the 4 KiB Appender
block (`30 83 19 89 64` followed by zeros) at exactly `imagesize_actual`.

Basic commands:

```bash
# Inspect an image: header version, page size, imagesize_actual, trailing
# bytes, and whether Appender is already at the end
python3 tools/make_appender.py --info work/boot.img

# Patch any boot or recovery image
python3 tools/make_appender.py input.img output.img
```

Example output for the tested SyberiaOS v2.6 boot image:

```text
work/boot-appended.img: header_v0 imagesize_actual=0x105a000, total=0x105b000, block@+0x105a000
```

Real-world examples:

```bash
# 1) Patch a custom ROM's boot.img extracted from its zip
unzip -p syberia_capricorn-v2.6-20190622-2001-OFFICIAL.zip boot.img > work/boot.img
python3 tools/make_appender.py --info work/boot.img
python3 tools/make_appender.py work/boot.img work/boot-appended.img
# imagesize_actual=0x105a000, total=0x105b000 (17,149,952 bytes)
# sha256: 8422d2a042279b3813a54a4fc064c68d00d9fb6a890fa9054948b0f2dde26b76

# 2) Patch the Magisk-patched boot dumped while in TWRP
python3 tools/make_appender.py work/boot-current.img work/boot-appended.img
# with the tested SyberiaOS + Magisk v31.1 image:
# imagesize_actual=0x1045000, total=0x1046000 (17,063,936 bytes)
# sha256: d7a4e51b6079c35496a00c55b1bde1ac13bfe81145e3857db587a2c8d7c5b1f3

# 3) Patch a TWRP recovery image before flashing it
python3 tools/make_appender.py twrp-3.7.0_9-0-capricorn.img work/twrp-appended.img
# imagesize_actual=0x14cb000, total=0x14cc000 (21,807,104 bytes)
# sha256: cd626a37bc82f1058043e35fa132f77b955644bcc21c98b998a86cb417535f07

# 4) Re-apply to an already-patched image (idempotent; same output bytes)
python3 tools/make_appender.py work/boot-appended.img work/boot-check.img

# 5) Patch an offline ROM zip (replaces its root-level boot.img)
python3 tools/patch_rom_zip.py syberia_capricorn-v2.6-20190622-2001-OFFICIAL.zip \
  work/syberia-appended.zip
```

Notes from the script:

- If the input has extra trailing bytes after `imagesize_actual` (padding,
  AVB footer, etc.), the script warns that those bytes are dropped and places
  the Appender block exactly at `imagesize_actual`. This is required.
- Running it on an image that already has the Appender block is idempotent: it
  replaces the old block with an identical one.
- It supports boot image header v0/v1/v2; Mi 5S images use header v0, which is
  the tested layout.

## Patching any custom ROM

Every time you change what boots, re-apply Appender before rebooting. There are
two ways:

### A. Post-flash patching (recommended, always works)

1. Flash ROM -> Magisk (optional) -> custom kernel (optional) in TWRP.
2. While still in TWRP, run:
   ```bash
   tools/patch_boot_after_flash.sh
   ```
3. Reboot.

This patches the **actual** `boot` partition after every tool has done its
changes, including Magisk's ramdisk repack and AnyKernel kernel zips. It is the
only method shown to work across SyberiaOS v2.6 + Magisk v31.1.

### B. Offline ROM zip patching (convenience, no Magisk/kernel afterwards)

To make a self-contained patched ROM zip:

```bash
python3 tools/patch_rom_zip.py \
  /path/to/custom-rom.zip \
  /path/to/custom-rom-appended.zip
```

The tool extracts root-level `boot.img`, appends the 4 KiB block, and rewrites
the zip with the patched `boot.img` while preserving the other entries.

Caveats:

- Rewriting the zip invalidates its signature. In TWRP, leave **Zip signature
  verification unchecked** (it is off by default).
- This only works if the ROM's updater-script writes the root-level `boot.img`
  (most custom ROMs do).
- If you flash Magisk or a custom kernel **after** this patched ROM, those
  modify `boot` again and remove the Appender. In that case also run
  `tools/patch_boot_after_flash.sh` before rebooting. When in doubt, use
  method A.

### Patching recovery (TWRP) images

If you update TWRP, the new recovery image also needs the Appender block before
it can boot on the locked bootloader:

```bash
python3 tools/make_appender.py /path/to/new-twrp.img work/twrp-appended.img
```

Then write it to `recovery` via EDL (`edl w recovery work/twrp-appended.img
--memory=ufs --lun=0 --sectorsize=4096 --loader=work/loader.elf`) or install it
as an image in TWRP. A recovery image without Appender will fail the same
signature check as boot.

### Patching a boot image that already has extra trailing data

`make_appender.py` calculates `imagesize_actual` from the boot header and
**drops any trailing bytes after that offset** before appending the 4 KiB
block. This is required because the Appender must start exactly at
`imagesize_actual`, not at the end of an arbitrary file containing padding or
an AVB footer. Running the script on an already-Appender-patched image is
idempotent (it replaces the old block with an identical one).

## Recovery and troubleshooting

See [`docs/troubleshooting.md`](docs/troubleshooting.md). The most important
cases:

- **Phone does not boot / you started from a dead or half-flashed phone:** flash
  the full MIUI 8 `V8.0.10.0.MAGCNDH` ROM first with Step 2, let it boot, then
  install the EDL bypass with Step 3. The bypass partitions alone are not a
  complete ROM.
- **"The system has been destroyed" or phone shuts down after reboot:** you
  rebooted without Appender (or flashed Magisk/kernel after applying it). Boot
  TWRP with Volume Up + Power, run `tools/patch_boot_after_flash.sh`, reboot.
- **Magisk says "Requires Additional Setup" / Magisk reflash breaks boot and
  camera:** every Magisk reflash rewrites `boot` without Appender. Boot TWRP,
  reflash Magisk (if needed), immediately run `tools/patch_boot_after_flash.sh`
  before rebooting. If the camera stack breaks, Wipe -> Format Data -> type
  `yes` in TWRP; this fixed the camera stack on the tested phone.
- **TWRP also doesn't boot:** re-enter EDL and run
  `tools/flash_edl_bypass.sh` again (it rewrites aboot, splash and recovery).
- **Accidentally flashed a later full firmware package (for example V11):**
  EDL is still your recovery route. Re-enter EDL and re-run
  `tools/flash_edl_bypass.sh` to restore the vulnerable V8.0.10 aboot and
  patched splash/TWRP. If the base OS or boot image is also broken, flash the
  full MIUI 8 V8.0.10 base with Step 2 first, then re-run the EDL bypass and
  apply Appender to boot.

## Credits and references

- **xaacnz** — original aboot vulnerability analysis and locked-bootloader
  bypass for Redmi 5A (`riva`):
  <https://xdaforums.com/t/bypass-bootloader-lock-of-redmi-5a-riva-without-permission-from-xiaomi.3772381/>
- **saurabh6377** — Appender v4 tooling and guide:
  <https://xdaforums.com/t/tool-riva-appender-for-redmi-5a.3911660/>
- **bkerler** — `edl` Qualcomm EDL/Firehose client: <https://github.com/bkerler/edl>
- **Linaro** — `qdl` Qualcomm EDL flashing tool:
  <https://git.linaro.org/landing-teams/working/qualcomm/qdl.git>
- TWRP, SyberiaOS, Magisk and custom kernel projects and their maintainers.

This repository adapts the method to the Xiaomi Mi 5S (`capricorn`) with
full-ROM EDL flashing, partition-specific EDL bypass tools, boot-image size
calculation, splash patching, safe firmware subset creation and automated TWRP
boot patching. Licensed under MIT (see `LICENSE`). No proprietary Xiaomi images
are included.
