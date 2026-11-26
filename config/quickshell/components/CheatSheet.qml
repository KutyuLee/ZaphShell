import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import ".."

IslandFloatPanel {
    id: root

    open: ShellState.cheatSheetOpen
    modalMode: "cheatSheet"
    layerNamespace: "quickshell-cheatsheet"
    useLiquidGlass: false
    onCloseRequested: ShellState.cheatSheetOpen = false

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // Header Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 20
                color: Theme.lightMode ? Qt.rgba(0.0, 0.0, 0.0, 0.05) : Qt.rgba(0.063, 0.063, 0.082, 1.0)
                border.color: Theme.lightMode ? Theme.glassBorder : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰌌"
                    font.family: Theme.iconFont
                    font.pixelSize: 19
                    color: Theme.text
                }
            }

            ColumnLayout {
                spacing: 2

                Text {
                    text: "Keyboard Shortcuts"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    text: "System & desktop keybindings"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.subtext
                }
            }

            Item { Layout.fillWidth: true }

            // Top-Right Close Button
            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 13
                color: closeEscMouse.containsMouse
                    ? (Theme.lightMode ? Qt.rgba(0.0, 0.0, 0.0, 0.09) : Qt.rgba(0.11, 0.11, 0.14, 1.0))
                    : (Theme.lightMode ? Qt.rgba(0.0, 0.0, 0.0, 0.045) : Qt.rgba(0.063, 0.063, 0.082, 1.0))
                border.color: closeEscMouse.containsMouse
                    ? (Theme.lightMode ? Theme.glassHighlight : Qt.rgba(1.0, 1.0, 1.0, 0.22))
                    : (Theme.lightMode ? Theme.glassCardBorder : Qt.rgba(1.0, 1.0, 1.0, 0.10))
                border.width: 1
                scale: closeEscMouse.pressed ? 0.90 : (closeEscMouse.containsMouse ? 1.05 : 1.0)
                Behavior on scale { NumberAnimation { duration: ShellState.animDur(160, 115); easing.type: ShellState.animPrimaryEase } }
                Behavior on color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
                Behavior on border.color { ColorAnimation { duration: ShellState.animDur(160, 115) } }

                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: closeEscMouse.containsMouse ? Theme.text : Theme.subtext
                    Behavior on color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
                }

                MouseArea {
                    id: closeEscMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        ShellState.cheatSheetOpen = false;
                    }
                }
            }
        }

        // Separator line
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.lightMode ? Theme.glassBorder : Qt.rgba(1.0, 1.0, 1.0, 0.07)
        }

        // 3x3 Grid of Categorized Shortcut Cards (scrollable on compact screens, non-scrolling on standard displays)
        Flickable {
            id: gridFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: shortcutsGrid.implicitHeight
            interactive: contentHeight > height + 1
            boundsBehavior: Flickable.StopAtBounds

            readonly property real topFade: Math.min(1.0, Math.max(0.0, contentY / 16.0))
            readonly property real botFade: Math.min(1.0, Math.max(0.0, (contentHeight - height - contentY) / 16.0))
            layer.enabled: gridFlick.topFade > 0.005 || gridFlick.botFade > 0.005
            layer.effect: OpacityMask {
                maskSource: Item {
                    width: Math.max(1, gridFlick.width)
                    height: Math.max(1, gridFlick.height)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - gridFlick.topFade) }
                            GradientStop { position: 0.04; color: Qt.rgba(1, 1, 1, 1.0 - 0.65 * gridFlick.topFade) }
                            GradientStop { position: 0.10; color: "#ffffffff" }
                            GradientStop { position: 0.90; color: "#ffffffff" }
                            GradientStop { position: 0.96; color: Qt.rgba(1, 1, 1, 1.0 - 0.65 * gridFlick.botFade) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - gridFlick.botFade) }
                        }
                    }
                }
            }

            GridLayout {
                id: shortcutsGrid
                width: gridFlick.width
                height: Math.max(gridFlick.height, implicitHeight)
                columns: 3
                rowSpacing: 10
                columnSpacing: 12

                // 1. Applications
                ShortcutCard {
                    icon: "󰅟"
                    title: "Applications"
                    ShortcutRow { key: "SUPER + T"; desc: "Terminal · kitty" }
                    ShortcutRow { key: "SUPER + W"; desc: "Browser · firefox" }
                    ShortcutRow { key: "SUPER + C"; desc: "Editor · codium" }
                    ShortcutRow { key: "SUPER + E"; desc: "Files · thunar" }
                    ShortcutRow { key: "CTRL + ALT + V"; desc: "Audio · pwvucontrol" }
                }

                // 2. Special Workspaces (Scratchpads)
                ShortcutCard {
                    icon: "󰵉"
                    title: "Scratchpads"
                    ShortcutRow { key: "SUPER + S"; desc: "Toggle Special" }
                    ShortcutRow { key: "CTRL+SHIFT+Esc"; desc: "System Monitor" }
                    ShortcutRow { key: "SUPER + M"; desc: "Music Scratchpad" }
                    ShortcutRow { key: "SUPER + D"; desc: "Communication" }
                    ShortcutRow { key: "SUPER + ALT + S"; desc: "Send to Special" }
                    ShortcutRow { key: "C+SUPER+S+↓"; desc: "Pull from Special" }
                }

                // 3. System & Interface
                ShortcutCard {
                    icon: "󰍹"
                    title: "System & Interface"
                    ShortcutRow { key: "SUPER (Tap)"; desc: "App Launcher" }
                    ShortcutRow { key: "SUPER + Space"; desc: "Keyboard Layout" }
                    ShortcutRow { key: "SUPER + A"; desc: "Show / Hide Desktop" }
                    ShortcutRow { key: "SUPER + N"; desc: "Control Center" }
                    ShortcutRow { key: "CTRL + ALT + Del"; desc: "Power / Session Menu" }
                    ShortcutRow { key: "SUPER + L"; desc: "Lock Screen" }
                    ShortcutRow { key: "SUPER+SHIFT+L"; desc: "Suspend / Sleep" }
                    ShortcutRow { key: "SUPER+SHIFT+R"; desc: "Restart Shell" }
                }

                // 4. Window Actions
                ShortcutCard {
                    icon: "󰖲"
                    title: "Window Actions"
                    ShortcutRow { key: "SUPER + Q"; desc: "Close Window" }
                    ShortcutRow { key: "SUPER + Arrows"; desc: "Focus Direction" }
                    ShortcutRow { key: "SUPER+LMB/RMB"; desc: "Drag / Resize Window" }
                    ShortcutRow { key: "SUPER+ALT+Space"; desc: "Toggle Floating" }
                    ShortcutRow { key: "SUPER + F"; desc: "Fullscreen" }
                    ShortcutRow { key: "SUPER + ALT + F"; desc: "Bordered Fullscreen" }
                    ShortcutRow { key: "SUPER + ALT + \\"; desc: "Picture-in-Picture" }
                }

                // 5. Sizing & Modes
                ShortcutCard {
                    icon: "󰩨"
                    title: "Sizing & Modes"
                    ShortcutRow { key: "SUPER + P"; desc: "Pin Window" }
                    ShortcutRow { key: "SUPER + Z / X"; desc: "Move / Resize Mode" }
                    ShortcutRow { key: "CTRL+SUPER+\\"; desc: "Center Window" }
                    ShortcutRow { key: "C+S+ALT+\\"; desc: "Normalize 50%" }
                    ShortcutRow { key: "SUPER + - / ="; desc: "Width · S+ALT+←/→" }
                    ShortcutRow { key: "SUPER+SHIFT+-/="; desc: "Height · S+ALT+↑/↓" }
                }

                // 6. Overview & Groups
                ShortcutCard {
                    icon: "󰓩"
                    title: "Overview & Groups"
                    ShortcutRow { key: "ALT + TAB"; desc: "Workspace Overview" }
                    ShortcutRow { key: "SHIFT+ALT+TAB"; desc: "Overview · Prev WS" }
                    ShortcutRow { key: "CTRL+ALT+TAB"; desc: "Next in Group" }
                    ShortcutRow { key: "C+S+ALT+TAB"; desc: "Prev in Group" }
                    ShortcutRow { key: "SUPER + , / U"; desc: "Group / Ungroup" }
                    ShortcutRow { key: "SUPER+SHIFT+,"; desc: "Lock Active Group" }
                }

                // 7. Workspace Navigation
                ShortcutCard {
                    icon: "󱂬"
                    title: "Workspaces"
                    ShortcutRow { key: "SUPER + [0-9]"; desc: "Switch Workspace" }
                    ShortcutRow { key: "CTRL+SUPER+[0-9]"; desc: "Switch WS Group" }
                    ShortcutRow { key: "SUPER+ALT+[0-9]"; desc: "Move Window to WS" }
                    ShortcutRow { key: "SUPER+SHIFT+[0-9]"; desc: "Move Silently to WS" }
                    ShortcutRow { key: "C+S+ALT+[0-9]"; desc: "Move to WS Group" }
                    ShortcutRow { key: "SUPER+Scroll/Pg"; desc: "Next / Prev WS" }
                    ShortcutRow { key: "S+ALT+Scroll/Pg"; desc: "Move Next / Prev WS" }
                }

                // 8. Clipboard & Alerts
                ShortcutCard {
                    icon: "󰅍"
                    title: "Clipboard & Alerts"
                    ShortcutRow { key: "SUPER + V"; desc: "Clipboard Manager" }
                    ShortcutRow { key: "SUPER + ALT + V"; desc: "Delete Latest Clip" }
                    ShortcutRow { key: "C+S+ALT+V"; desc: "Paste Latest Clip" }
                    ShortcutRow { key: "SUPER + ."; desc: "Emoji Picker" }
                    ShortcutRow { key: "CTRL + ALT + C"; desc: "Clear Notifications" }
                }

                // 9. Media & Capture
                ShortcutCard {
                    icon: "󰝚"
                    title: "Media & Capture"
                    ShortcutRow { key: "CTRL+SUPER+Space"; desc: "Play / Pause Toggle" }
                    ShortcutRow { key: "CTRL+SUPER+=/-"; desc: "Next / Prev Track" }
                    ShortcutRow { key: "CTRL+SUPER+Bksp"; desc: "Stop Playback" }
                    ShortcutRow { key: "SUPER+SHIFT+M"; desc: "Mute Audio" }
                    ShortcutRow { key: "Print"; desc: "Full Screenshot" }
                    ShortcutRow { key: "SUPER+SHIFT+S"; desc: "Region Screenshot" }
                    ShortcutRow { key: "Media / Fn Keys"; desc: "Vol, Mic, Brightness" }
                }
            }
        }

        // Footer hint
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Text {
                text: "󰌌"
                font.family: Theme.iconFont
                font.pixelSize: 12
                color: Theme.textDim
            }

            Text {
                text: "Press Super + / or Esc to close this cheat sheet"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textDim
            }
        }
    }

    // Helper component for clean category card
    component ShortcutCard: Rectangle {
        required property string icon
        required property string title
        default property alias rows: cardCol.children

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        Layout.minimumHeight: Math.max(146, cardCol.implicitHeight + 20)
        implicitHeight: Math.max(146, cardCol.implicitHeight + 20)
        clip: true
        radius: 18
        color: Theme.lightMode ? Qt.rgba(1.0, 1.0, 1.0, 0.78) : Qt.rgba(0.043, 0.043, 0.059, 1.0)
        border.color: Theme.lightMode ? Theme.glassCardBorder : Qt.rgba(0.11, 0.11, 0.138, 1.0)
        border.width: 1

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: icon; font.family: Theme.iconFont; font.pixelSize: 13; color: Theme.subtext }
                Text {
                    text: title
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.text
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }
    }

    // Helper component for clean shortcut row
    component ShortcutRow: RowLayout {
        required property string key
        required property string desc
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredHeight: 18
            Layout.preferredWidth: Math.min(148, keyText.implicitWidth + 12)
            Layout.alignment: Qt.AlignVCenter
            radius: 9
            color: Theme.lightMode ? Qt.rgba(0.0, 0.0, 0.0, 0.07) : Qt.rgba(0.078, 0.078, 0.102, 1.0)
            border.color: Theme.lightMode ? Theme.glassCardBorder : Qt.rgba(1.0, 1.0, 1.0, 0.09)
            border.width: 1

            Text {
                id: keyText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, 138)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: key
                font.family: Theme.fontFamily
                font.pixelSize: 9
                font.bold: true
                color: Theme.text
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: desc
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.subtext
        }
    }
}
