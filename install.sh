#!/usr/bin/env bash
# Install the power-saving toggle for illogical-impulse (Quickshell) + Hyprland.
set -euo pipefail

REPO=$(cd "$(dirname "$0")" && pwd)
HOME_DIR=${HOME:?}
QS="$HOME_DIR/.config/quickshell/ii"
HYPR_CUSTOM="$HOME_DIR/.config/hypr/custom"

say() { printf '\033[1m%s\033[0m\n' "$*"; }

say "Installing privileged helper and polkit rule"
pkexec install -m 755 -o root -g root "$REPO/root/powersave-mode" /usr/local/bin/powersave-mode
pkexec install -m 644 -o root -g root "$REPO/polkit/49-powersave-mode.rules" /etc/polkit-1/rules.d/49-powersave-mode.rules
pkexec install -m 644 -o root -g root "$REPO/systemd/powersave-kbd.service" /etc/systemd/system/powersave-kbd.service
pkexec systemctl daemon-reload
pkexec systemctl enable powersave-kbd.service >/dev/null 2>&1 || true

say "Installing user script"
install -Dm 755 "$REPO/user/powersave-mode-user.sh" "$HYPR_CUSTOM/scripts/powersave-mode-user.sh"

if [ -d "$QS" ]; then
    say "Installing Quickshell components"
    install -Dm 644 "$REPO/quickshell/ii/modules/common/models/quickToggles/PowerSavingToggle.qml" \
        "$QS/modules/common/models/quickToggles/PowerSavingToggle.qml"
    install -Dm 644 "$REPO/quickshell/ii/modules/ii/sidebarRight/quickToggles/androidStyle/AndroidPowerSavingToggle.qml" \
        "$QS/modules/ii/sidebarRight/quickToggles/androidStyle/AndroidPowerSavingToggle.qml"
    install -Dm 644 "$REPO/quickshell/ii/modules/settings/PowerConfig.qml" \
        "$QS/modules/settings/PowerConfig.qml"

    python3 - "$QS" <<'PY'
import json, pathlib, sys
qs = pathlib.Path(sys.argv[1])

p = qs / "modules/ii/sidebarRight/quickToggles/androidStyle/AndroidToggleDelegateChooser.qml"
t = p.read_text()
if "powerSaving" not in t:
    block = '''    DelegateChoice { roleValue: "powerSaving"; AndroidPowerSavingToggle {
        required property int index
        required property var modelData
        buttonIndex: root.startingIndex + index
        buttonData: modelData
        editMode: root.editMode
        expandedSize: modelData.size > 1
        baseCellWidth: root.baseCellWidth
        baseCellHeight: root.baseCellHeight
        cellSpacing: root.spacing
        cellSize: modelData.size
    } }

'''
    anchor = '    DelegateChoice { roleValue: "screenSnip"'
    touch = pathlib.Path(str(p) + ".bak-powersave")
    if not touch.exists():
        touch.write_text(t)
    p.write_text(t.replace(anchor, block + anchor, 1))

p = qs / "settings.qml"
t = p.read_text()
if "PowerConfig.qml" not in t:
    block = '''        {
            name: Translation.tr("Power"),
            icon: "battery_saver",
            component: "modules/settings/PowerConfig.qml"
        },
'''
    anchor = '''        {
            name: Translation.tr("Bar"),'''
    p.write_text(t.replace(anchor, block + anchor, 1))

cfg_path = pathlib.Path.home() / ".config/illogical-impulse/config.json"
if cfg_path.exists():
    cfg = json.loads(cfg_path.read_text())
    toggles = cfg.get("sidebar", {}).get("quickToggles", {}).get("android", {}).get("toggles", [])
    if not any(t.get("type") == "powerSaving" for t in toggles):
        toggles.append({"size": 2, "type": "powerSaving"})
        cfg_path.write_text(json.dumps(cfg, indent=4) + "\n")
PY
fi

say "Wiring Hyprland env and autostart"
python3 - "$HYPR_CUSTOM" "$REPO/hypr/env.lua.snippet" <<'PY'
import pathlib, re, sys
custom = pathlib.Path(sys.argv[1])
snippet = pathlib.Path(sys.argv[2]).read_text()

env = custom / "env.lua"
t = env.read_text() if env.exists() else ""
if "powersave-mode/enabled" not in t:
    t = re.sub(r'(?m)^(\s*)(hl\.env\("AQ_DRM_DEVICES".*)$', r'\1-- \2', t)
    t = t.rstrip() + "\n\n" + snippet
    env.write_text(t)

execs = custom / "execs.lua"
t = execs.read_text() if execs.exists() else ""
if "powersave-mode-user.sh session-start" not in t:
    t += '''
hl.on("hyprland.start", function()
    hl.exec_cmd("$HOME/.config/hypr/custom/scripts/powersave-mode-user.sh session-start")
end)
'''
    execs.write_text(t)
PY

say "Done."
echo "Open the quick panel and press 'Power saving'."
echo "GPU power-off takes effect after the next login (Hyprland must restart on the Intel iGPU)."
if [ ! -e /dev/acer-gkbbl-0 ]; then
    echo "Keyboard backlight needs the facer module: sudo $REPO/optional/install-acer-rgb.sh"
fi
