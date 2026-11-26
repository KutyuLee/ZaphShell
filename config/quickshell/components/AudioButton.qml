import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Pipewire
import ".."

Rectangle {
    id: root

    property var targetScreen: null
    property bool ownsActivePanel: true
    readonly property bool isActive: root.ownsActivePanel && ShellState.audioPanelOpen
    readonly property bool isPillHighlighted: isActive || mouseArea.containsMouse

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool isMuted: audio ? audio.muted : false
    readonly property real vol: (audio && !isNaN(audio.volume)) ? Math.min(1.0, Math.max(0.0, audio.volume)) : 0.0

    function getAudioIcon() {
        if (isMuted || vol <= 0.001) return "󰝟";
        if (vol < 0.33) return "󰕿";
        if (vol < 0.66) return "󰖀";
        return "󰕾";
    }

    implicitWidth: 24
    implicitHeight: 24
    radius: height / 2
    color: audioBtnLg.isLiquidActive
        ? "transparent"
        : (root.isActive
            ? Theme.glassSurfaceActive
            : (mouseArea.containsMouse ? Theme.glassSurfaceHover : "transparent"))
    border.width: 0

    LiquidGlassSurface {
        id: audioBtnLg
        anchors.fill: parent
        z: -1
        cornerRadius: parent.height / 2
        active: root.isActive
        hovered: mouseArea.containsMouse
        onlyWhenHighlighted: true
    }

    scale: mouseArea.pressed ? 0.92 : (mouseArea.containsMouse ? 1.05 : 1.0)
    Behavior on scale { NumberAnimation { duration: ShellState.animDur(160, 115); easing.type: ShellState.animPrimaryEase } }
    Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 130) } }

    Text {
        anchors.centerIn: parent
        text: root.getAudioIcon()
        font.family: Theme.iconFont
        font.pixelSize: 14
        color: root.isActive
            ? Theme.accent
            : (root.isMuted ? Theme.textDim : Theme.text)
        Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 140) } }
        layer.enabled: ShellState.liquidGlassEnabled
        layer.effect: DropShadow {
            verticalOffset: 1
            radius: 4
            samples: 9
            color: Qt.rgba(0, 0, 0, Theme.lightMode ? 0.22 : 0.78)
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: mouse => {
            ShellState.activateMonitor(root.targetScreen);
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                if (root.audio) root.audio.muted = !root.audio.muted;
            } else {
                ShellState.toggleAudioPanel();
            }
        }

        onWheel: wheel => {
            if (root.audio) {
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                root.audio.volume = Math.max(0.0, Math.min(1.0, root.vol + delta));
                if (root.audio.muted && delta > 0) root.audio.muted = false;
            }
        }
    }
}
