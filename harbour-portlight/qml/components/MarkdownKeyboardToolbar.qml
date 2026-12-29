import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: toolbar

    signal commandRequested(string command)
    signal commandStarted()
    signal interaction(string phase)

    property bool interacting: false
    property string headingCommand: "heading3"
    property string listCommand: "bullet"
    property string openGroup: ""
    property int highlightedOption: -1
    property real keyCenter: 0
    property real keyWidth: 0
    property bool expanded: false
    property real cellWidth: Math.min(Theme.itemSizeExtraSmall,
                                      (width - 2 * Theme.paddingSmall) / options.length)
    property real expandedWidth: cellWidth * options.length + 2 * Theme.paddingSmall
    property real expandedX: Math.max(Theme.paddingSmall,
        Math.min(width - expandedWidth - Theme.paddingSmall,
                 keyCenter - (defaultIndex(openGroup) + 0.5) * cellWidth - Theme.paddingSmall))
    property var headings: [
        { label: "H1", command: "heading1" }, { label: "H2", command: "heading2" },
        { label: "H3", command: "heading3" }, { label: "H4", command: "heading4" },
        { label: "H5", command: "heading5" }, { label: "H6", command: "heading6" }
    ]
    property var lists: [
        { label: "☑", command: "task" }, { label: "•", command: "bullet" },
        { label: "1.", command: "number" }
    ]
    property var options: openGroup === "heading" ? headings : lists

    height: Theme.itemSizeExtraSmall + Theme.paddingSmall
    width: parent.width
    z: 2

    function keyLabel(key) {
        if (key.group === "heading")
            return "H" + headingCommand.slice(-1)
        if (key.group === "list")
            return lists[defaultIndex("list")].label
        return key.label
    }

    function defaultIndex(group) {
        if (group === "heading")
            return Number(headingCommand.slice(-1)) - 1
        for (var i = 0; i < lists.length; ++i) {
            if (lists[i].command === listCommand)
                return i
        }
        return 0
    }

    function openOptions(group, center, width) {
        keyCenter = center
        keyWidth = width
        expanded = false
        openGroup = group
        highlightedOption = defaultIndex(group)
        expandTimer.restart()
    }

    function closeOptions() {
        expandTimer.stop()
        openGroup = ""
        expanded = false
        highlightedOption = -1
    }

    function chooseOption(index) {
        if (!openGroup || index < 0 || index >= options.length)
            return
        var command = options[index].command
        if (openGroup === "heading")
            headingCommand = command
        else
            listCommand = command
        closeOptions()
        commandRequested(command)
    }

    function trackOption(x, y) {
        if (!openGroup || !expanded)
            return
        var cellX = x - expandedX - Theme.paddingSmall
        if (cellX >= 0 && cellX < cellWidth * options.length) {
            highlightedOption = Math.floor(cellX / cellWidth)
        } else {
            highlightedOption = -1
        }
    }

    function isSelectedOption(index) {
//        console.log("isselected ix " + index + " highlighted: " + toolbar.highlightedOption)
        return toolbar.highlightedOption != -1 && toolbar.highlightedOption === index;
    }

    onVisibleChanged: {
        if (!visible)
            closeOptions()
    }

    Timer {
        id: expandTimer
        interval: 500
        onTriggered: toolbar.expanded = true
    }

    Timer {
        id: endInteraction
        interval: 0
        onTriggered: toolbar.interacting = false
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.darkSecondaryColor
//        color: "#000000" //Theme.highlightBackgroundColor
    }

    Row {
        anchors.fill: parent

        Repeater {
            id: buttonsRepeater
            model: [
                { label: "B", style: "bold", command: "bold" },
                { label: "I", style: "italic", command: "italic" },
                { label: "S", style: "strike", command: "strike" },
                { label: "H", group: "heading" },
                { label: "≡", group: "list" },
                { command: "link", icon: "image://theme/icon-m-link" }
            ]

            delegate: BackgroundItem {
                id: key
                property bool held: false
                width: parent.width / buttonsRepeater.count
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.paddingSmall
                    color: touch.pressed ? Theme.secondaryColor : Theme.darkSecondaryColor
                    opacity: touch.pressed ? 0.6 : 0.17
                }

                Label {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    visible: !modelData.icon
                    text: toolbar.keyLabel(modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    font.bold: modelData.style === "bold"
                    font.italic: modelData.style === "italic"
                    font.strikeout: modelData.style === "strike"
                    color: Theme.primaryColor
//                    styleColor:
//                    color: "#000000" //Theme.primaryColor //touch.pressed ? Theme.secondaryColor : Theme.darkSecondaryColor
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !!modelData.icon
                    source: modelData.icon || ""
                    highlighted: touch.pressed
                    color: Theme.primaryColor
//                    color:
                }

                MouseArea {
                    id: touch
                    anchors.fill: parent
                    preventStealing: true
                    onPressed: {
                        endInteraction.stop()
                        toolbar.interacting = true
                        key.held = false
                        toolbar.closeOptions()
                        toolbar.commandStarted()
                        toolbar.interaction("pressed")
                        if (modelData.group) {
                            key.held = true
                            toolbar.openOptions(modelData.group, key.x + key.width / 2, key.width)
                        }
                    }
                    onPositionChanged: {
                        if (key.held) {
                            var point = touch.mapToItem(toolbar, mouse.x, mouse.y)
                            toolbar.trackOption(point.x, point.y)
                        }
                    }
                    onReleased: {
                        toolbar.interaction("released")
                        if (key.held && toolbar.highlightedOption >= 0)
                            toolbar.chooseOption(toolbar.highlightedOption)
                        else if (key.held)
                            toolbar.closeOptions()
                        endInteraction.restart()
                    }
                    onCanceled: {
                        toolbar.interaction("canceled")
                        if (key.held)
                            toolbar.closeOptions()
                        endInteraction.restart()
                    }
                    onClicked: {
                        if (key.held)
                            return
                        var command = modelData.command
                        if (modelData.group === "heading")
                            command = toolbar.headingCommand
                        else if (modelData.group === "list")
                            command = toolbar.listCommand
                        toolbar.commandRequested(command)
                    }
                }
            }
        }
    }

    Rectangle {
        id: bubble
        // Keep the popup inside the preview's hit-test area.
        parent: toolbar.parent
        z: toolbar.z + 1
        visible: toolbar.visible && toolbar.openGroup !== ""
        width: toolbar.expanded ? toolbar.expandedWidth : toolbar.keyWidth
        height: Theme.itemSizeMedium
        x: toolbar.x + (toolbar.expanded ? toolbar.expandedX
                       : Math.max(Theme.paddingSmall, Math.min(toolbar.width - width - Theme.paddingSmall,
                                                              toolbar.keyCenter - width / 2)))
        y: toolbar.y - height + Theme.paddingSmall
        radius: Theme.paddingMedium
        color: Theme.secondaryColor
//        color: "#999999"//Theme.highlightBackgroundColor
        clip: true

        Behavior on width {
            enabled: toolbar.expanded
            NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
        }
        Behavior on x {
            enabled: toolbar.expanded
            NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
        }

        Row {
            x: toolbar.expanded ? Theme.paddingSmall
               : (bubble.width - toolbar.cellWidth) / 2
                 - toolbar.defaultIndex(toolbar.openGroup) * toolbar.cellWidth
            height: bubble.height

            Behavior on x {
                enabled: toolbar.expanded
                NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
            }

            Repeater {
                model: toolbar.openGroup ? toolbar.options : []
                delegate: Item {
                    width: toolbar.cellWidth
                    height: parent.height

                    Label {
                        anchors.centerIn: parent
                        text: modelData.label
                        visible: toolbar.expanded || isSelectedOption(index)
                        color: "#FFFFFF" //isSelectedOption(index) ? Theme.primaryColor : Theme.lightSecondaryColor
//                        color: "#999999" //index === toolbar.highlightedOption ? Theme.highlightColor : Theme.secondaryColor
                        font.bold: isSelectedOption(index)
//                        palette.
                    }
                }
            }
        }
    }
}

// Toolbar buttons background: dark secondary
// on press: secondary / light secondary
// label: primary / light primary

// droplet background: button on press
// droplet label: highlight background?
// droplet label selected: button label
