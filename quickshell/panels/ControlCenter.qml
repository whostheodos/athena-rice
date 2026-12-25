import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Networking
import Quickshell.Bluetooth
import "../components" as C

PanelWindow {
    id: root

    property bool open: false
    property string side: "right"

    // Which collapsible list is currently open: "", "study", "wifi", "bt", "out", "mic".
    // Only one at a time, or the panel gets taller than the screen.
    property string expanded: ""

    function toggle(targetSide, expandSection) {
        if (targetSide) {
            const sameSection = !expandSection || root.expanded === expandSection;
            if (root.open && root.side === targetSide && sameSection)
                root.open = false;
            else
                root.show(targetSide, expandSection);
            return;
        }
        if (root.open) {
            root.open = false;
        } else {
            root.side = "right";
            root.open = true;
        }
    }
    function show(targetSide, expandSection) {
        root.side = targetSide || "right";
        root.open = true;
        if (expandSection)
            root.expanded = expandSection;
    }
    function close() { root.open = false; }

    visible: root.open
    focusable: true
    color: "transparent"
    aboveWindows: true

    anchors {
        top: true
        left: root.side === "left"
        right: root.side === "right"
    }
    margins {
        top: C.Theme.barHeight + C.Theme.barMargin + 6
        left: C.Theme.barMargin + 2
        right: C.Theme.barMargin + 2
    }
    implicitWidth: 384
    readonly property int maxHeight: (root.screen ? root.screen.height : 900)
                                     - (C.Theme.barHeight + C.Theme.barMargin + 6) - 14
    // The panel is always as tall as its collapsed contents; an expanded
    // section scrolls inside it instead of making it longer. The surface has a
    // constant size too, because resizing one flashes a stale frame.
    implicitHeight: root.maxHeight
    property int collapsedHeight: 0
    readonly property int cardHeight: Math.min(root.maxHeight, Math.max(420, root.collapsedHeight + 32))

    // Bring a freshly expanded section into view, header first.
    property bool revealPending: false
    function revealExpanded() {
        const header = { study: studyHeader, wifi: wifiHeader, bt: btHeader, out: outRow, mic: inRow }[root.expanded];
        if (!root.revealPending || !header)
            return;
        root.revealPending = false;
        const bottom = header.y + header.height + column.spacing + column.implicitHeight - root.collapsedHeight;
        const target = Math.min(header.y, Math.max(flick.contentY, bottom - flick.height));
        if (Math.abs(target - flick.contentY) < 1)
            return;
        revealAnim.to = Math.max(0, target);
        revealAnim.restart();
    }
    // clicks below the card belong to whatever is underneath
    mask: Region { item: card }

    WlrLayershell.namespace: "athena-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: root.grabActive
        windows: [root]
        onCleared: {
            if (!root.open)
                return;
            if (!pointerCheck.running)
                pointerCheck.running = true;
        }
    }

    // Hyprland also clears the focus grab when the layer surface resizes
    // (expanding a list or showing the password row), so ask the compositor
    // where the pointer actually is before closing.
    Process {
        id: pointerCheck
        command: ["hyprctl", "cursorpos"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.open)
                    return;

                const parts = text.trim().split(",");
                const cx = parseInt(parts[0]);
                const cy = parseInt(parts[1]);
                if (isNaN(cx) || isNaN(cy))
                    return;

                const sw = root.screen ? root.screen.width : 1536;
                const margin = C.Theme.barMargin + 2;
                const ox = root.screen ? root.screen.x : 0;
                const oy = root.screen ? root.screen.y : 0;
                const left = ox + (root.side === "right" ? sw - margin - root.width : margin);
                const top = oy + C.Theme.barHeight + C.Theme.barMargin + 6;
                const inside = cx >= left && cx <= left + root.width
                            && cy >= top && cy <= top + card.height;

                if (inside) {
                    root.grabActive = false;
                    grabTimer.restart();
                } else {
                    root.close();
                }
            }
        }
    }

    // Grab only after the panel is on screen, and let go while a list opens,
    // or the panel closes on its own.
    property bool grabActive: false

    onExpandedChanged: {
        revealAnim.stop();
        root.revealPending = root.expanded !== "";
        if (root.open) {
            root.grabActive = false;
            grabTimer.restart();
        }
    }

    Timer {
        id: grabTimer
        interval: 260
        onTriggered: if (root.open) root.grabActive = true
    }

    Shortcut {
        sequences: ["Escape"]
        context: Qt.WindowShortcut
        onActivated: root.close()
    }

    onOpenChanged: {
        if (open) {
            brightGet.running = true;
            grabTimer.restart();
            if (root.wifiDevice)
                root.wifiDevice.scannerEnabled = true;
        } else {
            root.grabActive = false;
            grabTimer.stop();
            root.expanded = "";
            root.pendingWifi = "";
            root.wifiPass = "";
            root.wifiMsg = "";
            if (root.wifiDevice)
                root.wifiDevice.scannerEnabled = false;
        }
    }

    // clock
    SystemClock {
        id: panelClock
        precision: SystemClock.Seconds
    }

    readonly property int dayOfYear: {
        const d = panelClock.date;
        const start = new Date(d.getFullYear(), 0, 0);
        return Math.floor((d - start) / 86400000);
    }

    readonly property int isoWeek: {
        const d = new Date(panelClock.date.getTime());
        d.setHours(0, 0, 0, 0);
        d.setDate(d.getDate() + 3 - (d.getDay() + 6) % 7);
        const week1 = new Date(d.getFullYear(), 0, 4);
        return 1 + Math.round(((d - week1) / 86400000 - 3 + (week1.getDay() + 6) % 7) / 7);
    }

    readonly property real dayProgress: {
        const d = panelClock.date;
        return Math.min(1, Math.max(0, (d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400));
    }

    // themes index
    property var themes: []
    FileView {
        path: C.Theme.stateDir + "/themes.json"
        watchChanges: true
        preload: true
        blockLoading: true
        onFileChanged: reload()
        onLoaded: {
            try { root.themes = JSON.parse(text()); } catch (e) { root.themes = []; }
        }
    }

    function switchTheme(id) {
        Quickshell.execDetached([C.Theme.repo + "/scripts/theme.sh", id]);
    }

    // networking
    readonly property var wifiDevice: {
        const ds = Networking.devices.values;
        for (let i = 0; i < ds.length; ++i)
            if (ds[i].type === DeviceType.Wifi)
                return ds[i];
        return null;
    }

    readonly property var wifiNetworks: {
        const out = [];
        const seen = {};
        if (!root.wifiDevice)
            return out;
        const ns = root.wifiDevice.networks.values;
        for (let i = 0; i < ns.length; ++i) {
            const n = ns[i];
            if (!n || !n.name || seen[n.name])
                continue;
            seen[n.name] = true;
            out.push(n);
        }
        out.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.known !== b.known) return a.known ? -1 : 1;
            return (b.signalStrength || 0) - (a.signalStrength || 0);
        });
        return out;
    }

    readonly property var wifiConnected: {
        const ns = root.wifiNetworks;
        for (let i = 0; i < ns.length; ++i)
            if (ns[i].connected)
                return ns[i];
        return null;
    }

    readonly property string wifiStatus: {
        if (!Networking.wifiEnabled)
            return "off";
        const n = root.wifiConnected;
        return n ? n.name : "not connected";
    }

    property string pendingWifi: ""
    property string wifiPass: ""
    property string wifiMsg: ""
    // a new (or dismissed) prompt must never start with the last password
    onPendingWifiChanged: passField.clear()

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function scanWifi() {
        if (!root.wifiDevice)
            return;
        root.wifiDevice.scannerEnabled = true;
        root.wifiMsg = "";
        wifiScanTimer.restart();
    }

    function wifiClick(n) {
        if (!n || n.connected)
            return;
        root.wifiMsg = "";
        if (n.known || n.security === WifiSecurityType.Open) {
            root.wifiMsg = "connecting to " + n.name + "...";
            n.connect();
        } else {
            root.pendingWifi = n.name;
            root.wifiPass = "";
        }
    }

    function submitWifi() {
        if (!root.pendingWifi)
            return;
        const name = root.pendingWifi;
        const pass = root.wifiPass;
        root.pendingWifi = "";
        root.wifiPass = "";
        root.wifiMsg = "connecting to " + name + "...";
        wifiConnect.command = ["nmcli", "device", "wifi", "connect", name, "password", pass];
        wifiConnect.running = true;
    }

    Process {
        id: wifiConnect
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length) root.wifiMsg = text.trim();
        }
        onExited: (code, status) => {
            if (code === 0) {
                root.wifiMsg = "";
                if (root.expanded === "wifi")
                    root.expanded = "";
            } else if (root.wifiMsg.indexOf("connecting") === 0) {
                root.wifiMsg = "could not connect (nmcli " + code + ")";
            }
        }
    }

    Timer {
        id: wifiScanTimer
        interval: 15000
        onTriggered: if (root.wifiDevice) root.wifiDevice.scannerEnabled = false
    }

    // bluetooth
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btScanning: btAdapter ? btAdapter.discovering : false

    function toggleBt() {
        if (root.btAdapter)
            root.btAdapter.enabled = !root.btAdapter.enabled;
    }

    function btScan() {
        if (!root.btAdapter)
            return;
        const start = !root.btAdapter.discovering;
        root.btAdapter.discovering = start;
        if (start)
            btScanTimer.restart();
        else
            btScanTimer.stop();
    }

    function btClick(d) {
        if (!d)
            return;
        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else
            d.pair();
    }

    Timer {
        id: btScanTimer
        interval: 20000
        onTriggered: {
            if (root.btAdapter)
                root.btAdapter.discovering = false;
        }
    }

    readonly property var btDevices: {
        const out = [];
        const ad = root.btAdapter;
        if (!ad)
            return out;
        const ds = ad.devices.values;
        for (let i = 0; i < ds.length; ++i) {
            const d = ds[i];
            if (!d.name && !d.deviceName)
                continue;
            if (!root.btScanning && !d.paired && !d.connected)
                continue;
            out.push(d);
        }
        out.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            return String(a.name || a.deviceName).localeCompare(String(b.name || b.deviceName));
        });
        return out;
    }

    readonly property var btConnected: {
        const ds = root.btDevices;
        for (let i = 0; i < ds.length; ++i)
            if (ds[i].connected)
                return ds[i];
        return null;
    }

    readonly property string btStatus: {
        const ad = root.btAdapter;
        if (!ad)
            return "no adapter";
        if (!ad.enabled)
            return "off";
        const d = root.btConnected;
        if (d)
            return d.name || d.deviceName;
        return ad.devices.values.length + " known";
    }

    // audio
    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => !n.isStream) }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink ? sink.audio : null
    readonly property real vol: sinkAudio ? sinkAudio.volume : 0
    readonly property bool muted: sinkAudio ? sinkAudio.muted : false

    function deviceLabel(n) {
        return n ? (n.description || n.nickname || n.name || "unknown") : "-";
    }

    readonly property var sinks: {
        const out = [];
        const ns = Pipewire.nodes.values;
        for (let i = 0; i < ns.length; ++i) {
            const n = ns[i];
            if (n.isSink && !n.isStream && n.audio)
                out.push(n);
        }
        out.sort((a, b) => root.deviceLabel(a).localeCompare(root.deviceLabel(b)));
        return out;
    }

    readonly property var sources: {
        const out = [];
        const ns = Pipewire.nodes.values;
        for (let i = 0; i < ns.length; ++i) {
            const n = ns[i];
            if (!n.isSink && !n.isStream && n.audio)
                out.push(n);
        }
        out.sort((a, b) => root.deviceLabel(a).localeCompare(root.deviceLabel(b)));
        return out;
    }

    readonly property string sinkLabel: root.deviceLabel(root.sink)
    readonly property string sourceLabel: root.deviceLabel(Pipewire.defaultAudioSource)

    function setVolume(v) {
        if (sinkAudio) {
            sinkAudio.volume = v;
            if (v > 0 && sinkAudio.muted)
                sinkAudio.muted = false;
        }
    }

    function toggleMute() {
        if (sinkAudio)
            sinkAudio.muted = !sinkAudio.muted;
    }

    function pickSink(n) {
        Pipewire.preferredDefaultAudioSink = n;
        root.expanded = "";
    }

    function pickSource(n) {
        Pipewire.preferredDefaultAudioSource = n;
        root.expanded = "";
    }

    // brightness
    property int brightness: 50
    property int pendingBrightness: -1
    Process {
        id: brightGet
        command: ["bash", "-c", "max=$(brightnessctl max 2>/dev/null || true); cur=$(brightnessctl get 2>/dev/null || true); [ -n \"$max\" ] && [ \"$max\" -gt 0 ] && echo $((cur*100/max))"]
        stdout: SplitParser {
            onRead: line => {
                const v = parseInt(line);
                if (!isNaN(v)) root.brightness = v;
            }
        }
    }
    Process {
        id: brightSet
        onRunningChanged: {
            if (!running && root.pendingBrightness >= 0) {
                const next = root.pendingBrightness;
                root.pendingBrightness = -1;
                brightSet.command = ["brightnessctl", "set", next + "%"];
                brightSet.running = true;
            }
        }
    }
    // brightness keys pressed while the panel is open
    function syncBrightness(pct) {
        if (pct >= 0 && !brightSet.running && root.pendingBrightness < 0)
            root.brightness = pct;
    }
    function setBrightness(v) {
        const pct = Math.max(1, Math.min(100, Math.round(v * 100)));
        root.brightness = pct;
        if (brightSet.running) {
            root.pendingBrightness = pct;
        } else {
            brightSet.command = ["brightnessctl", "set", pct + "%"];
            brightSet.running = true;
        }
    }

    // media
    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return null;
        for (const p of list) if (p.isPlaying) return p;
        return list[0];
    }

    function mediaCmd(action) {
        if (!root.player) return;
        if (action === "next") root.player.next();
        else if (action === "prev") root.player.previous();
        else root.player.togglePlaying();
    }

    // power
    function run(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    // card
    Rectangle {
        id: card
        width: parent.width
        height: root.cardHeight
        radius: 16
        // Hyprland's own animation is off for this layer (rules.lua), it
        // stretched the panel while it shrank. So fade in here.
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        color: C.Theme.panelBg
        border.width: 1
        border.color: C.Theme.a(C.Theme.gold, 0.35)

        gradient: Gradient {
            GradientStop { position: 0.0; color: C.Theme.a(C.Theme.bg1, 0.98) }
            GradientStop { position: 1.0; color: C.Theme.a(C.Theme.bg0, 0.96) }
        }

        // scroll position, only while there is something to scroll to
        Rectangle {
            visible: flick.interactive
            anchors.right: parent.right
            anchors.rightMargin: 6
            width: 3
            radius: 1.5
            height: Math.max(24, flick.height * flick.height / Math.max(1, flick.contentHeight))
            y: flick.y + (flick.height - height) * flick.contentY / Math.max(1, flick.contentHeight - flick.height)
            color: C.Theme.a(C.Theme.gold, 0.45)
        }

        NumberAnimation {
            id: revealAnim
            target: flick
            property: "contentY"
            duration: 160
            easing.type: Easing.OutCubic
        }

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 16
            contentWidth: width
            contentHeight: column.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            // a scrolled list that collapses must not be left past its end
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            flickableDirection: Flickable.VerticalFlick

            Column {
                id: column
                width: flick.width
                spacing: 11
                onImplicitHeightChanged: {
                    if (root.expanded === "")
                        root.collapsedHeight = implicitHeight;
                    else
                        Qt.callLater(root.revealExpanded);
                }

                // header
                Item {
                    width: parent.width
                    height: 34

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: "ΑΘΗΝΑ"
                            color: C.Theme.gold
                            font.family: C.Theme.displayFont
                            font.pixelSize: 17
                            font.weight: Font.Bold
                            font.letterSpacing: 4
                        }
                        Text {
                            text: C.Theme.name
                            color: C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 8
                        color: closeArea.containsMouse ? C.Theme.a(C.Theme.urgent, 0.22) : "transparent"
                        border.width: 1
                        border.color: C.Theme.a(C.Theme.border, 0.7)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: closeArea.containsMouse ? C.Theme.urgent : C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }
                }

                // clock & date
                Rectangle {
                    width: parent.width
                    height: clockCol.implicitHeight + 18
                    radius: 11
                    color: C.Theme.a(C.Theme.bg2, 0.45)
                    border.width: 1
                    border.color: C.Theme.a(C.Theme.border, 0.55)

                    Column {
                        id: clockCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 11
                        anchors.topMargin: 9
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 36

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    text: Qt.formatDateTime(panelClock.date, "HH:mm")
                                    color: C.Theme.fgBright
                                    font.family: C.Theme.displayFont
                                    font.pixelSize: 28
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1
                                }
                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    text: ":" + Qt.formatDateTime(panelClock.date, "ss")
                                    color: C.Theme.gold
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }

                            Column {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    anchors.right: parent.right
                                    text: "wk " + root.isoWeek
                                    color: C.Theme.gold
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    anchors.right: parent.right
                                    text: "day " + root.dayOfYear + " · " + Math.round(root.dayProgress * 100) + "%"
                                    color: C.Theme.muted
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 9
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            text: Qt.formatDateTime(panelClock.date, "dddd · d MMMM yyyy").toLowerCase()
                            color: C.Theme.a(C.Theme.fg, 0.78)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            width: parent.width
                            height: 3
                            radius: 1.5
                            color: C.Theme.a(C.Theme.border, 0.75)

                            Rectangle {
                                width: parent.width * root.dayProgress
                                height: parent.height
                                radius: 1.5
                                color: C.Theme.a(C.Theme.gold, 0.75)
                            }
                        }
                    }
                }

                // focus / pomodoro & study tracker
                Rectangle {
                    id: studyHeader
                    width: parent.width
                    height: 44
                    radius: 10
                    color: studyHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.72) : C.Theme.a(C.Theme.bg2, 0.45)
                    border.width: 1
                    border.color: C.StudyStore.running
                                  ? C.Theme.a(C.StudyStore.phase === "focus" ? C.Theme.gold : C.Theme.olive, 0.55)
                                  : C.Theme.a(C.Theme.border, 0.5)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MouseArea {
                        id: studyHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = root.expanded === "study" ? "" : "study"
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Rectangle {
                            width: 8; height: 8; radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: C.StudyStore.running
                                   ? (C.StudyStore.phase === "focus" ? C.Theme.gold : C.Theme.olive)
                                   : C.Theme.a(C.Theme.muted, 0.7)
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0

                            Row {
                                spacing: 6
                                Text {
                                    text: C.StudyStore.formatClock(C.StudyStore.secondsLeft)
                                    color: C.Theme.fgBright
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: C.StudyStore.phase === "focus"
                                          ? C.StudyStore.category
                                          : (C.StudyStore.phase === "long" ? "long break" : "break")
                                    color: C.StudyStore.phase === "focus"
                                           ? (C.StudyStore.category === "work" ? C.Theme.aegean : C.Theme.gold)
                                           : C.Theme.olive
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                }
                            }

                            Text {
                                text: "today " + C.StudyStore.formatDuration(C.StudyStore.todayTotalSec)
                                      + " / " + C.StudyStore.formatDuration(C.StudyStore.dailyGoalSec)
                                color: C.StudyStore.goalMetToday ? C.Theme.olive : C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // streak pill
                        Rectangle {
                            height: 22
                            width: streakRow.implicitWidth + 12
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: C.StudyStore.currentStreak > 0
                                   ? C.Theme.a(C.Theme.olive, 0.18)
                                   : C.Theme.a(C.Theme.bg3, 0.45)
                            border.width: 1
                            border.color: C.StudyStore.currentStreak > 0
                                          ? C.Theme.a(C.Theme.olive, 0.45)
                                          : C.Theme.a(C.Theme.border, 0.5)

                            Row {
                                id: streakRow
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf06d"
                                    color: C.StudyStore.currentStreak > 0 ? C.Theme.gold : C.Theme.muted
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 10
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: C.StudyStore.currentStreak + "d"
                                    color: C.StudyStore.currentStreak > 0 ? C.Theme.fgBright : C.Theme.muted
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        // quick start/pause button
                        Rectangle {
                            width: 26; height: 26; radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: quickPlayHover.containsMouse ? C.Theme.a(C.Theme.gold, 0.30) : C.Theme.a(C.Theme.gold, 0.16)
                            border.width: 1
                            border.color: C.Theme.a(C.Theme.gold, 0.5)

                            Text {
                                anchors.centerIn: parent
                                text: C.StudyStore.running ? "\uf04c" : "\uf04b"
                                color: C.Theme.gold
                                font.family: C.Theme.monoFont
                                font.pixelSize: 10
                            }
                            MouseArea {
                                id: quickPlayHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: C.StudyStore.toggle()
                            }
                        }
                    }
                }

                // expanded Pomodoro + stats + 7-day history
                Rectangle {
                    width: parent.width
                    height: studyBody.implicitHeight + 20
                    visible: root.expanded === "study"
                    radius: 10
                    color: C.Theme.a(C.Theme.bg2, 0.32)
                    border.width: 1
                    border.color: C.Theme.a(C.Theme.border, 0.55)

                    Column {
                        id: studyBody
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 9

                        // phase selector
                        Row {
                            width: parent.width
                            spacing: 5
                            Repeater {
                                model: [
                                    { id: "focus", label: "focus" },
                                    { id: "short", label: "short" },
                                    { id: "long",  label: "long"  }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: C.StudyStore.phase === modelData.id
                                    width: (parent.width - 10) / 3
                                    height: 24
                                    radius: 6
                                    color: active ? C.Theme.a(modelData.id === "focus" ? C.Theme.gold : C.Theme.olive, 0.22)
                                                  : C.Theme.a(C.Theme.bg3, 0.4)
                                    border.width: 1
                                    border.color: active ? C.Theme.a(modelData.id === "focus" ? C.Theme.gold : C.Theme.olive, 0.6)
                                                         : C.Theme.a(C.Theme.border, 0.4)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: active ? C.Theme.fgBright : C.Theme.muted
                                        font.family: C.Theme.uiFont
                                        font.pixelSize: 10
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: C.StudyStore.setPhase(modelData.id)
                                    }
                                }
                            }
                        }

                        // big timer readout + controls
                        Item {
                            width: parent.width
                            height: 44

                            Column {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    text: C.StudyStore.formatClock(C.StudyStore.secondsLeft)
                                    color: C.Theme.fgBright
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 24
                                    font.weight: Font.Bold
                                }
                                Text {
                                    text: "session #" + (C.StudyStore.totalSessions + (C.StudyStore.phase === "focus" ? 1 : 0))
                                    color: C.Theme.muted
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 9
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                C.PanelButton {
                                    text: C.StudyStore.running ? "pause" : "start"
                                    glyph: C.StudyStore.running ? "\uf04c" : "\uf04b"
                                    accent: true
                                    onClicked: C.StudyStore.toggle()
                                }
                                C.PanelButton {
                                    glyph: "\uf021"
                                    onClicked: C.StudyStore.reset()
                                }
                                C.PanelButton {
                                    glyph: "\uf051"
                                    onClicked: C.StudyStore.skipPhase()
                                }
                            }
                        }

                        // session progress bar
                        Rectangle {
                            width: parent.width
                            height: 4
                            radius: 2
                            color: C.Theme.a(C.Theme.border, 0.7)
                            Rectangle {
                                readonly property int dur: Math.max(1, C.StudyStore.phaseDuration(C.StudyStore.phase))
                                width: parent.width * Math.min(1, Math.max(0, (dur - C.StudyStore.secondsLeft) / dur))
                                height: parent.height
                                radius: 2
                                color: C.StudyStore.phase === "focus"
                                       ? (C.StudyStore.category === "work" ? C.Theme.aegean : C.Theme.gold)
                                       : C.Theme.olive
                            }
                        }

                        // category (study / work) + presets
                        Row {
                            width: parent.width
                            spacing: 5

                            Repeater {
                                model: [
                                    { id: "study", label: "study", col: C.Theme.gold },
                                    { id: "work",  label: "work",  col: C.Theme.aegean }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: C.StudyStore.category === modelData.id
                                    width: 58
                                    height: 22
                                    radius: 6
                                    color: active ? C.Theme.a(modelData.col, 0.22) : C.Theme.a(C.Theme.bg3, 0.35)
                                    border.width: 1
                                    border.color: active ? C.Theme.a(modelData.col, 0.65) : C.Theme.a(C.Theme.border, 0.4)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: active ? C.Theme.fgBright : C.Theme.muted
                                        font.family: C.Theme.uiFont
                                        font.pixelSize: 10
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: C.StudyStore.setCategory(modelData.id)
                                    }
                                }
                            }

                            Item { width: Math.max(0, parent.width - 273); height: 1 }

                            Repeater {
                                model: [
                                    { f: 25, s: 5,  l: 15 },
                                    { f: 45, s: 15, l: 25 },
                                    { f: 50, s: 10, l: 20 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: C.StudyStore.focusMinutes === modelData.f
                                    width: 44
                                    height: 22
                                    radius: 6
                                    color: active ? C.Theme.a(C.Theme.gold, 0.16) : "transparent"
                                    border.width: 1
                                    border.color: active ? C.Theme.a(C.Theme.gold, 0.5) : C.Theme.a(C.Theme.border, 0.4)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.f + "/" + modelData.s
                                        color: active ? C.Theme.goldHi : C.Theme.muted
                                        font.family: C.Theme.monoFont
                                        font.pixelSize: 9
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: C.StudyStore.setPreset(modelData.f, modelData.s, modelData.l)
                                    }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.5) }

                        // stats grid
                        Row {
                            width: parent.width
                            spacing: 5
                            Repeater {
                                model: [
                                    { label: "today",  val: C.StudyStore.formatDuration(C.StudyStore.todayTotalSec), col: C.StudyStore.goalMetToday ? C.Theme.olive : C.Theme.fgBright },
                                    { label: "week",   val: C.StudyStore.formatDuration(C.StudyStore.weekTotalSec),  col: C.Theme.fgBright },
                                    { label: "total",  val: C.StudyStore.formatHoursShort(C.StudyStore.allTimeSec),  col: C.Theme.gold },
                                    { label: "streak", val: C.StudyStore.currentStreak + "d (best " + C.StudyStore.bestStreak + ")", col: C.StudyStore.currentStreak > 0 ? C.Theme.olive : C.Theme.muted }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 15) / 4
                                    height: 36
                                    radius: 7
                                    color: C.Theme.a(C.Theme.bg3, 0.42)
                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.val
                                            color: modelData.col
                                            font.family: C.Theme.monoFont
                                            font.pixelSize: modelData.label === "streak" ? 9 : 10
                                            font.weight: Font.DemiBold
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.label
                                            color: C.Theme.muted
                                            font.family: C.Theme.uiFont
                                            font.pixelSize: 8
                                        }
                                    }
                                }
                            }
                        }

                        // daily goal progress + adjuster
                        Item {
                            width: parent.width
                            height: 20

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "daily goal · " + C.StudyStore.formatDuration(C.StudyStore.dailyGoalSec)
                                      + " (" + Math.round(C.StudyStore.todayProgress * 100) + "%)"
                                color: C.StudyStore.goalMetToday ? C.Theme.olive : C.Theme.a(C.Theme.fg, 0.85)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 10
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Rectangle {
                                    width: 20; height: 18; radius: 5
                                    color: C.Theme.a(C.Theme.bg3, 0.7)
                                    Text { anchors.centerIn: parent; text: "-"; color: C.Theme.fg; font.family: C.Theme.monoFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: C.StudyStore.adjustGoal(-30) }
                                }
                                Rectangle {
                                    width: 20; height: 18; radius: 5
                                    color: C.Theme.a(C.Theme.bg3, 0.7)
                                    Text { anchors.centerIn: parent; text: "+"; color: C.Theme.fg; font.family: C.Theme.monoFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: C.StudyStore.adjustGoal(30) }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: C.Theme.a(C.Theme.border, 0.7)
                            Rectangle {
                                width: parent.width * C.StudyStore.todayProgress
                                height: parent.height
                                radius: 2.5
                                color: C.StudyStore.goalMetToday ? C.Theme.olive : C.Theme.gold
                                Behavior on width { NumberAnimation { duration: 180 } }
                            }
                        }

                        // last 7 days breakdown
                        C.PanelLabel { text: "last 7 days (gold: study · blue: work)" }

                        Column {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: C.StudyStore.last7Days
                                delegate: Row {
                                    required property var modelData
                                    width: parent.width
                                    height: 14
                                    spacing: 6

                                    Text {
                                        width: 34
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: modelData.isToday ? C.Theme.goldHi : C.Theme.muted
                                        font.family: C.Theme.monoFont
                                        font.pixelSize: 9
                                        font.weight: modelData.isToday ? Font.DemiBold : Font.Normal
                                    }

                                    Item {
                                        width: parent.width - 34 - 52 - 12
                                        height: 8
                                        anchors.verticalCenter: parent.verticalCenter

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 4
                                            color: C.Theme.a(C.Theme.bg3, 0.65)
                                        }

                                        // study portion (gold)
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: parent.width * modelData.studyFrac
                                            radius: 4
                                            color: modelData.met ? C.Theme.olive : C.Theme.gold
                                        }

                                        // work portion (aegean)
                                        Rectangle {
                                            x: parent.width * modelData.studyFrac
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: parent.width * modelData.workFrac
                                            radius: 4
                                            color: C.Theme.aegean
                                        }

                                        // daily goal marker
                                        Rectangle {
                                            x: Math.min(parent.width - 1, parent.width * modelData.goalFrac)
                                            width: 1
                                            height: parent.height + 2
                                            y: -1
                                            color: C.Theme.a(C.Theme.fgBright, 0.45)
                                        }
                                    }

                                    Text {
                                        width: 52
                                        horizontalAlignment: Text.AlignRight
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: C.StudyStore.formatDuration(modelData.total)
                                        color: modelData.met ? C.Theme.olive : (modelData.total > 0 ? C.Theme.a(C.Theme.fg, 0.86) : C.Theme.muted)
                                        font.family: C.Theme.monoFont
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.6) }

                // palette (compact chips)
                C.PanelLabel { text: "palette" }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: root.themes
                        delegate: Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool isActive: modelData.id === C.Theme.id

                            width: Math.floor((parent.width - 12) / 3)
                            height: 34
                            radius: 9
                            color: chip.isActive ? C.Theme.a(C.Theme.gold, 0.16)
                                                 : (chipHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.85)
                                                                            : C.Theme.a(C.Theme.bg2, 0.45))
                            border.width: 1
                            border.color: chip.isActive ? C.Theme.a(C.Theme.gold, 0.65)
                                                        : C.Theme.a(C.Theme.border, 0.55)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "●"
                                    color: chip.modelData.colors.gold
                                    font.family: C.Theme.monoFont
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: chip.modelData.short || chip.modelData.name
                                    color: chip.isActive ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.86)
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 11
                                    font.weight: chip.isActive ? Font.DemiBold : Font.Medium
                                }
                            }

                            MouseArea {
                                id: chipHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTheme(chip.modelData.id)
                            }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.6) }

                // wi-fi
                Rectangle {
                    id: wifiHeader
                    width: parent.width
                    height: 38
                    radius: 9
                    color: wifiHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.7) : C.Theme.a(C.Theme.bg2, 0.42)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf1eb"
                            color: Networking.wifiEnabled ? C.Theme.gold : C.Theme.muted
                            font.family: C.Theme.monoFont
                            font.pixelSize: 13
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                text: "wi-fi"
                                color: C.Theme.a(C.Theme.fg, 0.9)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Text {
                                text: root.wifiStatus
                                color: C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                width: 190
                            }
                        }
                    }

                    MouseArea {
                        id: wifiHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = root.expanded === "wifi" ? "" : "wifi"
                    }

                    // power switch
                    Rectangle {
                        id: wifiSwitch
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 17; radius: 8.5
                        color: Networking.wifiEnabled ? C.Theme.a(C.Theme.gold, 0.7) : C.Theme.a(C.Theme.border, 0.9)
                        border.width: 1
                        border.color: Networking.wifiEnabled ? C.Theme.a(C.Theme.gold, 0.9) : C.Theme.a(C.Theme.border, 1)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Rectangle {
                            width: 11; height: 11; radius: 5.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: Networking.wifiEnabled ? parent.width - width - 3 : 3
                            color: Networking.wifiEnabled ? C.Theme.bg0 : C.Theme.a(C.Theme.fg, 0.7)
                            Behavior on x { NumberAnimation { duration: 120 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleWifi()
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 3
                    visible: root.expanded === "wifi"

                    Repeater {
                        model: root.wifiNetworks.slice(0, 7)
                        delegate: Rectangle {
                            id: netRow
                            required property var modelData
                            readonly property bool sec: modelData.security !== WifiSecurityType.Open

                            width: parent.width
                            height: 30
                            radius: 7
                            color: netHover.containsMouse ? C.Theme.a(C.Theme.gold, 0.12) : "transparent"

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 7

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netRow.modelData.connected ? "●" : (netRow.sec ? "" : "○")
                                    color: netRow.modelData.connected ? C.Theme.gold : C.Theme.a(C.Theme.muted, 0.9)
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 9
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netRow.modelData.name
                                    color: netRow.modelData.connected ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.88)
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 11
                                    font.weight: netRow.modelData.connected ? Font.DemiBold : Font.Normal
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: netRow.modelData.connected
                                      ? "connected"
                                      : (netRow.modelData.known ? "saved" : Math.round((netRow.modelData.signalStrength || 0) * 100) + "%")
                                color: netRow.modelData.connected ? C.Theme.gold : C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }

                            MouseArea {
                                id: netHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.wifiClick(netRow.modelData)
                            }
                        }
                    }

                    // password prompt for new secured networks
                    Row {
                        width: parent.width
                        height: root.pendingWifi !== "" ? 34 : 0
                        visible: height > 0
                        spacing: 6

                        Rectangle {
                            width: parent.width - joinBtn.width - 6
                            height: 30
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: C.Theme.a(C.Theme.bg0, 0.8)
                            border.width: 1
                            border.color: passField.activeFocus ? C.Theme.a(C.Theme.gold, 0.7) : C.Theme.a(C.Theme.border, 0.9)

                            TextInput {
                                id: passField
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: C.Theme.fg
                                selectionColor: C.Theme.a(C.Theme.gold, 0.35)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 11
                                echoMode: TextInput.Password
                                focus: root.pendingWifi !== ""
                                onTextChanged: root.wifiPass = text
                                onAccepted: root.submitWifi()
                                onVisibleChanged: if (visible) forceActiveFocus()
                            }

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                visible: passField.text.length === 0
                                text: "password for " + root.pendingWifi
                                color: C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 10
                            }
                        }

                        C.PanelButton {
                            id: joinBtn
                            text: "join"
                            accent: true
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: root.submitWifi()
                        }
                    }

                    Item {
                        width: parent.width
                        height: 16

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 90
                            elide: Text.ElideRight
                            text: root.wifiMsg
                            color: C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 9
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "rescan"
                            color: rescanHover.containsMouse ? C.Theme.gold : C.Theme.a(C.Theme.gold, 0.7)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 9
                            MouseArea {
                                id: rescanHover
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.scanWifi()
                            }
                        }
                    }
                }

                // bluetooth
                Rectangle {
                    id: btHeader
                    width: parent.width
                    height: 38
                    radius: 9
                    color: btHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.7) : C.Theme.a(C.Theme.bg2, 0.42)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf293"
                            color: root.btAdapter && root.btAdapter.enabled ? C.Theme.aegean : C.Theme.muted
                            font.family: C.Theme.monoFont
                            font.pixelSize: 13
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                text: "bluetooth"
                                color: C.Theme.a(C.Theme.fg, 0.9)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Text {
                                text: root.btStatus
                                color: C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                width: 190
                            }
                        }
                    }

                    MouseArea {
                        id: btHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = root.expanded === "bt" ? "" : "bt"
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 17; radius: 8.5
                        color: root.btAdapter && root.btAdapter.enabled
                               ? C.Theme.a(C.Theme.aegean, 0.7) : C.Theme.a(C.Theme.border, 0.9)
                        border.width: 1
                        border.color: root.btAdapter && root.btAdapter.enabled
                                      ? C.Theme.a(C.Theme.aegean, 0.9) : C.Theme.a(C.Theme.border, 1)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Rectangle {
                            width: 11; height: 11; radius: 5.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: (root.btAdapter && root.btAdapter.enabled) ? parent.width - width - 3 : 3
                            color: (root.btAdapter && root.btAdapter.enabled) ? C.Theme.bg0 : C.Theme.a(C.Theme.fg, 0.7)
                            Behavior on x { NumberAnimation { duration: 120 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleBt()
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 3
                    visible: root.expanded === "bt"

                    Repeater {
                        model: root.btDevices.slice(0, 6)
                        delegate: Rectangle {
                            id: btRow
                            required property var modelData

                            width: parent.width
                            height: 32
                            radius: 7
                            color: btRowHover.containsMouse ? C.Theme.a(C.Theme.aegean, 0.12) : "transparent"

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: btRow.modelData.icon === "audio-headset" || btRow.modelData.icon === "audio-headphones" ? "\uf025" :
                                      (btRow.modelData.icon === "input-gaming" ? "\uf11b" : "\uf293")
                                color: btRow.modelData.connected ? C.Theme.aegean : C.Theme.muted
                                font.family: C.Theme.monoFont
                                font.pixelSize: 12
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 30
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                Text {
                                    text: btRow.modelData.name || btRow.modelData.deviceName
                                    color: btRow.modelData.connected ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.88)
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 11
                                    font.weight: btRow.modelData.connected ? Font.DemiBold : Font.Normal
                                }
                                Text {
                                    text: (btRow.modelData.connected ? "connected"
                                           : (btRow.modelData.paired ? "paired" : "available"))
                                          + (btRow.modelData.batteryAvailable ? " · " + Math.round(btRow.modelData.battery * 100) + "%" : "")
                                    color: C.Theme.muted
                                    font.family: C.Theme.uiFont
                                    font.pixelSize: 9
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: btRow.modelData.connected ? "on" : (btRow.modelData.paired ? "connect" : "pair")
                                color: btRow.modelData.connected ? C.Theme.aegean : C.Theme.a(C.Theme.gold, 0.8)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }

                            MouseArea {
                                id: btRowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.btClick(btRow.modelData)
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 18
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.btScanning ? "scanning..." : "scan for devices"
                            color: scanHover.containsMouse ? C.Theme.gold : C.Theme.a(C.Theme.gold, 0.75)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 9
                            MouseArea {
                                id: scanHover
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.btScan()
                            }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.6) }

                // sound
                Item {
                    width: parent.width
                    height: 16
                    C.PanelLabel { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: "sound" }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: (root.muted ? "muted · " : "") + Math.round(root.vol * 100) + "%"
                        color: root.muted ? C.Theme.urgent : C.Theme.fg
                        font.family: C.Theme.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleMute()
                        }
                    }
                }

                // output selector
                Rectangle {
                    id: outRow
                    width: parent.width
                    height: 32
                    radius: 8
                    color: outHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.7) : C.Theme.a(C.Theme.bg2, 0.38)

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf028"
                            color: C.Theme.gold
                            font.family: C.Theme.monoFont
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 40
                            elide: Text.ElideRight
                            text: root.sinkLabel
                            color: C.Theme.a(C.Theme.fg, 0.86)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.expanded === "out" ? "⌃" : "⌄"
                            color: C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: outHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = root.expanded === "out" ? "" : "out"
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2
                    visible: root.expanded === "out"

                    Repeater {
                        model: root.sinks
                        delegate: Rectangle {
                            id: sinkRow
                            required property var modelData
                            readonly property bool current: root.sink && modelData.id === root.sink.id

                            width: parent.width
                            height: 28
                            radius: 7
                            color: sinkHover.containsMouse ? C.Theme.a(C.Theme.gold, 0.12) : "transparent"

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: sinkRow.current ? "●" : "○"
                                color: sinkRow.current ? C.Theme.gold : C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 30
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: root.deviceLabel(sinkRow.modelData)
                                color: sinkRow.current ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.86)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 10
                            }
                            MouseArea {
                                id: sinkHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pickSink(sinkRow.modelData)
                            }
                        }
                    }
                }

                C.AthenaSlider {
                    width: parent.width
                    value: root.muted ? 0 : root.vol
                    fillColor: root.muted ? C.Theme.muted : C.Theme.gold
                    onMoved: v => root.setVolume(v)
                }

                // input selector
                Rectangle {
                    id: inRow
                    width: parent.width
                    height: 32
                    radius: 8
                    color: inHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.7) : C.Theme.a(C.Theme.bg2, 0.38)

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf130"
                            color: C.Theme.olive
                            font.family: C.Theme.monoFont
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 40
                            elide: Text.ElideRight
                            text: root.sourceLabel
                            color: C.Theme.a(C.Theme.fg, 0.86)
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.expanded === "mic" ? "⌃" : "⌄"
                            color: C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: inHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = root.expanded === "mic" ? "" : "mic"
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2
                    visible: root.expanded === "mic"

                    Repeater {
                        model: root.sources
                        delegate: Rectangle {
                            id: srcRow
                            required property var modelData
                            readonly property bool current: Pipewire.defaultAudioSource
                                                          && modelData.id === Pipewire.defaultAudioSource.id

                            width: parent.width
                            height: 28
                            radius: 7
                            color: srcHover.containsMouse ? C.Theme.a(C.Theme.olive, 0.12) : "transparent"

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: srcRow.current ? "●" : "○"
                                color: srcRow.current ? C.Theme.olive : C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 30
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: root.deviceLabel(srcRow.modelData)
                                color: srcRow.current ? C.Theme.fgBright : C.Theme.a(C.Theme.fg, 0.86)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 10
                            }
                            MouseArea {
                                id: srcHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pickSource(srcRow.modelData)
                            }
                        }
                    }
                }

                // brightness
                Item {
                    width: parent.width
                    height: 16
                    C.PanelLabel { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: "brightness" }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.brightness + "%"
                        color: C.Theme.fg
                        font.family: C.Theme.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
                C.AthenaSlider {
                    width: parent.width
                    value: root.brightness / 100
                    fillColor: C.Theme.olive
                    onMoved: v => root.setBrightness(v)
                }

                // stay awake
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 9
                    color: awakeHover.containsMouse ? C.Theme.a(C.Theme.bg3, 0.7) : C.Theme.a(C.Theme.bg2, 0.42)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf0f4"
                            color: C.KeepAwake.on ? C.Theme.gold : C.Theme.muted
                            font.family: C.Theme.monoFont
                            font.pixelSize: 13
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                text: "stay awake"
                                color: C.Theme.a(C.Theme.fg, 0.9)
                                font.family: C.Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Text {
                                text: C.KeepAwake.on ? "won't sleep or lock on its own" : "off"
                                color: C.Theme.muted
                                font.family: C.Theme.uiFont
                                font.pixelSize: 9
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 17; radius: 8.5
                        color: C.KeepAwake.on ? C.Theme.a(C.Theme.gold, 0.7) : C.Theme.a(C.Theme.border, 0.9)
                        border.width: 1
                        border.color: C.KeepAwake.on ? C.Theme.a(C.Theme.gold, 0.9) : C.Theme.a(C.Theme.border, 1)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Rectangle {
                            width: 11; height: 11; radius: 5.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: C.KeepAwake.on ? parent.width - width - 3 : 3
                            color: C.KeepAwake.on ? C.Theme.bg0 : C.Theme.a(C.Theme.fg, 0.7)
                            Behavior on x { NumberAnimation { duration: 120 } }
                        }
                    }

                    MouseArea {
                        id: awakeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: C.KeepAwake.toggle()
                    }
                }

                Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.6) }

                // now playing
                Item {
                    width: parent.width
                    height: 42

                    Column {
                        anchors.left: parent.left
                        anchors.right: controls.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.player ? (root.player.trackTitle || "-") : "nothing playing"
                            color: root.player ? C.Theme.a(C.Theme.fg, 0.92) : C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.player ? (root.player.trackArtist || root.player.identity || "") : ""
                            color: C.Theme.muted
                            font.family: C.Theme.uiFont
                            font.pixelSize: 10
                        }
                    }

                    Row {
                        id: controls
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        C.PanelButton { glyph: "\uf048"; onClicked: root.mediaCmd("prev") }
                        C.PanelButton {
                            glyph: root.player && root.player.isPlaying ? "\uf04c" : "\uf04b"
                            accent: true
                            onClicked: root.mediaCmd("play")
                        }
                        C.PanelButton { glyph: "\uf051"; onClicked: root.mediaCmd("next") }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: C.Theme.a(C.Theme.border, 0.6) }

                // power
                Row {
                    width: parent.width
                    spacing: 6

                    C.PanelButton {
                        text: "lock"
                        glyph: "\uf023"
                        onClicked: { root.close(); root.run("hyprlock"); }
                    }
                    C.PanelButton {
                        text: "logout"
                        glyph: "\uf08b"
                        onClicked: { root.close(); root.run("hyprctl dispatch 'hl.dsp.exit()' || hyprctl dispatch exit"); }
                    }
                    C.PanelButton {
                        text: "restart"
                        glyph: "\uf021"
                        onClicked: { root.close(); root.run("systemctl reboot"); }
                    }
                    C.PanelButton {
                        text: "off"
                        glyph: "\uf011"
                        danger: true
                        onClicked: { root.close(); root.run("systemctl poweroff"); }
                    }
                }
            }
        }
    }
}
