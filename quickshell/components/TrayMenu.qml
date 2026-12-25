import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "."

// Tray menu drawn by hand. The native one (QsMenuAnchor) can't attach to the
// bar, and when it fails it takes the mouse with it.
PopupWindow {
    id: root

    property var anchorWindow: null
    property var trayItem: null
    property real iconCenterX: 0

    function openFor(item, centerX) {
        root.trayItem = item;
        root.iconCenterX = centerX;
        root.visible = true;
    }

    function close() {
        root.visible = false;
    }

    visible: false
    color: "transparent"
    // Leave this off, Hyprland kills the shell with "Invalid size" otherwise.
    // HyprlandFocusGrab below closes the menu on an outside click.
    grabFocus: false

    anchor.window: root.anchorWindow
    anchor.rect.x: {
        const winWidth = root.anchorWindow ? root.anchorWindow.width : 1920;
        const w = root.implicitWidth;
        return Math.round(Math.max(6, Math.min(root.iconCenterX - w / 2, winWidth - w - 6)));
    }
    anchor.rect.y: Math.round(Theme.barMargin * 2 + Theme.barHeight + 2)

    implicitWidth: 200
    implicitHeight: bg.height

    // Wait a moment before grabbing, or the click that opened the menu also
    // closes it.
    property bool grabActive: false

    onVisibleChanged: {
        if (visible) {
            grabTimer.restart();
        } else {
            grabTimer.stop();
            root.grabActive = false;
            root.trayItem = null;
        }
    }

    Timer {
        id: grabTimer
        interval: 250
        onTriggered: root.grabActive = true
    }

    // Close the menu when the user clicks anywhere outside it.
    HyprlandFocusGrab {
        windows: [root]
        active: root.grabActive
        onCleared: root.close()
    }

    Rectangle {
        id: bg
        width: root.width
        height: Math.max(10, list.implicitHeight + 10)
        radius: Theme.radius
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.a(Theme.gold, 0.5)

        TrayMenuList {
            id: list
            x: 5
            y: 5
            width: bg.width - 10
            menuHandle: root.trayItem ? root.trayItem.menu : null
            onActivated: root.close()
        }
    }
}
