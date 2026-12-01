# Решения и обоснование

## 1. Почему Halium 11 / api30

Droidian `apiXX` должен соответствовать **vendor-разделу**, а не версии
LineageOS. У davinci последняя официальная прошивка — MIUI 12.5.2.0
(`V12.5.2.0.RFJCNXM`, Android 11, security patch 2021-10-01). Более нового
vendor'а Xiaomi не выпускала, поэтому:

- vendor = Android 11 → VNDK 30 → `api30` / Halium 11;
- LOS 20/21/22/23 работают поверх этого же A11 vendor'а;
- LOS 17.1 (Android 10) тянул бы `api29` и старые блобы — смысла нет.

Проверка на устройстве: `getprop ro.vndk.version` должен быть `30`.
Если там `33`/`34` — значит на телефоне vendor от другого устройства
(гибридный порт), и это отдельная большая проблема.

## 2. Почему ядро и дерево из LOS 23.2, а не LOS 17

Ядро у davinci — 4.14 во всех ветках. Разница между 20 и 23.2 для Halium
небольшая, но 23.2 — единственная ветка, которая активно обновляется
(сборки идут в ноябре 2026, мейнтейнер ArianK16a).

Плюсы 23.2:

- актуальные правки дисплея, UDFPS, моторчика pop-up камеры;
- блобы из MIUI 12.5.2.0;
- дерево не заброшено.

Риски 23.2:

- Halium-фрагменты/патчи писались под более старые 4.14 — возможно,
  придётся forward-port'ить;
- clang, которым собирается 4.14-openela в 2026, может быть новее, чем
  тулчейны в Droidian (`clang-android-14.0-r450784d` — первый кандидат);
- device tree активно меняется, меньше шансов найти готовые рецепты.

Fallback: если 23.2 не заведётся — `lineage-20` (первая ветка с современным
bring-up davinci; там же появились блобы из MIUI 12.5.2.0). Ядро то же 4.14.

## 3. Почему не кастомный ROM как «база»

Droidian не использует system-раздел ROM'а. Ему нужны только:

1. Halium-совместимое ядро;
2. vendor-раздел (блобы);
3. adaptation-пакет;
4. Droidian rootfs + Halium system image.

crDroid/DerpFest/PixelOS почти всегда форкают LOS device tree и kernel.
Для порта это не даёт преимуществ, а лишние framework-хаки не нужны.
Поэтому источник — чистое официальное дерево LineageOS.

## 4. Dynamic partitions

В LOS 20+ у davinci включены retrofit dynamic partitions:

```
BOARD_SUPER_PARTITION_BLOCK_DEVICES := cust system vendor
BOARD_SUPER_PARTITION_METADATA_DEVICE := system
BOARD_SUPER_PARTITION_SIZE := 6442450944
```

То есть vendor может оказаться **логическим** разделом внутри `super`.
Это надо проверить на устройстве (`/dev/block/by-name`, `mount`, `ro.boot.dynamic_partitions`)
и понять, как его монтирует Halium. У Droidian есть api30-устройства с
dynamic partitions (например, Sony Xperia 5 / bahamut), так что это решаемо,
но потребует внимания при установке.

Порядок установки, скорее всего:

1. Стоковая MIUI 12.5.2.0 (A11) → физический vendor;
2. Проверочный LOS 23.2 (для валидации железа и снятия props);
3. Droidian + adaptation.

Точный порядок и необходимость `fastboot wipe-super` — TODO.

## 5. Что НЕ выбрано

- **Halium 13 / api33** — нет A13 vendor'а; гибридные HyperOS-порты с чужим
  vendor'ом не годятся как база.
- **Halium 10 / api29 + LOS 17.1** — тупиковая ветка; старый UT-порт
  (ricardo-c) умер, ссылки мертвы. Можно использовать только как источник
  идей по железу.
- **mainline / postmarketOS** — другой продукт (не Droidian, нет libhybris
  и Waydroid). У davinci есть живой mainline-порт Adrian'а — полезен для
  понимания железа, но не как база Droidian.
