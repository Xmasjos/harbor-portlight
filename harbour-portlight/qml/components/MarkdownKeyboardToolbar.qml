import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar

    signal commandRequested(string command)
    signal interaction(string phase)

    property bool darkKeys: Theme.colorScheme === Theme.LightOnDark
    property color keyColor: darkKeys ? "#484848" : "#f4f4f4"
    property color keyTextColor: darkKeys ? "#eeeeee" : "#222222"

    height: Theme.itemSizeSmall + 2 * Theme.paddingSmall

    Rectangle {
        anchors.fill: parent
        color: toolbar.darkKeys ? "#292929" : "#dddddd"
    }

    Row {
        anchors.fill: parent
        anchors.margins: Theme.paddingSmall
        spacing: Theme.paddingSmall

        Repeater {
            model: [
                { label: "B", command: "bold" },
                { label: "H3", command: "heading" },
                { label: "• ≡", command: "bullet" },
                { label: "1. ≡", command: "number" }
            ]

            delegate: Item {
                id: key
                width: (toolbar.width - 5 * Theme.paddingSmall) / 4
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: toolbar.darkKeys ? "#151515" : "#aaaaaa"
                }

                Rectangle {
                    width: parent.width
                    height: parent.height - 2
                    radius: 4
                    color: touch.pressed ? Theme.highlightColor : toolbar.keyColor

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: touch.pressed ? Theme.primaryColor : toolbar.keyTextColor
                        font.pixelSize: Theme.fontSizeMedium
                        font.bold: modelData.command === "bold"
                    }
                }

                MouseArea {
                    id: touch
                    anchors.fill: parent
                    onPressed: toolbar.interaction("pressed " + modelData.command)
                    onReleased: toolbar.interaction("released " + modelData.command)
                    onCanceled: toolbar.interaction("canceled " + modelData.command)
                    onClicked: toolbar.commandRequested(modelData.command)
                }
            }
        }
    }
}
