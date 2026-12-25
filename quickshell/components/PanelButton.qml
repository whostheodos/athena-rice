import QtQuick
import "."

Item {
    id: root

    property string text: ""
    property string glyph: ""
    property bool accent: false
    property bool danger: false
    signal clicked()

    implicitWidth: Math.max(46, content.implicitWidth + 24)
    implicitHeight: 32

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Theme.smallRadius
        color: {
            if (root.danger)
                return hover.containsMouse ? Theme.a(Theme.urgent, 0.34) : Theme.a(Theme.urgent, 0.16);
            if (root.accent)
                return hover.containsMouse ? Theme.a(Theme.gold, 0.32) : Theme.a(Theme.gold, 0.18);
            return hover.containsMouse ? Theme.a(Theme.bg3, 0.95) : Theme.a(Theme.bg2, 0.72);
        }
        border.width: 1
        border.color: root.danger ? Theme.a(Theme.urgent, 0.5)
                    : (root.accent ? Theme.a(Theme.gold, 0.55) : Theme.a(Theme.border, 0.8))
        Behavior on color { ColorAnimation { duration: 130 } }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            color: root.danger ? Theme.urgent : (root.accent ? Theme.gold : Theme.fg)
            font.family: Theme.monoFont
            font.pixelSize: 12
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            text: root.text
            color: root.danger ? Theme.urgent : (root.accent ? Theme.goldHi : Theme.a(Theme.fg, 0.9))
            font.family: Theme.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
            font.letterSpacing: 0.4
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
