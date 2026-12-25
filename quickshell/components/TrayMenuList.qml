import QtQuick
import Quickshell
import "."

// Renders one level of a DBusMenu tree. Nested menus load another
// TrayMenuList through a Loader, so the recursion stays lazy.
Column {
    id: root

    property var menuHandle: null
    property int level: 0

    // Emitted when a leaf entry has been triggered, so the containing
    // popup can close itself.
    signal activated()

    width: 200
    spacing: 0

    QsMenuOpener {
        id: opener
        menu: root.menuHandle
    }

    Repeater {
        model: opener.children

        delegate: Column {
            id: entry
            required property var modelData

            readonly property bool separator: modelData ? modelData.isSeparator : false
            readonly property bool usable: modelData ? modelData.enabled : false
            readonly property bool hasChildren: modelData ? modelData.hasChildren : false
            readonly property int kind: modelData ? modelData.buttonType : 0
            readonly property bool checked: modelData ? modelData.checkState === Qt.Checked : false

            property bool expanded: false

            width: root.width
            spacing: 0

            // separator
            Item {
                width: entry.width
                height: entry.separator ? 9 : 0
                visible: entry.separator

                Rectangle {
                    x: 8
                    width: parent.width - 16
                    height: 1
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.a(Theme.border, 0.9)
                }
            }

            // one menu row
            Rectangle {
                id: row
                width: entry.width
                height: entry.separator ? 0 : (entry.hasChildren ? 28 : 26)
                visible: !entry.separator
                radius: 4
                color: rowMouse.containsMouse && entry.usable ? Theme.a(Theme.gold, 0.14) : "transparent"
                Behavior on color { ColorAnimation { duration: 90 } }

                Row {
                    id: content
                    anchors.left: parent.left
                    anchors.leftMargin: 8 + root.level * 12
                    anchors.right: entry.hasChildren ? chevron.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    // checkbox / radio indicator
                    Item {
                        width: 12; height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: entry.kind !== QsMenuButtonType.None

                        Text {
                            anchors.centerIn: parent
                            visible: entry.checked
                            text: entry.kind === QsMenuButtonType.RadioButton ? "●" : "✓"
                            color: Theme.gold
                            font.family: Theme.uiFont
                            font.pixelSize: entry.kind === QsMenuButtonType.RadioButton ? 7 : 10
                            font.weight: Font.Bold
                        }
                    }

                    Image {
                        width: 14; height: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: source.toString().length > 0
                        source: entry.modelData && entry.modelData.icon ? entry.modelData.icon : ""
                        sourceSize.width: 14
                        sourceSize.height: 14
                        smooth: true
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(40, content.width
                            - (entry.kind !== QsMenuButtonType.None ? 19 : 0)
                            - (entry.modelData && entry.modelData.icon ? 21 : 0))
                        text: entry.modelData ? entry.modelData.text : ""
                        color: entry.usable ? Theme.fg : Theme.a(Theme.fg, 0.38)
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    id: chevron
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.hasChildren
                    text: entry.expanded ? "⌄" : "›"
                    color: Theme.a(Theme.fg, 0.55)
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: entry.usable && !entry.separator
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        if (entry.hasChildren) {
                            entry.expanded = !entry.expanded;
                            return;
                        }
                        if (entry.modelData)
                            entry.modelData.triggered();
                        root.activated();
                    }
                }
            }

            // nested menu
            Loader {
                id: submenu
                width: entry.width
                active: entry.expanded && entry.hasChildren
                visible: active
                source: "TrayMenuList.qml"

                onLoaded: {
                    item.menuHandle = entry.modelData;
                    item.level = root.level + 1;
                    item.activated.connect(root.activated);
                }
            }
        }
    }
}
