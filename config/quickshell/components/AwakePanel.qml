import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "./cc"

PanelWindow {
    id: root

    anchors {
        right: true
        top: true
        bottom: true
    }

    margins {
        right: 0
        top: 0
        bottom: 0
    }

    property var barWindow: null
    readonly property real h: Math.max(0, ShellState.rightIslandHeight - Theme.barHeight)
    readonly property real targetW: ShellState.targetAwakePanelWidth
    readonly property real targetH: ShellState.targetAwakePanelHeight
    readonly property real smoothHRatio: Math.min(1.0, Math.max(0.0, (ShellState.smoothRightIslandHeight - Theme.barHeight) / Math.max(1, targetH)))
    readonly property real rightOffset: Theme.barMarginX
    readonly property bool isActiveRight: ShellState.awakePanelOpen || ShellState.rightIslandOwner === "awake"

    implicitWidth: targetW + Theme.barMarginX + 56
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-awake-panel"
    WlrLayershell.keyboardFocus: ShellState.awakePanelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: 0
    visible: h > 0.5 && isActiveRight
    mask: Region { item: awakeContent }

    HyprlandFocusGrab {
        active: ShellState.awakePanelOpen && root.visible
        windows: root.barWindow ? [root, root.barWindow] : [root]
        onCleared: {
            ShellState.awakePanelOpen = false;
        }
    }

    Item {
        focus: ShellState.awakePanelOpen
        Keys.onEscapePressed: ShellState.awakePanelOpen = false
    }

    DesktopCaptureSource {
        id: awakeCap
        targetScreen: root.screen
        sceneWidth: root.screen ? root.screen.width : ShellState.mainScreenWidth
        sceneHeight: root.screen ? root.screen.height : ShellState.mainScreenHeight
        active: ShellState.liquidGlassEnabled && root.visible
    }

    // Aligned flush with ScreenFrame's Right Morphing Island
    Item {
        id: awakeContent
        x: root.width - root.rightOffset - ShellState.rightIslandWidth
        y: 0
        width: Math.max(1, ShellState.rightIslandWidth)
        height: Math.max(1, root.h)
        clip: true

        BottomGlassWave {
            z: 20
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            panelWidth: parent.width
            panelHeight: parent.height
            cornerRadius: ShellState.rightIslandRadius
            intensity: 1.0
            active: ShellState.liquidGlassEnabled && ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && ShellState.awakePanelOpen && ShellState.rightIslandHeight > Theme.barHeight + 2
        }

        // Subtle inset glass divider between Right Island header and Keep Awake body
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 1
            color: Theme.glassBorder
        }

        Item {
            id: awakeScaled
            readonly property bool liquidGlassHost: true
            readonly property var liquidSource: awakeCap.textureSource
            readonly property bool liquidSourceReady: awakeCap.ready
            readonly property real liquidOriginX: (root.screen ? root.screen.width : ShellState.mainScreenWidth) - root.width
            readonly property real liquidOriginY: Theme.barBottomY
            readonly property real liquidTexWidth: awakeCap.sceneWidth
            readonly property real liquidTexHeight: awakeCap.sceneHeight
            readonly property real liquidLayoutRev: ShellState.rightIslandWidth
                + ShellState.smoothRightIslandHeight * 3.0
                + ShellState.rightIslandDeformScaleY * 1000.0
            readonly property real scaleX: ShellState.rightIslandWidth / Math.max(1, root.targetW)
            readonly property real scaleY: (0.72 + 0.28 * root.smoothHRatio) * ShellState.rightIslandDeformScaleY
            width: root.targetW
            height: root.targetH
            anchors.top: parent.top
            anchors.right: parent.right
            opacity: Math.min(1.0, Math.max(0.0, root.smoothHRatio * 1.35))

            transform: Scale {
                origin.x: root.targetW
                origin.y: 0
                xScale: awakeScaled.scaleX
                yScale: awakeScaled.scaleY
            }

            AwakeMenuContent {
                id: awakeMenuView
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 12
                anchors.bottomMargin: 14
                active: ShellState.awakePanelOpen
                showBackButton: false
            }
        }
    }
}
