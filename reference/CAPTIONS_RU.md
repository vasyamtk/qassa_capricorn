# Краткие подписи к файлам для загрузки в Telegram

- `qassa_...-Vanilla-signed-dtfix-appender.zip` — QASSA Sisu v2.4_0.s Android 10 для Mi 5s (capricorn), Vanilla, с исправлением звука/ADSP (DT-фикс), device info в Settings, maintainer vasyomtk и Appender для залоченного загрузчика. Прошивать в TWRP 3.7.0_9-0; проверка подписи ZIP должна быть выключена.
- `qassa_...-Vanilla-signed.zip` — Vanilla без DT-фикса и Appender (исходная V11-раскладка boot), для разблокированного загрузчика; Settings с device info, maintainer vasyomtk.
- `qassa_...-GApps-signed-dtfix-appender.zip` — QASSA Sisu v2.4_0.s Android 10 для Mi 5s, GApps, с исправлением звука/ADSP (DT-фикс), device info в Settings, maintainer vasyomtk и Appender для залоченного загрузчика (~859 МБ).
- `qassa_...-GApps-signed.zip` — GApps без DT-фикса и Appender (исходная V11-раскладка boot), для unlocked bootloader; Settings APK с device info, maintainer vasyomtk.
- `twrp-3.7.0_9-0-capricorn-appender.img` — TWRP 3.7.0_9-0 для Mi 5s с Appender (locked bootloader).
- `twrp-3.7.0_9-0-capricorn.img` — TWRP 3.7.0_9-0 без Appender (unlocked bootloader).
- `boot-dtfix-miui8-layout-appender.img` — boot-образ с DT-фиксом под MIUI8 TZ/devcfg и Appender; можно прошить отдельно в раздел boot через TWRP.
- `boot-dtfix-miui8-layout.img` — тот же boot без Appender.
- `boot-v11-layout-appender.img` — старый boot с V11-раскладкой памяти и Appender (только для пары с V11 TZ/devcfg).
- `boot-v11-layout.img` — boot с V11-раскладкой памяти без Appender (для unlocked bootloader).
- `fw-capricorn-V11-modem-dsp-bt-only.zip` — безопасный firmware-патч: только modem, dsp и bluetooth от MIUI V11.0.2.0.OAGCNXM; не меняет aboot/xbl/TZ. Нужен для прохождения проверки модема QASSA.
- `EXPERIMENTAL_fw-capricorn-V11-no-aboot-xbl.zip` — экспериментальный firmware V11 без aboot/xbl (TZ, hyp, devcfg, keymaster, cmnlib, rpm, lksecapp, modem, dsp, bt, logo). Не тестировался; требует V11-layout boot.
- `fw_capricorn_V11.0.2.0.OAGCNXM.zip` — полный стоковый V11 firmware с aboot/xbl. НЕ прошивать на bypass-устройство — перезапишет уязвимый aboot и сломает bypass.
- `aboot_2016_2MB.bin` — уязвимый aboot из MIUI8 V8.0.10.0.MAGCNDH, дополненный до 2 МиБ.
- `splash-patched-32m.bin` — пропатченный splash (magic 19890604), 32 МиБ.
- `loader.elf` — Firehose loader для EDL.
- `msm8996-xiaomi-common-dt-miui8-layout.patch` — патч ядра QASSA, возвращающий MIUI8-раскладку reserved-memory для работы ADSP/звука.
- `settings_xd_strings_device_info.xml` — overlay Settings для device info (Mi 5S, Snapdragon 821/MSM8996, Adreno 530, IMX378 12 MP, 1920×1080 FHD).
