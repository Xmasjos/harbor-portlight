import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar

    signal commandRequested(string command)
    signal interaction(string phase)

    height: Theme.itemSizeExtraSmall + Theme.paddingSmall
    width: parent.width

    Rectangle {
        anchors.fill: parent
        color: Theme.highlightDimmerColor
    }

    Row {
        anchors.fill: parent
        spacing: 0

        Repeater {
            id: buttonsRepeater
            model: [
                { label: "B", bold: true, command: "bold" },
                { label: "H3", command: "heading" },
                { label: "• ≡", command: "bullet" },
                { label: "1. ≡", command: "number" }
            ]

            delegate: BackgroundItem {
                id: key
                width: parent.width / 4 //buttonsRepeater.model.count
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.paddingSmall
                    radius: Theme.paddingSmall
                    color: touch.pressed ? Theme.highlightBackgroundColor : Theme.primaryColor
                    opacity: touch.pressed ? 0.6 : 0.17
                }

                Label {
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    font.bold: modelData.bold
                    color: touch.pressed ? Theme.highlightColor : Theme.primaryColor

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
