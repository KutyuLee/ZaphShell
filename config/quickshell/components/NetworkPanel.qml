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
    readonly property real targetW: ShellState.targetNetworkPanelWidth
    readonly property real targetH: Math.max(1, ShellState.targetNetworkPanelHeight)
    property real animTargetH: targetH
    Behavior on animTargetH {
        enabled: root.h > 2 && ShellState.networkPanelOpen
        NumberAnimation { duration: ShellState.rightPanelAdaptDur; easing.type: ShellState.animPrimaryEase }
    }
    readonly property real smoothHRatio: Math.min(1.0, Math.max(0.0, (ShellState.smoothRightIslandHeight - Theme.barHeight) / Math.max(1, root.animTargetH)))
    readonly property real rightOffset: Theme.barMarginX
    readonly property bool isActiveRight: ShellState.networkPanelOpen || ShellState.rightIslandOwner === "network"

    implicitWidth: targetW + Theme.barMarginX + 56
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-network-panel"
    WlrLayershell.keyboardFocus: ShellState.networkPanelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: 0
    visible: h > 0.5 && isActiveRight
    mask: Region { item: netContent }

    HyprlandFocusGrab {
        active: ShellState.networkPanelOpen && root.visible
        windows: root.barWindow ? [root, root.barWindow] : [root]
        onCleared: {
            ShellState.networkPanelOpen = false;
        }
    }

    Item {
        focus: ShellState.networkPanelOpen
        Keys.onEscapePressed: ShellState.networkPanelOpen = false
    }

    DesktopCaptureSource {
        id: netCap
        targetScreen: root.screen
        sceneWidth: root.screen ? root.screen.width : ShellState.mainScreenWidth
        sceneHeight: root.screen ? root.screen.height : ShellState.mainScreenHeight
        active: ShellState.liquidGlassEnabled && root.visible
    }

    // Aligned flush with ScreenFrame's Right Morphing Island
    Item {
        id: netContent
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
            active: ShellState.liquidGlassEnabled && ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && ShellState.networkPanelOpen && ShellState.rightIslandHeight > Theme.barHeight + 2
        }

        // Subtle inset glass divider between Right Island header and Network body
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
            id: netScaled
            readonly property bool liquidGlassHost: true
            readonly property var liquidSource: netCap.textureSource
            readonly property bool liquidSourceReady: netCap.ready
            readonly property real liquidOriginX: (root.screen ? root.screen.width : ShellState.mainScreenWidth) - root.width
            readonly property real liquidOriginY: Theme.barBottomY
            readonly property real liquidTexWidth: netCap.sceneWidth
            readonly property real liquidTexHeight: netCap.sceneHeight
            readonly property real liquidLayoutRev: ShellState.rightIslandWidth
                + ShellState.smoothRightIslandHeight * 3.0
                + ShellState.rightIslandDeformScaleY * 1000.0
                + netMenuView.listScrollY * 1.03
            readonly property real scaleX: ShellState.rightIslandWidth / Math.max(1, root.targetW)
            readonly property real scaleY: (0.72 + 0.28 * root.smoothHRatio) * ShellState.rightIslandDeformScaleY
            width: root.targetW
            height: root.animTargetH
            anchors.top: parent.top
            anchors.right: parent.right
            opacity: Math.min(1.0, Math.max(0.0, root.smoothHRatio * 1.35))

            transform: Scale {
                origin.x: root.targetW
                origin.y: 0
                xScale: netScaled.scaleX
                yScale: netScaled.scaleY
            }

            NetworkMenuContent {
                id: netMenuView
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 12
                anchors.bottomMargin: 14
                active: ShellState.networkPanelOpen
                showBackButton: false
                onPreferredContentHeightChanged: {
                    if (ShellState.networkPanelOpen && netMenuView.hasLoaded) {
                        ShellState.networkPanelContentHeight = preferredContentHeight + 26;
                    }
                }
            }
        }
    }

    Connections {
        target: ShellState
        function onNetworkPanelOpenChanged() {
            if (ShellState.networkPanelOpen && netMenuView.hasLoaded) {
                ShellState.networkPanelContentHeight = netMenuView.preferredContentHeight + 26;
            }
        }
    }
}
