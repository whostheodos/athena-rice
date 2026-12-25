import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "../components" as C

// Volume / mic / brightness readout. Watches the real state rather than the
// keybinds, so it reacts to anything that changes it. Click-through, never
// takes focus; Hyprland's layer fade handles the in/out motion.
PanelWindow {
    id: root

    // set while another surface already shows these values (control centre)
    property bool suppressed: false

    property string kind: "volume"      // "volume" | "mic" | "brightness"
    property bool shown: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink ? sink.audio : null
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sourceAudio: source ? source.audio : null

    readonly property int volume: sinkAudio ? Math.round(sinkAudio.volume * 100) : -1
    readonly property bool volumeMuted: sinkAudio ? sinkAudio.muted : false
    readonly property bool micMuted: sourceAudio ? sourceAudio.muted : false

    readonly property bool off: kind === "volume" ? volumeMuted : (kind === "mic" ? micMuted : false)
    readonly property int level: kind === "brightness" ? Math.max(0, brightness)
                               : kind === "mic" ? (sourceAudio ? Math.round(sourceAudio.volume * 100) : 0)
                               : Math.max(0, volume)

    PwObjectTracker { objects: [root.sink, root.source].filter(n => n) }

    function flash(what) {
        if (settle.running || root.suppressed)
            return;
        root.kind = what;
        root.shown = true;
        hideTimer.restart();
    }

    onSuppressedChanged: if (suppressed) shown = false

    // Startup and default-device switches deliver a burst of "changes" that
    // nobody asked for; stay quiet until the values have landed.
    Timer { id: settle; interval: 700; running: true }
    onSinkChanged: settle.restart()
    onSourceChanged: settle.restart()

    onVolumeChanged: flash("volume")
    onVolumeMutedChanged: flash("volume")
    onMicMutedChanged: flash("mic")

    Timer {
        id: hideTimer
        interval: 1300
        onTriggered: root.shown = false
    }

    // backlight
    property string backlight: ""
    property int maxBrightness: 0
    property int brightness: -1

    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -r \"$d/brightness\" ] && echo \"$d $(cat \"$d/max_brightness\")\" && break; done"]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(" ");
                root.maxBrightness = parseInt(parts[1]) || 0;
                root.backlight = parts[0];
            }
        }
    }

    FileView {
        path: root.backlight ? root.backlight + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const raw = parseInt(text());
            if (isNaN(raw) || root.maxBrightness <= 0)
                return;
            const pct = Math.round(raw * 100 / root.maxBrightness);
            const first = root.brightness < 0;
            if (pct === root.brightness)
                return;
            root.brightness = pct;
            if (!first)
                root.flash("brightness");
        }
    }

    // surface
    screen: {
        const m = Hyprland.focusedMonitor;
        const ss = Quickshell.screens;
        for (let i = 0; i < ss.length; ++i)
            if (m && ss[i].name === m.name)
                return ss[i];
        return ss.length ? ss[0] : null;
    }

    visible: root.shown
    color: "transparent"
    anchors { bottom: true }
    margins { bottom: 56 }
    implicitWidth: 260
    implicitHeight: 48
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    WlrLayershell.namespace: "athena-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: C.Theme.panelBg
        border.width: 1.6
        border.color: C.Theme.a(C.Theme.gold, 0.4)

        Text {
            id: glyph
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            horizontalAlignment: Text.AlignHCenter
            text: root.kind === "brightness" ? "\uf185"
                : root.kind === "mic" ? (root.off ? "\uf131" : "\uf130")
                : root.off ? "\uf026"
                : (root.level < 50 ? "\uf027" : "\uf028")
            color: root.off ? C.Theme.urgent : C.Theme.gold
            font.family: C.Theme.monoFont
            font.pixelSize: 15
        }

        Rectangle {
            anchors.left: glyph.right
            anchors.leftMargin: 12
            anchors.right: label.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 4
            radius: 2
            color: C.Theme.a(C.Theme.border, 0.9)

            Rectangle {
                width: parent.width * Math.min(1, root.level / 100)
                height: parent.height
                radius: 2
                color: root.off ? C.Theme.a(C.Theme.muted, 0.6) : C.Theme.gold
            }
        }

        Text {
            id: label
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            horizontalAlignment: Text.AlignRight
            text: root.off ? "mute" : root.level + "%"
            color: root.off ? C.Theme.urgent : C.Theme.fgBright
            font.family: C.Theme.uiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
