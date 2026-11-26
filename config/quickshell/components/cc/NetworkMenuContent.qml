import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../.."
import ".."

Item {
    id: root

    property bool active: false
    property bool showBackButton: false
    property bool embeddedInSettings: false
    property bool hasLoaded: false
    property int modelRev: 0
    readonly property real listScrollY: netListView.contentY
    readonly property real headerHeight: 28
    readonly property real telemetryCardHeight: ShellState.netConnected ? (embeddedInSettings ? 92 : 82) : 44
    readonly property real targetListContentHeight: {
        const _rev = root.modelRev;
        const _exp = root.expandedKey;
        const _ek = root.wifiErrorKey;
        const _em = root.wifiErrorMsg;
        const n = netListModel.count;
        if (n <= 0) return 54;
        let total = 0;
        for (let i = 0; i < n; ++i) {
            const it = netListModel.get(i);
            if (it.isHeader) {
                total += 20;
            } else {
                let h = 32;
                if (_exp.length > 0 && it.rowKey === _exp) {
                    h += root.expandedExtraForItem(it);
                }
                total += h;
            }
        }
        return total + Math.max(0, n - 1) * 3 + 6;
    }
    readonly property real listIdealHeight: Math.max(54, Math.min(280, targetListContentHeight + 4))
    readonly property real preferredContentHeight: headerHeight + 6 + telemetryCardHeight + 6 + listIdealHeight
    signal backRequested()

    property string expandedKey: ""
    property string netActionCmd: ""
    property string netActionTarget: ""
    property string netActionPassword: ""
    property string wifiErrorMsg: ""
    property string wifiErrorKey: ""
    property bool busy: false
    property bool showPassword: false

    ListModel { id: netListModel }

    function itemKeyFor(it) {
        return String(it.type || "net") + ":" + String(it.id || "");
    }

    function expandedExtraForItem(it) {
        if (!it || it.isHeader) return 0;
        const chips = [];
        if (it.ipv4 && it.ipv4.length > 0) chips.push("IP " + it.ipv4);
        if (it.security && it.security.length > 0) chips.push(it.security);
        if (it.band && it.band.length > 0) chips.push(it.band);
        if (it.rate && it.rate.length > 0) chips.push(it.rate);
        if (it.gateway && it.gateway.length > 0) chips.push("GW " + it.gateway);
        if (it.mac && it.mac.length > 0 && chips.length < 3) chips.push(it.mac);
        if (chips.length === 0 && it.subtitle && it.subtitle.length > 0) chips.push(it.subtitle);

        const maxW = Math.max(240, (netListView.width > 0 ? netListView.width : 342) - 18);
        let rows = 1;
        let curW = 0;
        for (let i = 0; i < chips.length; ++i) {
            const cw = Math.ceil(chips[i].length * 5.5 + 12);
            if (curW > 0 && curW + 4 + cw > maxW) {
                rows++;
                curW = cw;
            } else {
                curW = curW > 0 ? (curW + 4 + cw) : cw;
            }
        }
        const chipsH = rows * 18 + Math.max(0, rows - 1) * 4;
        let extra = chipsH + 44;
        if (it.itemType === "ssid" && !it.active && !it.hasSecret) extra += 32;
        if (root.wifiErrorKey === it.rowKey && root.wifiErrorMsg.length > 0) extra += 16;
        return extra;
    }

    function applyNetworksJson(raw, fromAction) {
        try {
            const parsed = JSON.parse(String(raw || "").trim());
            const arr = Array.isArray(parsed) ? parsed : (parsed.items || []);
            const err = (!Array.isArray(parsed) && parsed.error) ? String(parsed.error) : "";
            const pwSsid = (!Array.isArray(parsed) && parsed.needsPasswordSsid) ? String(parsed.needsPasswordSsid) : "";

            // Build clean grouped list: interfaces first, then Wi-Fi networks
            const interfaces = [];
            const wifis = [];
            for (let i = 0; i < arr.length; ++i) {
                const it = arr[i];
                const t = String(it.type || "ssid");
                const entry = {
                    rowKey: itemKeyFor(it),
                    itemId: String(it.id || ""),
                    title: String(it.title || "Network"),
                    subtitle: String(it.subtitle || ""),
                    icon: String(it.icon || "󰤨"),
                    statusText: String(it.status || "Connect"),
                    active: Boolean(it.active),
                    itemType: t,
                    security: String(it.security || ""),
                    hasSecret: it.hasSecret !== undefined ? Boolean(it.hasSecret) : true,
                    saved: Boolean(it.saved),
                    signal: Number(it.signal || 0),
                    band: String(it.band || ""),
                    rate: String(it.rate || ""),
                    ipv4: String(it.ipv4 || ""),
                    gateway: String(it.gateway || ""),
                    dns: String(it.dns || ""),
                    mac: String(it.mac || ""),
                    isHeader: false
                };
                if (t === "ethernet" || t === "wifi") {
                    interfaces.push(entry);
                } else {
                    wifis.push(entry);
                }
            }

            const mapped = [];
            if (interfaces.length > 0) {
                mapped.push({
                    rowKey: "__hdr_iface",
                    itemId: "",
                    title: "INTERFACES",
                    subtitle: "",
                    icon: "",
                    statusText: "",
                    active: false,
                    itemType: "header",
                    security: "",
                    hasSecret: true,
                    saved: false,
                    signal: 0,
                    band: "",
                    rate: "",
                    ipv4: "",
                    gateway: "",
                    dns: "",
                    mac: "",
                    isHeader: true
                });
                for (let i = 0; i < interfaces.length; ++i) mapped.push(interfaces[i]);
            }
            if (wifis.length > 0) {
                mapped.push({
                    rowKey: "__hdr_wifi",
                    itemId: "",
                    title: "WI-FI NETWORKS (" + wifis.length + ")",
                    subtitle: "",
                    icon: "",
                    statusText: "",
                    active: false,
                    itemType: "header",
                    security: "",
                    hasSecret: true,
                    saved: false,
                    signal: 0,
                    band: "",
                    rate: "",
                    ipv4: "",
                    gateway: "",
                    dns: "",
                    mac: "",
                    isHeader: true
                });
                for (let i = 0; i < wifis.length; ++i) mapped.push(wifis[i]);
            }

            // Sync in-place when order matches to preserve expanded state smoothly
            let sameOrder = (netListModel.count === mapped.length);
            if (sameOrder) {
                for (let i = 0; i < mapped.length; ++i) {
                    if (netListModel.get(i).rowKey !== mapped[i].rowKey) {
                        sameOrder = false;
                        break;
                    }
                }
            }
            if (sameOrder) {
                for (let i = 0; i < mapped.length; ++i) {
                    const cur = netListModel.get(i);
                    const nxt = mapped[i];
                    if (cur.title !== nxt.title) netListModel.setProperty(i, "title", nxt.title);
                    if (cur.subtitle !== nxt.subtitle) netListModel.setProperty(i, "subtitle", nxt.subtitle);
                    if (cur.icon !== nxt.icon) netListModel.setProperty(i, "icon", nxt.icon);
                    if (cur.statusText !== nxt.statusText) netListModel.setProperty(i, "statusText", nxt.statusText);
                    if (cur.active !== nxt.active) netListModel.setProperty(i, "active", nxt.active);
                    if (cur.hasSecret !== nxt.hasSecret) netListModel.setProperty(i, "hasSecret", nxt.hasSecret);
                    if (cur.saved !== nxt.saved) netListModel.setProperty(i, "saved", nxt.saved);
                    if (cur.signal !== nxt.signal) netListModel.setProperty(i, "signal", nxt.signal);
                    if (cur.band !== nxt.band) netListModel.setProperty(i, "band", nxt.band);
                    if (cur.rate !== nxt.rate) netListModel.setProperty(i, "rate", nxt.rate);
                    if (cur.ipv4 !== nxt.ipv4) netListModel.setProperty(i, "ipv4", nxt.ipv4);
                    if (cur.gateway !== nxt.gateway) netListModel.setProperty(i, "gateway", nxt.gateway);
                    if (cur.dns !== nxt.dns) netListModel.setProperty(i, "dns", nxt.dns);
                    if (cur.mac !== nxt.mac) netListModel.setProperty(i, "mac", nxt.mac);
                }
            } else {
                netListModel.clear();
                for (let i = 0; i < mapped.length; ++i) {
                    netListModel.append(mapped[i]);
                }
            }
            root.hasLoaded = true;
            root.modelRev++;

            if (fromAction) {
                root.busy = false;
                root.netActionPassword = "";
                if (pwSsid.length > 0) {
                    root.expandedKey = "ssid:" + pwSsid;
                    root.wifiErrorKey = root.expandedKey;
                    root.wifiErrorMsg = err.length > 0 ? err : "Password required";
                } else if (err.length > 0) {
                    root.wifiErrorKey = root.expandedKey;
                    root.wifiErrorMsg = err;
                } else {
                    root.wifiErrorMsg = "";
                    root.wifiErrorKey = "";
                }
                ShellState.refreshNetworkTelemetry();
                ShellState.runNetworkProbe();
            }
        } catch (e) {}
    }

    function refreshList(withRescan) {
        if (withRescan) {
            Quickshell.execDetached([ShellState.script("network-manager.sh"), "rescan"]);
            rescanDelayTimer.restart();
        }
        listProc.running = false;
        listProc.running = true;
        ShellState.refreshNetworkTelemetry();
    }

    function runAction(cmd, target, password) {
        root.busy = true;
        root.wifiErrorMsg = "";
        root.wifiErrorKey = "";
        root.netActionCmd = cmd;
        root.netActionTarget = target || "";
        root.netActionPassword = password || "";
        actionProc.running = false;
        actionProc.running = true;
    }

    Process {
        id: listProc
        command: [ShellState.script("network-manager.sh")]
        stdout: SplitParser {
            onRead: data => root.applyNetworksJson(data, false)
        }
    }

    Process {
        id: actionProc
        command: {
            if (root.netActionPassword.length > 0) {
                return [ShellState.script("network-manager.sh"), root.netActionCmd, root.netActionTarget, root.netActionPassword];
            }
            if (root.netActionTarget.length > 0) {
                return [ShellState.script("network-manager.sh"), root.netActionCmd, root.netActionTarget];
            }
            return [ShellState.script("network-manager.sh"), root.netActionCmd];
        }
        stdout: SplitParser {
            onRead: data => root.applyNetworksJson(data, true)
        }
    }

    Timer {
        id: rescanDelayTimer
        interval: 1400
        repeat: false
        onTriggered: {
            listProc.running = false;
            listProc.running = true;
        }
    }

    onActiveChanged: {
        if (active) {
            root.expandedKey = "";
            root.showPassword = false;
            root.wifiErrorMsg = "";
            root.wifiErrorKey = "";
            root.refreshList(false);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // ================= 1. HEADER ROW =================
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
                hovered: backBtnMouse.containsMouse
                pressed: backBtnMouse.pressed

                Text {
                    anchors.centerIn: parent
                    text: "󰅁"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.text
                }

                MouseArea {
                    id: backBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.backRequested()
                }
            }

            Text {
                visible: !root.showBackButton
                text: ShellState.netIcon
                font.family: Theme.iconFont
                font.pixelSize: 14
                color: ShellState.netConnected ? Theme.accent : Theme.textDim
            }

            Text {
                Layout.fillWidth: true
                text: "Network"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Theme.text
                elide: Text.ElideRight
            }

            // Quick Wi-Fi Radio Toggle Pill
            GlassBox {
                implicitWidth: 64
                implicitHeight: 26
                Layout.preferredWidth: 64
                Layout.preferredHeight: 26
                cornerRadius: 13
                active: ShellState.netWifiRadioOn
                hovered: wifiRadioMouse.containsMouse
                pressed: wifiRadioMouse.pressed

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: ShellState.netWifiRadioOn ? "󰤨" : "󰤭"
                        font.family: Theme.iconFont
                        font.pixelSize: 11
                        color: ShellState.netWifiRadioOn ? Theme.accent : Theme.textDim
                    }

                    Text {
                        text: ShellState.netWifiRadioOn ? "Wi-Fi" : "Off"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: ShellState.netWifiRadioOn ? Theme.text : Theme.subtext
                    }
                }

                MouseArea {
                    id: wifiRadioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.runAction(ShellState.netWifiRadioOn ? "off" : "on", "", "")
                }
            }

            // Rescan / Refresh button
            GlassBox {
                implicitWidth: 26
                implicitHeight: 26
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                cornerRadius: 13
                hovered: rescanMouse.containsMouse
                pressed: rescanMouse.pressed

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: rescanMouse.containsMouse ? Theme.text : Theme.subtext
                }

                MouseArea {
                    id: rescanMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.refreshList(true);
                        ShellState.runNetworkProbe();
                    }
                }
            }

            // Compact Advanced Network Manager (nmtui) shortcut
            GlassBox {
                implicitWidth: 26
                implicitHeight: 26
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                cornerRadius: 13
                hovered: nmtuiMouse.containsMouse
                pressed: nmtuiMouse.pressed

                Text {
                    anchors.centerIn: parent
                    text: "󰒓"
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: nmtuiMouse.containsMouse ? Theme.text : Theme.subtext
                }

                MouseArea {
                    id: nmtuiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellState.networkPanelOpen = false;
                        ShellState.controlCenterOpen = false;
                        ShellState.settingsOpen = false;
                        ShellState.launchTerminal("nmtui");
                    }
                }
            }
        }

        // ================= 2. ACTIVE CONNECTION & LIVE TELEMETRY CARD =================
        GlassBox {
            Layout.fillWidth: true
            Layout.preferredHeight: root.telemetryCardHeight
            cornerRadius: 18
            active: ShellState.netConnected

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 5

                // Connection identity header (makes it immediately obvious what is active)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: ShellState.netConnected
                                ? (ShellState.netType === "ethernet" ? "Ethernet · " + ShellState.netIface : ShellState.netName)
                                : "No Active Connection"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: Theme.text
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: ShellState.netConnected
                                ? (ShellState.netIpv4
                                    + (ShellState.netLinkSpeed.length > 0 ? (" · " + ShellState.netLinkSpeed) : "")
                                    + (ShellState.netGateway.length > 0 ? (" · GW " + ShellState.netGateway) : ""))
                                : "Select a network below to connect"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.subtext
                            elide: Text.ElideRight
                        }
                    }

                    // Compact session totals readout
                    Text {
                        visible: ShellState.netConnected
                        text: "↓" + ShellState.netRxTotal + " ↑" + ShellState.netTxTotal
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.features: { "tnum": 1 }
                        color: Theme.textDim
                    }
                }

                // 4-Metric Live Telemetry Strip: Download, Upload, Ping, Packet Loss
                RowLayout {
                    Layout.fillWidth: true
                    visible: ShellState.netConnected
                    spacing: 4

                    // Metric 1: Download Speed
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.embeddedInSettings ? 44 : 36
                        radius: 12
                        color: Theme.glassCard
                        border.width: 1
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "↓ DOWN"
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.5
                                color: Theme.textDim
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: ShellState.netRxText
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                                color: Theme.text
                            }
                        }
                    }

                    // Metric 2: Upload Speed
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.embeddedInSettings ? 44 : 36
                        radius: 12
                        color: Theme.glassCard
                        border.width: 1
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "↑ UP"
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.5
                                color: Theme.textDim
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: ShellState.netTxText
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                                color: Theme.text
                            }
                        }
                    }

                    // Metric 3: Latency / Ping (+ jitter in Settings)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.embeddedInSettings ? 44 : 36
                        radius: 12
                        color: Theme.glassCard
                        border.width: 1
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "PING"
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.5
                                color: Theme.textDim
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: ShellState.netProbeReady
                                    ? (ShellState.netPingMs >= 0 ? (Math.round(ShellState.netPingMs) + " ms") : "N/A")
                                    : "..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                                color: (!ShellState.netProbeReady || ShellState.netPingMs < 0) ? Theme.subtext : Theme.text
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                visible: root.embeddedInSettings && ShellState.netProbeReady && ShellState.netPingMs >= 0
                                text: "±" + ShellState.netJitterMs.toFixed(1) + "ms"
                                font.family: Theme.fontFamily
                                font.pixelSize: 8
                                font.features: { "tnum": 1 }
                                color: Theme.textDim
                            }
                        }
                    }

                    // Metric 4: Packet Loss %
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.embeddedInSettings ? 44 : 36
                        radius: 12
                        color: Theme.glassCard
                        border.width: 1
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "LOSS"
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.5
                                color: Theme.textDim
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: ShellState.netProbeReady ? (ShellState.netPacketLoss.toFixed(0) + "%") : "..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                                color: !ShellState.netProbeReady ? Theme.subtext : Theme.text
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                visible: root.embeddedInSettings && ShellState.netProbeReady
                                text: ShellState.netProbeTarget
                                font.family: Theme.fontFamily
                                font.pixelSize: 8
                                color: Theme.textDim
                            }
                        }
                    }
                }
            }
        }

        // ================= 3. THIN EXPANDABLE NETWORKS LIST =================
        ListView {
            id: netListView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            topMargin: 2
            bottomMargin: 4
            model: netListModel
            boundsBehavior: Flickable.StopAtBounds

            property real scrollTargetY: 0
            readonly property real topFade: Math.min(1.0, Math.max(0.0, contentY / 14.0))
            readonly property real botFade: Math.min(1.0, Math.max(0.0, (contentHeight - height - contentY) / 14.0))

            Behavior on contentY {
                NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
            }

            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxY = Math.max(0, netListView.contentHeight - netListView.height);
                    const delta = event.angleDelta.y;
                    const step = (delta !== 0 ? (delta / 120.0) : (event.pixelDelta.y / 18.0)) * 96;
                    netListView.scrollTargetY = Math.max(0, Math.min(maxY, netListView.scrollTargetY - step));
                    netListView.contentY = netListView.scrollTargetY;
                    event.accepted = true;
                }
            }

            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Item {
                    width: Math.max(1, netListView.width)
                    height: Math.max(1, netListView.height)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - netListView.topFade) }
                            GradientStop { position: 0.06; color: "#ffffffff" }
                            GradientStop { position: 0.90; color: "#ffffffff" }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - netListView.botFade) }
                        }
                    }
                }
            }

            delegate: Item {
                id: rowWrap
                required property var model
                required property int index

                readonly property bool isHdr: model.isHeader
                readonly property bool isExpanded: !isHdr && root.expandedKey === model.rowKey
                readonly property bool needsPasswordBox: isExpanded && model.itemType === "ssid" && !model.active && !model.hasSecret
                readonly property bool hasRowError: isExpanded && root.wifiErrorKey === model.rowKey && root.wifiErrorMsg.length > 0
                readonly property real expandedExtraH: {
                    if (!isExpanded) return 0;
                    let extra = Math.max(18, chipsFlow ? chipsFlow.implicitHeight : 18) + 44;
                    if (needsPasswordBox) extra += 32;
                    if (hasRowError) extra += 16;
                    return Math.max(root.expandedExtraForItem(model), extra);
                }

                width: netListView.width
                height: isHdr ? 20 : (32 + expandedExtraH)

                Behavior on height {
                    NumberAnimation { duration: ShellState.rightPanelAdaptDur; easing.type: ShellState.animPrimaryEase }
                }

                // Section Header Row
                Text {
                    visible: rowWrap.isHdr
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    text: rowWrap.model.title
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 0.7
                    color: Theme.textDim
                }

                // Thin Network Card (32px collapsed; expands smoothly on click to reveal details + controls)
                GlassBox {
                    id: rowCard
                    visible: !rowWrap.isHdr
                    anchors.fill: parent
                    cornerRadius: 16
                    active: rowWrap.model.active || rowWrap.isExpanded
                    hovered: headerMouse.containsMouse
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Compact 32px Header Strip
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                spacing: 7

                                Text {
                                    text: rowWrap.model.icon
                                    font.family: Theme.iconFont
                                    font.pixelSize: 14
                                    color: rowWrap.model.active ? Theme.text : Theme.subtext
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: rowWrap.model.title
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: rowWrap.model.active ? Font.Bold : Font.Medium
                                    color: Theme.text
                                    elide: Text.ElideRight
                                }

                                // Subtle Connected pill when active
                                Rectangle {
                                    visible: rowWrap.model.active && rowWrap.model.itemType !== "wifi"
                                    implicitWidth: connBadgeLbl.implicitWidth + 10
                                    implicitHeight: 16
                                    radius: 8
                                    color: Theme.glassSurfaceActive
                                    border.width: 1
                                    border.color: Theme.glassBorder

                                    Text {
                                        id: connBadgeLbl
                                        anchors.centerIn: parent
                                        text: "Active"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: Theme.text
                                    }
                                }

                                // Saved badge icon for non-active saved Wi-Fi
                                Text {
                                    visible: rowWrap.model.itemType === "ssid" && rowWrap.model.saved && !rowWrap.model.active
                                    text: "󰆓"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.textDim
                                }

                                // Lock icon if secured Wi-Fi
                                Text {
                                    visible: rowWrap.model.itemType === "ssid" && rowWrap.model.security !== "Open" && rowWrap.model.security.length > 0
                                    text: "󰌾"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 10
                                    color: Theme.textDim
                                }

                                // Signal % for Wi-Fi networks
                                Text {
                                    visible: rowWrap.model.itemType === "ssid"
                                    text: rowWrap.model.signal + "%"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.features: { "tnum": 1 }
                                    color: Theme.subtext
                                }

                                Text {
                                    text: rowWrap.isExpanded ? "󰅃" : "󰅀"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.textDim
                                }
                            }

                            MouseArea {
                                id: headerMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.expandedKey === rowWrap.model.rowKey) {
                                        root.expandedKey = "";
                                    } else {
                                        root.expandedKey = rowWrap.model.rowKey;
                                        root.showPassword = false;
                                    }
                                }
                            }
                        }

                        // Expanded Details & Actions Drawer (only rendered when clicked)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: rowWrap.isExpanded || rowWrap.height > 36
                            opacity: Math.max(0.0, Math.min(1.0, (rowWrap.height - 36) / 28.0))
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

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                anchors.topMargin: 6
                                anchors.bottomMargin: 7
                                spacing: 5

                                // Info chips row (Security / Band / Rate / IP / MAC)
                                Flow {
                                    id: chipsFlow
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Repeater {
                                        model: {
                                            const chips = [];
                                            if (rowWrap.model.ipv4 && rowWrap.model.ipv4.length > 0) chips.push("IP " + rowWrap.model.ipv4);
                                            if (rowWrap.model.security && rowWrap.model.security.length > 0) chips.push(rowWrap.model.security);
                                            if (rowWrap.model.band && rowWrap.model.band.length > 0) chips.push(rowWrap.model.band);
                                            if (rowWrap.model.rate && rowWrap.model.rate.length > 0) chips.push(rowWrap.model.rate);
                                            if (rowWrap.model.gateway && rowWrap.model.gateway.length > 0) chips.push("GW " + rowWrap.model.gateway);
                                            if (rowWrap.model.mac && rowWrap.model.mac.length > 0 && chips.length < 3) chips.push(rowWrap.model.mac);
                                            if (chips.length === 0 && rowWrap.model.subtitle.length > 0) chips.push(rowWrap.model.subtitle);
                                            return chips;
                                        }

                                        delegate: Rectangle {
                                            required property string modelData
                                            implicitWidth: chipTxt.implicitWidth + 10
                                            implicitHeight: 18
                                            radius: 9
                                            color: Theme.glassCard
                                            border.width: 1
                                            border.color: Theme.glassBorder

                                            Text {
                                                id: chipTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                color: Theme.subtext
                                            }
                                        }
                                    }
                                }

                                // Inline Password Input (only for secured unsaved Wi-Fi)
                                Rectangle {
                                    visible: rowWrap.needsPasswordBox
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    radius: 13
                                    color: Theme.glassCard
                                    border.width: 1
                                    border.color: pwField.activeFocus ? Theme.accent : Theme.glassBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 6
                                        spacing: 4

                                        TextInput {
                                            id: pwField
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.text
                                            selectionColor: Theme.accent
                                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                            clip: true
                                            Keys.onReturnPressed: root.runAction("connect", rowWrap.model.itemId, pwField.text)
                                            Keys.onEnterPressed: root.runAction("connect", rowWrap.model.itemId, pwField.text)

                                            Text {
                                                anchors.fill: parent
                                                verticalAlignment: Text.AlignVCenter
                                                text: "Enter Wi-Fi password..."
                                                font: parent.font
                                                color: Theme.textDim
                                                visible: parent.text.length === 0
                                            }
                                        }

                                        Rectangle {
                                            width: 20
                                            height: 20
                                            radius: 10
                                            color: eyeMouse.containsMouse ? Theme.glassSurfaceHover : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.showPassword ? "󰈈" : "󰈉"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 12
                                                color: Theme.subtext
                                            }

                                            MouseArea {
                                                id: eyeMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.showPassword = !root.showPassword
                                            }
                                        }
                                    }
                                }

                                // Inline Error Message
                                Text {
                                    visible: rowWrap.hasRowError
                                    Layout.fillWidth: true
                                    text: root.wifiErrorMsg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: Theme.subtext
                                    elide: Text.ElideRight
                                }

                                // Action Buttons Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    GlassBox {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        cornerRadius: 13
                                        active: !rowWrap.model.active
                                        hovered: primaryActMouse.containsMouse
                                        pressed: primaryActMouse.pressed
                                        Text {
                                            anchors.centerIn: parent
                                            text: root.busy ? "Working..." : rowWrap.model.statusText
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                            color: Theme.text
                                        }

                                        MouseArea {
                                            id: primaryActMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (rowWrap.model.itemType === "ssid") {
                                                    if (rowWrap.model.active) {
                                                        root.runAction("disconnect", rowWrap.model.itemId, "");
                                                    } else if (!rowWrap.model.hasSecret) {
                                                        root.runAction("connect", rowWrap.model.itemId, pwField.text);
                                                    } else {
                                                        root.runAction("connect", rowWrap.model.itemId, "");
                                                    }
                                                } else if (rowWrap.model.itemType === "wifi") {
                                                    root.runAction(rowWrap.model.active ? "off" : "on", "", "");
                                                } else if (rowWrap.model.itemType === "ethernet") {
                                                    root.runAction(rowWrap.model.active ? "eth_off" : "eth_on", rowWrap.model.itemId, "");
                                                }
                                            }
                                        }
                                    }

                                    // Forget button for saved Wi-Fi networks
                                    GlassBox {
                                        visible: rowWrap.model.itemType === "ssid" && rowWrap.model.saved
                                        Layout.preferredWidth: 68
                                        Layout.preferredHeight: 26
                                        cornerRadius: 13
                                        hovered: forgetMouse.containsMouse
                                        pressed: forgetMouse.pressed
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Forget"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: forgetMouse.containsMouse ? Theme.text : Theme.subtext
                                        }

                                        MouseArea {
                                            id: forgetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runAction("forget", rowWrap.model.itemId, "")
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
}
