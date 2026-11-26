import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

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

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-startup-splash"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusiveZone: -1
    color: "transparent"
    visible: ShellState.startupPreviewOpen || startupSeq.running || dismissAnim.running

    readonly property real screenW: root.width > 0 ? root.width : (root.screen ? root.screen.width : ShellState.mainScreenWidth)
    readonly property real screenH: root.height > 0 ? root.height : (root.screen ? root.screen.height : ShellState.mainScreenHeight)
    readonly property string startupSoundPath: ShellState.configDir + "/assets/zaphshell-startup.ogg"

    Item {
        id: dismissMask
        x: 0
        y: 0
        width: (root.visible && !dismissAnim.running) ? root.width : 0
        height: (root.visible && !dismissAnim.running) ? root.height : 0
    }
    mask: Region { item: dismissMask }

    // Live desktop/wallpaper capture feeding authentic ZaphShell Liquid Glass refraction inside the logo
    DesktopCaptureSource {
        id: splashCap
        targetScreen: root.screen
        sceneWidth: root.screenW
        sceneHeight: root.screenH
        active: root.visible
    }

    // Minimalist Liquid-Glass startup chime: 3 unhurried crystal-glass notes (Bb4 -> Eb5 -> F5 @ 100 BPM) resolving into one clean, warm Eb Major chord + G5 glint at 2.15s synced to the wordmark reveal
    Process {
        id: startupSoundProc
        command: [
            "sh", "-c",
            "if [ -f \"$1\" ]; then if command -v pw-play >/dev/null 2>&1; then exec pw-play --volume 0.82 \"$1\"; elif command -v paplay >/dev/null 2>&1; then exec paplay \"$1\"; fi; fi",
            "_",
            root.startupSoundPath
        ]
    }

    // Final balanced lockup geometry matching zaphshell-logo-wordmark.svg proportions
    readonly property real finalIconSize: 112
    readonly property real wordmarkH: 74
    readonly property real wordmarkW: Math.round(wordmarkH * (1480.0 / 340.0))
    readonly property real wmPadX: wordmarkW * (48.0 / 1480.0)
    readonly property real wmPadY: wordmarkH * (48.0 / 340.0)
    readonly property real wmBoxW: wordmarkW + wmPadX * 2
    readonly property real wmBoxH: wordmarkH + wmPadY * 2
    readonly property real lockupGap: 10
    readonly property real totalLockupW: finalIconSize + lockupGap + wordmarkW
    readonly property real finalIconOffsetX: -(totalLockupW / 2) + (finalIconSize / 2)
    // Exact visible right edge of the squircle inside the 512x512 icon (x=480 -> +224/512 from center)
    readonly property real squircleRightEdgeX: iconOffsetX + (finalIconSize * iconScale) * (224.0 / 512.0)
    readonly property real wordmarkRestX: -(totalLockupW / 2) + finalIconSize + lockupGap

    // Animated stage properties
    property real scrimOpacity: 0.0
    property real masterOpacity: 1.0
    property real masterScale: 1.0

    property real iconScale: 1.48
    property real iconOffsetX: 0.0
    property real traceProgress: 0.0
    property real sweepProgress: 0.0
    property real fillProgress: 0.0

    property real wordmarkReveal: 0.0
    property real wordmarkDriftX: -48.0

    function playPreview() {
        dismissAnim.stop();
        startupSeq.stop();
        scrimOpacity = 0.0;
        masterOpacity = 1.0;
        masterScale = 1.0;

        iconScale = 1.48;
        iconOffsetX = 0.0;
        traceProgress = 0.0;
        sweepProgress = 0.0;
        fillProgress = 0.0;

        wordmarkReveal = 0.0;
        wordmarkDriftX = -48.0;

        splashCap.refreshNow();
        startupSoundProc.running = false;
        startupSoundProc.running = true;
        startupSeq.restart();
    }

    function cancelAnimation() {
        if (dismissAnim.running) return;
        startupSeq.stop();
        dismissAnim.restart();
    }

    ParallelAnimation {
        id: dismissAnim
        onFinished: {
            ShellState.startupPreviewOpen = false;
            ShellState.startupShellHidden = false;
        }
        NumberAnimation { target: root; property: "masterOpacity"; to: 0.0; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "masterScale"; to: 0.96; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "scrimOpacity"; to: 0.0; duration: 240; easing.type: Easing.OutCubic }
    }

    Connections {
        target: ShellState
        function onStartupPreviewSeqChanged() {
            if (ShellState.startupPreviewOpen) {
                root.playPreview();
            }
        }
    }

    SequentialAnimation {
        id: startupSeq

        onFinished: {
            ShellState.startupPreviewOpen = false;
            ShellState.startupShellHidden = false;
        }

        // 1. Luminous pure-white light strokes trace the squircle border, divider & inner emblem (0.92s, synced to audio build-up)
        ParallelAnimation {
            NumberAnimation { target: root; property: "scrimOpacity"; from: 0.0; to: 1.0; duration: 380; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "traceProgress"; from: 0.0; to: 1.0; duration: 920; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "iconScale"; from: 1.48; to: 1.58; duration: 920; easing.type: Easing.OutCubic }
        }

        // 2. Rim comet sweeps once while transparent Liquid Glass materializes (~0.82s; total intro ~1.74s <= 2s)
        ParallelAnimation {
            NumberAnimation { target: root; property: "sweepProgress"; from: 0.0; to: 1.0; duration: 800; easing.type: Easing.InOutSine }
            SequentialAnimation {
                PauseAnimation { duration: 180 }
                NumberAnimation { target: root; property: "fillProgress"; from: 0.0; to: 1.0; duration: 640; easing.type: Easing.OutCubic }
            }
        }

        PauseAnimation { duration: 100 }

        // 3 & 4. Continuous overlapping liquid motion: icon floats left & shrinks while wordmark softly unfolds out of its momentum
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "iconOffsetX"
                to: root.finalIconOffsetX
                duration: 780
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
            }
            NumberAnimation {
                target: root
                property: "iconScale"
                to: 1.0
                duration: 780
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
            }

            SequentialAnimation {
                PauseAnimation { duration: 340 }
                ParallelAnimation {
                    NumberAnimation {
                        target: root
                        property: "wordmarkReveal"
                        from: 0.0
                        to: 1.0
                        duration: 940
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
                    }
                    NumberAnimation {
                        target: root
                        property: "wordmarkDriftX"
                        from: -48.0
                        to: 0.0
                        duration: 940
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
                    }
                }
            }
        }

        // Hold cleanly while the chord rings out, then fade out in lockstep with the final audio tail (3.94s -> 4.86s)
        PauseAnimation { duration: 820 }

        // 5. Relaxed cinematic fade out synced to the end of the startup chime (~4.85s)
        ParallelAnimation {
            NumberAnimation { target: root; property: "masterOpacity"; from: 1.0; to: 0.0; duration: 900; easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "masterScale"; from: 1.0; to: 0.96; duration: 900; easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "scrimOpacity"; from: 1.0; to: 0.0; duration: 920; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 480 }
                ScriptAction { script: ShellState.startupShellHidden = false }
            }
        }
    }

    // Airy translucent dark vignette scrim so the live wallpaper/desktop refracts cleanly through the Liquid Glass logo
    Rectangle {
        anchors.fill: parent
        opacity: root.scrimOpacity
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.025, 0.04, 0.44) }
            GradientStop { position: 0.5; color: Qt.rgba(0.015, 0.02, 0.035, 0.52) }
            GradientStop { position: 1.0; color: Qt.rgba(0.02, 0.025, 0.04, 0.46) }
        }
    }

    // Click anywhere to immediately fade out and cancel the startup animation
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        enabled: root.visible && !dismissAnim.running
        onPressed: root.cancelAnimation()
    }

    // Centered lockup stage
    Item {
        id: stage
        anchors.centerIn: parent
        width: 1
        height: 1
        opacity: root.masterOpacity
        scale: root.masterScale

        // GPU-accelerated feathered wordmark reveal
        Item {
            id: wordmarkHost
            x: root.wordmarkRestX - root.wmPadX + root.wordmarkDriftX
            y: -(root.wmBoxH / 2)
            width: root.wmBoxW
            height: root.wmBoxH
            visible: root.wordmarkReveal > 0.002

            Image {
                id: wmWhiteTex
                anchors.fill: parent
                source: Qt.resolvedUrl("../assets/zaphshell-wordmark.png")
                cache: false
                smooth: true
                mipmap: true
                visible: false
            }

            Image {
                id: wmColorTex
                anchors.fill: parent
                source: Qt.resolvedUrl("../assets/zaphshell-wordmark-color.png")
                cache: false
                smooth: true
                mipmap: true
                visible: false
            }

            Image {
                id: wmEdgesTex
                anchors.fill: parent
                source: Qt.resolvedUrl("../assets/zaphshell-wordmark-edges.png")
                cache: false
                smooth: true
                mipmap: true
                visible: false
            }

            ShaderEffect {
                id: wordmarkShader
                anchors.fill: parent
                property var uWhiteTex: wmWhiteTex
                property var uColorTex: wmColorTex
                property var uEdgesTex: wmEdgesTex
                property real uReveal: root.wordmarkReveal
                property real uColorMix: 0.0
                property real uLeftEdge: Math.max(-0.2, Math.min(1.0, (root.squircleRightEdgeX - wordmarkHost.x) / Math.max(1.0, wordmarkHost.width)))
                fragmentShader: Qt.resolvedUrl("wordmark_reveal_v2.frag.qsb")
            }
        }

        // GPU-accelerated luminous stroke trace + rim-comet sweep + live transparent ZaphShell Liquid Glass logo
        Item {
            id: logoContainer
            z: 2
            x: root.iconOffsetX - root.finalIconSize / 2
            y: -root.finalIconSize / 2
            width: root.finalIconSize
            height: root.finalIconSize
            scale: root.iconScale

            readonly property real effW: root.finalIconSize * root.iconScale * root.masterScale
            readonly property real effH: root.finalIconSize * root.iconScale * root.masterScale
            readonly property real screenCenterX: root.screenW * 0.5 + root.iconOffsetX * root.masterScale
            readonly property real screenCenterY: root.screenH * 0.5

            Image {
                id: edgesTexImg
                anchors.fill: parent
                source: Qt.resolvedUrl("../assets/zaphshell-logo-edges.png")
                smooth: true
                mipmap: true
                visible: false
            }

            Image {
                id: maskTexImg
                anchors.fill: parent
                source: Qt.resolvedUrl("../assets/zaphshell-logo-mask.png")
                smooth: true
                mipmap: true
                visible: false
            }

            ShaderEffect {
                id: logoShader
                anchors.fill: parent
                property var uEdgesTex: edgesTexImg
                property var uMaskTex: maskTexImg
                property var uDesktopTex: splashCap.textureSource
                property real uTrace: root.traceProgress
                property real uSweep: root.sweepProgress
                property real uFill: root.fillProgress
                property real uHasDesktop: splashCap.ready ? 1.0 : 0.0
                property vector4d uBounds: Qt.vector4d(
                    (logoContainer.screenCenterX - logoContainer.effW * 0.5) / Math.max(1.0, root.screenW),
                    (logoContainer.screenCenterY - logoContainer.effH * 0.5) / Math.max(1.0, root.screenH),
                    logoContainer.effW / Math.max(1.0, root.screenW),
                    logoContainer.effH / Math.max(1.0, root.screenH)
                )
                property size uBoxSize: Qt.size(Math.max(1.0, logoContainer.effW), Math.max(1.0, logoContainer.effH))
                property size uTexSize: Qt.size(Math.max(1.0, root.screenW), Math.max(1.0, root.screenH))
                fragmentShader: Qt.resolvedUrl("logo_trace_v5.frag.qsb")
            }
        }
    }
}
