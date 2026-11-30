import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import ".."
import "./cc"

PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    margins {
        top: 0
        bottom: 0
        left: 0
        right: 0
    }

    property bool overlayMode: false
    readonly property bool isFullscreenActive: root.overlayMode && ShellState.hasFullscreenOnScreen(root.screen)
    readonly property bool leftOverlayActive: root.ownsActivePanel && !ShellState.lockVisualOpen
        && (ShellState.leftIslandMode !== "collapsed" || ShellState.leftIslandHeight > Theme.barHeight + 0.5)
    readonly property bool centerOverlayActive: root.ownsActivePanel && !ShellState.lockVisualOpen
        && (ShellState.centerIslandMode !== "collapsed" || ShellState.centerIslandHeight > Theme.barHeight + 0.5 || ShellState.centerIslandY > Theme.barTopGap + 0.5)
    readonly property bool rightOverlayActive: root.ownsActivePanel && !ShellState.lockVisualOpen
        && (ShellState.rightIslandMode !== "collapsed" || ShellState.rightIslandHeight > Theme.barHeight + 0.5)
    readonly property bool dismissActive: ShellState.anyDismissiblePanelOpen && !ShellState.lockVisualOpen && (!root.overlayMode || root.isFullscreenActive)

    color: "transparent"
    WlrLayershell.layer: root.overlayMode ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: root.overlayMode ? "quickshell-frame-overlay" : "quickshell-frame"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    // Click-through when idle; catches clicks outside open panels (including on other monitors) below the top bar
    Item {
        id: backdropDismissMask
        x: 0
        y: root.dismissActive ? (root.overlayMode ? 0 : Theme.barBottomY) : 0
        width: root.dismissActive ? root.width : 0
        height: root.dismissActive ? (root.overlayMode ? root.height : Math.max(0, root.height - Theme.barBottomY)) : 0
    }
    mask: Region { item: backdropDismissMask }

    MouseArea {
        anchors.fill: backdropDismissMask
        enabled: root.dismissActive
        onClicked: ShellState.closeAll()
    }

    readonly property real w: root.width
    readonly property real h: root.height

    // Floating full-pill top bar bounds
    readonly property real barX: Theme.barMarginX
    readonly property real barRightX: Math.max(barX + barR * 2 + 20, w - Theme.barMarginX)
    readonly property real barTopY: Theme.barTopGap
    readonly property real topT: Theme.barBottomY
    readonly property real barR: Theme.barRadius

    readonly property bool isMainMonitor: ShellState.isMainScreen(root.screen)
    readonly property string screenName: root.screen ? String(root.screen.name || "") : Theme.mainMonitorName
    readonly property bool ownsActivePanel: root.screenName === ShellState.activeMonitorName

    function syncMainScreenBounds() {
        if (root.overlayMode) return;
        if (root.w > 0 && root.h > 0) {
            const sx = root.screen ? Number(root.screen.x || 0) : 0;
            const sy = root.screen ? Number(root.screen.y || 0) : 0;
            ShellState.setMonitorGeometry(root.screenName, sx, sy, root.w, root.h);
        }
    }

    Component.onCompleted: syncMainScreenBounds()
    onWChanged: syncMainScreenBounds()
    onHChanged: syncMainScreenBounds()

    // Shared per-monitor offscreen compositor (wallpaper + live app windows on this monitor) feeding Liquid Glass on all capsules
    DesktopCaptureSource {
        id: desktopCap
        active: ShellState.liquidGlassEnabled && !ShellState.lockVisualOpen && !root.overlayMode
        targetScreen: root.screen
        sceneWidth: root.w
        sceneHeight: root.h
    }

    Connections {
        target: ShellState
        function onControlCenterOpenChanged() {
            if (root.ownsActivePanel && ShellState.controlCenterOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onSysMenuOpenChanged() {
            if (root.ownsActivePanel && ShellState.sysMenuOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onNotifCenterOpenChanged() {
            if (root.ownsActivePanel && ShellState.notifCenterOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onWeatherOpenChanged() {
            if (root.ownsActivePanel && ShellState.weatherOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onAudioPanelOpenChanged() {
            if (root.ownsActivePanel && ShellState.audioPanelOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onNetworkPanelOpenChanged() {
            if (root.ownsActivePanel && ShellState.networkPanelOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onAwakePanelOpenChanged() {
            if (root.ownsActivePanel && ShellState.awakePanelOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onIsFloatingModalModeChanged() {
            if (root.ownsActivePanel && ShellState.isFloatingModalMode) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onCalendarOpenChanged() {
            if (root.ownsActivePanel && ShellState.calendarOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onAnyDismissiblePanelOpenChanged() {
            if (root.ownsActivePanel && ShellState.anyDismissiblePanelOpen) {
                ShellState.scheduleDesktopRefresh(5);
                desktopCap.refreshNow();
            }
        }
        function onCenterIslandModeChanged() {
            if (root.ownsActivePanel) desktopCap.triggerSettle();
        }
        function onLeftIslandModeChanged() {
            if (root.ownsActivePanel) desktopCap.triggerSettle();
        }
        function onRightIslandModeChanged() {
            if (root.ownsActivePanel) desktopCap.triggerSettle();
        }
        function onDesktopLayoutRevChanged() {
            if (root.ownsActivePanel) desktopCap.triggerSettle();
        }
    }

    readonly property bool liquidGlassReady: !root.overlayMode && ShellState.liquidGlassEnabled && desktopCap.ready

    // Reusable helper: standard dark translucent gradient shown when Liquid Glass is disabled or on secondary monitors
    component StandardCapsuleFill: Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.islandTopColor }
            GradientStop { position: 0.62; color: Theme.islandMidColor }
            GradientStop { position: 1.0; color: Theme.islandBottomColor }
        }
        border.width: 1
        border.color: Theme.borderStroke
    }

    // ================= 3 MORPHING BAR ISLANDS + CENTER DYNAMIC ISLAND =================
    Item {
        id: shellChromeRoot
        anchors.fill: parent
        enabled: !ShellState.startupShellHidden
        opacity: ShellState.startupShellHidden ? 0.0 : 1.0
        Behavior on opacity { NumberAnimation { duration: 720; easing.type: Easing.InOutCubic } }
        transform: Translate {
            y: ShellState.startupShellHidden ? -18 : 0
            Behavior on y { NumberAnimation { duration: 760; easing.type: Easing.OutQuart } }
        }

    // 1. Left Morphing Capsule (Arch + Workspaces + Scratchpads -> morphs in-place into System Menu)
    Rectangle {
        id: leftCapsule
        visible: !root.overlayMode || (root.isFullscreenActive && root.leftOverlayActive)
        x: root.barX
        y: root.barTopY
        width: root.ownsActivePanel ? ShellState.leftIslandWidth : ShellState.getSecondaryBarWidth(root.screenName, "left", ShellState.leftIslandBaseWidth)
        height: root.ownsActivePanel ? ShellState.leftIslandHeight : Theme.barHeight
        radius: root.ownsActivePanel ? ShellState.leftIslandRadius : root.barR
        color: "transparent"
        border.width: 0

        Behavior on width {
            enabled: !root.ownsActivePanel
            NumberAnimation { duration: ShellState.animDur(320, 220); easing.type: ShellState.animPrimaryEase }
        }

        StandardCapsuleFill {
            visible: !root.liquidGlassReady
        }

        LiquidGlassEffect {
            anchors.fill: parent
            visible: root.liquidGlassReady
            desktopSource: desktopCap.textureSource
            screenX: leftCapsule.x
            screenY: leftCapsule.y
            screenW: leftCapsule.width
            screenH: leftCapsule.height
            cornerRadius: leftCapsule.radius
            screenWidth: root.w
            screenHeight: root.h
        }

        BottomGlassWave {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            panelWidth: parent.width
            panelHeight: parent.height
            cornerRadius: parent.radius
            intensity: 1.0
            active: !ShellState.liquidGlassEnabled && ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && root.ownsActivePanel && (ShellState.sysMenuOpen || ShellState.leftIslandHeight > Theme.barHeight + 2)
        }
    }

    // 2. Center Dynamic Island (Active Window / Live Media -> morphs into Volume/Power/Notif/Control Center/Floating Modals)
    Rectangle {
        id: centerCapsule
        visible: (root.isMainMonitor || ShellState.secondaryFullBar) && (!root.overlayMode || (root.isFullscreenActive && root.centerOverlayActive))
        readonly property bool isSolidDarkModal: root.ownsActivePanel && (ShellState.centerIslandMode === "settings" || ShellState.centerIslandMode === "cheatSheet")
        width: root.ownsActivePanel ? ShellState.centerIslandWidth : ShellState.getSecondaryBarWidth(root.screenName, "center", ShellState.centerIslandBaseWidth)
        height: root.ownsActivePanel ? ShellState.centerIslandHeight : Theme.barHeight
        x: (root.w - width) / 2 + (root.ownsActivePanel ? ShellState.centerIslandShiftX : 0)
        y: root.ownsActivePanel ? ShellState.centerIslandY : root.barTopY
        radius: root.ownsActivePanel ? ShellState.centerIslandRadius : root.barR
        color: "transparent"
        border.width: 0

        StandardCapsuleFill {
            visible: !root.liquidGlassReady && !(centerCapsule.isSolidDarkModal && solidModalOverlay.opacity > 0.98)
        }

        LiquidGlassEffect {
            anchors.fill: parent
            visible: root.liquidGlassReady && !(centerCapsule.isSolidDarkModal && solidModalOverlay.opacity > 0.98)
            desktopSource: desktopCap.textureSource
            screenX: centerCapsule.x
            screenY: centerCapsule.y
            screenW: centerCapsule.width
            screenH: centerCapsule.height
            cornerRadius: centerCapsule.radius
            screenWidth: root.w
            screenHeight: root.h
        }

        // Deep obsidian non-glass modal surface for Settings & Shortcuts (replaces Liquid Glass and gray haze)
        Rectangle {
            id: solidModalOverlay
            anchors.fill: parent
            radius: parent.radius
            opacity: centerCapsule.isSolidDarkModal ? 1.0 : 0.0
            visible: opacity > 0.005
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.lightMode ? Qt.rgba(0.96, 0.965, 0.98, 0.985) : Qt.rgba(0.024, 0.024, 0.031, 0.99) }
                GradientStop { position: 1.0; color: Theme.lightMode ? Qt.rgba(0.93, 0.94, 0.965, 0.99) : Qt.rgba(0.014, 0.014, 0.018, 0.995) }
            }
            border.width: 1
            border.color: Theme.lightMode ? Qt.rgba(0.0, 0.0, 0.0, 0.09) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
            Behavior on opacity { NumberAnimation { duration: ShellState.animDur(220, 160); easing.type: ShellState.animPrimaryEase } }
        }

        readonly property bool isCenterPrimaryWaveMode: ShellState.centerIslandMode === "mediaToast"
            || ShellState.centerIslandMode === "ccMedia"
            || ShellState.centerIslandMode === "ccQuick"
        readonly property bool isCenterUtilityWaveMode: ShellState.centerIslandMode === "launcher"
            || ShellState.centerIslandMode === "emoji"
            || ShellState.centerIslandMode === "clipboard"

        BottomGlassWave {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            panelWidth: parent.width
            panelHeight: parent.height
            cornerRadius: parent.radius
            intensity: 1.0
            active: ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && root.ownsActivePanel && ShellState.centerIslandHeight > Theme.barHeight + 2
                && !parent.isSolidDarkModal
                && (parent.isCenterPrimaryWaveMode || parent.isCenterUtilityWaveMode)
                && (!ShellState.liquidGlassEnabled || ShellState.centerIslandMode === "mediaToast")
        }
    }

    // 2B. Split Dynamic Island Quick Settings Circular Orb (tucks behind and emerges from the left edge of the resting music pill)
    Rectangle {
        id: quickDotCapsule
        z: -1
        visible: (root.isMainMonitor || ShellState.secondaryFullBar) && root.ownsActivePanel && !root.overlayMode && ShellState.splitQuickDotProgress > 0.01
        width: ShellState.splitQuickDotSize
        height: ShellState.splitQuickDotSize
        radius: width / 2
        readonly property real restPillLeftX: (root.w - ShellState.centerIslandBaseWidth) / 2 + ShellState.centerIslandShiftX
        x: restPillLeftX + (1.0 - ShellState.splitQuickDotProgress) * 6.0 - ShellState.splitQuickDotProgress * (width + ShellState.splitQuickDotGap)
        y: root.barTopY + (Theme.barHeight - height) / 2
        opacity: ShellState.splitQuickDotProgress
        scale: 0.45 + 0.55 * ShellState.splitQuickDotProgress
        color: "transparent"
        border.width: 0

        StandardCapsuleFill {
            visible: !root.liquidGlassReady
        }

        LiquidGlassEffect {
            anchors.fill: parent
            visible: root.liquidGlassReady
            desktopSource: desktopCap.textureSource
            screenX: quickDotCapsule.x
            screenY: quickDotCapsule.y
            screenW: quickDotCapsule.width
            screenH: quickDotCapsule.height
            cornerRadius: quickDotCapsule.radius
            screenWidth: root.w
            screenHeight: root.h
        }
    }

    // 3. Right Morphing Capsule (Tray + Weather + Battery + Clock + Bell -> morphs into Notification Center / Weather)
    Rectangle {
        id: rightCapsule
        visible: (root.isMainMonitor || ShellState.secondaryFullBar) && (!root.overlayMode || (root.isFullscreenActive && root.rightOverlayActive))
        width: root.ownsActivePanel ? ShellState.rightIslandWidth : ShellState.getSecondaryBarWidth(root.screenName, "right", ShellState.rightIslandBaseWidth)
        height: root.ownsActivePanel ? ShellState.rightIslandHeight : Theme.barHeight
        x: root.barRightX - width
        y: root.barTopY
        radius: root.ownsActivePanel ? ShellState.rightIslandRadius : root.barR
        color: "transparent"
        border.width: 0

        Behavior on width {
            enabled: !root.ownsActivePanel
            NumberAnimation { duration: ShellState.animDur(320, 220); easing.type: ShellState.animPrimaryEase }
        }

        // Full-height animated Honor-style weather sky shader (stretches from top of bar to bottom of panel)
        readonly property bool weatherSkyActive: root.ownsActivePanel && (ShellState.weatherOpen || rightCapsule.skyProgress > 0.005 || (ShellState.rightIslandOwner === "weather" && ShellState.rightIslandHeight > Theme.barHeight + 0.5))

        StandardCapsuleFill {
            visible: !root.liquidGlassReady
        }

        LiquidGlassEffect {
            anchors.fill: parent
            visible: root.liquidGlassReady
            desktopSource: desktopCap.textureSource
            screenX: rightCapsule.x
            screenY: rightCapsule.y
            screenW: rightCapsule.width
            screenH: rightCapsule.height
            cornerRadius: rightCapsule.radius
            screenWidth: root.w
            screenHeight: root.h
        }
        property real skyProgress: 0.0
        onSkyProgressChanged: if (root.ownsActivePanel && !root.overlayMode) ShellState.weatherSkyProgress = skyProgress
        NumberAnimation {
            id: skyFadeAnim
            target: rightCapsule
            property: "skyProgress"
            duration: 210
            easing.type: Easing.InOutCubic
            onRunningChanged: {
                if (!running && !ShellState.weatherOpen) {
                    rightCapsule.skyProgress = 0.0;
                }
            }
        }

        function syncWeatherSkyFade() {
            if (!root.ownsActivePanel) {
                skyFadeAnim.stop();
                rightCapsule.skyProgress = 0.0;
                return;
            }
            const target = ShellState.weatherOpen ? 1.0 : 0.0;
            if (Math.abs(rightCapsule.skyProgress - target) < 0.001 && !skyFadeAnim.running) {
                rightCapsule.skyProgress = target;
                return;
            }
            skyFadeAnim.stop();
            skyFadeAnim.from = rightCapsule.skyProgress;
            skyFadeAnim.to = target;
            skyFadeAnim.duration = ShellState.weatherOpen ? 240 : 200;
            skyFadeAnim.easing.type = ShellState.weatherOpen ? Easing.OutCubic : Easing.InOutCubic;
            skyFadeAnim.restart();
        }

        onVisibleChanged: if (!visible) { skyFadeAnim.stop(); skyProgress = 0.0; }

        property real introProgress: 0.0
        onIntroProgressChanged: if (root.ownsActivePanel && !root.overlayMode) ShellState.weatherSkyIntro = introProgress
        NumberAnimation {
            id: skyIntroAnim
            target: rightCapsule
            property: "introProgress"
            from: 0.0
            to: 1.0
            duration: 820
            easing.type: Easing.OutCubic
        }

        Connections {
            target: ShellState
            function onWeatherOpenChanged() {
                rightCapsule.syncWeatherSkyFade();
                if (ShellState.weatherOpen && root.ownsActivePanel) {
                    skyIntroAnim.restart();
                }
            }
            function onWeatherDebugModeChanged() {
                if (ShellState.weatherOpen && root.ownsActivePanel) {
                    skyIntroAnim.restart();
                }
            }
        }

        Connections {
            target: root
            function onOwnsActivePanelChanged() {
                rightCapsule.syncWeatherSkyFade();
            }
        }

        property real skyShaderTime: 0.0
        onSkyShaderTimeChanged: if (root.ownsActivePanel && !root.overlayMode) ShellState.weatherSkyTime = skyShaderTime
        NumberAnimation on skyShaderTime {
            from: 0.0
            to: 3600.0
            duration: 3600000
            loops: Animation.Infinite
            running: rightCapsule.weatherSkyActive
        }

        WeatherSkyBackdrop {
            anchors.fill: parent
            visible: rightCapsule.weatherSkyActive && rightCapsule.skyProgress > 0.005
            opacity: rightCapsule.skyProgress
            skyTime: rightCapsule.skyShaderTime
            introProgress: rightCapsule.introProgress
            cornerRadius: rightCapsule.radius
        }

        // Ambient music wave on Right Island panels (Notification Center) — explicitly disabled on Weather and Liquid Glass
        BottomGlassWave {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            panelWidth: parent.width
            panelHeight: parent.height
            cornerRadius: parent.radius
            intensity: 1.0
            active: !ShellState.liquidGlassEnabled && ShellState.panelWavesEnabled && ShellState.isAnyMediaPlaying && root.ownsActivePanel && !rightCapsule.weatherSkyActive && (ShellState.notifCenterOpen || (ShellState.rightIslandOwner === "notifCenter" && ShellState.rightIslandHeight > Theme.barHeight + 2))
        }
    }

    // Per-monitor Identify OSD badge (KDE/GNOME style)
    Rectangle {
        id: identifyPill
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 44
        anchors.horizontalCenter: parent.horizontalCenter
        width: identifyRow.implicitWidth + 32
        height: 44
        radius: 22
        opacity: ShellState.identifyMonitorsOpen ? 1.0 : 0.0
        visible: opacity > 0.01 && (!root.overlayMode || root.isFullscreenActive)
        scale: ShellState.identifyMonitorsOpen ? 1.0 : 0.90
        color: root.liquidGlassReady ? "transparent" : Theme.glassSurfaceActive
        border.width: root.liquidGlassReady ? 0 : 1
        border.color: Theme.glassHighlight

        Behavior on opacity { NumberAnimation { duration: ShellState.animDur(220, 140); easing.type: ShellState.animPrimaryEase } }
        Behavior on scale { NumberAnimation { duration: ShellState.animDur(240, 160); easing.type: ShellState.animPrimaryEase } }

        LiquidGlassEffect {
            anchors.fill: parent
            visible: root.liquidGlassReady && identifyPill.visible
            desktopSource: desktopCap.textureSource
            screenX: identifyPill.x
            screenY: identifyPill.y
            screenW: identifyPill.width
            screenH: identifyPill.height
            cornerRadius: 22
            screenWidth: root.w
            screenHeight: root.h
            tintColor: Theme.lightMode ? Qt.rgba(1.0, 1.0, 1.0, 0.24) : Qt.rgba(0.14, 0.16, 0.22, 0.10)
            rimColor: Theme.lightMode ? Qt.rgba(1.0, 1.0, 1.0, 0.92) : Qt.rgba(1.0, 1.0, 1.0, 0.85)
        }

        Row {
            id: identifyRow
            anchors.centerIn: parent
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰍹"
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: Theme.accent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.screenName + (root.ownsActivePanel ? " (Primary)" : "") + "  •  " + Math.round(root.w) + "×" + Math.round(root.h)
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Theme.text
            }
        }
    }
    }
}
