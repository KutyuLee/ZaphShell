import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import ".."
import "EmojiData.js" as EmojiData

IslandFloatPanel {
    id: root

    open: ShellState.emojiPickerOpen
    modalMode: "emoji"
    layerNamespace: "quickshell-emoji"
    subLayoutRev: emojiGrid.contentY
    onCloseRequested: ShellState.emojiPickerOpen = false

    property string activeCategory: "all"
    property var recentEmojis: ["😂", "🔥", "❤️", "👍", "✨", "🚀", "💀", "😭"]
    property var filteredEmojis: []
    property int hoveredIndex: -1
    property string copiedFeedback: ""

    readonly property int previewIdx: hoveredIndex >= 0 && hoveredIndex < filteredEmojis.length
        ? hoveredIndex
        : (emojiGrid.currentIndex >= 0 && emojiGrid.currentIndex < filteredEmojis.length ? emojiGrid.currentIndex : -1)
    readonly property var previewItem: previewIdx >= 0 ? filteredEmojis[previewIdx] : null

    readonly property string recentFilePath: ShellState.userHome + "/.cache/quickshell/recent-emojis.json"

    Process {
        id: loadRecentProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '[]'", "_", root.recentFilePath]
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                try {
                    const parsed = JSON.parse(String(data || "").trim());
                    if (Array.isArray(parsed) && parsed.length > 0) {
                        root.recentEmojis = parsed.slice(0, 24);
                        if (root.activeCategory === "recent") root.rebuildList();
                    }
                } catch (e) {}
            }
        }
    }

    function saveRecent(emojiChar) {
        const next = [emojiChar];
        for (let i = 0; i < root.recentEmojis.length; ++i) {
            if (root.recentEmojis[i] !== emojiChar && next.length < 24) {
                next.push(root.recentEmojis[i]);
            }
        }
        root.recentEmojis = next;
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "_",
            root.recentFilePath,
            JSON.stringify(next)
        ]);
    }

    function pickEmoji(item) {
        if (!item || !item.e) return;
        const ch = String(item.e);
        saveRecent(ch);
        root.copiedFeedback = ch;
        ShellState.emojiPickerOpen = false;
        Quickshell.execDetached([ShellState.script("clipboard.sh"), "paste-text", ch]);
    }

    function rebuildList() {
        const q = searchInput.text.trim().toLowerCase();
        const out = [];
        const all = EmojiData.EMOJIS;

        if (q.length > 0) {
            const tokens = q.split(/\s+/);
            for (let i = 0; i < all.length; ++i) {
                const it = all[i];
                const hay = (it.n + " " + it.k + " " + it.c + " " + it.e).toLowerCase();
                let ok = true;
                for (let t = 0; t < tokens.length; ++t) {
                    if (hay.indexOf(tokens[t]) === -1) { ok = false; break; }
                }
                if (ok) out.push(it);
            }
        } else if (root.activeCategory === "recent") {
            const byChar = {};
            for (let i = 0; i < all.length; ++i) byChar[all[i].e] = all[i];
            for (let i = 0; i < root.recentEmojis.length; ++i) {
                const ch = root.recentEmojis[i];
                out.push(byChar[ch] || { e: ch, n: "recent emoji", c: "recent", k: "" });
            }
        } else if (root.activeCategory === "all") {
            for (let i = 0; i < all.length; ++i) out.push(all[i]);
        } else {
            for (let i = 0; i < all.length; ++i) {
                if (all[i].c === root.activeCategory) out.push(all[i]);
            }
        }

        root.filteredEmojis = out;
        root.hoveredIndex = -1;
        emojiGrid.currentIndex = out.length > 0 ? 0 : -1;
        emojiGrid.scrollTargetY = 0;
        emojiGrid.contentY = 0;
    }

    Timer {
        id: focusTimer
        interval: 45
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Connections {
        target: ShellState
        function onEmojiPickerOpenChanged() {
            if (ShellState.emojiPickerOpen) {
                searchInput.text = "";
                root.rebuildList();
                searchInput.forceActiveFocus();
                focusTimer.restart();
            }
        }
    }

    Component.onCompleted: {
        loadRecentProc.running = true;
        rebuildList();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        // ================= CATEGORY PILLS BAR =================
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: EmojiData.CATEGORIES

                delegate: Rectangle {
                    id: catPill
                    required property var modelData
                    readonly property bool isCurrent: root.activeCategory === modelData.id && searchInput.text.trim().length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: 15
                    color: catPillLg.isLiquidActive
                        ? "transparent"
                        : (isCurrent
                            ? Theme.glassSurfaceActive
                            : (catMouse.containsMouse ? Theme.glassSurfaceHover : "transparent"))
                    border.width: (!catPillLg.isLiquidActive && isCurrent) ? 1 : 0
                    border.color: Theme.glassHighlight
                    scale: catMouse.pressed ? 0.92 : (catMouse.containsMouse ? 1.04 : 1.0)
                    Behavior on scale { NumberAnimation { duration: ShellState.animDur(150, 105); easing.type: ShellState.animPrimaryEase } }
                    Behavior on color { ColorAnimation { duration: ShellState.animDur(150, 105) } }

                    LiquidGlassSurface {
                        id: catPillLg
                        anchors.fill: parent
                        z: -1
                        cornerRadius: 15
                        onlyWhenHighlighted: true
                        active: catPill.isCurrent
                        hovered: catMouse.containsMouse
                    }

                    Text {
                        anchors.centerIn: parent
                        text: catPill.modelData.icon
                        font.family: (catPill.modelData.id === "all" || catPill.modelData.id === "recent") ? Theme.iconFont : Theme.fontFamily
                        font.pixelSize: (catPill.modelData.id === "all" || catPill.modelData.id === "recent") ? 13 : 14
                        color: catPill.isCurrent ? Theme.text : Theme.subtext
                    }

                    MouseArea {
                        id: catMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.activeCategory = catPill.modelData.id;
                            if (searchInput.text.length > 0) searchInput.text = "";
                            root.rebuildList();
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // ================= EMOJI GRID =================
        GridView {
            id: emojiGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            readonly property int cols: 8
            cellWidth: Math.floor(width / cols)
            cellHeight: 54
            model: root.filteredEmojis
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds

            property real scrollTargetY: 0
            readonly property real topFade: Math.min(1.0, Math.max(0.0, contentY / 14.0))
            readonly property real botFade: Math.min(1.0, Math.max(0.0, (contentHeight - height - contentY) / 14.0))

            Behavior on contentY {
                NumberAnimation { duration: 105; easing.type: Easing.OutCubic }
            }

            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxY = Math.max(0, emojiGrid.contentHeight - emojiGrid.height);
                    const delta = event.angleDelta.y;
                    const step = (delta !== 0 ? (delta / 120.0) : (event.pixelDelta.y / 18.0)) * 110;
                    emojiGrid.scrollTargetY = Math.max(0, Math.min(maxY, emojiGrid.scrollTargetY - step));
                    emojiGrid.contentY = emojiGrid.scrollTargetY;
                    event.accepted = true;
                }
            }

            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Item {
                    width: Math.max(1, emojiGrid.width)
                    height: Math.max(1, emojiGrid.height)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - emojiGrid.topFade) }
                            GradientStop { position: 0.08; color: "#ffffffff" }
                            GradientStop { position: 0.90; color: "#ffffffff" }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - emojiGrid.botFade) }
                        }
                    }
                }
            }

            delegate: Item {
                id: cellRoot
                required property var modelData
                required property int index
                width: emojiGrid.cellWidth
                height: emojiGrid.cellHeight

                readonly property bool isSel: emojiGrid.currentIndex === index || cellMouse.containsMouse

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 6
                    height: parent.height - 6
                    radius: 16
                    color: cellRoot.isSel ? Theme.glassSurfaceActive : "transparent"
                    border.width: cellRoot.isSel ? 1 : 0
                    border.color: Theme.glassHighlight
                    scale: cellMouse.pressed ? 0.88 : (cellMouse.containsMouse ? 1.12 : 1.0)
                    Behavior on scale { NumberAnimation { duration: ShellState.animDur(150, 105); easing.type: ShellState.animPrimaryEase } }
                    Behavior on color { ColorAnimation { duration: ShellState.animDur(140, 100) } }

                    Text {
                        anchors.centerIn: parent
                        text: cellRoot.modelData.e
                        font.pixelSize: 25
                    }
                }

                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.hoveredIndex = cellRoot.index
                    onExited: if (root.hoveredIndex === cellRoot.index) root.hoveredIndex = -1
                    onClicked: root.pickEmoji(cellRoot.modelData)
                }
            }

            // Empty search result hint
            Text {
                anchors.centerIn: parent
                visible: emojiGrid.count === 0
                text: "No matching emojis found"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.subtext
            }
        }

        // ================= SELECTED EMOJI PREVIEW STRIP =================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            Text {
                text: root.previewItem ? root.previewItem.e : "✨"
                font.pixelSize: 18
            }

            Text {
                Layout.fillWidth: true
                text: root.previewItem
                    ? (root.previewItem.n.charAt(0).toUpperCase() + root.previewItem.n.slice(1))
                    : "Pick an emoji"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Theme.text
                elide: Text.ElideRight
            }

            Text {
                text: "Click or Enter to paste"
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textDim
            }
        }

        // ================= BOTTOM SEARCH PILL =================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: Theme.radiusPill
            color: emojiSearchLg.isLiquidActive ? "transparent" : (searchInput.activeFocus ? Theme.glassSurfaceActive : Theme.glassCard)
            border.width: emojiSearchLg.isLiquidActive ? 0 : 1
            border.color: searchInput.activeFocus ? Theme.glassHighlight : Theme.glassBorder
            Behavior on color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
            Behavior on border.color { ColorAnimation { duration: ShellState.animDur(160, 115) } }

            LiquidGlassSurface {
                id: emojiSearchLg
                anchors.fill: parent
                z: -1
                cornerRadius: 22
                active: searchInput.activeFocus
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 10

                Text {
                    text: "󰍉"
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: searchInput.activeFocus ? Theme.text : Theme.textDim
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeNormal
                    color: Theme.text
                    selectionColor: Theme.blueContainer
                    selectedTextColor: Theme.blueOnContainer
                    clip: true

                    Text {
                        anchors.fill: parent
                        visible: !searchInput.text && !searchInput.inputMethodComposing
                        text: "Search emojis (e.g. fire, heart, laugh, rocket)..."
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeNormal
                        color: Theme.textDim
                    }

                    onTextChanged: root.rebuildList()

                    Keys.onEscapePressed: ShellState.emojiPickerOpen = false

                    Keys.onRightPressed: event => {
                        if (searchInput.cursorPosition === searchInput.text.length && emojiGrid.count > 0) {
                            emojiGrid.currentIndex = (emojiGrid.currentIndex + 1) % emojiGrid.count;
                            emojiGrid.positionViewAtIndex(emojiGrid.currentIndex, GridView.Contain);
                            emojiGrid.scrollTargetY = emojiGrid.contentY;
                            event.accepted = true;
                        }
                    }

                    Keys.onLeftPressed: event => {
                        if (searchInput.cursorPosition === 0 && emojiGrid.count > 0) {
                            emojiGrid.currentIndex = (emojiGrid.currentIndex - 1 + emojiGrid.count) % emojiGrid.count;
                            emojiGrid.positionViewAtIndex(emojiGrid.currentIndex, GridView.Contain);
                            emojiGrid.scrollTargetY = emojiGrid.contentY;
                            event.accepted = true;
                        }
                    }

                    Keys.onDownPressed: {
                        if (emojiGrid.count > 0) {
                            emojiGrid.currentIndex = Math.min(emojiGrid.count - 1, emojiGrid.currentIndex + emojiGrid.cols);
                            emojiGrid.positionViewAtIndex(emojiGrid.currentIndex, GridView.Contain);
                            emojiGrid.scrollTargetY = emojiGrid.contentY;
                        }
                    }

                    Keys.onUpPressed: {
                        if (emojiGrid.count > 0) {
                            emojiGrid.currentIndex = Math.max(0, emojiGrid.currentIndex - emojiGrid.cols);
                            emojiGrid.positionViewAtIndex(emojiGrid.currentIndex, GridView.Contain);
                            emojiGrid.scrollTargetY = emojiGrid.contentY;
                        }
                    }

                    Keys.onReturnPressed: {
                        if (root.filteredEmojis.length > 0) {
                            const idx = Math.max(0, Math.min(emojiGrid.currentIndex, root.filteredEmojis.length - 1));
                            root.pickEmoji(root.filteredEmojis[idx]);
                        }
                    }

                    Keys.onEnterPressed: {
                        if (root.filteredEmojis.length > 0) {
                            const idx = Math.max(0, Math.min(emojiGrid.currentIndex, root.filteredEmojis.length - 1));
                            root.pickEmoji(root.filteredEmojis[idx]);
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 20
                    implicitHeight: 20
                    radius: 10
                    visible: searchInput.text.length > 0
                    color: clearEmojiMouse.containsMouse ? Theme.glassSurfaceHover : Theme.glassCard
                    border.width: 1
                    border.color: clearEmojiMouse.containsMouse ? Theme.glassHighlight : Theme.glassBorder
                    scale: clearEmojiMouse.pressed ? 0.90 : (clearEmojiMouse.containsMouse ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: ShellState.animDur(160, 115); easing.type: ShellState.animPrimaryEase } }
                    Behavior on color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
                    Behavior on border.color { ColorAnimation { duration: ShellState.animDur(160, 115) } }

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        color: clearEmojiMouse.containsMouse ? Theme.text : Theme.subtext
                        Behavior on color { ColorAnimation { duration: ShellState.animDur(160, 115) } }
                    }

                    MouseArea {
                        id: clearEmojiMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchInput.text = "";
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}
