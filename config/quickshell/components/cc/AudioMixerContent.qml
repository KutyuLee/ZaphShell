import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import "../.."
import ".."

Item {
    id: root

    property bool active: false
    property bool showMasterSection: true
    property bool showBackButton: false
    property bool outputsExpanded: false
    property bool draggingAnySlider: false
    property bool hasLoaded: false
    readonly property real appsScrollY: appsListView.contentY
    readonly property real outputCardHeight: outputSelectorCard.height
    signal backRequested()

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool masterMuted: audio ? audio.muted : false
    readonly property real masterVol: (audio && !isNaN(audio.volume)) ? Math.min(1.0, Math.max(0.0, audio.volume)) : 0.0

    property string activeSinkTitle: "Audio Output"
    property string activeSinkSubtitle: "Default Output"
    property string activeSinkIcon: "󰓃"
    property string pendingSinkName: ""
    property string pendingSinkId: ""
    property int pendingMuteAppId: -1

    readonly property int appCount: appsModel.count
    readonly property int sinkCount: sinksModel.count
    readonly property real maxDrawerH: Math.max(54, Math.min(168, root.height - outputSlot.y - 48))
    readonly property real outputsDrawerH: outputsExpanded ? Math.min(maxDrawerH, Math.max(48, sinkCount * 34 + Math.max(0, sinkCount - 1) * 3 + 15)) : 0
    readonly property real appsListIdealH: appCount > 0 ? Math.min(220, appCount * 58 + Math.max(0, appCount - 1) * 6 + 6) : 54
    readonly property real preferredContentHeight: (showMasterSection ? 86 : 0) + 78 + appsListIdealH

    ListModel { id: sinksModel }
    ListModel { id: appsModel }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    function masterIcon() {
        if (masterMuted || masterVol <= 0.001) return "󰝟";
        if (masterVol < 0.33) return "󰕿";
        if (masterVol < 0.66) return "󰖀";
        return "󰕾";
    }

    function applyMixerJson(raw) {
        try {
            const obj = JSON.parse(String(raw || "").trim());
            const sinks = Array.isArray(obj.sinks) ? obj.sinks : [];
            const apps = Array.isArray(obj.apps) ? obj.apps : [];

            // Sync sinks model in-place when possible
            let sameSinks = (sinksModel.count === sinks.length);
            if (sameSinks) {
                for (let i = 0; i < sinks.length; ++i) {
                    if (sinksModel.get(i).sinkName !== String(sinks[i].name || "")) {
                        sameSinks = false;
                        break;
                    }
                }
            }
            if (sameSinks) {
                for (let i = 0; i < sinks.length; ++i) {
                    const s = sinks[i];
                    const cur = sinksModel.get(i);
                    const t = String(s.title || "Audio Output");
                    const sub = String(s.subtitle || "");
                    const ic = String(s.icon || "󰓃");
                    const act = Boolean(s.active);
                    if (cur.title !== t) sinksModel.setProperty(i, "title", t);
                    if (cur.subtitle !== sub) sinksModel.setProperty(i, "subtitle", sub);
                    if (cur.icon !== ic) sinksModel.setProperty(i, "icon", ic);
                    if (cur.active !== act) sinksModel.setProperty(i, "active", act);
                }
            } else {
                sinksModel.clear();
                for (let i = 0; i < sinks.length; ++i) {
                    const s = sinks[i];
                    sinksModel.append({
                        sinkId: Number(s.id || 0),
                        sinkName: String(s.name || ""),
                        title: String(s.title || "Audio Output"),
                        subtitle: String(s.subtitle || ""),
                        icon: String(s.icon || "󰓃"),
                        active: Boolean(s.active)
                    });
                }
            }
            for (let i = 0; i < sinks.length; ++i) {
                if (sinks[i].active) {
                    root.activeSinkTitle = String(sinks[i].title || "Audio Output");
                    root.activeSinkSubtitle = String(sinks[i].subtitle || "Default Output");
                    root.activeSinkIcon = String(sinks[i].icon || "󰓃");
                    break;
                }
            }

            if (root.draggingAnySlider) return;

            // Sync apps model in-place so sliders don't rebuild while open
            let sameApps = (appsModel.count === apps.length);
            if (sameApps) {
                for (let i = 0; i < apps.length; ++i) {
                    if (appsModel.get(i).appId !== Number(apps[i].id || 0)) {
                        sameApps = false;
                        break;
                    }
                }
            }
            if (sameApps) {
                for (let i = 0; i < apps.length; ++i) {
                    const a = apps[i];
                    const cur = appsModel.get(i);
                    const nm = String(a.name || "Audio App");
                    const sub = String(a.subtitle || "");
                    const ic = String(a.icon || "");
                    const gl = String(a.glyph || "󰎈");
                    const v = Number(a.volume !== undefined ? a.volume : 1.0);
                    const vp = Number(a.volumePct !== undefined ? a.volumePct : Math.round(v * 100));
                    const m = Boolean(a.muted);
                    const ck = Boolean(a.corked);
                    if (cur.appName !== nm) appsModel.setProperty(i, "appName", nm);
                    if (cur.subtitle !== sub) appsModel.setProperty(i, "subtitle", sub);
                    if (cur.iconName !== ic) appsModel.setProperty(i, "iconName", ic);
                    if (cur.glyph !== gl) appsModel.setProperty(i, "glyph", gl);
                    if (Math.abs(cur.volume - v) > 0.005) appsModel.setProperty(i, "volume", v);
                    if (cur.volumePct !== vp) appsModel.setProperty(i, "volumePct", vp);
                    if (cur.muted !== m) appsModel.setProperty(i, "muted", m);
                    if (cur.corked !== ck) appsModel.setProperty(i, "corked", ck);
                }
            } else {
                appsModel.clear();
                for (let i = 0; i < apps.length; ++i) {
                    const a = apps[i];
                    appsModel.append({
                        appId: Number(a.id || 0),
                        appName: String(a.name || "Audio App"),
                        subtitle: String(a.subtitle || ""),
                        iconName: String(a.icon || ""),
                        glyph: String(a.glyph || "󰎈"),
                        volume: Number(a.volume !== undefined ? a.volume : 1.0),
                        volumePct: Number(a.volumePct !== undefined ? a.volumePct : 100),
                        muted: Boolean(a.muted),
                        corked: Boolean(a.corked)
                    });
                }
            }
            root.hasLoaded = true;
        } catch (e) {}
    }

    function refresh() {
        if (!mixerFetchProc.running) {
            mixerFetchProc.running = true;
        }
    }

    function selectSink(sinkName, sinkId) {
        root.pendingSinkName = String(sinkName);
        root.pendingSinkId = String(sinkId);
        sinkSelectProc.running = false;
        sinkSelectProc.running = true;
        root.outputsExpanded = false;
    }

    function setAppVolume(idx, appId, normVal) {
        const clamped = Math.max(0.0, Math.min(1.0, normVal));
        const pct = Math.round(clamped * 100);
        if (idx >= 0 && idx < appsModel.count) {
            appsModel.setProperty(idx, "volume", clamped);
            appsModel.setProperty(idx, "volumePct", pct);
            if (pct > 0 && appsModel.get(idx).muted) {
                appsModel.setProperty(idx, "muted", false);
            }
        }
        Quickshell.execDetached([ShellState.script("audio-manager.sh"), "app-vol", String(appId), String(pct)]);
    }

    function toggleAppMute(idx, appId) {
        if (idx >= 0 && idx < appsModel.count) {
            const nextMute = !appsModel.get(idx).muted;
            appsModel.setProperty(idx, "muted", nextMute);
        }
        root.pendingMuteAppId = appId;
        appMuteProc.running = false;
        appMuteProc.running = true;
    }

    Process {
        id: mixerFetchProc
        command: [ShellState.script("audio-manager.sh"), "mixer"]
        stdout: SplitParser {
            onRead: data => root.applyMixerJson(data)
        }
    }

    Process {
        id: sinkSelectProc
        command: [ShellState.script("audio-manager.sh"), "set-mixer", root.pendingSinkName, root.pendingSinkId]
        stdout: SplitParser {
            onRead: data => root.applyMixerJson(data)
        }
    }

    Process {
        id: appMuteProc
        command: [ShellState.script("audio-manager.sh"), "app-mute", String(root.pendingMuteAppId), "toggle"]
        stdout: SplitParser {
            onRead: data => root.applyMixerJson(data)
        }
    }

    Timer {
        id: pollTimer
        interval: 1800
        running: root.active && !root.draggingAnySlider
        repeat: true
        onTriggered: root.refresh()
    }

    onActiveChanged: {
        if (active) {
            root.outputsExpanded = false;
            root.refresh();
        } else {
            root.draggingAnySlider = false;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // ================= MASTER VOLUME HEADER + SLIDER (AudioPanel mode) =================
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showMasterSection
            spacing: 8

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
                    hovered: mixerBackMouse.containsMouse
                    pressed: mixerBackMouse.pressed

                    Text {
                        anchors.centerIn: parent
                        text: "󰅁"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: Theme.text
                    }

                    MouseArea {
                        id: mixerBackMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.backRequested()
                    }
                }

                Text {
                    visible: !root.showBackButton
                    text: "󰕾"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.accent
                }

                Text {
                    Layout.fillWidth: true
                    text: "Audio Mixer"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: Theme.text
                }

                // Refresh button
                GlassBox {
                    implicitWidth: 26
                    implicitHeight: 26
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    cornerRadius: 13
                    hovered: refMouse.containsMouse
                    pressed: refMouse.pressed

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.iconFont
                        font.pixelSize: 11
                        color: refMouse.containsMouse ? Theme.text : Theme.subtext
                    }

                    MouseArea {
                        id: refMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refresh()
                    }
                }

                // Full mixer shortcut (pwvucontrol)
                GlassBox {
                    implicitWidth: 26
                    implicitHeight: 26
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    cornerRadius: 13
                    hovered: pwvuMouse.containsMouse
                    pressed: pwvuMouse.pressed

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        font.family: Theme.iconFont
                        font.pixelSize: 11
                        color: pwvuMouse.containsMouse ? Theme.text : Theme.subtext
                    }

                    MouseArea {
                        id: pwvuMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.audioPanelOpen = false;
                            ShellState.controlCenterOpen = false;
                            Quickshell.execDetached(["sh", "-c", "command -v pwvucontrol >/dev/null 2>&1 && exec pwvucontrol || exec pavucontrol"]);
                        }
                    }
                }
            }

            // Master Volume Capsule Row
            GlassBox {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                cornerRadius: 21

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 10
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: mMuteMouse.containsMouse ? Theme.glassSurfaceHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: root.masterIcon()
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                            color: root.masterMuted ? Theme.textDim : Theme.text
                        }

                        MouseArea {
                            id: mMuteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.audio) root.audio.muted = !root.audio.muted;
                            }
                        }
                    }

                    Rectangle {
                        id: masterTrack
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                        radius: 8
                        color: Theme.sliderTrack
                        border.width: 1
                        border.color: Theme.glassBorder
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(parent.height, parent.height + (parent.width - parent.height) * (root.masterMuted ? 0 : root.masterVol))
                            radius: 8
                            color: root.masterMuted ? Theme.glassSurfaceActive : Theme.sliderFill
                            Behavior on width { NumberAnimation { duration: ShellState.animDur(75, 55); easing.type: ShellState.animPrimaryEase } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function applyX(mx) {
                                if (!root.audio) return;
                                const usable = Math.max(1, masterTrack.width - 16);
                                const norm = Math.max(0.0, Math.min(1.0, (mx - 8) / usable));
                                root.audio.volume = norm;
                                if (root.audio.muted && norm > 0.01) root.audio.muted = false;
                            }
                            onPressed: mouse => { root.draggingAnySlider = true; applyX(mouse.x); }
                            onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                            onReleased: root.draggingAnySlider = false
                            onCanceled: root.draggingAnySlider = false
                            onWheel: wheel => {
                                if (!root.audio) return;
                                const d = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                root.audio.volume = Math.max(0.0, Math.min(1.0, root.masterVol + d));
                                if (root.audio.muted && d > 0) root.audio.muted = false;
                            }
                        }
                    }

                    Text {
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                        text: root.masterMuted ? "Mute" : (Math.round(root.masterVol * 100) + "%")
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                        color: root.masterMuted ? Theme.textDim : Theme.text
                    }
                }
            }
        }

        // ================= OVERLAY EXPANDABLE OUTPUT SELECTOR CARD (Network-style, zero layout push) =================
        Item {
            id: outputSlot
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            z: 30

            GlassBox {
                id: outputSelectorCard
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 44 + root.outputsDrawerH
                cornerRadius: 16
                active: root.outputsExpanded
                hovered: outCardMouse.containsMouse && !root.outputsExpanded
                autoLiquidGlass: !root.outputsExpanded && height <= 45
                color: (root.outputsExpanded || height > 45)
                    ? (Theme.lightMode ? Qt.rgba(0.95, 0.96, 0.99, 0.96) : Qt.rgba(0.075, 0.082, 0.105, 0.95))
                    : (autoLiquidGlass && liquidActive ? "transparent" : (hovered ? Theme.glassSurfaceHover : Theme.glassCard))
                clip: true

                Behavior on height {
                    NumberAnimation { duration: ShellState.animDur(260, 185); easing.type: ShellState.animPrimaryEase }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Compact 44px Header Strip (matches Network panel expandable card)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 9

                            Text {
                                text: root.activeSinkIcon
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                color: Theme.text
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: root.activeSinkTitle
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    color: Theme.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Output • " + (root.outputsExpanded ? "Choose device" : root.activeSinkSubtitle)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: Theme.subtext
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                text: "󰅀"
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: Theme.textDim
                                rotation: root.outputsExpanded ? 180 : 0
                                Behavior on rotation {
                                    NumberAnimation { duration: ShellState.animDur(240, 170); easing.type: ShellState.animPrimaryEase }
                                }
                            }
                        }

                        MouseArea {
                            id: outCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.outputsExpanded = !root.outputsExpanded
                        }
                    }

                    // Smoothly Revealed Devices Drawer (overlays cleanly without pushing anything below!)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.outputsExpanded || outputSelectorCard.height > 46
                        opacity: Math.max(0.0, Math.min(1.0, (outputSelectorCard.height - 48) / 28.0))
                        clip: true

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            height: 1
                            color: Theme.glassBorder
                        }

                        Flickable {
                            id: sinksFlick
                            anchors.fill: parent
                            anchors.topMargin: 1
                            clip: true
                            contentWidth: width
                            contentHeight: sinksCol.implicitHeight + 14
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height

                            property real scrollTargetY: 0
                            readonly property real topFade: Math.min(1.0, Math.max(0.0, contentY / 14.0))
                            readonly property real botFade: Math.min(1.0, Math.max(0.0, (contentHeight - height - contentY) / 14.0))

                            Behavior on contentY {
                                NumberAnimation { id: sinksContentYAnim; duration: 100; easing.type: Easing.OutCubic }
                            }

                            WheelHandler {
                                target: null
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: event => {
                                    const maxY = Math.max(0, sinksFlick.contentHeight - sinksFlick.height);
                                    if (maxY <= 0) return;
                                    const delta = event.angleDelta.y;
                                    const step = (delta !== 0 ? (delta / 120.0) : (event.pixelDelta.y / 18.0)) * 72;
                                    const baseY = sinksContentYAnim.running ? sinksFlick.scrollTargetY : sinksFlick.contentY;
                                    sinksFlick.scrollTargetY = Math.max(0, Math.min(maxY, baseY - step));
                                    sinksFlick.contentY = sinksFlick.scrollTargetY;
                                    event.accepted = true;
                                }
                            }

                            layer.enabled: sinksFlick.topFade > 0.005 || sinksFlick.botFade > 0.005
                            layer.effect: OpacityMask {
                                maskSource: Item {
                                    width: Math.max(1, sinksFlick.width)
                                    height: Math.max(1, sinksFlick.height)

                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - sinksFlick.topFade) }
                                            GradientStop { position: 0.08; color: "#ffffffff" }
                                            GradientStop { position: 0.90; color: "#ffffffff" }
                                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - sinksFlick.botFade) }
                                        }
                                    }
                                }
                            }

                            Column {
                                id: sinksCol
                                x: 7
                                y: 7
                                width: Math.max(1, sinksFlick.width - 14)
                                spacing: 3

                                Repeater {
                                    model: sinksModel

                                    delegate: Rectangle {
                                        id: sinkRow
                                        required property var model
                                        width: sinksCol.width
                                        height: 34
                                        radius: 17
                                        color: model.active
                                            ? Theme.glassSurfaceActive
                                            : (sinkRowMouse.containsMouse ? Theme.glassSurfaceHover : "transparent")
                                        border.width: (model.active || sinkRowMouse.containsMouse) ? 1 : 0
                                        border.color: model.active ? Theme.glassHighlight : Theme.glassBorder
                                        scale: sinkRowMouse.pressed ? 0.98 : 1.0
                                        Behavior on scale { NumberAnimation { duration: ShellState.animDur(140, 100); easing.type: ShellState.animPrimaryEase } }
                                        Behavior on color { ColorAnimation { duration: ShellState.animDur(140, 100) } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                text: sinkRow.model.icon
                                                font.family: Theme.iconFont
                                                font.pixelSize: 13
                                                color: sinkRow.model.active ? Theme.text : Theme.subtext
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: sinkRow.model.title
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: sinkRow.model.active ? Font.Bold : Font.Medium
                                                    color: Theme.text
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: sinkRow.model.subtitle
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 10
                                                    color: Theme.textDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Text {
                                                visible: sinkRow.model.active
                                                text: "󰄬"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 13
                                                color: Theme.text
                                            }
                                        }

                                        MouseArea {
                                            id: sinkRowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.selectSink(sinkRow.model.sinkName, sinkRow.model.sinkId)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ================= PER-APP VOLUME MIXER =================
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "APPLICATIONS"
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.7
                color: Theme.textDim
            }

            Rectangle {
                implicitWidth: Math.max(18, appCountLbl.implicitWidth + 10)
                implicitHeight: 16
                radius: 8
                color: Theme.glassSurfaceHover

                Text {
                    id: appCountLbl
                    anchors.centerIn: parent
                    text: String(root.appCount)
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: Theme.subtext
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Empty state when no applications are currently outputting audio
        GlassBox {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            visible: root.appCount === 0
            cornerRadius: 18

            RowLayout {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "󰎊"
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: Theme.textDim
                }

                Text {
                    text: "No apps currently playing audio"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.subtext
                }
            }
        }

        // Scrollable list of per-app audio stream controls
        ListView {
            id: appsListView
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.appCount > 0
            clip: true
            spacing: 6
            topMargin: 2
            bottomMargin: 4
            model: appsModel
            boundsBehavior: Flickable.StopAtBounds

            property real scrollTargetY: 0
            readonly property real topFade: Math.min(1.0, Math.max(0.0, contentY / 14.0))
            readonly property real botFade: Math.min(1.0, Math.max(0.0, (contentHeight - height - contentY) / 14.0))

            Behavior on contentY {
                NumberAnimation { id: appsContentYAnim; duration: 100; easing.type: Easing.OutCubic }
            }

            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxY = Math.max(0, appsListView.contentHeight - appsListView.height);
                    const delta = event.angleDelta.y;
                    const step = (delta !== 0 ? (delta / 120.0) : (event.pixelDelta.y / 18.0)) * 78;
                    const baseY = appsContentYAnim.running ? appsListView.scrollTargetY : appsListView.contentY;
                    appsListView.scrollTargetY = Math.max(0, Math.min(maxY, baseY - step));
                    appsListView.contentY = appsListView.scrollTargetY;
                    event.accepted = true;
                }
            }

            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Item {
                    width: Math.max(1, appsListView.width)
                    height: Math.max(1, appsListView.height)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - appsListView.topFade) }
                            GradientStop { position: 0.06; color: "#ffffffff" }
                            GradientStop { position: 0.90; color: "#ffffffff" }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - appsListView.botFade) }
                        }
                    }
                }
            }

            delegate: GlassBox {
                id: appCard
                required property var model
                required property int index
                width: appsListView.width
                height: 58
                cornerRadius: 18

                readonly property real sliderNorm: Math.max(0.0, Math.min(1.0, Number(model.volume || 0)))

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 7
                    anchors.bottomMargin: 7
                    spacing: 5

                    // Row 1: App Icon + Name + Mute + %
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7

                        Item {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18

                            IconImage {
                                id: appIconImg
                                anchors.fill: parent
                                source: appCard.model.iconName ? Quickshell.iconPath(appCard.model.iconName) : ""
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: appIconImg.status !== Image.Ready
                                text: appCard.model.glyph || "󰎈"
                                font.family: Theme.iconFont
                                font.pixelSize: 13
                                color: Theme.subtext
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: appCard.model.subtitle && appCard.model.subtitle.length > 0
                                ? (appCard.model.appName + " · " + appCard.model.subtitle)
                                : appCard.model.appName
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: appCard.model.corked ? Theme.subtext : Theme.text
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 20
                            radius: 10
                            color: appMuteMouse.containsMouse ? Theme.glassSurfaceHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: appCard.model.muted ? "󰝟" : "󰕾"
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: appCard.model.muted ? Theme.textDim : Theme.subtext
                            }

                            MouseArea {
                                id: appMuteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAppMute(appCard.index, appCard.model.appId)
                            }
                        }

                        Text {
                            Layout.preferredWidth: 32
                            horizontalAlignment: Text.AlignRight
                            text: appCard.model.muted ? "Mute" : (appCard.model.volumePct + "%")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.features: { "tnum": 1 }
                            color: appCard.model.muted ? Theme.textDim : Theme.subtext
                        }
                    }

                    // Row 2: Per-app capsule slider
                    Rectangle {
                        id: appSliderTrack
                        Layout.fillWidth: true
                        Layout.preferredHeight: 12
                        radius: 6
                        color: Theme.sliderTrack
                        border.width: 1
                        border.color: Theme.glassBorder
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(parent.height, parent.height + (parent.width - parent.height) * (appCard.model.muted ? 0 : appCard.sliderNorm))
                            radius: 6
                            color: appCard.model.muted ? Theme.glassSurfaceActive : Theme.sliderFill
                            Behavior on width { NumberAnimation { duration: ShellState.animDur(60, 45); easing.type: ShellState.animPrimaryEase } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function setFromX(mx) {
                                const usable = Math.max(1, appSliderTrack.width - 12);
                                const norm = Math.max(0.0, Math.min(1.0, (mx - 6) / usable));
                                root.setAppVolume(appCard.index, appCard.model.appId, norm);
                            }
                            onPressed: mouse => { root.draggingAnySlider = true; setFromX(mouse.x); }
                            onPositionChanged: mouse => { if (pressed) setFromX(mouse.x); }
                            onReleased: root.draggingAnySlider = false
                            onCanceled: root.draggingAnySlider = false
                            onWheel: wheel => {
                                const d = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                root.setAppVolume(appCard.index, appCard.model.appId, appCard.sliderNorm + d);
                            }
                        }
                    }
                }
            }
        }
    }
}
