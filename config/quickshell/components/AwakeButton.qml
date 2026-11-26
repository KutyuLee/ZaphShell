import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import ".."

Item {
    id: root

    property var targetScreen: null
    property bool ownsActivePanel: true
    readonly property bool isPanelDocking: root.ownsActivePanel && (ShellState.awakePanelOpen || ShellState.rightIslandOwner === "awake")
    readonly property bool isShown: ShellState.awakeActive || isPanelDocking
    readonly property bool isActive: root.ownsActivePanel && ShellState.awakePanelOpen
    readonly property bool isPillHighlighted: isShown && (isActive || mouseArea.containsMouse)
    readonly property bool liveHasTimer: ShellState.awakeActive && ShellState.awakeTimerRemainingSec > 0
    readonly property string liveTimerText: liveHasTimer ? ShellState.formatAwakeRemaining(true) : ""
    property bool frozenHasTimer: false
    property string frozenTimerText: ""
    readonly property bool hasTimer: ShellState.awakeActive ? liveHasTimer : (isPanelDocking ? frozenHasTimer : false)
    readonly property string displayTimerText: ShellState.awakeActive ? liveTimerText : (isPanelDocking ? frozenTimerText : "")
    readonly property real contentWidth: hasTimer ? (btnRow.implicitWidth + 14) : 24
    readonly property real trailGap: 10
    readonly property real targetSlotWidth: isShown ? (contentWidth + trailGap) : 0

    function syncFrozenTimer() {
        if (ShellState.awakeActive) {
            frozenHasTimer = liveHasTimer;
            frozenTimerText = liveTimerText;
        } else if (!isPanelDocking) {
            frozenHasTimer = false;
            frozenTimerText = "";
        }
    }

    onLiveHasTimerChanged: syncFrozenTimer()
    onLiveTimerTextChanged: syncFrozenTimer()
    onIsPanelDockingChanged: syncFrozenTimer()

    property bool initialized: false
    property real animatedSlotWidth: 0
    Component.onCompleted: {
        syncFrozenTimer();
        animatedSlotWidth = targetSlotWidth;
        initialized = true;
    }
    onTargetSlotWidthChanged: {
        if (!initialized) {
            animatedSlotWidth = targetSlotWidth;
            return;
        }
        slotWidthAnim.stop();
        slotWidthAnim.to = targetSlotWidth;
        slotWidthAnim.restart();
    }

    NumberAnimation {
        id: slotWidthAnim
        target: root
        property: "animatedSlotWidth"
        duration: ShellState.animDur(320, 220)
        easing.type: ShellState.animPrimaryEase
    }

    width: animatedSlotWidth
    implicitWidth: animatedSlotWidth
    height: 24
    implicitHeight: 24
    clip: true
    opacity: isShown ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: ShellState.animDur(260, 180); easing.type: ShellState.animPrimaryEase } }
    visible: animatedSlotWidth > 0.25 || opacity > 0.01

    Rectangle {
        id: pillRect
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, root.animatedSlotWidth - root.trailGap)
        height: 24
        radius: 12
        clip: true
        color: awakeBtnLg.isLiquidActive
            ? "transparent"
            : (root.isActive
                ? Theme.glassSurfaceActive
                : (mouseArea.containsMouse ? Theme.glassSurfaceHover : "transparent"))
        border.width: 0

        LiquidGlassSurface {
            id: awakeBtnLg
            anchors.fill: parent
            z: -1
            cornerRadius: 12
            active: root.isActive
            hovered: mouseArea.containsMouse
            onlyWhenHighlighted: true
        }

        scale: !root.isShown ? 0.72 : (mouseArea.pressed ? 0.92 : (mouseArea.containsMouse ? 1.05 : 1.0))
        Behavior on scale { NumberAnimation { duration: ShellState.animDur(160, 115); easing.type: ShellState.animPrimaryEase } }
        Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 130) } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: "󰅶"
                font.family: Theme.iconFont
                font.pixelSize: 13
                color: root.isActive ? Theme.accent : Theme.text
                Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 140) } }
                layer.enabled: ShellState.liquidGlassEnabled
                layer.effect: DropShadow {
                    verticalOffset: 1
                    radius: 4
                    samples: 9
                    color: Qt.rgba(0, 0, 0, Theme.lightMode ? 0.22 : 0.78)
                }
            }

            Text {
                visible: root.hasTimer
                text: root.displayTimerText
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
                color: root.isActive ? Theme.accent : Theme.subtext
                Behavior on color { ColorAnimation { duration: ShellState.animDur(180, 140) } }
                layer.enabled: ShellState.liquidGlassEnabled
                layer.effect: DropShadow {
                    verticalOffset: 1
                    radius: 4
                    samples: 9
                    color: Qt.rgba(0, 0, 0, Theme.lightMode ? 0.22 : 0.78)
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            enabled: root.isShown
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                ShellState.activateMonitor(root.targetScreen);
                ShellState.toggleAwakePanel();
            }
        }
    }
}
