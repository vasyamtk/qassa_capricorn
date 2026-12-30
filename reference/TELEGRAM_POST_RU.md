# Пост для Telegram-канала (готовый текст)

Ниже 3 сообщения: основное, состав релиза, установка/предупреждения.
Можно публиковать подряд или собрать в одно сообщение (лимит Telegram —
4096 символов на сообщение).

---

## Пост 1/3 — Анонс

**QASSA Sisu v2.4_0.s (Android 10) для Xiaomi Mi 5s (capricorn) — сборка с исправленным звуком для залоченного загрузчика (Appender bypass)**

📱 **Устройство:** Xiaomi Mi 5s (`capricorn`)
▫️ Чипсет: Qualcomm Snapdragon 821 (MSM8996)
▫️ GPU: Adreno 530
▫️ Камера: Sony IMX378, 12 Мп
▫️ Экран: 1920 × 1080 (FHD)
▫️ ОС: Android 10 (QASSA Sisu v2.4_0.s)

Собрал свежую QASSA для Mi 5s на базе PixelExperience 10 и починил главную проблему — **отсутствие звука** на устройствах с bypass залоченного загрузчика.

Что было не так:
▫️ `adsprpcd` не поднимался, звуковой карты не было;
▫️ в ядре: `adsp: Failed to bring out of reset`, `scm_call failed: func id 0x42000205, ret: -1`;
▫️ причина — несовпадение раскладки reserved-memory в DT ядра (`peripheral_region@8fe00000` / `modem_region@89c00000`) с ожиданиями старого MIUI8 TZ/devcfg (`8ea00000` / `88800000`). ADSP выходил за разрешённую область и не проходил `PAS_AUTH_AND_RESET`.

Что исправлено:
▫️ в `msm8996-xiaomi-common.dtsi` возвращена стоковая Xiaomi-раскладка памяти;
▫️ ADSP проходит авторизацию, появляется `/sys/class/sound/card0`, работают `/dev/snd/pcm*`, `adsprpcd` и вывод звука на динамик.

Также добавлен device info в Settings APK (шапка «О телефоне»), maintainer: vasyomtk:
▫️ Device Name: Mi 5S
▫️ Chipset: Qualcomm Snapdragon 821 (MSM8996)
▫️ GPU: Adreno 530
▫️ Camera: Sony IMX378 12 MP
▫️ Screen: 1920 × 1080 (FHD)

Проверено на Mi 5s:
✅ загрузка Android 10;
✅ звук (динамик, `low-latency-playback`, `snd_device(2: speaker)`);
✅ MIUI 11 modem/dsp/bluetooth + MIUI8 TZ/devcfg (без замены aboot);
✅ загрузчик остался залоченным, Appender на месте.

В релизе:
▫️ ROM Vanilla и GApps: для locked bootloader (DT-фикс + Appender) и для unlocked (без DT-фикса);
▫️ device info в Settings APK + maintainer vasyomtk;
▫️ TWRP 3.7.0_9-0 (Appender и обычный);
▫️ boot-образы: DTfix + Appender, DTfix без Appender, старый V11-layout;
▫️ firmware: только modem/dsp/bt от V11 (безопасный), экспериментальный V11 без aboot/xbl, полный V11 (НЕ для bypass!);
▫️ bypass-инструменты и патч ядра.

Подробное описание, инструкция и SHA-256 — в README и `SHA256SUMS.txt`.
Автор сборки: [ваш ник / канал]

---

## Пост 2/3 — Что качать

**Состав релиза QASSA Mi 5s (capricorn), 2026-12-29**

📱 Mi 5s: MSM8996 (Snapdragon 821) · Adreno 530 · Sony IMX378 12 Мп · 1920×1080 FHD

📦 **ROM**
▫️ `01_ROM/locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed-dtfix-appender.zip` — **Vanilla, для locked bootloader с bypass** (DT-фикс + Appender уже внутри; Settings APK с device info; maintainer: vasyomtk). ✅
▫️ `01_ROM/unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1828-Vanilla-signed.zip` — Vanilla без DT-фикса и Appender (unlocked bootloader, исходная V11-раскладка boot; Settings с device info и maintainer vasyomtk). ✅
▫️ `01_ROM/locked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed-dtfix-appender.zip` — **GApps**, DT-фикс + Appender (locked bootloader), Settings с device info, maintainer vasyomtk. ~859 МБ.
▫️ `01_ROM/unlocked_bootloader/qassa_Sisu-v2.4_0.s-COMMUNITY-capricorn-20261229-1845-GApps-signed.zip` — **GApps**, без DT-фикса и Appender (V11-раскладка boot), для unlocked bootloader, Settings с device info и maintainer vasyomtk.

🛠 **Recovery и boot**
▫️ `02_RECOVERY/twrp-3.7.0_9-0-capricorn-appender.img` — TWRP с Appender.
▫️ `02_RECOVERY/twrp-3.7.0_9-0-capricorn.img` — TWRP без Appender.
▫️ `03_BOOT/boot-dtfix-miui8-layout-appender.img` — рабочий boot с DT-фиксом и Appender.
▫️ `03_BOOT/boot-dtfix-miui8-layout.img` — то же без Appender.
▫️ `03_BOOT/boot-v11-layout-appender.img` — старый boot под V11-раскладку (для пары с V11 TZ/devcfg).
▫️ `03_BOOT/boot-v11-layout.img` — boot с V11-раскладкой без Appender (unlocked bootloader).

📶 **Firmware**
▫️ `04_FIRMWARE/fw-capricorn-V11-modem-dsp-bt-only.zip` — **безопасный вариант**: только modem/dsp/bluetooth от V11. Обязателен для прохождения проверки модема QASSA. ✅ проверено.
▫️ `04_FIRMWARE/EXPERIMENTAL_fw-capricorn-V11-no-aboot-xbl.zip` — V11 без aboot/xbl (TZ, hyp, devcfg и т.д.). ⚠️ экспериментальный, не тестировался; требует V11-layout boot.
▫️ `04_FIRMWARE/unsafe_full_stock_V11/fw_capricorn_V11.0.2.0.OAGCNXM.zip` — полный V11 с aboot/xbl. ☠️ **НЕ прошивать на bypass-устройстве** — сломает bypass!

🔓 **Bypass**
▫️ `05_BYPASS/` — `aboot_2016_2MB.bin`, `splash-patched-32m.bin`, `loader.elf`, скрипты Appender, оригинальный README и docs.
▫️ `06_PATCHES/msm8996-xiaomi-common-dt-miui8-layout.patch` — патч ядра для сборки.

SHA-256 основных файлов:
▫️ Vanilla locked (DTfix+Appender): `f7839e759f45cd69a1661795cc9ef7186231157e15d83ef8d0ea4e965a47b616`
▫️ Vanilla unlocked (без DTfix): `9c75087445fde5133f674e6039e10aad3c0d60dfa04ef1886dda71ed30e29b13`
▫️ GApps locked (DTfix+Appender): `e1cc308cdb467144240d966ea75805bcd7e341e98171f0531726410b8e57050a`
▫️ GApps unlocked (без DTfix): `879b6522976766739e47e793f54f1136d9a73b42dd69bec44a91b54ef4a8af93`
▫️ boot DTfix+Appender: `836bd6c6b6749f85b000f5b4d00b95cc523ca91cd94de67cb0f9ae2bab62c473`
▫️ TWRP Appender: `cd626a37bc82f1058043e35fa132f77b955644bcc21c98b998a86cb417535f07`
▫️ modem/dsp/bt V11: `57c8cffa193313bfdcf10a556d44817f7a766c2d250c87f18d0545ff9ca8585e`

Полный список — в `SHA256SUMS.txt` и `README_RU.md`.

---

## Пост 3/3 — Установка и предупреждения

**Установка QASSA Mi 5s (locked bootloader + Appender bypass)**

Предполагается, что bypass уже установлен: MIUI8-база `V8.0.10.0.MAGCNDH` (EDL), уязвимый `aboot` 2016, пропатченный splash, TWRP с Appender. Подробно — в `05_BYPASS/BYPASS_README_EN.md`.

1. Загрузиться в TWRP 3.7.0_9-0.
2. Прошить `04_FIRMWARE/fw-capricorn-V11-modem-dsp-bt-only.zip` (только modem/dsp/bt; нужно для проверки модема QASSA). `aboot`/`xbl`/`tz` не меняются.
3. Прошить `01_ROM/locked_bootloader/qassa_...-Vanilla-signed-dtfix-appender.zip` (или GApps-вариант).
4. Перезагрузиться в систему. `boot.img` уже с DT-фиксом и Appender.
5. Проверить звук: должен появиться `/sys/class/sound/card0`, `/dev/snd/pcm*`, процесс `adsprpcd`.

⚠️ **Важно:**
▫️ DT-фикс нужен **только для locked bootloader**: на locked-устройстве нельзя полноценно обновить firmware (V11 aboot/xbl/TZ), поэтому остаётся MIUI8 TZ/devcfg. На unlocked bootloader DT-фикс не нужен — используйте unlocked-сборку с V11-раскладкой и актуальным firmware.
▫️ После прошивки ROM с Appender можно перезагружаться.
▫️ Если после ROM прошиваете **Magisk / кастомное ядро / другой boot/recovery** — Appender стирается! Перед перезагрузкой запустите в TWRP `05_BYPASS/tools/patch_boot_after_flash.sh` (есть в релизе).
▫️ **Не прошивайте полный V11 firmware** (`unsafe_full_stock_V11/...`) на bypass-устройство — он перезапишет уязвимый `aboot` и убьёт bypass.
▫️ В TWRP отключите Zip signature verification для patched ZIP (подпись изменена).
▫️ Если аппарат уже на QASSA без фикса — можно прошить только `03_BOOT/boot-dtfix-miui8-layout-appender.img` в раздел `boot` из TWRP.

Известные ограничения:
▫️ Отпечаток пальца отдельно не проверялся/ранее TZ не запускал fingerprint TA (ошибка `TZ_OS_APP_START`) — для него нужен отдельный фикс.
▫️ Камера/Wi-Fi/BT/RIL/сенсоры специально не тестировались в этом релизе.

Проверка:
```sh
ls /sys/class/sound        # card0
ls /dev/snd                # pcmC0D*, controlC0
ps -A | grep adsprpcd      # должен быть запущен
```
