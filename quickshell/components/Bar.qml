import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Io
import "."

PanelWindow {
    id: bar
    property var modelData: null
    signal toggleControl(string side, string section)
    screen: modelData

    anchors { top: true; left: true; right: true }
    margins { top: 0; left: Theme.barMargin; right: Theme.barMargin }
    implicitHeight: Theme.barHeight + Theme.barMargin * 2
    color: "transparent"
    exclusiveZone: Theme.barHeight + Theme.barMargin * 2
    aboveWindows: true

    WlrLayershell.namespace: "athena-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    IdleInhibitor {
        window: bar
        enabled: KeepAwake.on
    }

    // volume (the tracker is needed or the values stay empty)
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink ? sink.audio : null
    readonly property int volume: sinkAudio ? Math.round(sinkAudio.volume * 100) : 0
    readonly property bool muted: sinkAudio ? sinkAudio.muted : false

    function nudgeVolume(delta) {
        if (sinkAudio)
            sinkAudio.volume = Math.max(0, Math.min(1, sinkAudio.volume + delta));
    }

    readonly property var battery: UPower.displayDevice
    readonly property int batteryPct: {
        if (!battery || !battery.ready)
            return -1;
        const p = battery.percentage;
        // Quickshell reports 0..1 on some systems and 0..100 on others
        return Math.round(p <= 1 ? p * 100 : p);
    }
    readonly property bool charging: battery && battery.ready
        && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged)

    // memory
    property int memPct: 0
    Process {
        id: memProc
        command: ["sh", "-c", "awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{if(t>0)printf \"%d\\n\",(t-a)*100/t}' /proc/meminfo"]
        stdout: SplitParser {
            onRead: line => {
                const v = parseInt(line);
                if (!isNaN(v)) bar.memPct = v;
            }
        }
    }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: memProc.running = true
    }

    // clock
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // workspace helpers
    function greekNumeral(n) {
        const g = ["α", "β", "γ", "δ", "ε", "ϝ", "ζ", "η", "θ", "ι"];
        return n >= 1 && n <= g.length ? g[n - 1] : String(n);
    }

    function focusWorkspace(id) {
        if (Hyprland.usingLua) {
            Hyprland.dispatch(
                "(function() "
                + "local m = hl.get_monitor_at_cursor() or hl.get_active_monitor(); "
                + "local s = m and hl.get_active_special_workspace(m); "
                + "if s then hl.dispatch(hl.dsp.workspace.toggle_special((s.name or s.addressable_name or 'scratch'):gsub('^special:', ''))) end; "
                + "return hl.dsp.focus({ workspace = " + id + " }) "
                + "end)()"
            );
            return;
        }
        const top = Hyprland.activeToplevel;
        if (top && top.workspace && top.workspace.name && top.workspace.name.startsWith("special:")) {
            Hyprland.dispatch("togglespecialworkspace " + top.workspace.name.slice("special:".length));
        }
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (const w of list) {
            if (w.id === id) {
                w.activate();
                return;
            }
        }
        Hyprland.dispatch("workspace " + id);
    }

    function occupied(id) {
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (const w of list) {
            if (w.id !== id)
                continue;
            const tops = w.toplevels ? w.toplevels.values : [];
            if (tops.length > 0)
                return true;
        }
        return false;
    }

    readonly property var activeWindow: {
        const top = Hyprland.activeToplevel;
        if (!top || !top.title || top.title.length === 0)
            return null;
        const ws = top.workspace;
        const mon = bar.screen ? Hyprland.monitorFor(bar.screen) : null;
        const curWs = (mon && mon.activeWorkspace) ? mon.activeWorkspace : Hyprland.focusedWorkspace;
        if (!ws || !curWs)
            return null;
        if (ws.id === curWs.id)
            return top;
        if (ws.active && ws.name && ws.name.startsWith("special:")
                && (!mon || !top.monitor || top.monitor.id === mon.id))
            return top;
        return null;
    }

    function openControl(side, section) {
        bar.toggleControl(side || "right", section || "");
    }

    function cycleTheme() {
        Quickshell.execDetached([Theme.repo + "/scripts/theme.sh", "cycle"]);
    }

    // Clicking a tray icon does nothing in Spotify and Vesktop. So focus the
    // app's window if it has one, otherwise open the icon's menu.
    function focusClient(address) {
        let a = String(address || "");
        if (!a.startsWith("0x"))
            a = "0x" + a;
        Quickshell.execDetached(["hyprctl", "dispatch",
            "hl.dsp.focus({ window = \"address:" + a + "\" })"]);
    }

    function openTrayMenu(item, x) {
        trayMenu.openFor(item, x);
    }

    function trayLeftClick(item, centerX) {
        if (!item.hasMenu) {
            item.activate();
            return;
        }
        if (trayClients.running)
            return;
        trayClients.pending = { item: item, x: centerX };
        trayClients.running = true;
    }

    Process {
        id: trayClients
        command: ["hyprctl", "-j", "clients"]
        property var pending: null

        stdout: StdioCollector {
            onStreamFinished: {
                const req = trayClients.pending;
                if (!req)
                    return;
                trayClients.pending = null;

                let clients = [];
                try {
                    clients = JSON.parse(text);
                } catch (e) {
                    clients = [];
                }

                const blob = ((req.item.id || "") + " " + (req.item.title || "")
                    + " " + (req.item.tooltipTitle || "")).toLowerCase();
                let found = null;
                for (let i = 0; i < clients.length; ++i) {
                    const cls = String(clients[i].class || "").toLowerCase();
                    if (cls.length >= 3 && blob.indexOf(cls) !== -1) {
                        found = clients[i];
                        break;
                    }
                }

                if (found)
                    bar.focusClient(found.address);
                else
                    bar.openTrayMenu(req.item, req.x);
            }
        }
    }

    // one menu shared by all tray icons
    TrayMenu {
        id: trayMenu
        anchorWindow: bar
    }

    // body
    Rectangle {
        id: body
        anchors.fill: parent
        anchors.topMargin: Theme.barMargin
        anchors.bottomMargin: Theme.barMargin

        radius: Theme.radius
        color: Theme.barBg
        border.width: 1
        border.color: Theme.a(Theme.border, 0.85)

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.a(Theme.bg1, 0.96) }
            GradientStop { position: 0.45; color: Theme.a(Theme.bg1, 0.84) }
            GradientStop { position: 1.0; color: Theme.a(Theme.bg0, 0.92) }
        }

        // thin light line on top
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            anchors.leftMargin: Theme.radius
            anchors.rightMargin: Theme.radius
            height: 1
            color: Theme.a(Theme.goldHi, 0.18)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            // identity (no chrome, just the owl)
            Item {
                id: identity
                readonly property real owlDx: 1.5
                readonly property real owlDy: 1
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 20; implicitHeight: 22

                Image {
                    id: owlMark
                    anchors.centerIn: parent
                    // the owl sits a bit high and left in its own box
                    anchors.horizontalCenterOffset: identity.owlDx
                    anchors.verticalCenterOffset: identity.owlDy
                    width: 20; height: 20
                    // draw it at real pixel size, downscaling made it blurry
                    sourceSize.height: Math.round(height * Screen.devicePixelRatio)
                    source: Theme.owl ? "file://" + Theme.stateDir + "/" + Theme.owl : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: owlMark.status !== Image.Ready
                    text: "Α"
                    color: Theme.gold
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: activeMark
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.openControl("left")
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 1; implicitHeight: 16
                color: Theme.hairline
            }

            // workspaces
            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Repeater {
                    model: 10
                    delegate: Rectangle {
                        id: pill
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property var mon: bar.screen ? Hyprland.monitorFor(bar.screen) : null
                        readonly property var activeWs: (mon && mon.activeWorkspace) ? mon.activeWorkspace : Hyprland.focusedWorkspace
                        readonly property bool isActive: activeWs && activeWs.id === wsId
                        readonly property bool isOccupied: bar.occupied(wsId)

                        width: 24
                        height: 22
                        radius: 7
                        color: isActive
                            ? Theme.gold
                            : (isOccupied ? Theme.a(Theme.bg3, 0.85)
                                          : (hover.containsMouse ? Theme.a(Theme.gold, 0.14)
                                                                 : "transparent"))
                        border.width: isOccupied && !isActive ? 1 : 0
                        border.color: Theme.a(Theme.gold, 0.28)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        Text {
                            anchors.centerIn: parent
                            text: bar.greekNumeral(pill.wsId)
                            color: pill.isActive ? Theme.onAccent
                                 : (pill.isOccupied ? Theme.gold : Theme.muted)
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: pill.isActive ? Font.Bold : Font.Medium
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bar.focusWorkspace(pill.wsId)
                        }
                    }
                }
            }

            // centre: focused window
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignVCenter
                Layout.minimumWidth: 80

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: bar.activeWindow
                        ? bar.activeWindow.title
                        : "ΑΘΗΝΑ · " + Theme.name
                    color: bar.activeWindow ? Theme.a(Theme.fg, 0.92) : Theme.muted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            // right cluster
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 12

                // memory
                Text {
                    text: "ram " + bar.memPct + "%"
                    color: bar.memPct > 85 ? Theme.urgent : Theme.muted
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    font.letterSpacing: 0.3
                }

                // volume
                Item {
                    implicitWidth: volumeRow.implicitWidth
                    implicitHeight: 20

                    Row {
                        id: volumeRow
                        anchors.centerIn: parent
                        spacing: 5
                        Rectangle {
                            width: 3; height: 13; radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.a(Theme.gold, 0.28)
                            Rectangle {
                                width: 3; radius: 1.5
                                height: parent.height * (bar.muted ? 0.0 : Math.min(1, Math.max(0, bar.volume / 100)))
                                anchors.bottom: parent.bottom
                                color: Theme.gold
                                Behavior on height { NumberAnimation { duration: 140 } }
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: bar.muted ? "mute" : bar.volume + "%"
                            color: bar.muted ? Theme.urgent : Theme.a(Theme.fg, 0.86)
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button !== Qt.MiddleButton)
                                bar.openControl("right");
                            else if (bar.sinkAudio)
                                bar.sinkAudio.muted = !bar.sinkAudio.muted;
                        }
                        // touchpads send many small deltas, so scale by distance
                        onWheel: wheel => bar.nudgeVolume(wheel.angleDelta.y / 120 * 0.05)
                    }
                }

                // battery
                Row {
                    spacing: 5
                    visible: bar.batteryPct >= 0
                    Rectangle {
                        width: 18; height: 9; radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.a(Theme.fg, 0.45)
                        Rectangle {
                            x: 1.5; y: 1.5
                            width: 15 * Math.min(1, Math.max(0, bar.batteryPct / 100))
                            height: 6
                            radius: 1.5
                            color: bar.batteryPct < 15 ? Theme.urgent
                                 : (bar.charging ? Theme.olive : Theme.gold)
                            Behavior on width { NumberAnimation { duration: 200 } }
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.right
                            anchors.leftMargin: 1
                            width: 2; height: 4; radius: 1
                            color: Theme.a(Theme.fg, 0.45)
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.batteryPct + "%"
                        color: bar.batteryPct < 15 ? Theme.urgent : Theme.a(Theme.fg, 0.86)
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                // tray
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Repeater {
                        model: SystemTray.items
                        delegate: Item {
                            id: trayItem
                            required property var modelData
                            readonly property string label: modelData.tooltipTitle || modelData.title || modelData.id || ""

                            // bigger than the icon so it is easy to click
                            width: 24; height: 24
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                anchors.fill: parent
                                radius: 6
                                color: trayMouse.containsMouse ? Theme.a(Theme.gold, 0.16) : "transparent"
                                Behavior on color { ColorAnimation { duration: 110 } }
                            }

                            Image {
                                id: trayIcon
                                anchors.centerIn: parent
                                width: 17; height: 17
                                source: trayItem.modelData.icon
                                sourceSize.width: 17
                                sourceSize.height: 17
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                asynchronous: true
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 17; height: 17; radius: 4
                                visible: trayIcon.status !== Image.Ready
                                color: Theme.a(Theme.bg3, 0.9)
                                border.width: 1
                                border.color: Theme.a(Theme.gold, 0.45)
                                Text {
                                    anchors.centerIn: parent
                                    text: (trayItem.label.length > 0 ? trayItem.label.charAt(0) : "?").toUpperCase()
                                    color: Theme.gold
                                    font.family: Theme.uiFont
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                id: trayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const item = trayItem.modelData;
                                    const p = () => trayItem.mapToItem(null, trayItem.width / 2, 0).x;
                                    if (mouse.button === Qt.MiddleButton) {
                                        item.secondaryActivate();
                                        return;
                                    }
                                    if (mouse.button === Qt.RightButton || item.onlyMenu) {
                                        if (item.hasMenu) {
                                            bar.openTrayMenu(item, p());
                                        } else {
                                            item.secondaryActivate();
                                        }
                                        return;
                                    }
                                    bar.trayLeftClick(item, p());
                                }
                                onWheel: wheel => {
                                    const item = trayItem.modelData;
                                    if (!item)
                                        return;
                                    const dy = wheel.angleDelta.y;
                                    if (dy !== 0)
                                        item.scroll(dy > 0 ? 1 : -1, false);
                                }
                            }
                        }
                    }
                }

                // stay-awake marker (only while on; click turns it off)
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    visible: KeepAwake.on
                    text: "\uf0f4"
                    color: Theme.gold
                    font.family: Theme.monoFont
                    font.pixelSize: 13

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: KeepAwake.toggle()
                    }
                }

                // active pomodoro pill (visible when running or paused mid-session)
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    visible: StudyStore.isActiveOrPaused
                    implicitWidth: pomoRow.implicitWidth + 12
                    implicitHeight: 20
                    radius: 6
                    color: Theme.a(StudyStore.phase === "focus"
                                   ? (StudyStore.category === "work" ? Theme.aegean : Theme.gold)
                                   : Theme.olive, 0.16)
                    border.width: 1
                    border.color: Theme.a(StudyStore.phase === "focus"
                                          ? (StudyStore.category === "work" ? Theme.aegean : Theme.gold)
                                          : Theme.olive, 0.5)

                    Row {
                        id: pomoRow
                        anchors.centerIn: parent
                        spacing: 5
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: StudyStore.running
                                   ? (StudyStore.phase === "focus"
                                      ? (StudyStore.category === "work" ? Theme.aegean : Theme.gold)
                                      : Theme.olive)
                                   : Theme.muted
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: StudyStore.formatClock(StudyStore.secondsLeft)
                            color: Theme.fgBright
                            font.family: Theme.monoFont
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.openControl("right", "study")
                    }
                }

                // clock (date + time, clickable to open control centre)
                Text {
                    text: Qt.formatDateTime(clock.date, "ddd d MMM · HH:mm").toLowerCase()
                    color: Theme.fgBright
                    font.family: Theme.displayFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.4

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.openControl("right")
                    }
                }

                // theme dot
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 8; implicitHeight: 8; radius: 4
                    color: Theme.gold
                    border.width: 1
                    border.color: Theme.a(Theme.goldHi, 0.7)
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -5
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.cycleTheme()
                    }
                }
            }
        }
    }
}
