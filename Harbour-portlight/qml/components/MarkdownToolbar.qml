import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar
    property bool toolbarEnabled: true
    property string openMenu: ""
    property var listMenuItems: [
        { text: "Checkbox list", action: "task" },
        { text: "Bullet list", action: "bullet" },
        { text: "Numbered list", action: "numbered" }
    ]
    property var moreMenuItems: [
        { text: "Underline", action: "underline" },
        { text: "Heading", action: "heading" },
        { text: "Code", action: "code" },
        { text: "Code block", action: "codeblock" },
        { text: "Quote", action: "quote" },
        { text: "Image from vault", action: "vaultImage" },
        { text: "Image from device", action: "deviceImage" }
    ]
    signal action(string name)
    width: parent ? parent.width : 0
    height: Theme.itemSizeExtraSmall + Theme.paddingSmall
    opacity: toolbarEnabled ? 1 : 0
    visible: toolbarEnabled || opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
    }

    transform: Translate { y: (1 - toolbar.opacity) * Theme.paddingSmall }

    function triggerAction(name) {
        openMenu = ""
        action(name)
    }

    onToolbarEnabledChanged: {
        if (!toolbarEnabled) openMenu = ""
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.lighter(Theme.highlightDimmerColor, 1.3)
    }

    Row {
        anchors.fill: parent
        spacing: 0

        BackgroundItem {
            id: boldKey
            width: parent.width / 6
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
            onClicked: toolbar.triggerAction("bold")
        }
        BackgroundItem {
            id: italicKey
            width: parent.width / 6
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
            onClicked: toolbar.triggerAction("italic")
        }
        BackgroundItem {
            id: strikeKey
            width: parent.width / 6
            height: parent.height
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
            Rectangle {
                anchors.fill: parent
                radius: 0
                color: strikeKey.highlighted ? strikeKey.highlightedColor : Theme.rgba(Theme.primaryColor, 0.08)
            }
            Label {
                anchors.centerIn: parent
                text: "~"
                font.pixelSize: Theme.fontSizeSmall
                font.italic: true
                color: strikeKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.triggerAction("strikethrough")
        }
        BackgroundItem {
            id: linkKey
            width: parent.width / 6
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
            onClicked: toolbar.triggerAction("link")
        }
        BackgroundItem {
            id: taskKey
            width: parent.width / 6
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
            onClicked: toolbar.openMenu = toolbar.openMenu === "lists" ? "" : "lists"
        }
        BackgroundItem {
            id: moreKey
            width: parent.width / 6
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
            onClicked: toolbar.openMenu = toolbar.openMenu === "more" ? "" : "more"
        }
    }

    Rectangle {
        id: menuPanel
        z: 1
        width: toolbar.width
        height: menuRows.height
        y: -height
        visible: toolbar.openMenu !== ""
        color: Theme.rgba(Theme.overlayBackgroundColor, 1.0)

        Column {
            id: menuRows
            width: parent.width

            Repeater {
                model: toolbar.openMenu === "lists"
                       ? toolbar.listMenuItems : toolbar.moreMenuItems

                delegate: BackgroundItem {
                    width: menuRows.width
                    height: Theme.itemSizeSmall
                    highlightedColor: Theme.rgba(Theme.highlightBackgroundColor,
                                                 Theme.highlightBackgroundOpacity)

                    Label {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.horizontalPageMargin
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.text
                        color: parent.highlighted ? Theme.highlightColor : Theme.primaryColor
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    onClicked: toolbar.triggerAction(modelData.action)
                }
            }
        }
    }
}
