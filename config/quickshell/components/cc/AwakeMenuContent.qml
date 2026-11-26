import QtQuick
import QtQuick.Layouts
import "../.."
import ".."

Item {
    id: root

    property bool active: false
    property bool showBackButton: false
    signal backRequested()

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header Row
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 6

            GlassBox {
                visible: root.showBackButton
                implicitWidth: 28
                implicitHeight: 28
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                cornerRadius: 14
                hovered: backBtnMouse.containsMouse
                pressed: backBtnMouse.pressed

                Text {
                    anchors.centerIn: parent
                    text: "󰅁"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.text
                }

                MouseArea {
                    id: backBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.backRequested()
                }
            }

            Text {
                visible: !root.showBackButton
                text: "󰅶"
                font.family: Theme.iconFont
                font.pixelSize: 15
                color: ShellState.awakeActive ? Theme.text : Theme.textDim
            }

            Text {
                Layout.fillWidth: true
                text: "Keep Awake"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Theme.text
                elide: Text.ElideRight
            }

            Rectangle {
                implicitWidth: statusLbl.implicitWidth + 14
                implicitHeight: 22
                radius: 11
                color: Theme.glassCard
                border.width: 1
                border.color: Theme.glassBorder

                Text {
                    id: statusLbl
                    anchors.centerIn: parent
                    text: !ShellState.awakeActive
                        ? "Off"
                        : (ShellState.awakeTimerRemainingSec > 0
                            ? ShellState.formatAwakeRemaining(false)
                            : "Indefinite")
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    color: ShellState.awakeActive ? Theme.subtext : Theme.textDim
                }
            }
        }

        // Section Title
        Text {
            text: "AUTO TURN-OFF TIMER"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.7
            color: Theme.textDim
        }

        // Timer Presets 3x2 Grid
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 6
            columnSpacing: 6

            Repeater {
                model: [
                    { label: "15 min", mins: 15 },
                    { label: "30 min", mins: 30 },
                    { label: "1 hour", mins: 60 },
                    { label: "2 hours", mins: 120 },
                    { label: "4 hours", mins: 240 },
                    { label: "No Timer", mins: 0 }
                ]

                delegate: GlassBox {
                    id: presetCard
                    required property var modelData
                    readonly property bool isPresetActive: ShellState.awakeActive
                        && ShellState.awakeTimerDurationMin === modelData.mins
                        && (modelData.mins === 0 ? ShellState.awakeTimerRemainingSec === 0 : ShellState.awakeTimerRemainingSec > 0)

                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    cornerRadius: 18
                    active: isPresetActive
                    hovered: presetMouse.containsMouse
                    pressed: presetMouse.pressed

                    Text {
                        anchors.centerIn: parent
                        text: presetCard.modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: presetCard.isPresetActive ? Font.Bold : Font.Medium
                        color: presetCard.isPresetActive ? Theme.text : Theme.subtext
                    }

                    MouseArea {
                        id: presetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.setAwakeTimer(presetCard.modelData.mins)
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Turn On / Turn Off Action Button
        GlassBox {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            cornerRadius: 19
            hovered: toggleActionMouse.containsMouse
            pressed: toggleActionMouse.pressed
            active: !ShellState.awakeActive

            RowLayout {
                anchors.centerIn: parent
                spacing: 7

                Text {
                    text: ShellState.awakeActive ? "󰒲" : "󰅶"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.text
                }

                Text {
                    text: ShellState.awakeActive ? "Turn Off Keep Awake" : "Turn On Keep Awake"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
            }

            MouseArea {
                id: toggleActionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (ShellState.awakeActive) {
                        ShellState.turnOffAwake();
                    } else {
                        ShellState.setAwakeTimer(0);
                    }
                }
            }
        }
    }
}
