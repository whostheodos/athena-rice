import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../components" as C

// App launcher. It stays loaded inside the shell, so SUPER+D only has to show it.
PanelWindow {
    id: root

    property bool open: false
    property string query: ""
    property int index: 0

    function show() { open = true; }
    function close() { open = false; }
    function toggle() { open ? close() : show(); }

    // every .desktop entry, scanned once by Quickshell at startup
    property var apps: DesktopEntries.applications.values

    // subsequence match on a single string; returns the number of gaps or -1
    function subseq(text, q) {
        let i = 0, gaps = 0, last = -2;
        for (let k = 0; k < q.length; ++k) {
            const p = text.indexOf(q[k], i);
            if (p < 0) return -1;
            if (p !== last + 1) gaps++;
            last = p;
            i = p + 1;
        }
        return gaps;
    }

    // Lower is better. The name is matched loosely, metadata only as a plain
    // substring, so "fire" can't match a long comment by accident.
    function score(entry, q) {
        const name = entry.name.toLowerCase();
        if (name.startsWith(q)) return (name.length - q.length) * 0.05;
        if (name.includes(q)) return 10 + (name.length - q.length) * 0.05;
        const g = root.subseq(name, q);
        if (g >= 0) return 20 + g * 2 + (name.length - q.length) * 0.05;
        const meta = ((entry.genericName || "") + " " + (entry.keywords || []).join(" ")).toLowerCase();
        if (meta.includes(q)) return 40;
        if ((entry.comment || "").toLowerCase().includes(q)) return 60;
        return -1;
    }

    readonly property var results: {
        const all = root.apps || [];
        const q = root.query.trim().toLowerCase();
        const seen = {};
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const e = all[i];
            if (!e || !e.name || e.noDisplay || seen[e.id]) continue;
            if (!q) {
                seen[e.id] = true;
                out.push({ entry: e, rank: 0 });
                continue;
            }
            const s = root.score(e, q);
            if (s < 0) continue;
            seen[e.id] = true;
            out.push({ entry: e, rank: s });
        }
        out.sort((a, b) => a.rank - b.rank || a.entry.name.localeCompare(b.entry.name));
        return out;
    }

    // Rows also get hover events when the launcher opens, or the list scrolls,
    // under a resting pointer. Only a pointer that really moved may select.
    property var lastPointer: null

    function pointerAt(p, rowIndex) {
        const last = root.lastPointer;
        root.lastPointer = p;
        if (last && (Math.abs(last.x - p.x) > 1 || Math.abs(last.y - p.y) > 1))
            root.index = rowIndex;
    }

    readonly property int rows: Math.min(8, Math.max(1, results.length))

    function move(delta) {
        if (!results.length) return;
        index = Math.max(0, Math.min(results.length - 1, index + delta));
        list.positionViewAtIndex(index, ListView.Contain);
    }

    function launch() {
        const r = results[index];
        if (!r) return;
        close();
        // Not entry.execute(): it ignores Terminal=true, which would start btop
        // & co. invisibly, and it hands apps the software-rendering variables
        // that bar.sh sets for the shell alone.
        const term = r.entry.runInTerminal ? ["kitty", "-e"] : [];
        Quickshell.execDetached({
            command: [...term, ...r.entry.command],
            workingDirectory: r.entry.workingDirectory,
            environment: { QT_QUICK_BACKEND: null, QS_DISABLE_DMABUF: null }
        });
    }

    visible: open
    focusable: true
    color: "transparent"
    aboveWindows: true

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "athena-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onOpenChanged: {
        if (open) {
            // the field owns the text, so clearing `query` alone leaves the old
            // search visible in the box on the next open
            field.text = "";
            query = "";
            index = 0;
            lastPointer = null;
            list.positionViewAtBeginning();
            field.forceActiveFocus();
        } else {
            field.focus = false;
        }
    }

    onQueryChanged: {
        index = 0;
        list.positionViewAtBeginning();
    }

    // backdrop
    Rectangle {
        anchors.fill: parent
        color: C.Theme.a(C.Theme.bg0, 0.55)
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 560
        height: body.implicitHeight + 28
        radius: 18
        color: C.Theme.panelBg
        // 1.6 is exactly 2 real pixels at 1.25 scale, 1 looked patchy there
        border.width: 1.6
        border.color: C.Theme.a(C.Theme.gold, 0.45)

        gradient: Gradient {
            GradientStop { position: 0.0; color: C.Theme.a(C.Theme.bg1, 0.99) }
            GradientStop { position: 1.0; color: C.Theme.a(C.Theme.bg0, 0.97) }
        }

        // swallow clicks so they don't reach the backdrop
        MouseArea { anchors.fill: parent }

        Column {
            id: body
            width: parent.width - 28
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 14
            spacing: 10

            // search
            Row {
                width: parent.width
                height: 38
                spacing: 9

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf002"
                    color: C.Theme.gold
                    font.family: C.Theme.monoFont
                    font.pixelSize: 13
                }

                TextField {
                    id: field
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 60
                    height: 34
                    placeholderText: "search applications"
                    placeholderTextColor: C.Theme.a(C.Theme.muted, 0.8)
                    color: C.Theme.fgBright
                    selectionColor: C.Theme.a(C.Theme.gold, 0.35)
                    selectedTextColor: C.Theme.fgBright
                    font.family: C.Theme.uiFont
                    font.pixelSize: 14
                    background: null
                    focus: true

                    onTextChanged: root.query = text
                    onAccepted: root.launch()

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Down) { root.move(1); event.accepted = true; }
                        else if (event.key === Qt.Key_Up) { root.move(-1); event.accepted = true; }
                        else if (event.key === Qt.Key_PageDown) { root.move(5); event.accepted = true; }
                        else if (event.key === Qt.Key_PageUp) { root.move(-5); event.accepted = true; }
                        else if (event.key === Qt.Key_Escape) { root.close(); event.accepted = true; }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.results.length
                    color: C.Theme.muted
                    font.family: C.Theme.monoFont
                    font.pixelSize: 10
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: C.Theme.a(C.Theme.border, 0.6)
            }

            Item {
                width: parent.width
                height: Math.max(40, rows * 38)

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    model: root.results
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height
                    currentIndex: root.index

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property var entry: modelData ? modelData.entry : null
                        readonly property bool selected: index === root.index

                        width: ListView.view.width
                        height: 38
                        radius: 9
                        color: selected ? C.Theme.a(C.Theme.gold, 0.14)
                             : rowHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.65)
                             : "transparent"
                        Behavior on color { ColorAnimation { duration: 90 } }

                        Rectangle {
                            visible: row.selected
                            anchors.left: parent.left
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2; height: 18; radius: 1
                            color: C.Theme.gold
                        }

                        Item {
                            id: iconBox
                            anchors.left: parent.left
                            anchors.leftMargin: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18

                            IconImage {
                                id: icon
                                anchors.fill: parent
                                source: (row.entry && row.entry.icon)
                                        ? Quickshell.iconPath(row.entry.icon, true) : ""
                                visible: status === Image.Ready
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: icon.status !== Image.Ready
                                text: "◆"
                                color: C.Theme.a(C.Theme.gold, 0.7)
                                font.pixelSize: 9
                            }
                        }

                        Text {
                            anchors.left: iconBox.right
                            anchors.leftMargin: 11
                            anchors.right: generic.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: row.entry ? row.entry.name : ""
                            color: row.selected ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.88)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 12
                            font.weight: row.selected ? Font.Medium : Font.Normal
                        }

                        Text {
                            id: generic
                            anchors.right: parent.right
                            anchors.rightMargin: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(180, implicitWidth)
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            text: row.entry ? (row.entry.genericName || "") : ""
                            color: C.Theme.a(C.Theme.muted, 0.9)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: rowHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: mouse =>
                                root.pointerAt(rowHover.mapToItem(null, mouse.x, mouse.y), row.index)
                            onClicked: {
                                root.index = row.index;
                                root.launch();
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.results.length === 0
                    text: root.query === "" ? "scanning applications..." : "no matches"
                    color: C.Theme.muted
                    font.family: C.Theme.uiFont
                    font.pixelSize: 11
                }
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    id: navHint
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↑↓ navigate"
                    color: C.Theme.a(C.Theme.muted, 0.85)
                    font.family: C.Theme.uiFont
                    font.pixelSize: 10
                }
                Text {
                    anchors.left: navHint.right
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↵ launch"
                    color: C.Theme.a(C.Theme.muted, 0.85)
                    font.family: C.Theme.uiFont
                    font.pixelSize: 10
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "esc close"
                    color: C.Theme.a(C.Theme.muted, 0.85)
                    font.family: C.Theme.uiFont
                    font.pixelSize: 10
                }
            }
        }
    }

    Shortcut {
        sequences: ["Escape"]
        context: Qt.WindowShortcut
        onActivated: root.close()
    }
}
