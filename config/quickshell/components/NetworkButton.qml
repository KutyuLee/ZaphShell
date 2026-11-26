import QtQuick
import Qt5Compat.GraphicalEffects
import ".."

Rectangle {
    id: root

    property var targetScreen: null
    property bool ownsActivePanel: true
    readonly property bool isActive: root.ownsActivePanel && ShellState.networkPanelOpen
    readonly property bool isPillHighlighted: isActive || mouseArea.containsMouse

    implicitWidth: 24
    implicitHeight: 24
    radius: height / 2
    color: netBtnLg.isLiquidActive
        ? "transparent"
        : (root.isActive
            ? Theme.glassSurfaceActive
            : (mouseArea.containsMouse ? Theme.glassSurfaceHover : "transparent"))
    border.width: 0

    LiquidGlassSurface {
        id: netBtnLg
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
        text: ShellState.netIcon
        font.family: Theme.iconFont
        font.pixelSize: 13
        color: root.isActive
            ? Theme.accent
            : (ShellState.netConnected ? Theme.text : Theme.textDim)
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
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            ShellState.activateMonitor(root.targetScreen);
            ShellState.toggleNetworkPanel();
        }
    }
}
