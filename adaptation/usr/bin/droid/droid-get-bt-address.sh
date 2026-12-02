#!/bin/sh
# Provide the Bluetooth public address before bluez/bluebinder come up.
#
# /usr/bin/droid/bluebinder_post.sh sources this script first and exits as
# soon as /var/lib/bluetooth/board-address exists.  Without it the post
# script falls back to the Android property service (getprop), which can
# block for 60 s inside the lxc container: systemd then kills and restarts
# bluebinder, and every HCI power-on races bluebinder's own socket() call.
# On the sm6150 4.14 kernel that race is a rwlock self-deadlock in hci_power_on
# and freezes the whole system.
#
# Only plain files are consulted here on purpose (no getprop).

set -u

ADDR_FILE=/var/lib/bluetooth/board-address

[ -s "$ADDR_FILE" ] && exit 0

mkdir -p /var/lib/bluetooth

# Return the first MAC-looking token in $1, upper-case.
extract_mac() {
    printf '%s\n' "$1" | tr 'A-F' 'a-f' | \
        sed -n 's/.*\([0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]\).*/\1/p' | \
        head -n 1 | tr 'a-f' 'A-F'
}

for src in /persist/bluetooth/bdaddr \
           /persist/bluetooth/.bt_nv.bin \
           /data/vendor/bluetooth/bdaddr \
           /data/misc/bluetooth/bdaddr \
           /vendor/etc/bluetooth/bdaddr; do
    [ -r "$src" ] || continue
    addr=$(extract_mac "$(cat "$src" 2>/dev/null)")
    if [ -n "$addr" ]; then
        printf '%s\n' "$addr" > "$ADDR_FILE"
        exit 0
    fi
done

# Last resort: derive a stable locally administered address.  Bluez only
# needs a unique, stable address; it does not have to match the vendor NVM.
serial=$(sed -n 's/.*androidboot\.serialno=\([^ ]*\).*/\1/p' /proc/cmdline | head -n 1)
[ -n "$serial" ] || serial=$(cat /etc/machine-id 2>/dev/null)
hash=$(printf 'davinci-bt-%s' "${serial:-unknown}" | md5sum | cut -c1-12)
addr="02:$(printf '%s' "$hash" | cut -c3-12 | sed 's/\(..\)/\1:/g; s/:$//')"

printf '%s\n' "$addr" > "$ADDR_FILE"
exit 0
