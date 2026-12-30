# QASSA Sisu v2.4_0.s (Android 10) для Xiaomi Mi 5s (capricorn) — релиз 2026-12-29

Сборка QASSA (Android 10, Community, Vanilla/GApps) для **Xiaomi Mi 5s (capricorn)**
с исправлением звука/ADSP для **залоченного загрузчика с bypass (Appender)**,
плюс варианты прошивок, recovery, boot и инструменты bypass.

---

## 0. Устройство

| Параметр | Значение |
|---|---|
| Устройство | Xiaomi Mi 5s (`capricorn`) |
| Чипсет | Qualcomm Snapdragon 821 (MSM8996) |
| GPU | Adreno 530 |
| Камера | Sony IMX378, 12 Мп |
| Экран | 1920 × 1080 (FHD) |
| ОС | Android 10 (QASSA Sisu v2.4_0.s) |

---

## 1. Главное

В этом релизе исправлена известная проблема «нет звука» на QASSA при
использовании стоковой MIUI8-базы (TZ/devcfg) на Mi 5s:

- **Симптом:** `subsys-pil-tz 9300000.qcom,lpass: adsp: Failed to bring out of reset`,
  `scm_call failed: func id 0x42000205, ret: -1` (`PAS_AUTH_AND_RESET`,
  `SCM_ERROR`), нет `/dev/snd/card0`, `ASoC: platform (null) not registered`,
  `No soundcards found`.
- **Причина:** несовпадение раскладки reserved-memory в DT ядра и ожиданий
  старого MIUI8 TZ/devcfg. В QASSA/Lineage DT было
  `peripheral_region@8fe00000` и `modem_region@89c00000`, а MIUI8 TZ/devcfg
  рассчитан на стоковую Xiaomi-раскладку
  `peripheral_region@8ea00000` + `modem_region@88800000`.
  SLPI (10 МиБ) ещё помещался в разрешённую область, а ADSP (27 МиБ),
  загружавшийся вслед за ним, выходил за границу и не проходил
  `PAS_AUTH_AND_RESET`.
- **Исправление:** в `arch/arm/boot/dts/qcom/msm8996-xiaomi-common.dtsi`
  возвращена стоковая раскладка памяти:
  - `removed_regions@85800000`: size `0x3000000`
  - `peripheral_region@8ea00000`: size `0x2b00000`
  - `modem_region@88800000`: size `0x6200000`
- **Проверено на устройстве:** Android 10 загружается, ADSP поднимается,
  появляются `/sys/class/sound/card0` и `/dev/snd/pcm*`, `adsprpcd` работает,
  `logcat` показывает вывод звука на `speaker` (`low-latency-playback`).
- **Device info в Settings APK:** в шапке `About phone` (xdroid UI) теперь
  отображаются реальные данные устройства (overlay
  `device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values/xd_strings.xml`):
  Device Name `Mi 5S`, Chipset `Qualcomm Snapdragon 821 (MSM8996)`,
  GPU `Adreno 530`, Camera `Sony IMX378 12 MP`, Screen `1920 × 1080 (FHD)`.
  Также в Firmware information отображается maintainer `vasyomtk`
  (`maintainer_name` в `packages/apps/Settings/res/values/qassa_strings.xml`).

Патч DT лежит в `06_PATCHES/msm8996-xiaomi-common-dt-miui8-layout.patch`,
а overlay Settings — в `06_PATCHES/settings_xd_strings_device_info.xml`.

---

## 2. ⚠️ ВАЖНЫЕ ПРЕДУПРЕЖДЕНИЯ

1. **НИКОГДА не прошивайте полный стоковый V11 firmware**
   (`04_FIRMWARE/unsafe_full_stock_V11/fw_capricorn_V11.0.2.0.OAGCNXM.zip`)
   на устройство с bypassAppender: в нём есть `emmc_appsboot.mbn` и `xbl.elf`,
   которые перезапишут уязвимый `aboot`/`abootbak` (2016) и сломают bypass.
   Этот файл лежит в релизе только как справочный/для разблокированных
   устройств и восстановления через EDL.
2. **`EXPERIMENTAL_fw-capricorn-V11-no-aboot-xbl.zip`** не прошивает
   `aboot`/`abootbak`/`xbl`/`xblbak`, но обновляет `tz`, `hyp`, `devcfg`,
   `keymaster`, `cmnlib`, `cmnlib64`, `rpm`, `lksecapp`, `pmic`, `modem`,
   `dsp`, `bluetooth`, `logo`. Это **экспериментальный** вариант: в данном
   релизе он не тестировался. Если его использовать, то он меняет TZ/devcfg
   на V11, а V11 TZ/devcfg ожидает V11-раскладку памяти
   (`modem 0x89c00000` / `peripheral 0x8fe00000`), то есть его нужно
   комбинировать с `03_BOOT/boot-v11-layout-appender.img`, а не с DTfix-boot.
   Риск: несовместимость V11 TZ с оставшимся старым XBL/aboot не проверялась.
3. **QASSA ROM проверяет версию модема** в `updater-script`:
   `xiaomi.verify_modem("2019-10-23 05:59:08") == 1`, иначе установка
   прерывается с ошибкой E3004. Поэтому перед прошивкой ROM на MIUI8-базе
   нужно прошить `04_FIRMWARE/fw-capricorn-V11-modem-dsp-bt-only.zip`
   (только modem/dsp/bluetooth, без aboot/xbl/TZ).
4. **Appender:** после прошивки ROM с нашим Appender-патчем `boot` уже
   содержит 4 КиБ блок `30 83 19 89 64 ...` в конце. Если вы после ROM
   прошиваете **Magisk, кастомное ядро или другой boot/recovery**, Appender
   стирается. В этом случае перед перезагрузкой обязательно запустите
   `05_BYPASS/tools/patch_boot_after_flash.sh` из TWRP (или используйте
   готовый Appender-patched boot из `03_BOOT`).
5. **Проверка подписи ZIP в TWRP:** для patched ZIP-ов отключите
   «Zip signature verification» — после замены `boot.img` подпись ZIP
   становится недействительной (TWRP по умолчанию её и так не проверяет).
6. **DT-фикс нужен только для locked bootloader (bypass).** На locked-устройстве
   нельзя полноценно обновить firmware (V11 `aboot`/`xbl`/TZ/devcfg), поэтому
   остаётся MIUI8 TZ/devcfg с раскладкой `8ea00000/88800000` — под неё и сделан
   DT-фикс. На **unlocked bootloader** DT-фикс не нужен: там можно прошить
   актуальный firmware (включая V11 TZ/devcfg), и используется исходная
   V11-раскладка boot (`8fe00000/89c00000`).
7. **Проприетарные файлы:** прошивки Xiaomi/MIUI (включая MIUI8-базу)
   не входят в релиз, используйте свои законно полученные файлы.

---

## 3. Состав релиза

### 01_ROM/

| Файл | Назначение | Статус |
|---|---|---|
| `locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed-dtfix-appender.zip` | Vanilla, **boot с DT-фиксом + Appender** для залоченного загрузчика; Settings с device info и maintainer `vasyomtk` | ✅ собрано, device info проверен в APK |
| `unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed.zip` | Vanilla, **без DT-фикса и Appender** (исходная V11-раскладка boot), для разблокированного загрузчика; Settings с device info | ✅ собрано |
| `locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed-dtfix-appender.zip` | **GApps**, DT-фикс + Appender, для locked bootloader; Settings с device info и maintainer `vasyomtk` | ✅ собрано, Settings проверен в APK |
| `unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed.zip` | **GApps**, без DT-фикса и Appender (V11-раскладка boot), для unlocked bootloader; Settings с device info | ✅ собрано |

GApps-сборка весит ~859 МБ после чистой сборки (Vanilla ~610 МБ). Device info в Settings APK
проверен в собранном `Settings.apk`: строки `Mi 5S`,
`Qualcomm Snapdragon 821 (MSM8996)`, `Adreno 530`, `Sony IMX378 12 MP`,
`1920 × 1080 (FHD)` и `maintainer_name=vasyomtk` присутствуют в
`resources.arsc`.

### 02_RECOVERY/

- `twrp-3.7.0_9-0-capricorn-appender.img` — TWRP 3.7.0_9-0 с Appender
  (для залоченного загрузчика, проверено в работе).
- `twrp-3.7.0_9-0-capricorn.img` — тот же TWRP без Appender
  (для разблокированного загрузчика / ручного патча).

### 03_BOOT/

- `boot-dtfix-miui8-layout-appender.img` — текущий рабочий boot:
  DT-фикс под MIUI8 TZ/devcfg + Appender. SHA-256
  `836bd6c6b6749f85b000f5b4d00b95cc523ca91cd94de67cb0f9ae2bab62c473`.
- `boot-dtfix-miui8-layout.img` — тот же boot без Appender.
- `boot-v11-layout-appender.img` — старый boot с V11-раскладкой
  (`8fe00000/89c00000`) + Appender. Нужен только для пары с V11 TZ/devcfg
  (например, при экспериментальном `no-aboot-xbl` firmware); с MIUI8 TZ
  ADSP на нём не проходит авторизацию.
- `boot-v11-layout.img` — тот же boot с V11-раскладкой без Appender
  (для unlocked bootloader; он же исходный boot из Vanilla ROM).

### 04_FIRMWARE/

| Файл | Что делает | Статус |
|---|---|---|
| `fw-capricorn-V11-modem-dsp-bt-only.zip` | Прошивает **только** `NON-HLOS.bin` → modem, `adspso.bin` → dsp, `BTFM.bin` → bluetooth. Не трогает aboot/xbl/TZ/devcfg. Нужен для прохождения проверки модема QASSA. | ✅ проверено, стоит на устройстве |
| `EXPERIMENTAL_fw-capricorn-V11-no-aboot-xbl.zip` | V11 firmware без `aboot`/`abootbak`/`xbl`/`xblbak` (TZ, hyp, devcfg, keymaster, cmnlib*, rpm, lksecapp, pmic, modem, dsp, bt, logo). | ⚠️ экспериментально, не тестировалось |
| `unsafe_full_stock_V11/fw_capricorn_V11.0.2.0.OAGCNXM.zip` | Полный стоковый V11 flashable ZIP, **включая aboot/xbl** | ☠️ НЕ прошивать на bypass-устройстве |

Внутренние SHA-256 файлов из `fw-capricorn-V11-modem-dsp-bt-only.zip`:
- `NON-HLOS.bin`: `835086d7b1f40e3d744aae30766be5cda9e6e4ca28ccfe536dc8bda4dbf81905`
- `adspso.bin`: `3dc2298701f8ef878f0621616b3532fe26208c0057a5aba7c52af03cbcaf7c03`
- `BTFM.bin`: `e67ee44bd39ff576b3b06bc8be954312078f956e6110b485bded56f57e677213`

### 05_BYPASS/

Инструменты и файлы для bypass залоченного загрузчика (Appender):

- `aboot_2016_2MB.bin` — уязвимый aboot из MIUI 8 `V8.0.10.0.MAGCNDH`,
  дополненный до 2 МиБ.
- `splash-patched-32m.bin` — splash с magic `19890604`, 32 МиБ.
- `loader.elf` — Firehose programmer `prog_ufs_firehose_8996_ddr.elf`.
- `tools/` — скрипты `make_appender.py`, `patch_boot_after_flash.sh`,
  `patch_rom_zip.py`, `make_fw_subset.py`, `prepare_aboot.py`,
  `prepare_from_fastboot_rom.sh`, `flash_edl_bypass.sh`, `flash_full_miui8.sh`,
  `patch_splash.py`.
- `BYPASS_README_EN.md`, `docs/`, `CREDITS.md`, `LICENSE` — оригинальная
  документация и лицензия bypass-проекта.

Требуемая база для bypass (не входит в релиз):
`capricorn_images_V8.0.10.0.MAGCNDH_20160805.0000.29_6.0_cn`
(архив `..._49ab3a5120.tgz`, SHA-256 `76b8589c4a842d26e2fe87b4d6a0fcf4b3a17177567114cd1ed42069255ff34b`).
Полная процедура — в `05_BYPASS/BYPASS_README_EN.md`:
EDL-прошивка полного MIUI8 → `aboot`/`splash`/Appender-TWRP → TWRP.
Не заменяйте `aboot` на более новый: bypass работает только с уязвимым
`emmc_appsboot.mbn` 2016 года.

### 06_PATCHES/

- `msm8996-xiaomi-common-dt-miui8-layout.patch` — git-патч к ядру
  `kernel/xiaomi/msm8996` (файл
  `arch/arm/boot/dts/qcom/msm8996-xiaomi-common.dtsi`), возвращающий
  MIUI8-раскладку reserved-memory.
- `settings_xd_strings_device_info.xml` — overlay для
  `device/xiaomi/capricorn/overlay/packages/apps/Settings/res/values/xd_strings.xml`
  со значениями device info. Maintainer меняется в
  `packages/apps/Settings/res/values/qassa_strings.xml`:
  `<string name="maintainer_name">vasyomtk</string>`.

---

## 4. Установка (проверенный путь для locked bootloader + bypass)

Предполагается, что на телефоне уже установлен bypass (MIUI8-база,
уязвимый aboot 2016, пропатченный splash, TWRP с Appender).

1. Загрузитесь в **TWRP 3.7.0_9-0** (`Vol Up + Power` при включении).
2. Прошейте firmware только с modem/dsp/bluetooth:
   `04_FIRMWARE/fw-capricorn-V11-modem-dsp-bt-only.zip`.
   Это нужно для проверки модема QASSA (`xiaomi.verify_modem`).
   `aboot`, `xbl`, `tz`, `devcfg` при этом не меняются.
3. Прошейте ROM:
   `01_ROM/locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed-dtfix-appender.zip`
   (или GApps-вариант, если он есть в релизе).
   Внутри уже лежит `boot.img` с DT-фиксом и Appender, поэтому отдельно
   патчить boot после установки ROM не нужно.
4. Перезагрузитесь в систему.
5. Проверка звука:
   - в Android должен появиться звук;
   - при наличии root/adb:
     ```sh
     ls /sys/class/sound          # должен быть card0
     ls /dev/snd                  # должны быть pcmC0D* / controlC0
     ps -A | grep adsprpcd        # процесс должен быть запущен
     ls -l /dev/adsprpc-smd
     ```
   - в `logcat` при воспроизведении:
     `audio_hw_primary: start_output_stream ... low-latency-playback ... snd_device(2: speaker)`.

Если вы уже на QASSA, но со старым boot без DT-фикса, можно просто
прошить `03_BOOT/boot-dtfix-miui8-layout-appender.img` в раздел `boot`
через TWRP (`dd`), либо перепрошить ROM из этого релиза.

Команда для ручной прошивки boot из TWRP (только для понимания, делать
аккуратно; файл уже с Appender):
```sh
adb push boot-dtfix-miui8-layout-appender.img /tmp/boot.img
adb shell 'dd if=/tmp/boot.img of=/dev/block/bootdevice/by-name/boot bs=4096 conv=fsync; sync'
# проверить readback sha256 (см. раздел 6)
```
Помните: раздел `boot` — 64 МиБ, а образ 15 МиБ; `dd` пишет только
файл, а не обнуляет весь раздел. Главное — последние записанные байты
должны содержать Appender.

После прошивки Magisk/кастомного ядра:
```sh
# в TWRP, из папки 05_BYPASS
ADB=/usr/bin/adb sh tools/patch_boot_after_flash.sh --reboot
# или без --reboot, затем перезагрузка вручную
```

---

## 5. Технические подробности

- Устройство: Xiaomi Mi 5s (`capricorn`), MSM8996.
- Android: 10, QASSA `Sisu v2.4_0.s`, сборка
  `qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed`;
  maintainer в Settings: `vasyomtk`.
- Ядро: `3.18.124-JonasCardoso@FloppyKernel-HMP-Q+` (ветка `ten`).
- Источники (по состоянию на сборку):
  - `device/xiaomi/capricorn` — PixelExperience-Devices, ветка `ten`,
    адаптирован под QASSA (коммит `b46fa99`)
  - `device/xiaomi/msm8996-common` — PixelExperience-Devices, ветка `ten-3.18.x`
  - `kernel/xiaomi/msm8996` — PixelExperience-Devices, ветка `ten`
  - `vendor/xiaomi` — PixelExperience-Blobs `vendor_xiaomi_msm8996_common`, ветка `ten`
- Сборка ROM:
  ```sh
  source build/envsetup.sh
  lunch qassa_capricorn-userdebug
  m -j4 qassa
  # GApps-вариант: export WITH_GAPPS=true перед lunch
  ```
- Appender: 4 КиБ блок пишется по смещению `imagesize_actual` из заголовка
  Android boot image (`make_appender.py`). Для `boot-dtfix-miui8-layout-appender.img`:
  `imagesize_actual=0xec5000`, итоговый размер `0xec6000`.
- Причина ADSP-ошибки:
  - старый `boot` (V11-раскладка): `modem_region@89c00000`,
    `peripheral_region@8fe00000..0x92900000`;
  - MIUI8 TZ/devcfg: `modem_region@88800000`,
    `peripheral_region@8ea00000..0x91500000`;
  - SLPI грузился с `0x8fe00000` в `0x90800000` и ещё попадал в
    разрешённую область MIUI8; ADSP грузился с `0x90800000` в
    `0x92300000` и выходил за `0x91500000`, после чего
    `PAS_AUTH_AND_RESET` возвращал `SCM_ERROR`.
- После DT-фикса `peripheral_region@8ea00000` размер `0x2b00000`;
  SLPI/ADSP укладываются в разрешённую область, ADSP проходит
  авторизацию, регистрируется `snd_soc` карта `sound-9335`.

---

## 6. SHA-256 основных файлов

Полный список — в `SHA256SUMS.txt` (генерируется по всем файлам релиза).

| Файл | SHA-256 |
|---|---|
| `01_ROM/locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed-dtfix-appender.zip` | `f7839e759f45cd69a1661795cc9ef7186231157e15d83ef8d0ea4e965a47b616` |
| `01_ROM/unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed.zip` | `9c75087445fde5133f674e6039e10aad3c0d60dfa04ef1886dda71ed30e29b13` |
| `01_ROM/locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed-dtfix-appender.zip` | `e1cc308cdb467144240d966ea75805bcd7e341e98171f0531726410b8e57050a` |
| `01_ROM/unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed.zip` | `879b6522976766739e47e793f54f1136d9a73b42dd69bec44a91b54ef4a8af93` |
| `03_BOOT/boot-v11-layout.img` | `8ecd6320adfbfc210eebd379e11ce5aed512b9863ee6a6fc790d29cc391016de` |
| `02_RECOVERY/twrp-3.7.0_9-0-capricorn-appender.img` | `cd626a37bc82f1058043e35fa132f77b955644bcc21c98b998a86cb417535f07` |
| `03_BOOT/boot-dtfix-miui8-layout-appender.img` | `836bd6c6b6749f85b000f5b4d00b95cc523ca91cd94de67cb0f9ae2bab62c473` |
| `03_BOOT/boot-dtfix-miui8-layout.img` | `038ef29830417aae882eae3ac3457b7f058f0cd34cb3fa72bcf671fcff3f3721` |
| `03_BOOT/boot-v11-layout-appender.img` | `a32fb399e07ea0b0e5c56509e41c8a2b9f8d39ff11d3d2b0454256a2c481d1cf` |
| `04_FIRMWARE/fw-capricorn-V11-modem-dsp-bt-only.zip` | `57c8cffa193313bfdcf10a556d44817f7a766c2d250c87f18d0545ff9ca8585e` |
| `04_FIRMWARE/EXPERIMENTAL_fw-capricorn-V11-no-aboot-xbl.zip` | `05f2734fa81a0725f7b94cdc56380b158d9c1243f34ec7dd338d0cf68f4f9093` |
| `04_FIRMWARE/unsafe_full_stock_V11/fw_capricorn_V11.0.2.0.OAGCNXM.zip` | `b485b6db3bd7c367e6a83b9ffc77c37bd1c9bfda81f0e63611a94e1056314020` |
| `05_BYPASS/aboot_2016_2MB.bin` | `dec0ec826c93d00f1c2406be9cc00d6e78824af39f03e26245f02b55587deaed` |
| `05_BYPASS/splash-patched-32m.bin` | `148fa455fb8a685eb8731e72047f4e6ce74d7cb69305dfb8f8e7d05c2f05a720` |
| `05_BYPASS/loader.elf` | `2dde12f09b1217dbbd53860dd9145326a394bf6942131e440c161d9a13dc43dd` |

---

## 7. Известные ограничения

- **Сканер отпечатка пальца:** в предыдущих тестах TZ не запускал
  fingerprint TA (`QSEECOM: __qseecom_load_fw: scm_call to load failed`,
  `result ffffffe0`, `qbt1000_ioctl: Fingerprint Trusted App failed to load`).
  На текущем DTfix-boot отдельно не перепроверялся; если отпечаток нужен,
  проверяйте и готовьте отдельный фикс (`lksecapp`/TZ/TA).
- **V11 `no-aboot-xbl` firmware:** см. предупреждение в разделе 2.
- **Полный V11 stock firmware:** категорически не для bypass-устройства.
- Остальные модули (камера, Wi-Fi, Bluetooth, RIL, сенсоры, NFC)
  специально не тестировались в этом релизе; звук и загрузка проверены.

---

## 8. Благодарности

- `xaacnz` и `saurabh6377` — идея и исследования Appender bypass.
- Сообществу PixelExperience / QASSA / LineageOS за исходники.
- Всем, кто тестировал и помогал с отладкой ADSP/TZ.

Лицензии на скрипты bypass и оригинальную документацию — в
`05_BYPASS/LICENSE` и `05_BYPASS/CREDITS.md`. Прошивки и бинарные блобы
Xiaomi/Qualcomm остаются собственностью их правообладателей.
