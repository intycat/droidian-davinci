# Железо davinci: что ожидать

Телефон: Xiaomi Mi 9T / Redmi K20, SM7150 (Snapdragon 730), Adreno 618,
6/8 ГБ RAM, 64/128/256 ГБ, 2340x1080 AMOLED, 4000 мАч, без A/B,
pop-up фронтальная камера, UDFPS.

## Матрица подсистем

| Подсистема | Ожидание | Комментарий |
|---|---|---|
| Дисплей / touch | Должно завестись | DRM/MSM + goodix touch; в LOS работает |
| GPU | Должно | Adreno 618, libhybris GLES |
| Wi-Fi | Средне | WCN3990/cnss2, firmware из vendor; часто нужен `/dev/wlan` |
| Modem / RIL | Средне | ofono-binder-plugin; проверить `rmnet`, IPA |
| Звук | Средне | ALSA + audio policy overlay; маршрутизация динамик/наушники |
| Сенсоры | Средне | Qualcomm SSC; `libssc` + `iio-sensor-proxy` |
| Камера | Сложно | Halium 11 camera stack; 3 задние + pop-up фронт |
| Pop-up камера | Сложно | Драйвер `drv8846` есть; нужен userspace-контроль |
| UDFPS | Очень сложно | In-display Goodix; под Halium часто не работает |
| GPS | Средне | gnss HAL + firmware |
| Bluetooth | Сломано в ядре | WCN3990; 4.14-ядро зависает в `hci_power_on` (см. `docs/decisions.md`), по умолчанию выключен |
| NFC | Зависит от региона | Global/CN есть, India — нет |
| Зарядка | Должно | SMB5/QCOM charger, `battery-input-manager` |
| FDE | Должно | dm-crypt + unl0kr; проверить `DM_CRYPT` |

## Полезные источники по железу

- LOS device tree: `device/xiaomi/davinci`, `device/xiaomi/sm6150-common`
- LOS kernel: `arch/arm64/configs/vendor/davinci.config`
- postmarketOS mainline: <https://wiki.postmarketos.org/wiki/Xiaomi_Mi_9T_/_Redmi_K20_(xiaomi-davinci)>
- Старый Ubuntu Touch порт (Halium 10): исходники ricardo-c (ссылки мертвы,
  но код полезен)
- Droidian quirks: `droidian-quirks-*`, `libdroid`, `mobile-settings`

## Моторчик pop-up камеры

В ядре:

```
CONFIG_TI_DRV8846=y
```

В LOS есть HAL/драйвер, который двигает мотор. Для Droidian варианты:

1. Запускать Android HAL через libhybris (если он есть в vendor).
2. Маленький userspace-демон, который дёргает sysfs при старте камеры.
3. Оставить камеру закрытой; открывать вручную (не daily-driver).

Это одна из «фишек» устройства, но не блокер первого boot'а.

## UDFPS

Самый вероятный «незаводимый» узел. Под Halium доступ к fingerprint HAL
затруднён. Возможные пути:

- `libfprint` + vendor goodix firmware (маловероятно);
- Android fingerprint HAL через libhybris (сложно);
- `fpd-unlock` / `fprintd` экспериментально.

Не тратить на это время до того, как заведутся дисплей, сеть и звук.
