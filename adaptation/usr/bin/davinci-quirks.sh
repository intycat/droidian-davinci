#!/bin/bash
# User-session quirks for davinci.
#
# Ideas to try later:
#   - pop-up camera motor: open/close via the drv8846 sysfs interface
#   - UDFPS: start the fingerprint daemon only if the HAL is reachable
#   - display: adjust the HBM/backlight curve for the AMOLED panel
#
# Keep this script non-fatal: a failed quirk must not break the session.

exit 0
