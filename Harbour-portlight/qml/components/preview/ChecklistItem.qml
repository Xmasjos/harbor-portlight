import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: checklistItem

    property string itemText
    property bool checked
    property var renderInline
    property real markerSize: Theme.fontSizeLarge
    implicitHeight: Math.max(markerSize, itemLabel.implicitHeight)
    height: implicitHeight

    signal toggled()
    signal activated()
    signal linkActivated(string url)

    Rectangle {
        x: (Theme.itemSizeSmall - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: checklistItem.markerSize - 4
        height: width
        color: "transparent"
        border.color: toggleArea.pressed ? Theme.highlightColor : Theme.primaryColor
        border.width: 2
        radius: 3

        Label {
            anchors.centerIn: parent
            visible: checklistItem.checked
            text: "✓"
            color: toggleArea.pressed ? Theme.highlightColor : Theme.primaryColor
            font.pixelSize: Theme.fontSizeMedium
            font.bold: true
        }

    }

    MouseArea {
        id: toggleArea
        width: Theme.itemSizeSmall
        height: parent.height
        onClicked: checklistItem.toggled()
    }

    Label {
        id: itemLabel
        x: Theme.itemSizeSmall + Theme.paddingSmall
        width: checklistItem.width - x
        height: checklistItem.height
        text: checklistItem.renderInline
              ? (checklistItem.checked
                 ? "<s>" + checklistItem.renderInline(checklistItem.itemText) + "</s>"
                 : checklistItem.renderInline(checklistItem.itemText))
              : ""
        textFormat: Text.RichText
        color: labelArea.pressed ? Theme.highlightColor : Theme.primaryColor
        wrapMode: Text.Wrap
        verticalAlignment: Text.AlignVCenter
        onLinkActivated: checklistItem.linkActivated(link)
    }

    MouseArea {
        id: labelArea
        anchors.fill: itemLabel
        onClicked: checklistItem.activated()
    }
}
