#!/bin/sh
# Runs after the Android container is up.

if [ -z "${LAUNCHED_BY_SYSTEMD}" ]; then
    echo "This script is automatically executed at boot by systemd. Quitting.."
    exit 1
fi

# Enable WLAN (cnss). May not exist on all firmware revisions.
if [ -e /dev/wlan ]; then
    echo ON > /dev/wlan 2>/dev/null || true
fi

# Disable lowmemorykiller; Droidian manages memory from the Linux side.
for p in enable_adaptive_lmk enable_lmk; do
    f="/sys/module/lowmemorykiller/parameters/$p"
    [ -e "$f" ] && echo 0 > "$f" 2>/dev/null || true
done

# PulseAudio defaults to avoid crackling.
if [ -e /etc/pulse/daemon.conf ]; then
    sed -i '
    s/.*realtime-priority.*/realtime-priority = 5/g
    s/.*realtime-scheduling.*/realtime-scheduling = yes/g
    s/.*nice-level.*/;nice-level = -11/g
    s/.*high-priority.*/;high-priority = yes/g
    s/.*avoid-resampling.*/avoid-resampling = no/g
    ' /etc/pulse/daemon.conf
fi
