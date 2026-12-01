# Статус порта

## Milestones

- [ ] **M0. Инвентаризация** — снят `device-info/`, подтверждён `ro.vndk.version == 30`
- [ ] **M1. Ядро собирается** — `linux-*.deb` собраны, boot.img получен
- [ ] **M2. Boot в Halium** — устройство доходит до initramfs / USB-сети / логов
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
