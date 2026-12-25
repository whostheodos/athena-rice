pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours for the whole shell. `theme` rewrites theme.json, this watches it,
// so switching palettes doesn't need a restart.
Singleton {
    id: theme

    readonly property string stateDir: {
        const base = Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state");
        return base + "/athena";
    }
    readonly property string repo: Quickshell.env("ATHENA_REPO") || (Quickshell.env("HOME") + "/athena-rice")

    property var doc: ({})
    // filename of the palette-matched owl written by gen.py
    readonly property string owl: doc.owl || ""
    readonly property var pal: doc.colors ? doc.colors : ({})

    function col(key, fallback) {
        const v = pal[key];
        return v ? v : fallback;
    }

    readonly property string id: doc.id || "athena-night"
    readonly property string name: doc.name || "Athena Night"
    readonly property bool dark: (doc.mode || "dark") === "dark"

    // surfaces
    readonly property color bg0: col("bg0", "#0B1116")
    readonly property color bg1: col("bg1", "#111A21")
    readonly property color bg2: col("bg2", "#1A252E")
    readonly property color bg3: col("bg3", "#243441")
    readonly property color border: col("border", "#2A3A45")
    readonly property color shadow: col("shadow", "#05080B")

    // ink
    readonly property color fg: col("fg", "#EDE6D6")
    readonly property color fgBright: col("fg_bright", "#F7F1E3")
    readonly property color muted: col("muted", "#5B6E7A")

    // accents
    readonly property color gold: col("gold", "#D8B26A")
    readonly property color goldHi: col("gold_hi", "#F0D294")
    readonly property color olive: col("olive", "#A3B18A")
    readonly property color aegean: col("aegean", "#5FA8C0")
    readonly property color urgent: col("urgent", "#C9705A")
    readonly property color onAccent: col("on_accent", "#0B1116")

    // metrics
    readonly property int radius: 12
    readonly property int smallRadius: 8
    readonly property int barHeight: 36
    readonly property int barMargin: 7
    readonly property int gap: 8
    readonly property string uiFont: "Inter"
    readonly property string displayFont: "Inter Display"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    // helpers
    function a(c, alpha) {
        return Qt.rgba(c.r, c.g, c.b, alpha);
    }

    function brighten(c, amount) {
        return Qt.lighter(c, 1 + amount);
    }

    readonly property color barBg: a(bg1, dark ? 0.86 : 0.90)
    readonly property color panelBg: a(bg1, dark ? 0.94 : 0.96)
    readonly property color cardBg: a(bg2, dark ? 0.72 : 0.80)
    readonly property color hairline: a(gold, dark ? 0.30 : 0.42)

    FileView {
        path: theme.stateDir + "/theme.json"
        watchChanges: true
        preload: true
        blockLoading: true
        onFileChanged: reload()
        onLoaded: {
            try {
                theme.doc = JSON.parse(text());
            } catch (e) {
                console.warn("athena: theme.json parse failed:", e);
            }
        }
    }
}
