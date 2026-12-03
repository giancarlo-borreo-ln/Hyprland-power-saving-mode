import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common.models.quickToggles

QuickToggleModel {
    id: root

    name: Translation.tr("Power saving")
    icon: "energy_savings_leaf"
    hasStatusText: true
    statusText: root.busy
        ? Translation.tr("Applying…")
        : (root.active ? Translation.tr("Active") : Translation.tr("Off"))
    tooltipText: Translation.tr("Caps CPU, powers off the NVIDIA GPU (after relogin), 60 Hz, dim screen, Bluetooth and keyboard backlight off")

    toggled: root.active
    mainAction: () => {
        if (root.busy)
            return;
        root.pendingAction = root.active ? "off" : "on";
        applyProc.running = true;
    }

    property bool active: false
    property bool busy: false
    property string pendingAction: "on"
    readonly property string statePath: `${Quickshell.env("HOME")}/.local/state/powersave-mode/enabled`
    readonly property string helperPath: `${Quickshell.env("HOME")}/.config/hypr/custom/scripts/powersave-mode-user.sh`

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.active = true
        onLoadFailed: root.active = false
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: stateFile.reload()
    }

    Process {
        id: applyProc
        command: ["bash", root.helperPath, root.pendingAction]
        onRunningChanged: root.busy = applyProc.running
        onExited: (exitCode, exitStatus) => {
            stateFile.reload();
            if (exitCode !== 0)
                Quickshell.execDetached(["notify-send", "-a", "Power saving", "-u", "normal",
                    Translation.tr("Power saving failed"),
                    Translation.tr("Exit code %1").arg(exitCode)]);
        }
    }
}
