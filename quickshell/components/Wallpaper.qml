import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

// The wallpaper, drawn by the shell. No separate wallpaper daemon.
PanelWindow {
    id: root
    property var modelData: null
    screen: modelData

    anchors { top: true; left: true; right: true; bottom: true }
    color: Theme.bg0
    aboveWindows: false
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "athena-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property string wallpaperPath: ""

    FileView {
        id: pathFile
        path: Theme.stateDir + "/wallpaper.path"
        watchChanges: true
        preload: true
        blockLoading: true
        onFileChanged: reload()
        onLoaded: {
            const p = text().trim();
            if (p.length > 0) {
                // Clear first so Image reloads even when wallpaper.path keeps the same filename.
                root.wallpaperPath = "";
                root.wallpaperPath = p;
            }
        }
    }

    Image {
        anchors.fill: parent
        source: root.wallpaperPath.length > 0 ? "file://" + root.wallpaperPath.split("/").map(encodeURIComponent).join("/") : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
    }

    // darken it a little
    Rectangle {
        anchors.fill: parent
        color: Theme.a(Theme.shadow, Theme.dark ? 0.10 : 0.04)
    }
}
