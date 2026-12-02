# Сборка в GitHub Actions

Локальная сборка ядра/образа занимает десятки минут и грузит ноутбук, поэтому
тяжёлые шаги вынесены в `.github/workflows/build.yml`.

## Что собирается

| Job | Что делает | Артефакт |
|---|---|---|
| `kernel` | клонирует LineageOS `lineage-23.2`, применяет overlay, собирает `linux-*.deb` | `kernel-debs` |
| `adaptation` | собирает `adaptation-xiaomi-davinci*` в официальном контейнере | `adaptation-debs` |
| `image` | клонирует `droidian-images/droidian`, скачивает оба набора `.deb`, собирает fastboot-образ и проверяет его | `droidian-image` (zip) |

`image` запускается только после `kernel` и `adaptation`; ядро и адаптация
собираются параллельно.

## Запуск

Репозиторий должен быть на GitHub (сейчас локальный remote не настроен):

```bash
git remote add origin git@github.com:<user>/droidian-davinci.git
git push -u origin master
```

Затем: **Actions → build → Run workflow**. Можно задать версию снапшота
Droidian (по умолчанию `101`). Также workflow запускается на push тега `v*`.

## Требования и особенности

- Runner — `ubuntu-24.04` (4 vCPU / 16 ГБ). Сборка образа идёт в
  privileged-контейнере `rootfs-builder`, как в porting guide.
- Перед сборкой регистрируется `qemu-user` binfmt (`multiarch/qemu-user-static`),
  иначе amd64-runner не сможет исполнять arm64-бинари внутри rootfs.
- Шаг «Free disk space» удаляет предустановленные SDK/тулчейны runner'а:
  debos-образу нужно ~10 ГБ, плюс zip и распакованный `userdata.img`.
- Скрипты сами создают `/dev/loop*` через `mknod`: на CI свободные номера
  loop-устройств могут быть больше 7 (snap занимает младшие).
- `verify-image.sh` в CI распаковывает zip, поднимает LVM и проверяет
  `boot.img`/`dtbo.img` и список пакетов rootfs.
- Время: ядро ~30–60 мин, образ ~60–90 мин. Кэширования пока нет — каждый
  запуск заново клонирует ядро (~1.5 ГБ) и тянет контейнеры.

## Скачать результат

Артефакт `droidian-image` — готовый
`droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-101_*.zip`.
Распаковать и прошить по `docs/image.md`.
