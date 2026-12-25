import QtQuick
import "."

// Slider for volume and brightness.
Item {
    id: root

    property real value: 0          // 0..1
    property color fillColor: Theme.gold
    signal moved(real v)

    implicitHeight: 22

    function clamp(v) { return Math.max(0, Math.min(1, v)); }
    readonly property real clampedValue: clamp(value)

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 3
        radius: 1.5
        color: Theme.a(Theme.border, 0.9)
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.clampedValue * root.width
        height: 3
        radius: 1.5
        color: root.fillColor
        Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: 90 } }
    }

    Rectangle {
        id: knob
        x: root.clampedValue * (root.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: drag.pressed ? 15 : 12
        height: width
        radius: width / 2
        color: Theme.fgBright
        border.width: 2
        border.color: root.fillColor
        Behavior on width { NumberAnimation { duration: 100 } }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: -6
        anchors.bottomMargin: -6
        enabled: root.enabled
        preventStealing: true
        onPressed: (m) => root.moved(root.clamp(m.x / root.width))
        onPositionChanged: (m) => { if (pressed) root.moved(root.clamp(m.x / root.width)); }
    }
}
