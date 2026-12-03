#!/usr/bin/env bash
# User-session half of the Hyprland power-saving toggle.
# Usage: powersave-mode-user.sh on|off|toggle|status|session-start
#
# Privileged work is delegated to /usr/local/bin/powersave-mode via pkexec.
# Display/brightness/compositor work runs as the session user.

set -u
ACTION=${1:-toggle}
case "$ACTION" in
    on|off|toggle|status|session-start) ;;
    *) echo "usage: $0 on|off|toggle|status|session-start" >&2; exit 2 ;;
esac

STATE_DIR="$HOME/.local/state/powersave-mode"
ORIG="$STATE_DIR/orig"
MARKER="$STATE_DIR/enabled"
ROOT_HELPER=/usr/local/bin/powersave-mode

mkdir -p "$STATE_DIR" "$ORIG"

state() { [ -e "$MARKER" ] && echo on || echo off; }

if [ "$ACTION" = "status" ]; then
    state
    exit 0
fi

if [ "$ACTION" = "toggle" ]; then
    [ "$(state)" = "on" ] && ACTION=off || ACTION=on
fi

# ---------------------------------------------------------------- helpers
apply_display() {
    # 60 Hz on the internal panel.
    if [ -s "$ORIG/monitors.json" ]; then
        timeout 10 python3 - "$ORIG/monitors.json" <<'PY' 2>/dev/null || true
import json, subprocess, sys
for m in json.load(open(sys.argv[1])):
    if not m["name"].startswith("eDP"):
        continue
    w, h = m["width"], m["height"]
    rates = []
    for mode in m.get("availableModes", []):
        if not mode.startswith(f"{w}x{h}@"):
            continue
        try:
            rates.append(float(mode.split("@", 1)[1].rstrip("Hz")))
        except ValueError:
            pass
    if not rates:
        continue
    target = min(rates)
    code = (f'hl.monitor({{output = "{m["name"]}", '
            f'mode = "{w}x{h}@{target:.2f}", '
            f'position = "{m["x"]}x{m["y"]}", scale = {m["scale"]}}})')
    subprocess.run(["hyprctl", "eval", code],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PY
    fi

    brightnessctl set "30%" >/dev/null 2>&1 || true

    hyprctl eval 'hl.config({animations = {enabled = false}, decoration = {blur = {enabled = false}, shadow = {enabled = false}}})' >/dev/null 2>&1 || true
}

save_display() {
    hyprctl -j monitors > "$ORIG/monitors.json" 2>/dev/null || true
    brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f3 > "$ORIG/brightness" 2>/dev/null || true

    : > "$ORIG/hypr-opts"
    for o in animations:enabled decoration:blur:enabled decoration:shadow:enabled; do
        v=$(hyprctl getoption "$o" 2>/dev/null | awk '/^bool:/{print $2; exit}')
        printf '%s=%s\n' "$o" "${v:-true}" >> "$ORIG/hypr-opts"
    done
}

restore_display() {
    if [ -s "$ORIG/monitors.json" ]; then
        timeout 10 python3 - "$ORIG/monitors.json" <<'PY' 2>/dev/null || true
import json, subprocess, sys
for m in json.load(open(sys.argv[1])):
    if not m["name"].startswith("eDP"):
        continue
    code = (f'hl.monitor({{output = "{m["name"]}", '
            f'mode = "{m["width"]}x{m["height"]}@{m["refreshRate"]:.2f}", '
            f'position = "{m["x"]}x{m["y"]}", scale = {m["scale"]}}})')
    subprocess.run(["hyprctl", "eval", code],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PY
    fi

    if [ -s "$ORIG/brightness" ]; then
        brightnessctl set "$(cat "$ORIG/brightness")" >/dev/null 2>&1 || true
    fi

    if [ -s "$ORIG/hypr-opts" ]; then
        anim=$(awk -F= '$1 == "animations:enabled" {print $2; exit}' "$ORIG/hypr-opts")
        blur=$(awk -F= '$1 == "decoration:blur:enabled" {print $2; exit}' "$ORIG/hypr-opts")
        shadow=$(awk -F= '$1 == "decoration:shadow:enabled" {print $2; exit}' "$ORIG/hypr-opts")
        hyprctl eval "hl.config({animations = {enabled = ${anim:-true}}, decoration = {blur = {enabled = ${blur:-true}}, shadow = {enabled = ${shadow:-true}}}})" >/dev/null 2>&1 || true
    fi
}

session_uses_nvidia() {
    # hl.env() does not appear in Hyprland's own /proc environ; use the DRM fds.
    command -v fuser >/dev/null 2>&1 && fuser -s /dev/nvidiactl 2>/dev/null
}

stop_ollama() {
    if systemctl --user is-active --quiet ollama 2>/dev/null; then
        touch "$STATE_DIR/ollama-was-active"
        systemctl --user stop ollama >/dev/null 2>&1 || true
    fi
}

start_ollama() {
    [ -e "$STATE_DIR/ollama-was-active" ] || return 0
    systemctl --user start ollama >/dev/null 2>&1 || true
    rm -f "$STATE_DIR/ollama-was-active"
}

# ---------------------------------------------------------------- actions
case "$ACTION" in
    on)
        if [ ! -e "$MARKER" ]; then
            save_display
        fi
        pkexec "$ROOT_HELPER" on
        rc=$?
        [ "$rc" -ne 0 ] && exit "$rc"
        apply_display
        stop_ollama
        if session_uses_nvidia; then
            notify-send -a "Power saving" -u normal -i battery \
                "Power saving mode ON" \
                "NVIDIA is still the renderer in this session. Log out and back in once to power it off."
        else
            notify-send -a "Power saving" -u low -i battery \
                "Power saving mode ON" "CPU, display, radios and keyboard backlight reduced."
        fi
        ;;
    session-start)
        [ -e "$MARKER" ] || exit 0
        # Re-apply after login without overwriting the saved originals.
        sleep 2
        for _ in 1 2 3; do
            pkexec "$ROOT_HELPER" on >/dev/null 2>&1 && break
            sleep 2
        done
        apply_display
        stop_ollama
        ;;
    off)
        pkexec "$ROOT_HELPER" off
        rc=$?
        [ "$rc" -ne 0 ] && exit "$rc"
        restore_display
        start_ollama
        rm -f "$MARKER"
        rm -rf "$ORIG"
        if ! session_uses_nvidia; then
            notify-send -a "Power saving" -u low -i battery \
                "Power saving mode OFF" \
                "Normal power restored. NVIDIA returns after the next login."
        else
            notify-send -a "Power saving" -u low -i battery \
                "Power saving mode OFF" "Normal power restored."
        fi
        ;;
esac

exit 0
