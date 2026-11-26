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
    readonly property real targetW: ShellState.targetAudioPanelWidth
    readonly property real targetH: Math.max(1, ShellState.targetAudioPanelHeight)
    property real animTargetH: targetH
    Behavior on animTargetH {
        enabled: root.h > 2 && ShellState.audioPanelOpen
        NumberAnimation { duration: ShellState.rightPanelAdaptDur; easing.type: ShellState.animPrimaryEase }
    }
    readonly property real smoothHRatio: Math.min(1.0, Math.max(0.0, (ShellState.smoothRightIslandHeight - Theme.barHeight) / Math.max(1, root.animTargetH)))
    readonly property real rightOffset: Theme.barMarginX
    readonly property bool isActiveRight: ShellState.audioPanelOpen || ShellState.rightIslandOwner === "audio"

    implicitWidth: targetW + Theme.barMarginX + 56
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-audio-panel"
    WlrLayershell.keyboardFocus: ShellState.audioPanelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: 0
    visible: h > 0.5 && isActiveRight
    mask: Region { item: audioContent }

    HyprlandFocusGrab {
        active: ShellState.audioPanelOpen && root.visible
        windows: root.barWindow ? [root, root.barWindow] : [root]
        onCleared: {
            ShellState.audioPanelOpen = false;
        }
    }

    Item {
        focus: ShellState.audioPanelOpen
        Keys.onEscapePressed: ShellState.audioPanelOpen = false
    }

    DesktopCaptureSource {
        id: audioCap
        targetScreen: root.screen
        sceneWidth: root.screen ? root.screen.width : ShellState.mainScreenWidth
        sceneHeight: root.screen ? root.screen.height : ShellState.mainScreenHeight
        active: ShellState.liquidGlassEnabled && root.visible
    }

    // Aligned flush with ScreenFrame's Right Morphing Island
    Item {
        id: audioContent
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
            active: ShellState.liquidGlassEnabled && ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && ShellState.audioPanelOpen && ShellState.rightIslandHeight > Theme.barHeight + 2
        }

        // Subtle inset glass divider between the Right Island header row and Audio panel body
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
            id: audioScaled
            readonly property bool liquidGlassHost: true
            readonly property var liquidSource: audioCap.textureSource
            readonly property bool liquidSourceReady: audioCap.ready
            readonly property real liquidOriginX: (root.screen ? root.screen.width : ShellState.mainScreenWidth) - root.width
            readonly property real liquidOriginY: Theme.barBottomY
            readonly property real liquidTexWidth: audioCap.sceneWidth
            readonly property real liquidTexHeight: audioCap.sceneHeight
            readonly property real liquidLayoutRev: ShellState.rightIslandWidth
                + ShellState.smoothRightIslandHeight * 3.0
                + ShellState.rightIslandDeformScaleY * 1000.0
                + mixerView.appsScrollY * 1.09
                + mixerView.outputCardHeight * 2.13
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
                xScale: audioScaled.scaleX
                yScale: audioScaled.scaleY
            }

            AudioMixerContent {
                id: mixerView
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 12
                anchors.bottomMargin: 14
                active: ShellState.audioPanelOpen
                showMasterSection: true
                onPreferredContentHeightChanged: {
                    if (ShellState.audioPanelOpen && mixerView.hasLoaded) {
                        ShellState.audioPanelContentHeight = preferredContentHeight + 26;
                    }
                }
            }
        }
    }

    Connections {
        target: ShellState
        function onAudioPanelOpenChanged() {
            if (ShellState.audioPanelOpen && mixerView.hasLoaded) {
                ShellState.audioPanelContentHeight = mixerView.preferredContentHeight + 26;
            }
        }
    }
}
