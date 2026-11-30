import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar
    property bool toolbarEnabled: true
    signal action(string name)
    width: parent ? parent.width : 0
    height: Theme.itemSizeExtraSmall + Theme.paddingSmall
    opacity: toolbarEnabled ? 1 : 0
    visible: toolbarEnabled || opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
    }

    transform: Translate { y: (1 - toolbar.opacity) * Theme.paddingSmall }

    Rectangle {
        anchors.fill: parent
        color: Qt.lighter(Theme.highlightDimmerColor, 1.3)
    }

    Row {
        anchors.fill: parent
        spacing: 0

        BackgroundItem {
            id: boldKey
            width: parent.width / 5
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: boldKey.highlighted ? boldKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Label {
                anchors.centerIn: parent
                text: "B"
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: boldKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.action("bold")
        }
        BackgroundItem {
            id: italicKey
            width: parent.width / 5
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: italicKey.highlighted ? italicKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Label {
                anchors.centerIn: parent
                text: "I"
                font.pixelSize: Theme.fontSizeSmall
                font.italic: true
                color: italicKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.action("italic")
        }
        BackgroundItem {
            id: linkKey
            width: parent.width / 5
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: linkKey.highlighted ? linkKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Icon {
                anchors.centerIn: parent
                source: "image://theme/icon-m-link"
                width: Theme.iconSizeExtraSmall
                height: width
                color: linkKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.action("link")
        }
        BackgroundItem {
            id: taskKey
            width: parent.width / 5
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: taskKey.highlighted ? taskKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Icon {
                anchors.centerIn: parent
                source: "image://theme/icon-s-accept"
                width: Theme.iconSizeExtraSmall
                height: width
                color: taskKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.action("task")
        }
        BackgroundItem {
            id: moreKey
            width: parent.width / 5
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: moreKey.highlighted ? moreKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Icon {
                anchors.centerIn: parent
                source: "image://theme/icon-m-menu"
                width: Theme.iconSizeExtraSmall
                height: width
                color: moreKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: moreMenu.open(moreKey)
        }
    }

    ContextMenu {
        id: moreMenu
        MenuItem { text: "Underline"; onClicked: toolbar.action("underline") }
        MenuItem { text: "Heading"; onClicked: toolbar.action("heading") }
        MenuItem { text: "Code"; onClicked: toolbar.action("code") }
        MenuItem { text: "Code block"; onClicked: toolbar.action("codeblock") }
        MenuItem { text: "Quote"; onClicked: toolbar.action("quote") }
        MenuItem { text: "Bullet list"; onClicked: toolbar.action("bullet") }
        MenuItem { text: "Numbered list"; onClicked: toolbar.action("numbered") }
    }
}
