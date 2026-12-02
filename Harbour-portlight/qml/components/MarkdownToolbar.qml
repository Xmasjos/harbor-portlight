import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar
    property bool toolbarEnabled: true
    property string openMenu: ""
    property var listMenuItems: [
        { text: "Checkbox list", action: "task", glyph: "☑" },
        { text: "Bullet list", action: "bullet", glyph: "•" },
        { text: "Numbered list", action: "numbered", glyph: "1." }
    ]
    property var moreMenuItems: [
        { text: "Underline", action: "underline", glyph: "U" },
        { text: "Heading", action: "heading", glyph: "H" },
        { text: "Code", action: "code", glyph: "<>" },
        { text: "Code block", action: "codeblock", glyph: "[]" },
        { text: "Quote", action: "quote", glyph: "\"" },
        { text: "Image from vault", action: "vaultImage", icon: "image://theme/icon-m-folder" },
        { text: "Image from device", action: "deviceImage", icon: "image://theme/icon-m-image" }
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
        color: Theme.highlightDimmerColor
    }

    Row {
        anchors.fill: parent
        spacing: 0

        BackgroundItem {
            id: boldKey
            width: parent.width / 6
            height: parent.height
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: boldKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: boldKey.highlighted ? 0.6 : 0.17
            }
            Label {
                anchors.centerIn: parent
                text: "B"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                color: boldKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.triggerAction("bold")
        }
        BackgroundItem {
            id: italicKey
            width: parent.width / 6
            height: parent.height
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: italicKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: italicKey.highlighted ? 0.6 : 0.17
            }
            Label {
                anchors.centerIn: parent
                text: "I"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.italic: true
                color: italicKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.triggerAction("italic")
        }
        BackgroundItem {
            id: strikeKey
            width: parent.width / 6
            height: parent.height
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: strikeKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: strikeKey.highlighted ? 0.6 : 0.17
            }
            Label {
                anchors.centerIn: parent
                text: "~"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.italic: true
                color: strikeKey.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            onClicked: toolbar.triggerAction("strikethrough")
        }
        BackgroundItem {
            id: linkKey
            width: parent.width / 6
            height: parent.height
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: linkKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: linkKey.highlighted ? 0.6 : 0.17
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
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: taskKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: taskKey.highlighted ? 0.6 : 0.17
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
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                radius: Theme.paddingSmall
                color: moreKey.highlighted
                       ? Theme.highlightBackgroundColor
                       : Theme.primaryColor
                opacity: moreKey.highlighted ? 0.6 : 0.17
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
        color: Theme.highlightDimmerColor

        Grid {
            id: menuRows
            width: parent.width
            columns: 4
            property real tileWidth: width / columns
            property real tileHeight: Theme.itemSizeSmall
            property var items: toolbar.openMenu === "lists"
                               ? toolbar.listMenuItems : toolbar.moreMenuItems
            height: Math.ceil(items.length / columns) * tileHeight

            Repeater {
                model: menuRows.items

                delegate: BackgroundItem {
                    width: menuRows.tileWidth
                    height: menuRows.tileHeight

                    Accessible.name: modelData.text

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Theme.paddingSmall
                        radius: Theme.paddingSmall
                        color: parent.highlighted
                               ? Theme.highlightBackgroundColor
                               : Theme.primaryColor
                        opacity: parent.highlighted ? 0.6 : 0.17
                    }

                    Icon {
                        anchors.centerIn: parent
                        source: modelData.icon || ""
                        width: Theme.iconSizeSmall
                        height: width
                        color: parent.highlighted ? Theme.highlightColor : Theme.primaryColor
                        visible: !!modelData.icon
                    }

                    Label {
                        anchors.centerIn: parent
                        text: modelData.glyph || ""
                        color: parent.highlighted ? Theme.highlightColor : Theme.primaryColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeMedium
                        font.bold: modelData.action === "heading"
                        font.underline: modelData.action === "underline"
                        visible: !modelData.icon
                    }

                    onClicked: toolbar.triggerAction(modelData.action)
                }
            }
        }
    }
}
