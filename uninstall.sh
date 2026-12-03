#!/usr/bin/env bash
# Remove the power-saving toggle. Keyboard/RGB module and Hyprland env edits
# are intentionally left alone; see the README.
set -euo pipefail
HOME_DIR=${HOME:?}
QS="$HOME_DIR/.config/quickshell/ii"

bash "$HOME_DIR/.config/hypr/custom/scripts/powersave-mode-user.sh" off 2>/dev/null || true

pkexec systemctl disable --now powersave-kbd.service 2>/dev/null || true
pkexec rm -f /usr/local/bin/powersave-mode /etc/polkit-1/rules.d/49-powersave-mode.rules /etc/systemd/system/powersave-kbd.service
pkexec systemctl daemon-reload
rm -f "$HOME_DIR/.config/hypr/custom/scripts/powersave-mode-user.sh"
rm -rf "$HOME_DIR/.local/state/powersave-mode"

if [ -d "$QS" ]; then
    rm -f "$QS/modules/common/models/quickToggles/PowerSavingToggle.qml" \
          "$QS/modules/ii/sidebarRight/quickToggles/androidStyle/AndroidPowerSavingToggle.qml" \
          "$QS/modules/settings/PowerConfig.qml"
    echo "QML files removed. Remove the 'Power' page and the powerSaving delegate/config entry manually if desired."
fi
echo "Removed. Revert the AQ_DRM_DEVICES block in ~/.config/hypr/custom/env.lua manually."
