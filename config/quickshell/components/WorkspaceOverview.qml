import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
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
    WlrLayershell.namespace: "quickshell-overview"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (ShellState.overviewOpen && root.isPrimaryOverview) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1

    color: "transparent"

    readonly property string screenName: root.screen ? String(root.screen.name || "") : Theme.mainMonitorName
    readonly property bool isPrimaryOverview: root.screenName === ShellState.activeMonitorName || Quickshell.screens.length <= 1
    readonly property real screenW: root.width > 0 ? root.width : (root.screen ? root.screen.width : ShellState.mainScreenWidth)
    readonly property real screenH: root.height > 0 ? root.height : (root.screen ? root.screen.height : ShellState.mainScreenHeight)
    readonly property real aspect: screenW / Math.max(1, screenH)

    property real openProgress: ShellState.overviewOpen ? 1.0 : 0.0
    Behavior on openProgress {
        NumberAnimation {
            duration: ShellState.overviewOpen ? ShellState.animDur(320, 220) : ShellState.animDur(200, 150)
            easing.type: ShellState.overviewOpen ? Easing.OutQuart : Easing.InOutCubic
        }
    }

    readonly property bool overviewVisible: ShellState.overviewOpen || openProgress > 0.005
    visible: overviewVisible

    property int selectedIndex: 0
    property var workspaceCards: []
    property string lastLayoutSignature: ""
    property bool pointerPressed: false

    function resolveAppMeta(top) {
        let rawClass = "";
        if (top && top.wayland && top.wayland.appId) {
            rawClass = String(top.wayland.appId);
        } else if (top && top.lastIpcObject && top.lastIpcObject["class"]) {
            rawClass = String(top.lastIpcObject["class"]);
        } else if (top && top.lastIpcObject && top.lastIpcObject["initialClass"]) {
            rawClass = String(top.lastIpcObject["initialClass"]);
        }
        let icon = "application-x-executable";
        let name = rawClass || "Window";
        if (rawClass) {
            const entry = DesktopEntries.heuristicLookup(rawClass);
            if (entry) {
                if (entry.icon) icon = String(entry.icon);
                if (entry.name) name = String(entry.name);
            } else {
                icon = rawClass.toLowerCase();
            }
        }
        return { name: name, icon: icon };
    }

    function rebuildWorkspaces() {
        if (root.pointerPressed) return;

        const _rev = ShellState.desktopLayoutRev;
        const mon = ShellState.findHyprMonitorForScreen(root.screen);
        const monId = (mon && mon.id !== undefined) ? Number(mon.id) : -1;
        const monName = (mon && mon.name) ? String(mon.name) : root.screenName;
        const monX = root.screen ? Number(root.screen.x || 0) : ((mon && mon.x !== undefined) ? Number(mon.x) : 0);
        const monY = root.screen ? Number(root.screen.y || 0) : ((mon && mon.y !== undefined) ? Number(mon.y) : 0);
        const monW = root.screenW > 0 ? root.screenW : 1920;
        const monH = root.screenH > 0 ? root.screenH : 1080;
        const activeWsId = ShellState.activeWorkspaceIdForScreen(root.screen);
        const multiMon = Quickshell.screens && Quickshell.screens.length > 1;
        const closedMap = ShellState.closedWindowAddrs || {};

        const wsMap = {};
        const wsVals = (Hyprland.workspaces && Hyprland.workspaces.values) ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wsVals.length; ++i) {
            const ws = wsVals[i];
            if (!ws || ws.id === undefined || Number(ws.id) <= 0) continue;
            const id = Number(ws.id);
            const wsMon = ws.lastIpcObject && ws.lastIpcObject.monitor ? String(ws.lastIpcObject.monitor) : "";
            if (multiMon && wsMon.length > 0 && wsMon !== monName) continue;
            wsMap[id] = {
                id: id,
                name: ws.name ? String(ws.name) : String(id),
                isCurrent: id === activeWsId,
                windows: [],
                monX: monX,
                monY: monY,
                monW: monW,
                monH: monH
            };
        }

        // Always include the active workspace on this screen even if empty
        if (activeWsId > 0 && !wsMap[activeWsId]) {
            wsMap[activeWsId] = {
                id: activeWsId,
                name: String(activeWsId),
                isCurrent: true,
                windows: [],
                monX: monX,
                monY: monY,
                monW: monW,
                monH: monH
            };
        }

        const topVals = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        for (let i = 0; i < topVals.length; ++i) {
            const top = topVals[i];
            if (!top || !top.lastIpcObject) continue;
            const ipc = top.lastIpcObject;
            if (ipc.hidden) continue;
            const rawAddr = (ipc.address && String(ipc.address).length > 0) ? String(ipc.address) : (top.address ? String(top.address) : "");
            const normAddr = rawAddr.length > 0 ? ShellState.normalizeHyprAddr(rawAddr) : "";
            if (normAddr.length > 0 && closedMap[normAddr]) continue;

            const wObj = ipc.workspace;
            const wId = (wObj && wObj.id !== undefined) ? Number(wObj.id) : -1;
            if (wId <= 0) continue;
            if (multiMon && monId >= 0 && ipc.monitor !== undefined && Number(ipc.monitor) !== monId) continue;

            if (!wsMap[wId]) {
                wsMap[wId] = {
                    id: wId,
                    name: (wObj && wObj.name) ? String(wObj.name) : String(wId),
                    isCurrent: wId === activeWsId,
                    windows: [],
                    monX: monX,
                    monY: monY,
                    monW: monW,
                    monH: monH
                };
            }

            const at = ipc.at || [monX, monY];
            const sz = ipc.size || [monW * 0.5, monH * 0.5];
            const w = Math.max(40, Number(sz[0]));
            const h = Math.max(40, Number(sz[1]));
            const rx = Math.max(0, Math.min(monW - 20, Number(at[0]) - monX));
            const ry = Math.max(0, Math.min(monH - 20, Number(at[1]) - monY));
            const fhid = ipc.focusHistoryID !== undefined ? Number(ipc.focusHistoryID) : 50;
            const isFloating = Boolean(ipc.floating);
            const meta = resolveAppMeta(top);

            wsMap[wId].windows.push({
                address: rawAddr,
                title: top.title ? String(top.title) : meta.name,
                appName: meta.name,
                icon: meta.icon,
                wayland: top.wayland || null,
                nx: rx / Math.max(1, monW),
                ny: ry / Math.max(1, monH),
                nw: Math.min(1.0 - rx / Math.max(1, monW), w / Math.max(1, monW)),
                nh: Math.min(1.0 - ry / Math.max(1, monH), h / Math.max(1, monH)),
                floating: isFloating,
                zOrder: (isFloating ? 1000 : 0) + (100 - Math.min(99, fhid))
            });
        }

        const cards = [];
        const sigParts = [];
        const keys = Object.keys(wsMap).map(Number).sort((a, b) => a - b);
        for (let i = 0; i < keys.length; ++i) {
            const entry = wsMap[keys[i]];
            entry.windows.sort((a, b) => a.zOrder - b.zOrder);
            if (entry.windows.length > 0 || entry.isCurrent) {
                cards.push(entry);
                let winSig = "";
                for (let j = 0; j < entry.windows.length; ++j) {
                    const win = entry.windows[j];
                    winSig += win.address + ":"
                        + Math.round(win.nx * 1000) + ","
                        + Math.round(win.ny * 1000) + ","
                        + Math.round(win.nw * 1000) + ","
                        + Math.round(win.nh * 1000) + ";";
                }
                sigParts.push(entry.id + ":" + entry.name + ":" + (entry.isCurrent ? "1" : "0") + "[" + winSig + "]");
            }
        }

        const signature = sigParts.join("|");
        if (signature === root.lastLayoutSignature && root.workspaceCards.length > 0) {
            return;
        }
        root.lastLayoutSignature = signature;
        root.workspaceCards = cards;
        if (root.selectedIndex >= cards.length) {
            root.selectedIndex = Math.max(0, cards.length - 1);
        }
    }

    function selectCurrentWorkspaceIndex() {
        for (let i = 0; i < workspaceCards.length; ++i) {
            if (workspaceCards[i].isCurrent) {
                selectedIndex = i;
                return;
            }
        }
        selectedIndex = 0;
    }

    function activateWorkspace(wsId) {
        const id = Math.floor(Number(wsId));
        if (!(id > 0)) return;
        root.pointerPressed = false;
        ShellState.overviewOpen = false;
        ShellState.dispatchHypr("hl.dsp.focus({ workspace = " + id + " })", "workspace " + id);
    }

    function activateWindow(addr, fallbackWsId) {
        const id = Math.floor(Number(fallbackWsId));
        root.pointerPressed = false;
        ShellState.overviewOpen = false;
        const raw = String(addr || "").trim();
        const hexAddr = raw.length > 0 ? (raw.startsWith("0x") ? raw : ("0x" + raw)) : "";
        const safeAddr = hexAddr.replace(/[^0-9a-fA-Fx]/g, "");
        if (id > 0 && safeAddr.length > 2) {
            Quickshell.execDetached([
                "sh", "-c",
                "hyprctl dispatch 'hl.dsp.focus({ workspace = " + id + " })' >/dev/null 2>&1 || hyprctl dispatch workspace " + id + " >/dev/null 2>&1 || true; "
                + "hyprctl dispatch 'hl.dsp.focus({ window = \"address:" + safeAddr + "\" })' >/dev/null 2>&1 || hyprctl dispatch focuswindow 'address:" + safeAddr + "' >/dev/null 2>&1 || true"
            ]);
        } else if (id > 0) {
            ShellState.dispatchHypr("hl.dsp.focus({ workspace = " + id + " })", "workspace " + id);
        }
    }

    function closeWindow(addr) {
        const raw = String(addr || "").trim();
        if (raw.length === 0) return;
        const hexAddr = raw.startsWith("0x") ? raw : ("0x" + raw);
        ShellState.markWindowClosed(hexAddr);
        ShellState.dispatchHypr("hl.dsp.exec_raw(\"closewindow address:" + hexAddr + "\")", "closewindow address:" + hexAddr);
        ShellState.scheduleDesktopRefresh(4);
    }

    readonly property int cardCount: workspaceCards.length
    readonly property int gridCols: {
        if (cardCount <= 1) return 1;
        if (cardCount <= 2) return 2;
        if (cardCount <= 4) return 2;
        if (cardCount <= 9) return 3;
        return 4;
    }
    readonly property int gridRows: Math.max(1, Math.ceil(cardCount / Math.max(1, gridCols)))

    Connections {
        target: ShellState
        function onOverviewOpenChanged() {
            if (ShellState.overviewOpen) {
                root.pointerPressed = false;
                root.lastLayoutSignature = "";
                root.rebuildWorkspaces();
                root.selectCurrentWorkspaceIndex();
                if (ShellState.overviewCycleDir !== 0 && root.cardCount > 1) {
                    root.selectedIndex = (root.selectedIndex + ShellState.overviewCycleDir + root.cardCount) % root.cardCount;
                }
                if (root.isPrimaryOverview) {
                    keyScope.forceActiveFocus();
                }
            } else {
                root.pointerPressed = false;
            }
        }
        function onOverviewCycleSeqChanged() {
            if (ShellState.overviewOpen && root.cardCount > 1) {
                root.selectedIndex = (root.selectedIndex + ShellState.overviewCycleDir + root.cardCount) % root.cardCount;
            }
        }
        function onDesktopLayoutRevChanged() {
            if (ShellState.overviewOpen && !root.pointerPressed) {
                root.rebuildWorkspaces();
            }
        }
    }

    // ================= MAIN OVERVIEW OVERLAY =================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: ShellState.overviewOpen && root.isPrimaryOverview
        opacity: root.openProgress

        Keys.onEscapePressed: ShellState.overviewOpen = false

        Keys.onReturnPressed: {
            if (root.cardCount > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.cardCount) {
                root.activateWorkspace(root.workspaceCards[root.selectedIndex].id);
            } else {
                ShellState.overviewOpen = false;
            }
        }
        Keys.onEnterPressed: {
            if (root.cardCount > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.cardCount) {
                root.activateWorkspace(root.workspaceCards[root.selectedIndex].id);
            } else {
                ShellState.overviewOpen = false;
            }
        }
        Keys.onSpacePressed: {
            if (root.cardCount > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.cardCount) {
                root.activateWorkspace(root.workspaceCards[root.selectedIndex].id);
            }
        }
        Keys.onRightPressed: {
            if (root.cardCount > 0) root.selectedIndex = (root.selectedIndex + 1) % root.cardCount;
        }
        Keys.onLeftPressed: {
            if (root.cardCount > 0) root.selectedIndex = (root.selectedIndex - 1 + root.cardCount) % root.cardCount;
        }
        Keys.onDownPressed: {
            if (root.cardCount > 0) root.selectedIndex = Math.min(root.cardCount - 1, root.selectedIndex + root.gridCols);
        }
        Keys.onUpPressed: {
            if (root.cardCount > 0) root.selectedIndex = Math.max(0, root.selectedIndex - root.gridCols);
        }
        Keys.onTabPressed: {
            if (root.cardCount > 0) root.selectedIndex = (root.selectedIndex + 1) % root.cardCount;
        }
        Keys.onBacktabPressed: {
            if (root.cardCount > 0) root.selectedIndex = (root.selectedIndex - 1 + root.cardCount) % root.cardCount;
        }
        Keys.onPressed: event => {
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                const wsNum = event.key - Qt.Key_0;
                root.activateWorkspace(wsNum);
                event.accepted = true;
            }
        }

        // Pre-warmed wallpaper source + cached FastBlur (avoids decode/shader hitch on Alt+Tab)
        Image {
            id: overviewWallImg
            anchors.fill: parent
            source: (ShellState.wallpaperPath && ShellState.wallpaperPath.length > 0)
                ? ("file://" + ShellState.wallpaperPath)
                : ""
            sourceSize.width: Math.max(1, Math.round(root.screenW * 0.35))
            sourceSize.height: Math.max(1, Math.round(root.screenH * 0.35))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }

        FastBlur {
            id: overviewWallBlur
            anchors.fill: parent
            source: overviewWallImg
            radius: 52
            transparentBorder: false
            cached: true
            visible: overviewWallImg.status === Image.Ready
        }

        // Fallback dark matte if wallpaper is still loading
        Rectangle {
            anchors.fill: parent
            color: Theme.lightMode ? Qt.rgba(0.92, 0.94, 0.98, 0.85) : Qt.rgba(0.05, 0.06, 0.09, 0.85)
            visible: overviewWallImg.status !== Image.Ready
        }

        // Atmospheric readability scrim over blurred wallpaper
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.lightMode ? Qt.rgba(0.96, 0.97, 0.99, 0.42) : Qt.rgba(0.03, 0.04, 0.07, 0.48) }
                GradientStop { position: 1.0; color: Theme.lightMode ? Qt.rgba(0.90, 0.92, 0.96, 0.56) : Qt.rgba(0.02, 0.03, 0.05, 0.62) }
            }
        }

        // Click anywhere on blurred background to dismiss overview
        MouseArea {
            z: 1
            anchors.fill: parent
            enabled: ShellState.overviewOpen
            onClicked: ShellState.overviewOpen = false
        }

        // Main Scaled Content Container
        ColumnLayout {
            id: overviewLayout
            z: 10
            anchors.fill: parent
            anchors.leftMargin: Math.max(36, root.screenW * 0.045)
            anchors.rightMargin: Math.max(36, root.screenW * 0.045)
            anchors.topMargin: Math.max(28, root.screenH * 0.035)
            anchors.bottomMargin: Math.max(28, root.screenH * 0.035)
            spacing: 20
            scale: 0.96 + 0.04 * root.openProgress
            transformOrigin: Item.Center
            transform: Translate {
                y: (1.0 - root.openProgress) * 14
            }

            // ================= CENTERED HEADER TITLE =================
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Workspace Overview"
                font.family: Theme.fontFamily
                font.pixelSize: 20
                font.weight: Font.Bold
                color: Theme.text
                layer.enabled: true
                layer.effect: DropShadow {
                    verticalOffset: 2
                    radius: 8
                    samples: 15
                    color: Qt.rgba(0, 0, 0, Theme.lightMode ? 0.18 : 0.65)
                }
            }

            // ================= TILED WORKSPACES GRID =================
            Item {
                id: gridHost
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real gap: 20
                readonly property real cellMaxW: (width - gap * Math.max(0, root.gridCols - 1)) / Math.max(1, root.gridCols)
                readonly property real cellMaxH: (height - gap * Math.max(0, root.gridRows - 1)) / Math.max(1, root.gridRows)
                readonly property real headerH: 24
                readonly property real previewMaxH: Math.max(80, cellMaxH - headerH - 8)
                readonly property real previewMaxW: Math.max(120, cellMaxW)
                // Fit preview cleanly inside cell maintaining exact monitor aspect ratio
                readonly property real previewW: Math.min(previewMaxW, previewMaxH * root.aspect, root.screenW * 0.64)
                readonly property real previewH: previewW / Math.max(0.5, root.aspect)
                readonly property real tileW: previewW
                readonly property real tileH: previewH + headerH + 8

                Grid {
                    id: wsGrid
                    anchors.centerIn: parent
                    columns: root.gridCols
                    rowSpacing: gridHost.gap
                    columnSpacing: gridHost.gap

                    Repeater {
                        model: root.workspaceCards

                        delegate: Item {
                            id: wsTile
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: root.selectedIndex === index
                            readonly property bool isCurrent: Boolean(modelData.isCurrent)
                            readonly property var wins: modelData.windows || []
                            readonly property bool isHovered: tileMouse.containsMouse
                            readonly property bool isPressed: tileMouse.pressed
                            property string hoveredWinAddr: ""
                            readonly property string wsDisplayName: {
                                const raw = String(modelData.name || "").trim();
                                if (raw.length > 0 && isNaN(Number(raw))) return raw;
                                return "Workspace " + modelData.id;
                            }

                            function findWinAt(tileX, tileY) {
                                const px = tileX - previewCanvas.x;
                                const py = tileY - previewCanvas.y;
                                if (px < 0 || py < 0 || px > previewCanvas.width || py > previewCanvas.height) return "";
                                const w = Math.max(1, previewCanvas.width);
                                const h = Math.max(1, previewCanvas.height);
                                for (let i = wins.length - 1; i >= 0; --i) {
                                    const win = wins[i];
                                    const wx = Math.round(win.nx * w) + 2;
                                    const wy = Math.round(win.ny * h) + 2;
                                    const ww = Math.max(32, Math.round(win.nw * w) - 4);
                                    const wh = Math.max(26, Math.round(win.nh * h) - 4);
                                    if (px >= wx && px <= wx + ww && py >= wy && py <= wy + wh) {
                                        return String(win.address || "");
                                    }
                                }
                                return "";
                            }

                            width: gridHost.tileW
                            height: gridHost.tileH
                            scale: isPressed ? 0.985 : ((isSelected || isHovered) ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: ShellState.animDur(220, 150); easing.type: ShellState.animPrimaryEase } }

                            // Single top-level click & hover handler covering the entire tile (outside OpacityMask layers, zero dead zones)
                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                z: 60
                                enabled: ShellState.overviewOpen
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIndex = wsTile.index
                                onExited: wsTile.hoveredWinAddr = ""
                                onPositionChanged: mouse => {
                                    wsTile.hoveredWinAddr = wsTile.findWinAt(mouse.x, mouse.y);
                                }
                                onPressed: mouse => {
                                    const hitAddr = wsTile.findWinAt(mouse.x, mouse.y);
                                    if (mouse.button === Qt.MiddleButton) {
                                        if (hitAddr.length > 0) root.closeWindow(hitAddr);
                                    } else if (mouse.button === Qt.LeftButton) {
                                        if (hitAddr.length > 0) {
                                            root.activateWindow(hitAddr, wsTile.modelData.id);
                                        } else {
                                            root.activateWorkspace(wsTile.modelData.id);
                                        }
                                    }
                                    mouse.accepted = true;
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 8

                                // Centered Bare Workspace Title (no bar background)
                                Item {
                                    id: wsHeader
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 24

                                    Text {
                                        anchors.centerIn: parent
                                        text: wsTile.wsDisplayName
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        color: (wsTile.isSelected || wsTile.isCurrent || wsTile.isHovered) ? Theme.text : Theme.subtext
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        layer.enabled: true
                                        layer.effect: DropShadow {
                                            verticalOffset: 1
                                            radius: 5
                                            samples: 11
                                            color: Qt.rgba(0, 0, 0, Theme.lightMode ? 0.22 : 0.78)
                                        }
                                    }
                                }

                                // Miniature Scaled Workspace Canvas (always GPU-masked to rounded corners)
                                Item {
                                    id: previewCanvas
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        id: previewMask
                                        anchors.fill: parent
                                        radius: 22
                                        visible: false
                                    }

                                    Item {
                                        id: previewContent
                                        anchors.fill: parent
                                        layer.enabled: true
                                        layer.effect: OpacityMask {
                                            maskSource: previewMask
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: Theme.lightMode ? Qt.rgba(0.88, 0.90, 0.95, 0.9) : Qt.rgba(0.08, 0.09, 0.13, 0.92)
                                        }

                                        // Miniature crisp wallpaper inside each workspace tile
                                        Image {
                                            anchors.fill: parent
                                            source: (root.overviewVisible && ShellState.wallpaperPath && ShellState.wallpaperPath.length > 0)
                                                ? ("file://" + ShellState.wallpaperPath)
                                                : ""
                                            sourceSize.width: Math.max(1, Math.round(gridHost.previewW))
                                            sourceSize.height: Math.max(1, Math.round(gridHost.previewH))
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            opacity: 0.72
                                        }

                                        // Empty Workspace Hint
                                        Column {
                                            anchors.centerIn: parent
                                            visible: wsTile.wins.length === 0
                                            spacing: 4

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: "󰍹"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 22
                                                color: Theme.textDim
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: "Desktop"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                            }
                                        }

                                        // Scaled Open Windows on this Workspace
                                        Repeater {
                                            model: wsTile.wins

                                            delegate: Item {
                                                id: winCard
                                                required property var modelData

                                                x: Math.round(modelData.nx * previewCanvas.width) + 2
                                                y: Math.round(modelData.ny * previewCanvas.height) + 2
                                                width: Math.max(32, Math.round(modelData.nw * previewCanvas.width) - 4)
                                                height: Math.max(26, Math.round(modelData.nh * previewCanvas.height) - 4)
                                                z: modelData.zOrder + 10

                                                property bool sourceClosed: false
                                                readonly property var wlHandle: modelData.wayland || null

                                                Connections {
                                                    target: winCard.wlHandle
                                                    ignoreUnknownSignals: true
                                                    function onClosed() {
                                                        winCard.sourceClosed = true;
                                                    }
                                                }

                                                Rectangle {
                                                    id: winMask
                                                    anchors.fill: parent
                                                    radius: 12
                                                    visible: false
                                                }

                                                Item {
                                                    id: winContent
                                                    anchors.fill: parent
                                                    layer.enabled: true
                                                    layer.effect: OpacityMask {
                                                        maskSource: winMask
                                                    }

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        color: Theme.lightMode ? Qt.rgba(0.95, 0.96, 0.98, 0.92) : Qt.rgba(0.11, 0.12, 0.16, 0.92)
                                                    }

                                                    // Live Wayland Window Preview via ScreencopyView
                                                    ScreencopyView {
                                                        id: winCapture
                                                        anchors.fill: parent
                                                        captureSource: winCard.sourceClosed ? null : winCard.wlHandle
                                                        live: root.overviewVisible && !winCard.sourceClosed && winCard.wlHandle !== null
                                                    }

                                                    // Clean Frosted Window Card Fallback when unfocused workspace has no live frame yet
                                                    Item {
                                                        anchors.fill: parent
                                                        visible: !winCapture.hasContent

                                                        Column {
                                                            anchors.centerIn: parent
                                                            width: parent.width - 12
                                                            spacing: 5

                                                            Item {
                                                                anchors.horizontalCenter: parent.horizontalCenter
                                                                width: Math.min(34, Math.max(18, winCard.height * 0.28))
                                                                height: width

                                                                IconImage {
                                                                    id: fbIcon
                                                                    anchors.fill: parent
                                                                    source: winCard.modelData.icon ? Quickshell.iconPath(winCard.modelData.icon) : ""
                                                                }
                                                                Text {
                                                                    anchors.centerIn: parent
                                                                    visible: fbIcon.status !== Image.Ready
                                                                    text: "󰵆"
                                                                    font.family: Theme.iconFont
                                                                    font.pixelSize: 16
                                                                    color: Theme.subtext
                                                                }
                                                            }

                                                            Text {
                                                                width: parent.width
                                                                horizontalAlignment: Text.AlignHCenter
                                                                elide: Text.ElideRight
                                                                visible: winCard.width > 64 && winCard.height > 44
                                                                text: winCard.modelData.appName
                                                                font.family: Theme.fontFamily
                                                                font.pixelSize: 10
                                                                font.weight: Font.Bold
                                                                color: Theme.text
                                                            }
                                                        }
                                                    }

                                                    // Hover Window Title Overlay Pill
                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        anchors.margins: 4
                                                        height: 22
                                                        radius: 11
                                                        visible: wsTile.hoveredWinAddr === winCard.modelData.address && winCard.width > 60
                                                        color: Theme.lightMode ? Qt.rgba(1.0, 1.0, 1.0, 0.88) : Qt.rgba(0.05, 0.06, 0.09, 0.84)
                                                        border.width: 1
                                                        border.color: Theme.glassBorder

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 6
                                                            anchors.rightMargin: 6
                                                            spacing: 5

                                                            IconImage {
                                                                Layout.preferredWidth: 12
                                                                Layout.preferredHeight: 12
                                                                source: winCard.modelData.icon ? Quickshell.iconPath(winCard.modelData.icon) : ""
                                                            }

                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: winCard.modelData.title
                                                                font.family: Theme.fontFamily
                                                                font.pixelSize: 9
                                                                font.weight: Font.DemiBold
                                                                color: Theme.text
                                                                elide: Text.ElideRight
                                                            }
                                                        }
                                                    }
                                                }

                                                // Always-rounded border overlay on top of masked window content
                                                Rectangle {
                                                    anchors.fill: parent
                                                    z: 20
                                                    radius: 12
                                                    color: "transparent"
                                                    border.width: wsTile.hoveredWinAddr === winCard.modelData.address ? 1.5 : 1
                                                    border.color: wsTile.hoveredWinAddr === winCard.modelData.address ? Theme.accent : Theme.glassHighlight
                                                }
                                            }
                                        }
                                    }

                                    // Always-rounded border overlay on top of masked workspace preview
                                    Rectangle {
                                        anchors.fill: parent
                                        z: 50
                                        radius: 22
                                        color: "transparent"
                                        border.width: wsTile.isSelected ? 2 : 1
                                        border.color: wsTile.isSelected ? Theme.accent : (wsTile.isCurrent ? Theme.glassHighlight : Theme.glassCardBorder)
                                        Behavior on border.color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
