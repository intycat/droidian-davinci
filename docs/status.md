# Статус порта

## Milestones

- [ ] **M0. Инвентаризация** — снят `device-info/`, подтверждён `ro.vndk.version == 30`
- [x] **M1. Ядро собирается** — `linux-*.deb` собраны, boot.img получен, DTBO проверен
- [x] **M2. Boot в Halium** — устройство доходит до initramfs / USB-сети / логов
- [ ] **M3. Vendor смонтирован** — `lxc@android` стартует, `lxc-checkconfig` ок
- [ ] **M4. Phosh** — графическая сессия, touch, экран
- [ ] **M5. Сеть** — Wi-Fi
- [ ] **M6. Модем** — звонки/SMS/данные
- [ ] **M7. Звук**
- [ ] **M8. Сенсоры**
- [ ] **M9. Камера** (хотя бы задняя)
- [ ] **M10. UDFPS / pop-up моторчик** (nice-to-have)
- [ ] **M11. Fastboot-образ + OTA**

## Журнал

### 2026-12-02

- Создан scaffold репозитория.
- Завершён shallow-клон `lineage-23.2` kernel (`src/kernel/xiaomi/sm6150`),
  версия `4.14.357-openela`, davinci DTS на месте.
- Kernel overlay переведён на штатную схему Droidian:
  `droidian/davinci.config` + `droidian/common_fragments/*` (ветка
  `4.14-android`). Старые ad-hoc `10-`/`20-` фрагменты удалены.
- DTB/DTBO исправлены на `xiaomi-sdmmagpie.dtb` +
  `davinci-sdmmagpie-overlay.dtbo` (base DTB собирается как prerequisite
  overlay'а).
- Локальный merge конфига проходит; ключевые опции (`MACH_XIAOMI_DAVINCI`,
  `BUILD_ARM64_DT_OVERLAY`, `TI_DRV8846`, binder devices, cgroups, user_ns)
  выставлены.
- Вручную (host `cpp` + собранный `scripts/dtc`) скомпилированы
  `xiaomi-sdmmagpie.dtb` и три overlay'я (`davinci`, `davinci_m0a`,
  `davinci_m0b`). `mkdtboimg cfg_create` с `debian/dtbo_config.cfg` собрал
  корректный 3-entry dtbo.img (691 KiB).
- `debian/changelog` и `debian/compat` убраны (releng генерирует changelog,
  compat через `debhelper-compat`).
- Подготовлен adaptation skeleton (api30, davinci).
- Устройство сейчас на crDroid; ADB пока не подключён.
- Docker-демон работает, но `kptmx` не в группе `docker`; сборка ядра
  заблокирована до `sudo usermod -aG docker kptmx` + перелогина.

### 2026-12-02 (продолжение)

- Перешли на официальный контейнер `quay.io/droidian/build-essential`.
  Старый `trixie-amd64` не подходит: просроченный keyring Droidian и мёртвые
  сторонние репозитории. `current-amd64` (Debian 13, snapshot 101) обновляется.
- **Ядро собрано.** `linux-image`, `linux-headers`, `linux-bootimage` для
  `4.14-357-xiaomi-davinci`; сборка шла в `current-amd64` с
  `DEB_BUILD_OPTIONS=parallel`.
- Проверка артефактов:
  - `boot.img`: header v2, page 4096, kernel 18 MB, ramdisk 17 MB,
    cmdline с нашими `console=tty0`, `droidian.lvm.prefer` и v4l2loopback;
  - `dtbo.img`: 3 записи (`board-id` 0x27/0x28/0x29 = davinci,
    davinci_m0a, davinci_m0b), 742 KiB;
  - base dtb в boot.img — `Qualcomm Technologies, Inc. SDMMAGPIE SoC`;
  - `vbmeta.img` — 4 KiB, AVB отключён;
  - `flash-bootimage` конфиг: `DEVICE_IS_AB=no`, target
    `/dev/disk/by-partlabel/{boot,dtbo,vbmeta}`.
- Добавлен `FLASH_INFO_DEVICE_IDS = davinci davinciin`, иначе
  `flash_all.sh` не находит устройство.
- **Адаптация собрана**: `adaptation-xiaomi-davinci`,
  `-configs`, `-android` (0.1).
- Добавлены `image/community_devices.yml` и
  `scripts/build-image-docker.sh`: сборка fastboot-образа официальным
  `rootfs-builder` (debos), наши `.deb` инжектятся через локальный apt-репозиторий.
- Скачан официальный `rootfs-builder:current-amd64`; идёт сборка образа.
- ADB по-прежнему недоступен, устройство не подключено.

### 2026-12-02 (image pipeline)

- Первая сборка образа дошла до финального `genimage.sh` и упала на
  `losetup: /dev/loop0: failed to set up loop device: No such file or directory`.
  Причина: privileged-контейнер получает **снимок** host `/dev` на момент
  старта, а на этом хосте udev создаёт `/dev/loopN` только по требованию.
  `losetup -f` при этом всё равно возвращает `loop0` из sysfs.
  Исправление в `scripts/build-image-docker.sh`: перед `debos` создаём
  `loop-control` и `loop0..7` через `mknod` (privileged это позволяет).
- `scripts/verify-image.sh` переписан под LVM: `userdata.img` — это sparse
  образ с LVM PV, поэтому `debugfs` на нём напрямую не работает. Теперь
  verifier поднимает loop + `vgchange -ay droidian` в privileged-контейнере,
  читает rootfs LV через `debugfs` и всегда деактивирует VG/loop.
- `FLASH_INFO_DEVICE_IDS = davinci davinciin` был добавлен в overlay, но
  клон ядра не перебутстрапливался, поэтому в собранном `.deb` оказалось
  `EXTRA_INFO_DEVICE_IDS=""`. Выполнен `scripts/bootstrap-kernel.sh`,
  переменная на месте (строка 83 `debian/kernel-info.mk`); требуется
  пересборка ядра и образа.
- Мелочь: файлы в клоне ядра после сборки в контейнере принадлежат root —
  перед повторным bootstrap делаем `chown -R 1000:1000` из контейнера.

### 2026-12-02 (первый образ собран)

- `scripts/build-image-docker.sh` успешно собрал
  `droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-101_20261202.zip`
  (1.6 ГБ): 1294 пакета, `adaptation-xiaomi-davinci`/`-configs` 0.1,
  `android-system-gsi-30` 11.0.0+r47, Phosh phone.
- `verify-image.sh` подтвердил: `boot.img` (header v2, cmdline с
  `console=tty0`/`droidian.lvm.prefer`/v4l2loopback), `dtbo.img` (3 записи),
  LVM-образ (`droidian-rootfs` 4.23 GiB + persistent 128M + reserved 32M),
  `device-configuration.conf` с корректными слотами A-only.
- Найдено и исправлено в verifier: без udev внутри контейнера
  `/dev/mapper` узлы не появляются; нужен второй `vgscan --mknodes`
  **после** `vgchange -ay`.
- Образ прошиваемый, но `EXTRA_INFO_DEVICE_IDS` пуст (ядро собрано до
  bootstrap): `flash_all.sh` предложит выбрать fastboot-устройство вручную.
  Для автоопределения нужно пересобрать ядро и образ.
- На железе ничего не проверялось: устройство не подключено, vendor mount
  и загрузка Halium не подтверждены.

### 2026-12-02 (device-info + CI)

- ADB заработал после включения отладки. `device-info/` снят, см.
  `docs/decisions.md`: vendor — логический `dm-1` (crDroid A16),
  `ro.vndk.version` пустой → сток A11 обязателен.
- Локальная пересборка ядра остановлена по просьбе пользователя: сначала
  тестируем уже собранный образ (у него пустой `EXTRA_INFO_DEVICE_IDS`,
  `flash_all.sh` спросит устройство вручную).
- Добавлен GitHub Actions workflow (`.github/workflows/build.yml`):
  kernel + adaptation параллельно, затем image в privileged-контейнере
  с qemu binfmt; артефакты `kernel-debs`, `adaptation-debs`, `droidian-image`.
  Документация — `docs/ci.md`.
- `cdnorg.d.miui.com` рвёт соединение на ~300 МБ (`curl` exit 56),
  `wget -c` тоже падает (exit 4, потеря DNS/маршрута). Добавлен
  `scripts/fetch-miui-rom.sh`: качает чанками по 16 МБ через Range,
  чередует `cdnorg`/`bn`, продолжает с текущего размера. Команда
  зафиксирована в `docs/image.md`.

### 2026-12-02 (первый boot на железе)

- Собранный `boot.img` загружен без записи в разделы:
  `fastboot boot build/test/boot.img` → `OKAY`.
- Kernel стартовал (`Linux (none) 4.14-357-xiaomi-davinci #1 SMP PREEMPT
  aarch64`), Halium initrd поднял RNDIS и telnet.
- Сеть: хост `192.168.2.70/24`, устройство `192.168.2.15` (telnet, без SSH,
  пароль не нужен — сразу root). Для доступа добавлен
  `scripts/halium-console.py`.
- USB-гаджет представляется как `Halium initrd` / `Failed to boot` — это
  штатное поведение initrd, когда не найден rootfs.
- Причина: в `userdata` (`sda32`) нет LVM-разметки Droidian
  (`lvm pvscan` → `No matching physical volumes found`), образ ещё не
  прошивался. `root=PARTUUID=3f3d47bc…` в cmdline указывает на `system`,
  но `droidian.lvm.prefer` заставляет initrd сначала искать VG `droidian`.
- Физический `vendor` (`sda23`) не содержит рабочего A11: ext4 монтируется,
  но корневой каталог разрушен super-метаданными crDroid
  (`htree_dirblock_to_tree: bad entry in directory`). Подтверждает
  необходимость стока A11.
- ROM `V12.1.4.0.RFJMIXM` скачан и проверен: все 77 файлов из
  `md5sum.xml` совпали. `anti_version.txt=1`, на устройстве `anti=1` —
  anti-rollback не блокирует.

### 2026-12-02 (userspace, SSH и модем)

- Droidian штатно загрузился в userspace, Phosh поднялся; Wi-Fi даёт
  `root@192.168.43.2` (dropbear, пароль `1234`). Для диагностики без
  recovery включены persistent journal и debug SSH.
- SIM находится во **втором физическом слоте**: Android видит
  `card[1]` (`ril.mcc.mnc1=25020`, Tele2), `card[0]` пуст.
- Исходный `ofono` с `ExpectSlots = slot1` падал на втором слоте:
  `Facility lock query error: INVALID_ARGUMENTS` →
  `Requested file structure differs from SIM: 6fb7` →
  `session_read_info not implemented` → `Aborting (signal 11)`.
- Рабочая конфигурация регистрирует оба RIL-слота
  (`ExpectSlots = slot1,slot2`, `/ril_0` + `/ril_1`); после этого
  `ModemManager`/`ofono2mm` стартуют, `mmcli -L` видит два модема.
- При двух зарегистрированных слотах ofono **не выбирает data-SIM сам**:
  `ConnectionManager.Attached` остаётся `false`, PDP-контекст не
  активируется. Исправление — `[ModemManager] AutoSelectDataSim = always`
  в `/etc/ofono/main.conf` (ключ именно `AutoSelectDataSim`).
- Проверено: `/ril_1` регистрируется в Tele2 (`25020`), `Attached=true`,
  `context1` (`internet.tele2.ru`) активируется, `rmnet_data*` получает
  адрес и default route. На SIM нет баланса, поэтому оператор не
  пропускает реальный трафик; путь данных проверен до выдачи IP.

### 2026-12-02 (фризы: дедлок Bluetooth в ядре)

- Пользователь сообщил о частых фризах и просадках framerate в Phosh.
  Графический стек при этом аппаратный: `phoc` грузит
  `/android/vendor/lib64/egl/libEGL_adreno.so`, `GL_RENDERER` = Adreno 618,
  клиенты (`kgx`) тоже используют hybris EGL.
- Настоящая причина фризов — зависание ядра, а не рендеринг:
  `dmesg` содержит `INFO: rcu_sched self-detected stall`, load average
  до 20+, задачи в D-state, `SIGKILL` не срабатывает.
- Стек: kworker `hci_power_on` (`mgmt_index_added` →
  `hci_send_monitor_ctrl_event` → `hci_send_to_channel`, read-lock) против
  `bluebinder` (`socket()` → `hci_sock_create` → `bt_sock_link`,
  write-lock) — self-deadlock на `hci_sk_list.lock` в ядре 4.14.
- Запускает гонку `bluebinder.service` (`Restart=always`): каждый рестарт
  открывает HCI-сокет одновременно с power-on `hci0`. Рестарты начинались
  из-за `bluebinder_post.sh`, который висел на `getprop` (60 с таймаута).
- В adaptation добавлены `bluebinder.service.d/99-davinci.conf`
  (Bluetooth выключен, `Restart=no`) и
  `usr/bin/droid/droid-get-bt-address.sh` (MAC без `getprop`).
- Проверка: после перезагрузки без `bluebinder` RCU-сталлов быть не должно,
  load average в простое ~0.1–0.5.
