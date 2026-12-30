# QASSA Sisu v2.4_0.s для Xiaomi Mi 5s (capricorn) — rebuild kit

Компактный набор для повторной сборки ROM QASSA (Android 10) для **Xiaomi Mi 5s**
(`capricorn`, MSM8996, Snapdragon 821, Adreno 530, Sony IMX378 12 Мп, 1920×1080 FHD)
с фиксом звука/ADSP и device info в Settings.

> Полный исходный код Android 10 (~130+ ГБ) и `out` (~70+ ГБ) в этот репозиторий
> не входят — они скачиваются заново по манифесту. Здесь только манифесты, патчи,
> изменённые исходники, Containerfile, скрипты и инструкция.

---

## 1. Что меняется относительно исходников

1. **device/xiaomi/capricorn** — адаптация под QASSA:
   - `aosp_capricorn.mk` → `qassa_capricorn.mk`
   - `PRODUCT_NAME := qassa_capricorn`, наследование
     `vendor/qassa/config/common_full_phone.mk`
   - `AndroidProducts.mk` — `qassa_capricorn-*`
   - удалён `FlipFlap` из `device.mk`
2. **Kernel DT (только для locked bootloader / MIUI8 TZ/devcfg):**
   `arch/arm/boot/dts/qcom/msm8996-xiaomi-common.dtsi`:
   - `removed_regions@85800000`: size `0x3000000`
   - `peripheral_region@8ea00000`: size `0x2b00000`
   - `modem_region@88800000`: size `0x6200000`
   Это фиксит `subsys-pil-tz ... adsp: Failed to bring out of reset`
   (`scm_call ... 0x42000205`, `PAS_AUTH_AND_RESET`) и возвращает звуковую карту.
3. **Settings APK:**
   - `device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values/xd_strings.xml`
     — device info в шапке «О телефоне»: `Mi 5S`,
     `Qualcomm Snapdragon 821 (MSM8996)`, `Adreno 530`,
     `Sony IMX378 12 MP`, `1920 × 1080 (FHD)`.
   - `packages/apps/Settings/res/values/qassa_strings.xml` —
     `maintainer_name` = `vasyomtk`.
4. **Appender** (locked bootloader): 4 КиБ блок `30 83 19 89 64 ...` в конец
   `boot.img` / `recovery.img`; без него/после Magisk и ядра его нужно
   восстанавливать скриптом `patch_boot_after_flash.sh`.

---

## 2. Требования

- Linux с rootless Podman (проверено на Gentoo).
- ~250 ГБ свободного места на диске (полный sync + build + запас).
- 6+ ядер CPU, 15+ ГБ RAM.
- Интернет для `repo sync` и первоначальной сборки контейнера.
- Для locked bootloader: уже установленный bypass на телефоне
  (MIUI8 `V8.0.10.0.MAGCNDH` EDL-база, уязвимый `aboot` 2016,
  `splash` с magic `19890604`, TWRP с Appender).
  Инструменты bypass — в локальном репозитории `mi5s-capricorn-bl-bypass`
  (скрипты продублированы в `scripts/bypass/`).

---

## 3. Контейнер сборки

`container/Containerfile` — точный образ, использованный для сборки
(Ubuntu 20.04 + зависимости Android 10 + repo + git-lfs + ccache).

```bash
mkdir -p ~/rom
git clone https://github.com/vasyamtk/qassa_capricorn.git ~/rom/qassa-build-kit
cd ~/rom/qassa-build-kit

podman build -t localhost/qassa-builder:latest container/
podman volume create qassa-ccache
mkdir -p ~/rom/qassa
podman run -d --name qassa-build \
  -v "$HOME/rom/qassa:/workspace" \
  -v qassa-ccache:/ccache \
  localhost/qassa-builder:latest sleep infinity

podman exec qassa-build bash -lc 'ccache -M 20G'
```

Внутри контейнера `ccache` уже настроен через `USE_CCACHE=1`,
`CCACHE_DIR=/ccache`, `CCACHE_EXEC=/usr/bin/ccache`.

---

## 4. Синхронизация исходников

### Вариант A — точная фиксация версий (рекомендуется для повтора этой сборки)

`manifests/manifest_snapshot.xml` — снимок `repo manifest -r` со всеми
закреплёнными ревизиями проектов (включая PixelExperience device/vendor/kernel).
`manifest_default.xml` — исходный default.xml QASSA-манифеста.

```bash
mkdir -p ~/rom/qassa && cd ~/rom/qassa
podman exec qassa-build bash -lc 'cd /workspace && repo init -u https://github.com/keepQASSA/manifest -b Q --git-lfs'
# заменить default.xml на закреплённый снимок
cp ~/rom/qassa-build-kit/manifests/manifest_snapshot.xml ~/rom/qassa/.repo/manifests/default.xml
# local_manifests должен быть пуст/удалён, т.к. все проекты уже есть в снимке
rm -rf ~/rom/qassa/.repo/local_manifests
podman exec qassa-build bash -lc 'cd /workspace && repo sync -c -j6 --no-clone-bundle --no-tags'
```

### Вариант B — по веткам (если снимок не нужен)

```bash
mkdir -p ~/rom/qassa && cd ~/rom/qassa
podman exec qassa-build bash -lc 'cd /workspace && repo init -u https://github.com/keepQASSA/manifest -b Q --git-lfs'
mkdir -p ~/rom/qassa/.repo/local_manifests
cp ~/rom/qassa-build-kit/manifests/local_manifest_capricorn.xml ~/rom/qassa/.repo/local_manifests/capricorn.xml
podman exec qassa-build bash -lc 'cd /workspace && repo sync -c -j6 --no-clone-bundle --no-tags'
```

`local_manifest_capricorn.xml` подключает:
- `device/xiaomi/capricorn` (PixelExperience-Devices, branch `ten`)
- `device/xiaomi/msm8996-common` (branch `ten-3.18.x`)
- `kernel/xiaomi/msm8996` (branch `ten`)
- `vendor/xiaomi` = `vendor_xiaomi_msm8996_common` (branch `ten`)

Синхронизация занимает ~40 минут (786 проектов); `repo sync` должен завершиться
`repo sync has finished successfully.`

---

## 5. Применение патчей

Выполнять на хосте из `~/rom/qassa` (git установлен на хосте; можно и в контейнере):

```bash
cd ~/rom/qassa
KIT=~/rom/qassa-build-kit

# 1) адаптация device tree под QASSA (коммит b46fa99)
git -C device/xiaomi/capricorn am "$KIT/patches/device_xiaomi_capricorn_adapt_for_qassa.patch"

# 2) overlay Settings — device info
mkdir -p device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values
cp "$KIT/patches/device_xiaomi_capricorn_settings_xd_strings.xml" \
   device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values/xd_strings.xml

# 3) DT-фикс для locked bootloader (MIUI8 TZ/devcfg)
git -C kernel/xiaomi/msm8996 apply "$KIT/patches/kernel_xiaomi_msm8996_dt_miui8_layout.patch"

# 4) maintainer vasyomtk в Settings
git -C packages/apps/Settings apply "$KIT/patches/packages_apps_Settings_maintainer_vasyomtk.patch"
```

Если `git am` просит identity:
```bash
git -C device/xiaomi/capricorn config user.name vasyamtk
git -C device/xiaomi/capricorn config user.email vasyamtk320@gmail.com
```

---

## 6. Сборка ROM

### Vanilla (по умолчанию)

```bash
podman exec -it qassa-build bash -lc '
  cd /workspace &&
  source build/envsetup.sh &&
  lunch qassa_capricorn-userdebug &&
  m -j4 qassa
'
```

Результат:
`out/target/product/capricorn/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-<BUILD_DATE>-Vanilla-signed.zip`

### GApps

**ВАЖНО:** перед сменой варианта делать `m installclean`, иначе в выходной
zip попадут остатки APK от предыдущего варианта (проверено: Vanilla после GApps
без installclean весит ~1005 МБ вместо ~610 МБ).

```bash
podman exec -it qassa-build bash -lc '
  cd /workspace &&
  source build/envsetup.sh &&
  export WITH_GAPPS=true &&
  lunch qassa_capricorn-userdebug &&
  m installclean &&
  m -j4 qassa
'
```

Результат:
`out/target/product/capricorn/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-<BUILD_DATE>-GApps-signed.zip`
(~859 МБ после чистой сборки; Vanilla ~610 МБ).

### Пересборка Vanilla после GApps

```bash
podman exec -it qassa-build bash -lc '
  cd /workspace &&
  source build/envsetup.sh &&
  unset WITH_GAPPS &&
  lunch qassa_capricorn-userdebug &&
  m installclean &&
  m -j4 qassa
'
```

Время: холодная сборка — несколько часов; инкрементальная — 15–40 минут.
Для ускорения/снижения нагрузки используйте `-j2`/`-j4`, `taskset -c ...`, `nice`, `ionice`.

---

## 7. Appender для locked bootloader

Для locked Mi 5s установленный `boot`/`recovery` должен заканчиваться 4 КиБ
блоком Appender. Готовый патчер лежит в `scripts/bypass/`.

Проверить образ:
```bash
python3 scripts/bypass/make_appender.py --info boot.img
```

Пропатчить образ:
```bash
python3 scripts/bypass/make_appender.py boot.img boot-appended.img
```

Пропатчить ROM zip целиком (заменить `boot.img` внутри):
```bash
python3 scripts/bypass/patch_rom_zip.py \
  qassa_...-Vanilla-signed.zip \
  qassa_...-Vanilla-signed-appender.zip
```

После установки Magisk/кастомного ядра/другого boot/recovery Appender стирается.
В TWRP перед перезагрузкой:
```bash
cd scripts/bypass
sh patch_boot_after_flash.sh --reboot
```

---

## 8. Locked vs unlocked: DT-фикс и boot

- **Locked bootloader (bypass):** остаётся MIUI8 TZ/devcfg с раскладкой
  `peripheral_region@8ea00000` / `modem_region@88800000`. Поэтому нужен
  DT-фикс ядра (`patches/kernel_xiaomi_msm8996_dt_miui8_layout.patch`) и
  Appender. ROM zip для locked = собранный zip с `boot.img` + Appender.
- **Unlocked bootloader:** DT-фикс **не нужен** — можно установить актуальный
  firmware (V11 TZ/devcfg), где раскладка `peripheral_region@8fe00000` /
  `modem_region@89c00000` совпадает с исходным QASSA boot.
  Для unlocked-сборки либо не применяйте kernel DT-патч (сделайте чистую
  сборку без него), либо возьмите `boot_images/boot-v11-layout.img` без DTfix
  и без Appender. Appender для unlocked не требуется.

Готовые boot-образы для текущей сборки QASSA 1828/1845 (лежат локально в `boot_images/`, не коммитятся в git; также доступны в Telegram-релизе):
- `boot_images/boot-dtfix-miui8-layout-appender.img` — stock QASSA + DTfix + Appender
- `boot_images/boot-v11-layout.img` — исходный V11-layout boot
- `boot_images/magisk-preinit-appender.img` — QASSA + Magisk 31.1 + `PREINITDEVICE=userdata` + Appender
- `boot_images/magisk-before-preinit-appender.img` — предыдущий Magisk boot без preinit (fallback)

---

## 9. Firmware и требования QASSA

`updater-script` QASSA проверяет модем:
```text
xiaomi.verify_modem("2019-10-23 05:59:08") == 1
```
иначе установка прерывается. Поэтому на MIUI8-базе перед ROM нужно прошить
**только** `fw-capricorn-V11-modem-dsp-bt-only.zip` (modem/dsp/bluetooth от
V11.0.2.0.OAGCNXM; `NON-HLOS.bin` → modem, `adspso.bin` → dsp,
`BTFM.bin` → bluetooth). `aboot`/`xbl`/`tz`/`devcfg` он не меняет.

**Никогда не прошивайте полный V11 firmware с `emmc_appsboot.mbn` и `xbl.elf`
на bypass-устройство** — он перезапишет уязвимый `aboot` 2016 и сломает bypass.
Для locked bypass база — MIUI 8 `V8.0.10.0.MAGCNDH` (EDL), уязвимый aboot
2016, пропатченный splash и Appender-TWRP; подробности в `mi5s-capricorn-bl-bypass`.

---

## 10. Магический фикс Magisk 31.1 (PREINITDEVICE)

Проблема на QASSA: Magisk app после прошивки Magisk-patched boot пишет
`Requires additional setup` → «reinstall Magisk within app», в логе
`Magisk: mount: preinit dir not found`. Причина: в ramdisk
`.backup/.magisk` нет строки `PREINITDEVICE=userdata` (офлайн-патч boot не
добавляет её; `magisk --preinit-device` на устройстве возвращает `userdata`).

Проверить/исправить boot-образ на хосте (x86_64 `magiskboot` берётся из APK):
```bash
unzip -o Magisk-v31.1.apk 'lib/x86_64/libmagiskboot.so'
chmod +x lib/x86_64/libmagiskboot.so
MB=$PWD/lib/x86_64/libmagiskboot.so

# входной boot.img — Magisk-patched BLOB без Appender, размер imagesize_actual
$MB unpack boot.img
$MB cpio ramdisk.cpio 'extract .backup/.magisk cfg'
chmod u+rw cfg
python3 - <<'PY'
lines=[l for l in open('cfg').read().splitlines() if not l.startswith('PREINITDEVICE=')]
pos=next((i+1 for i,l in enumerate(lines) if l.startswith('VENDORBOOT=')), len(lines))
lines.insert(pos,'PREINITDEVICE=userdata')
open('cfg','w').write('\n'.join(lines)+'\n')
PY
$MB cpio ramdisk.cpio 'add 000 .backup/.magisk cfg'
$MB repack boot.img boot-preinit.img
python3 scripts/bypass/make_appender.py boot-preinit.img boot-preinit-appender.img
```

Прошить `boot-preinit-appender.img` в TWRP в `boot` и проверить readback
(SHA-256). После перезагрузки `Magisk: mount: preinit dir not found`
исчезает, диалог «reinstall» больше не появляется.
(Готовый образ для этой сборки: `boot_images/magisk-preinit-appender.img`.)

---

## 11. Быстрый чек-лист проверки после сборки

- [ ] `lunch qassa_capricorn-userdebug` → `TARGET_PRODUCT=qassa_capricorn`,
      `OUT_DIR=/workspace/out`.
- [ ] `python3 scripts/bypass/make_appender.py --info <boot>` →
      `appender_at_end: True` для locked-варианта.
- [ ] В `Settings.apk` (`resources.arsc`): `Mi 5S`,
      `Qualcomm Snapdragon 821 (MSM8996)`, `Adreno 530`, `Sony IMX378 12 MP`,
      `1920 × 1080 (FHD)`, `maintainer_name=vasyomtk`.
- [ ] На телефоне: `ls /sys/class/sound` → `card0`, `ls /dev/snd` → PCM,
      `ps -A | grep adsprpcd`, `magisk -v` → `31.1:MAGISK:R (31100)`,
      `logcat | grep preinit` без `preinit dir not found`.

---

## 12. Файлы в репозитории

```text
container/Containerfile              — образ сборки Ubuntu 20.04 + все зависимости
manifests/local_manifest_capricorn.xml — PixelExperience device/vendor/kernel
manifests/manifest_snapshot.xml      — точный снимок ревизий (repo manifest -r)
manifests/manifest_default.xml       — default.xml QASSA-манифеста
patches/                             — device/kernel/Settings патчи и overlay
source/                              — изменённые исходники (для справки/сверки)
scripts/bypass/                      — Appender/bypass-скрипты и документация
scripts/fix_magisk_boot.sh           — автоматизация добавления PREINITDEVICE (см. ниже)
boot_images/                         — готовые boot-образы для этой сборки (локально, вне git)
reference/                           — README/текст релиза для TG-канала
```
