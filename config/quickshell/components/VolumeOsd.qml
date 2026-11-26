import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import ".."

PanelWindow {
    id: root

    // Centered at the top — morphs directly inside the Center Dynamic Island
    anchors {
        top: true
    }

    margins {
        top: 0
    }

    implicitWidth: 500
    implicitHeight: Theme.barTopGap + 72
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-volume-osd"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    readonly property bool isVolumeMode: ShellState.centerIslandMode === "volume"
    visible: osdContent.opacity > 0.005
    mask: Region { item: osdHitMask }

    Item {
        id: osdHitMask
        x: osdContent.x
        y: osdContent.y
        width: root.isVolumeMode ? osdContent.width : 0
        height: root.isVolumeMode ? osdContent.height : 0
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool isMuted: audio ? audio.muted : false
    readonly property real vol: (audio && !isNaN(audio.volume)) ? Math.min(1.0, Math.max(0.0, audio.volume)) : 0.0
    property real displayVol: isMuted ? 0.0 : vol
    Behavior on displayVol {
        NumberAnimation { duration: ShellState.animDur(120, 70); easing.type: ShellState.animPrimaryEase }
    }
    property bool draggingMaster: false

    function getVolumeIcon() {
        if (isMuted || vol === 0) return "󰝟";
        if (vol < 0.33) return "󰕿";
        if (vol < 0.66) return "󰖀";
        return "󰕾";
    }

    Connections {
        target: ShellState
        function onVolumeOsdOpenChanged() {
            if (!ShellState.volumeOsdOpen) {
                root.draggingMaster = false;
            }
        }
    }

    // Clipped directly to the Center Dynamic Island pill bounds painted by ScreenFrame.qml
    Item {
        id: osdContent
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.barTopGap
        width: ShellState.centerIslandWidth
        height: ShellState.centerIslandHeight
        clip: true
        opacity: root.isVolumeMode ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: ShellState.animDur(270, 200); easing.type: Easing.InOutCubic }
        }

        Item {
            id: volDeformBox
            width: ShellState.targetVolumeIslandWidth
            height: ShellState.targetVolumeIslandHeight
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0

            transform: Scale {
                origin.x: volDeformBox.width / 2
                origin.y: 0
                xScale: ShellState.centerIslandWidth / Math.max(1, volDeformBox.width)
                yScale: ShellState.centerIslandHeight / Math.max(1, volDeformBox.height)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 14
                spacing: 10

                // 1. Volume / Mute Icon Button
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 15
                    color: muteMouse.containsMouse ? Theme.glassSurfaceHover : "transparent"
                    scale: muteMouse.pressed ? 0.92 : 1.0

                    Behavior on scale { NumberAnimation { duration: ShellState.animDur(160, 115); easing.type: ShellState.animPrimaryEase } }
                    Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 130) } }

                    Text {
                        anchors.centerIn: parent
                        text: root.getVolumeIcon()
                        font.family: Theme.iconFont
                        font.pixelSize: 17
                        color: root.isMuted ? Theme.textDim : Theme.text
                    }

                    MouseArea {
                        id: muteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.triggerVolumeOsd();
                            if (root.audio) {
                                root.audio.muted = !root.audio.muted;
                            }
                        }
                    }
                }

                // 2. Classic Thick Monochrome Capsule Slider
                Rectangle {
                    id: sliderTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    Layout.alignment: Qt.AlignVCenter
                    radius: 10
                    color: Theme.sliderTrack
                    border.color: Theme.glassBorder
                    border.width: 1
                    clip: true

                    Rectangle {
                        id: volOsdFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(parent.height, parent.height + (parent.width - parent.height) * root.displayVol)
                        radius: 10
                        color: root.isMuted ? Theme.glassSurfaceActive : Theme.sliderFill
                        border.color: root.isMuted ? Theme.glassBorder : Theme.glassHighlight
                        border.width: 1

                        Behavior on color {
                            ColorAnimation { duration: ShellState.animDur(140, 100) }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        function setVolFromX(mx) {
                            if (root.audio) {
                                ShellState.triggerVolumeOsd();
                                const usable = Math.max(1, sliderTrack.width - 20);
                                const normalized = (mx - 10) / usable;
                                root.audio.volume = Math.max(0.0, Math.min(1.0, normalized));
                                if (root.audio.muted && normalized > 0.01) {
                                    root.audio.muted = false;
                                }
                            }
                        }

                        onWheel: wheel => {
                            ShellState.triggerVolumeOsd();
                            if (root.audio) {
                                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                root.audio.volume = Math.max(0.0, Math.min(1.0, root.vol + delta));
                            }
                        }

                        onPressed: mouse => {
                            root.draggingMaster = true;
                            ShellState.pauseVolumeOsdTimer();
                            setVolFromX(mouse.x);
                        }
                        onPositionChanged: mouse => {
                            if (pressed) setVolFromX(mouse.x);
                        }
                        onReleased: {
                            root.draggingMaster = false;
                            ShellState.resumeVolumeOsdTimer();
                        }
                        onCanceled: {
                            root.draggingMaster = false;
                            ShellState.resumeVolumeOsdTimer();
                        }
                    }
                }

                // 3. Tabular Volume Percentage
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    text: root.isMuted ? "Mute" : (Math.round(root.vol * 100) + "%")
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                    color: root.isMuted ? Theme.textDim : Theme.text
                }
            }
        }
    }
}
