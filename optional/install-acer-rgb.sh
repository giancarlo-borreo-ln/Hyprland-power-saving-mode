#!/usr/bin/env bash
# Optional: build and load the facer / acer-gkbbl module so the Acer Predator
# keyboard backlight can be turned off by the power-saving mode.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

command -v dkms >/dev/null || { echo "install dkms first"; exit 1; }
[ -d "/lib/modules/$(uname -r)/build" ] || { echo "install kernel headers first"; exit 1; }

SRC=/usr/src/facer-0.20241016-1bP
rm -rf "$SRC"
git clone --depth=1 https://github.com/JafarAkhondali/acer-predator-turbo-and-rgb-keyboard-linux-module "$SRC"
rm -rf "$SRC/.git"
dkms remove -m facer -v 0.20241016-1bP --all 2>/dev/null || true
dkms add -m facer -v 0.20241016-1bP
dkms build -m facer -v 0.20241016-1bP
dkms install -m facer -v 0.20241016-1bP --force

echo facer > /etc/modules-load.d/facer.conf
printf 'blacklist acer_wmi\n' > /etc/modprobe.d/99-facer.conf

modprobe -r acer_wmi 2>/dev/null || true
modprobe facer
echo "facer loaded; /dev/acer-gkbbl-0 should exist."
