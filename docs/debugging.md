# Отладка загрузки

Короткая шпаргалка для первого запуска davinci на Halium. Полная версия —
[porting-guide/debugging-tips](https://github.com/droidian/porting-guide/blob/master/debugging-tips.md).

## Что должно появиться

1. Ядро + initramfs Halium → поиск rootfs на `userdata` (LVM, VG `droidian`).
2. `lxc@android` поднимает Android-контейнер с vendor-партиции.
3. `phosh` на `tty1`.

Признаки прогресса: USB-гаджет (`lsusb` на хосте), SSH по RNDIS
(`ssh droidian@10.15.19.82`, пароль `1234`), telnet `192.168.2.15`.

Проверено на davinci: при пустом `userdata` initrd поднимает telnet
(`192.168.2.15`, root без пароля), а USB-гаджет называется
`Halium initrd` / `Failed to boot`. Команды можно выполнять с хоста:

```bash
./scripts/halium-console.py "uname -a" "lvm pvscan" "dmesg | tail"
```

## Если не грузится

### Нет USB-сети

```bash
lsusb | grep -i -E 'rndis|droidian'
ip addr | grep 10.15.19
```

`CONFIG_USB_CONFIGFS_RNDIS=y` в нашем конфиге уже есть. Если устройство
перезагружается сразу после ядра:

* проверить, что в cmdline нет `systempart=`;
* `console=ttyMSM0,115200n8` + `console=tty0` — оба нужны: первый для логов
  ядра/Halium, второй становится `/dev/console`.

### initramfs не нашёл rootfs

Симптом: заставка Droidian и тишина, в `dmesg` ядра (если есть UART) —
`Failed to boot`. Проверить на устройстве из recovery/консоли:

```bash
ls -l /dev/disk/by-partlabel/userdata
lvm vgscan
lvm lvscan          # droidian-rootfs, droidian-persistent, droidian-reserved
```

Если LVM не активируется, добавить в cmdline `datapart=/dev/disk/by-partlabel/userdata`
через `scripts/set-datapart.sh` и пересобрать bootimage.

### Посмотреть журнал без SSH

Смонтировать LVM-том (из recovery/adb shell с root):

```bash
lvm vgchange -ay droidian
mkdir -p /mnt/root
mount /dev/droidian/droidian--rootfs /mnt/root
journalctl --directory=/mnt/root/var/log/journal --no-pager
cat /mnt/root/var/lib/lxc/android/*.log
```

### pstore

Ядро пишет oops/panic в `ramoops`; после перезагрузки:

```bash
ls /sys/fs/pstore/
cat /sys/fs/pstore/console-ramoops-*
```

`CONFIG_PSTORE_RAM=y` включён.

### UART

davinci не выводит UART на USB-разъём; нужен доступ к тестовым точкам
(`ttyMSM0`, 115200). Без разборки устройства рассчитывать стоит на
`pstore` + RNDIS/telnet.

## Полезное

```bash
# проверить, что ядро то
uname -r                       # 4.14-357-xiaomi-davinci
cat /proc/cmdline

# контейнер
systemctl status lxc@android
lxc-checkconfig
cat /var/lib/lxc/android/config

# адаптация
dpkg -l | grep -i davinci
systemctl --user status davinci-quirks
```

## Перепрошивка

```bash
cd build/images && unzip -o droidian-*.zip
cd droidian-*/
sudo ./flash_all.sh
```

`flash_all.sh` пишет `boot`, `dtbo`, `vbmeta`, `userdata`. Vendor/super не
трогает — они должны быть от stock Android 11.
