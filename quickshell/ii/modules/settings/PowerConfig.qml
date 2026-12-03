import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: root
    forceWidth: true

    readonly property string helperPath: `${Quickshell.env("HOME")}/.config/hypr/custom/scripts/powersave-mode-user.sh`
    readonly property string statePath: `${Quickshell.env("HOME")}/.local/state/powersave-mode/enabled`

    property bool active: false
    property bool busy: false
    property string message: ""

    function refreshState() {
        stateFile.reload();
    }

    function toggle() {
        if (root.busy)
            return;
        root.message = "";
        applyProc.action = root.active ? "off" : "on";
        applyProc.running = true;
    }

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.active = stateFile.text().trim() === "on"
        onLoadFailed: root.active = false
    }

    // FileView cannot watch a file that does not exist yet, so poll as a fallback.
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.refreshState()
    }

    Process {
        id: applyProc
        property string action: "on"
        command: ["bash", root.helperPath, applyProc.action]
        onRunningChanged: root.busy = applyProc.running
        stdout: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (line.length > 0)
                    root.message = line;
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 126 || exitCode === 127)
                root.message = Translation.tr("Authorization cancelled or denied.");
            else if (exitCode !== 0)
                root.message = Translation.tr("Failed with exit code %1.").arg(exitCode);
            else
                root.message = applyProc.action === "on"
                    ? Translation.tr("Power saving enabled.")
                    : Translation.tr("Normal power restored.");
            root.refreshState();
        }
    }

    ContentSection {
        icon: "battery_saver"
        title: Translation.tr("Battery")

        RippleButtonWithIcon {
            Layout.fillWidth: true
            implicitHeight: 64
            buttonRadius: Appearance.rounding.normal
            toggled: root.active
            enabled: !root.busy
            colBackground: Appearance.colors.colLayer2
            colBackgroundToggled: Appearance.colors.colPrimary

            mainContentComponent: Component {
                ColumnLayout {
                    spacing: 2
                    StyledText {
                        text: root.busy
                            ? Translation.tr("Applying…")
                            : root.active
                                ? Translation.tr("Power saving mode is ON")
                                : Translation.tr("Power saving mode is OFF")
                        font.pixelSize: Appearance.font.pixelSize.larger
                        color: root.active
                            ? Appearance.colors.colOnPrimary
                            : Appearance.colors.colOnSecondaryContainer
                    }
                    StyledText {
                        text: root.busy
                            ? Translation.tr("Please wait")
                            : root.active
                                ? Translation.tr("Click to restore normal power")
                                : Translation.tr("Click to cap CPU, GPU, display and radios")
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: root.active
                            ? Appearance.colors.colOnPrimary
                            : Appearance.colors.colOnLayer2
                    }
                }
            }

            onClicked: root.toggle()

            StyledToolTip {
                text: Translation.tr("Toggles CPU power limits, GPU limits, 60 Hz, dim screen, Bluetooth off and Wi-Fi power saving")
            }
        }

        StyledText {
            visible: root.message.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 4
            text: root.message
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
    }

    ContentSection {
        icon: "list"
        title: Translation.tr("What it does")

        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• CPU: powersave governor, EPP=power, turbo off, 35% max P-state, 8 W package limit")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• GPU: NVIDIA is not used; it powers down after the next login (external HDMI is unavailable in this mode)")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• Display: internal panel at 60 Hz and 30% brightness")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• Radios: Bluetooth off, Wi-Fi power saving on
        }
        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• Keyboard: Acer RGB backlight off (requires the facer module)")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("• Compositor: animations, blur and shadows off")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: 4
            text: Translation.tr("Every changed value is saved and restored when you toggle the mode off. The first activation may ask for authorization.")
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnLayer2
            wrapMode: Text.WordWrap
        }
    }
}
