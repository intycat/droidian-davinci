# Решения и обоснование

## 1. Почему Halium 11 / api30

Droidian `apiXX` должен соответствовать **vendor-разделу**, а не версии
LineageOS. У davinci последний официальный vendor — Android 11:
китайская MIUI `V12.5.2.0.RFJCNXM` (2021-10-01) и глобальная
`V12.1.4.0.RFJMIXM`. Более нового vendor'а Xiaomi не выпускала, поэтому:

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

В LOS 20+ у davinci включены **retrofit** dynamic partitions — это важный нюанс:

```
BOARD_SUPER_PARTITION_BLOCK_DEVICES := cust system vendor
BOARD_SUPER_PARTITION_METADATA_DEVICE := system
BOARD_SUPER_PARTITION_SIZE := 6442450944
```

То есть это не «обычный» `super`-раздел, а супер-раздел, собранный из
физических `cust` + `system` + `vendor`, с метаданными в `system`. После
установки LOS 20+/crDroid физический `vendor` больше не содержит файловую
систему — он является частью пула, а `/vendor` монтируется как
`/dev/block/dm-*` (device-mapper).

Halium 11 умеет работать с dynamic partitions через
[`parse-android-dynparts`](https://github.com/droidian/parse-android-dynparts),
но его initramfs-хук ищет один `/dev/disk/by-partlabel/super`. Для
retrofit-схемы (super из нескольких физических разделов) это не гарантирует
работу: метаданные лежат в `system`, а не в отдельном `super`.

### Рекомендуемый путь для davinci

Перед установкой Droidian вернуть **стоковую MIUI 12.5.2.0 (A11)** fastboot-ром
(для глобального Mi 9T — `V12.1.4.0.RFJMIXM`, см. `docs/image.md`).
Она восстанавливает исходную таблицу разделов: `cust`, `system`, `vendor`
снова физические, `vendor` содержит блобы. Droidian не использует `system`
раздел (его Android system image живёт в userdata), поэтому dynamic
partitions ему не нужны.

Порядок:

1. Fastboot ROM MIUI 12.5.2.0 (A11) → физический vendor, чистый раздел.
2. Проверить, что vendor снова A11: `ro.vndk.version=30`,
   `ro.vendor.build.version.sdk=30`, `ro.build.version.release=11`,
   а `by-name/vendor` указывает на физический `sdaN`.
   (`/vendor` при этом может остаться `dm-*` из-за dm-verity — это нормально.)
3. Прошить Droidian boot/rootfs + adaptation.

Альтернатива, если хочется остаться на LOS 20+/crDroid: патчить initramfs
Halium под retrofit (парсить метаданные из `system`, создавать dm-linear
по `cust/system/vendor`). Это отдельная нетривиальная работа; начинать с неё
не стоит.

Точный порядок установки и необходимость `fastboot wipe-super` — TODO после
дампa `device-info/`.

### Подтверждение на устройстве (2026-12-02)

`device-info/` с crDroid (Android 16) подтвердил retrofit-схему:

- `ro.boot.dynamic_partitions=true`, `androidboot.super_partition=system`,
  `ro.boot.slot_suffix` пуст (A-only), загрузчик разблокирован
  (`verifiedbootstate=orange`);
- `/vendor` = `/dev/block/dm-1` (erofs), `/system` = `dm-0`, `/product` = `dm-2`,
  `/odm` = `dm-3`; `by-name/super` отсутствует;
- vendor собран в составе crDroid: `ro.vendor.build.version.sdk=36`,
  `ro.vendor.build.version.release=16`, `ro.vendor.build.security_patch=2021-10-01`;
- **`ro.vndk.version` пустой**, `ro.board.api_level=202504`,
  `ro.vendor.api_level=28`.

Вывод не изменился: для Halium api30 нужен стоковый A11 vendor
(`ro.vndk.version=30`), поэтому перед прошивкой Droidian восстанавливаем
MIUI A11 fastboot-ром (глобальный `V12.1.4.0.RFJMIXM`). После восстановления
повторить `collect-device-info.sh` и проверить `ro.vndk.version=30`,
`ro.vendor.build.version.sdk=30`; физический `vendor` должен снова
монтироваться и содержать файлы. `dm-*` в `mount` — не показатель:
Android монтирует и стоковый vendor через dm-verity.

## 5. Почему fastboot-образ, а не recovery-zip

Официальный generic `rootfs-api30` zip ставится из TWRP: он кладёт
`rootfs.img` **файлом** в `/data` и создаёт симлинк `android-rootfs.img`.
Это рабочий путь, но у davinci `recovery` — отдельный раздел всего 64 MiB,
и держать TWRP ради установки неудобно.

`scripts/build-image-docker.sh` собирает штатный fastboot-образ
(`type: image`): LVM-группа `droidian` на разделе `userdata`
(`droidian-rootfs`, `-persistent`, `-reserved`), поддерживается FDE.
Прошивка — `flash_all.sh`, recovery не нужен. Наш `boot.img` содержит
`droidian.lvm.prefer`.

Важно: образ пишет только `boot`, `dtbo`, `vbmeta`, `userdata`.
`vendor`/`super` не трогаются — поэтому перед установкой нужен stock
vendor Android 11 (см. п. 4).

## 6. Что НЕ выбрано

- **Halium 13 / api33** — нет A13 vendor'а; гибридные HyperOS-порты с чужим
  vendor'ом не годятся как база.
- **Halium 10 / api29 + LOS 17.1** — тупиковая ветка; старый UT-порт
  (ricardo-c) умер, ссылки мертвы. Можно использовать только как источник
  идей по железу.
- **mainline / postmarketOS** — другой продукт (не Droidian, нет libhybris
  и Waydroid). У davinci есть живой mainline-порт Adrian'а — полезен для
  понимания железа, но не как база Droidian.

## 7. Модем: два слота и выбор data-SIM

davinci — DSDS (`persist.radio.multisim.config=dsds`), поэтому в Android
одновременно существуют оба RIL-слота, даже если вставлена одна SIM.
Droidian'овский `ofono-configs-binder-common` по умолчанию регистрирует
только `slot1` (`/ril_0`).

Если SIM стоит во втором физическом слоте, такая конфигурация приводит к
падению `ofonod`: при чтении SIM приходит
`session_read_info not implemented`, после чего процесс получает
`SIGSEGV`. Поэтому в adaptation `binder.conf` регистрирует **оба** слота:

```ini
[Settings]
ExpectSlots = slot1,slot2

[slot1]
path = /ril_0
slot = 0

[slot2]
path = /ril_1
slot = 1
```

Второй нюанс — data-SIM. `ofono`'s slot-manager выбирает data-слот
автоматически только когда зарегистрирован один слот (ветка
`g_slist_length(slots) < 2`). При двух слотах без явного выбора
`defaultDataModem` пустой, слот не получает роль `OFONO_SLOT_DATA_INTERNET`,
`ConnectionManager.Attached` остаётся `false`, и активация PDP-контекста
возвращает `GPRS is not attached`.

Поэтому в adaptation добавлен `/etc/ofono/main.conf`:

```ini
[ModemManager]
AutoSelectDataSim = always
```

Важно: ключ называется `AutoSelectDataSim`, а не `AutoDataSim` — при
опечатке файл молча игнорируется и поведение остаётся прежним. При одном
присутствующем SIM авто-выбор указывает на него; при двух выбирается
первый с прочитанным IMSI. Выбор также можно зафиксировать через
`org.nemomobile.ofono.ModemManager.SetDefaultDataSim` — он пишет
`DefaultDataSim` в `/var/lib/ofono/ril`.

## Bluetooth по умолчанию выключен (дедлок ядра в `hci_power_on`)

Симптом: частые полные зависания UI (на самом деле всей системы), рост
load average до 20+, процессы в D-state, `SIGKILL` не действует.

Причина — не графика. В `dmesg` видно `INFO: rcu_sched self-detected stall`
с двумя стеками:

```
kworker/u17:23 (Workqueue: hci0 hci_power_on)
  mgmt_index_added -> mgmt_send_event -> hci_send_monitor_ctrl_event
  -> hci_send_to_channel -> queued_read_lock_slowpath

bluebinder (SyS_socket)
  bt_sock_create -> hci_sock_create -> bt_sock_link
  -> queued_write_lock_slowpath
```

`hci_send_to_channel()` берёт `hci_sk_list.lock` на чтение из контекста
`hci_power_on`, а `bt_sock_link()` в это же время ждёт на нём запись.
Писатель блокирует новых читателей, рекурсивное чтение из `hci_power_on`
блокирует писателя — оба навсегда, ядро 4.14 (sm6150) не разжимается.

Триггер — `bluebinder.service`, у которого `Restart=always`. Он стартует
`/usr/sbin/bluebinder`, а `bluebinder` открывает HCI-сокет ровно в момент
автоматического power-on `hci0`; это и есть гоночная пара из стека выше.
Любой сбой старта (например, `bluebinder_post.sh` висит 60 с на
`getprop` внутри lxc) превращает одиночную гонку в цикл рестартов, и
зависание становится почти гарантированным.

Решение в adaptation:

- `usr/lib/systemd/system/bluebinder.service.d/99-davinci.conf` —
  `ConditionPathExists=/var/lib/droidian/bt-enabled` (по умолчанию файла
  нет, значит Bluetooth не запускается) и `Restart=no`, чтобы неудачный
  старт не плодил второй экземпляр в D-state;
- `usr/bin/droid/droid-get-bt-address.sh` — пишет
  `/var/lib/bluetooth/board-address` из обычных файлов, без `getprop`,
  чтобы `bluebinder_post.sh` выходил сразу и не висел на property service.

Включить Bluetooth для эксперимента:

```sh
touch /var/lib/droidian/bt-enabled
systemctl start bluebinder
```

Делать это стоит только после фикса гонки в ядре или bluebinder: пока
`hci_power_on` конфликтует с `bt_sock_link`, включение BT снова вешает
систему.
