# Инвентаризация устройства

Скрипт `scripts/collect-device-info.sh` делает **только чтение** и складывает
дамп в `device-info/`. Запускать при подключённом по USB телефоне с включённой
отладкой.

## Что снимаем

| Файл | Что внутри | Зачем |
|---|---|---|
| `props.txt` | полный `getprop` | версии vendor/VNDK, модель, API |
| `props-key.txt` | только ключевые свойства | быстрый просмотр |
| `partitions.txt` | `/dev/block/by-name`, `/proc/partitions` | userdata → `datapart`, vendor, super |
| `mounts.txt` | `mount`, `/proc/mounts` | vendor/system/product/odm |
| `cmdline.txt` | `/proc/cmdline` | slot, dynamic partitions, androidboot.* |
| `cpuinfo.txt` | `/proc/cpuinfo` | строка для `FLASH_INFO_CPU` |
| `vendor-libs.txt` | список `/vendor/lib64/hw` | какие HAL'ы есть |
| `getprop-vendor.txt` | `ro.product.vendor.*` | `FLASH_INFO_MANUFACTURER/MODEL` |

## Ключевые проверки

```bash
# 1. API vendor'а. Должно быть 30.
grep -E 'ro\.vndk\.version|ro\.vendor\.build\.version\.sdk|ro\.board\.api_level' device-info/props.txt

# 2. Dynamic partitions?
grep -E 'dynamic_partitions|slot_suffix|treble' device-info/cmdline.txt device-info/props.txt

# 3. Где userdata (для datapart=)
grep userdata device-info/partitions.txt

# 4. Vendor: физический или из super?
grep -E ' /(vendor|system|product|odm) ' device-info/mounts.txt
```

## Ожидаемые значения (davinci)

- `ro.board.platform` = `sm6150` (так Qualcomm называет семейство; davinci — SM7150)
- `ro.vndk.version` = `30`
- `ro.product.device` = `davinci`
- `ro.product.vendor.model` = `Mi 9T` / `Redmi K20` (зависит от региона)
- `ro.boot.dynamic_partitions` = `true` (после LOS 20+)
- A/B: нет (`ro.boot.slot_suffix` пустой)

## Если vendor НЕ 30

Тогда вариант B в текущем виде неверен. Сначала надо понять, откуда vendor:

- стоковая MIUI A11 → 30;
- гибридный порт с vendor от другого устройства → 32/33/34;
- GSI/treble эксперименты.

В этом случае обсудить переход на соответствующий `apiXX` или возврат на
стоковый vendor.
