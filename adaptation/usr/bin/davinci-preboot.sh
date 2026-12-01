#!/bin/bash
# Runs early in boot, before the Android container is fully up.

mkdir -p /sys/fs/cgroup/schedtune
mount -t cgroup -o schedtune stune /sys/fs/cgroup/schedtune 2>/dev/null || true

rm -f /etc/environment.d/99feedbackd.conf
