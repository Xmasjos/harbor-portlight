import QtQuick 2.0
import QtFeedback 5.0
import Sailfish.Silica 1.0
import Nemo.DBus 2.0

Item {
    id: toolbar

    signal commandRequested(string command)
    signal commandStarted()
    signal interaction(string phase)

    readonly property bool lightAmbience: Theme.colorScheme === Theme.DarkOnLight
    readonly property real toolbarIconSize: Theme.iconSizeMedium * 0.8
    property bool interacting: false
    property string headingCommand: "heading3"
    property string listCommand: "bullet"
    property string codeCommand: "inlineCode"
    property string attachmentCommand: "imageVault"
    property string openGroup: ""
    property bool sliding: false
    property real slideX: 0
    readonly property int highlightedOption: {
        if (!openGroup)
            return -1
        return sliding ? optionAt(slideX) : defaultIndex(openGroup)
    }
    property real keyCenter: 0
    property real keyWidth: 0
    property bool expanded: false
    property real cellWidth: Math.min(Theme.itemSizeExtraSmall,
        Math.max(0, width - 4 * Theme.paddingSmall) / options.length)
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
        { icon: "image://theme/icon-m-certificates", command: "task" },
        { icon: "image://theme/icon-m-menu", command: "bullet" },
        { label: "1.", command: "number" }
    ]
    property var codes: [
        { label: "`", command: "inlineCode" },
        { label: "<>", command: "codeBlock" }
    ]
    property var attachments: [
        { icon: "image://theme/icon-m-file-folder", command: "imageVault" },
        { icon: "image://theme/icon-m-image", command: "imageGallery" },
        { icon: "image://theme/icon-m-link", command: "imageUrl" }
    ]
    property var options: groupOptions(openGroup)

    height: Theme.itemSizeExtraSmall + Theme.paddingSmall
    width: parent.width
    z: 2

    function keyLabel(key) {
        if (key.group === "heading")
            return "H" + headingCommand.slice(-1)
        if (key.group === "list" || key.group === "code")
            return groupOptions(key.group)[defaultIndex(key.group)].label || ""
        return key.label || ""
    }

    function keyIcon(key) {
        if (key.group === "list")
            return lists[defaultIndex("list")].icon || ""
        return key.icon || ""
    }

    function groupOptions(group) {
        if (group === "heading")
            return headings
        if (group === "code")
            return codes
        if (group === "attachment")
            return attachments
        return lists
    }

    function defaultIndex(group) {
        var command = listCommand
        if (group === "heading")
            command = headingCommand
        else if (group === "code")
            command = codeCommand
        else if (group === "attachment")
            command = attachmentCommand
        var choices = groupOptions(group)
        for (var i = 0; i < choices.length; ++i) {
            if (choices[i].command === command)
                return i
        }
        return 0
    }

    function openOptions(group, center, width) {
        keyCenter = center
        keyWidth = width
        expanded = false
        openGroup = group
        expandTimer.restart()
    }

    function closeOptions() {
        expandTimer.stop()
        openGroup = ""
        expanded = false
        sliding = false
    }

    function chooseOption(index) {
        if (!openGroup || index < 0 || index >= options.length)
            return
        var command = options[index].command
        if (openGroup === "heading")
            headingCommand = command
        else if (openGroup === "list")
            listCommand = command
        else if (openGroup === "code")
            codeCommand = command
        else if (openGroup === "attachment")
            attachmentCommand = command
        closeOptions()
        commandRequested(command)
    }

    function optionAt(x) {
        // The popup and the row both move while expanding.
        var popupX = x - (bubble.x - toolbar.x)
        var cellX = popupX - optionRow.x
        if (popupX < 0 || popupX >= bubble.width || cellX < 0 || cellX >= cellWidth * options.length)
            return -1
        return Math.floor(cellX / cellWidth)
    }

    function playPressFeedback() {
        if (pressEffect.supported)
            pressEffect.play()

        // The sound-only event uses the system's Touch screen tones setting.
        pressTone.typedCall("Play", [
            { type: "s", value: "keyboard_option" },
            { type: "a{sv}", value: [] }
        ])
    }

    onVisibleChanged: {
        if (!visible)
            closeOptions()
    }

    ThemeEffect {
        id: pressEffect
        effect: ThemeEffect.PressWeak
    }

    DBusInterface {
        id: pressTone
        bus: DBus.SystemBus
        service: "com.nokia.NonGraphicFeedback1.Backend"
        path: "/com/nokia/NonGraphicFeedback1"
        iface: "com.nokia.NonGraphicFeedback1"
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
        id: backdrop
        anchors.fill: parent
        // Match the average tint measured at the light keyboard's top edge.
        color: toolbar.lightAmbience
               ? Qt.tint(Qt.lighter(Theme.highlightDimmerColor, 1.7),
                         Theme.rgba(Theme.highlightBackgroundColor, 0.19))
               : Qt.lighter(Theme.darkSecondaryColor, 1.02)
        border.color: backdrop.color
    }

    Row {
        anchors.fill: parent

        Repeater {
            id: buttonsRepeater
            model: [
                { label: "B", style: "bold", command: "bold" },
                { label: "I", style: "italic", command: "italic" },
                { label: "S", style: "strike", command: "strike" },
                { command: "quote" },
                { group: "code" },
                { label: "H", group: "heading" },
                { label: "≡", group: "list" },
                { command: "link", icon: "image://theme/icon-m-link" },
                { group: "attachment", icon: "image://theme/icon-m-attach" }
            ]

            delegate: BackgroundItem {
                id: key
                readonly property color foregroundColor: touch.pressed ? Theme.highlightColor : Theme.primaryColor
                width: parent.width / buttonsRepeater.count
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.paddingSmall
                    color: {
                        if (!touch.pressed)
                            return Theme.darkSecondaryColor
                        return toolbar.lightAmbience ? Theme.highlightBackgroundColor : Theme.secondaryColor
                    }
                    opacity: {
                        if (touch.pressed)
                            return 0.50
                        return toolbar.lightAmbience ? 0 : 0.17
                    }
                }

                Label {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    visible: !toolbar.keyIcon(modelData) && modelData.command !== "quote"
                    text: toolbar.keyLabel(modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    fontSizeMode: Text.Fit
                    font.bold: modelData.style === "bold"
                    font.italic: modelData.style === "italic"
                    font.strikeout: modelData.style === "strike"
                    color: key.foregroundColor
                }

                Icon {
                    anchors.centerIn: parent
                    width: toolbar.toolbarIconSize
                    height: width
                    fillMode: Image.PreserveAspectFit
                    visible: !!toolbar.keyIcon(modelData)
                    source: toolbar.keyIcon(modelData)
                    highlighted: touch.pressed
                    color: key.foregroundColor
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.paddingSmall / 2
                    visible: modelData.command === "quote"
                    Rectangle {
                        width: Math.max(1, Theme.paddingSmall / 3)
                        height: Theme.fontSizeMedium
                        color: key.foregroundColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        text: "❝"
                        font.pixelSize: Theme.fontSizeMedium
                        color: key.foregroundColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: touch
                    property point pressPosition
                    anchors.fill: parent
                    preventStealing: true

                    function updateSlide(x, y) {
                        if (!toolbar.expanded)
                            return

                        // Keep the remembered option on a stationary hold, even if the
                        // popup had to shift away from the key to fit on screen.
                        if (toolbar.sliding || x !== pressPosition.x || y !== pressPosition.y) {
                            var previousOption = toolbar.highlightedOption
                            toolbar.slideX = mapToItem(toolbar, x, y).x
                            toolbar.sliding = true
                            if (toolbar.highlightedOption >= 0 && toolbar.highlightedOption !== previousOption)
                                toolbar.playPressFeedback()
                        }
                    }


                    onPressed: {
                        endInteraction.stop()
                        toolbar.interacting = true
                        toolbar.playPressFeedback()
                        toolbar.closeOptions()
                        toolbar.commandStarted()
                        toolbar.interaction("pressed")
                        if (modelData.group) {
                            pressPosition = Qt.point(mouse.x, mouse.y)
                            toolbar.openOptions(modelData.group, key.x + key.width / 2, key.width)
                        }
                    }
                    onPositionChanged: {
                        if (modelData.group)
                            updateSlide(mouse.x, mouse.y)
                    }
                    onReleased: {
                        toolbar.interaction("released")
                        if (modelData.group) {
                            var insideKey = mouse.x >= 0 && mouse.x < width
                                         && mouse.y >= 0 && mouse.y < height
                            updateSlide(mouse.x, mouse.y)
                            if ((toolbar.expanded || insideKey) && toolbar.highlightedOption >= 0)
                                toolbar.chooseOption(toolbar.highlightedOption)
                            else
                                toolbar.closeOptions()
                        }
                        endInteraction.restart()
                    }
                    onCanceled: {
                        toolbar.interaction("canceled")
                        if (modelData.group)
                            toolbar.closeOptions()
                        endInteraction.restart()
                    }
                    onClicked: {
                        if (!modelData.group)
                            toolbar.commandRequested(modelData.command)
                    }
                }
            }
        }
    }

    Rectangle {
        id: bubble
        // Draw above the preview content while the key retains the pointer grab.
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
        color: Theme.colorScheme === Theme.LightOnDark
               ? Qt.darker(Theme.highlightBackgroundColor, 1.45)
               : Qt.lighter(Theme.highlightBackgroundColor, 1.45)
        clip: true

        Behavior on width {
            enabled: toolbar.expanded
            NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
        }
        Behavior on x {
            enabled: toolbar.expanded
            NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
        }

        Row {
            id: optionRow
            x: toolbar.expanded ? Theme.paddingSmall
               : (bubble.width - toolbar.cellWidth) / 2
                 - toolbar.defaultIndex(toolbar.openGroup) * toolbar.cellWidth
            height: bubble.height

            Behavior on x {
                enabled: toolbar.expanded
                NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
            }

            Repeater {
                model: toolbar.openGroup ? toolbar.options : []
                delegate: Item {
                    width: toolbar.cellWidth
                    height: parent.height

                    Label {
                        property bool active: index === toolbar.highlightedOption
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.label || ""
                        visible: !modelData.icon && (toolbar.expanded || active)
                        color: active ? Theme.primaryColor : Theme.secondaryColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLarge
                        font.bold: active
                        fontSizeMode: Text.Fit
                    }
                    Icon {
                        anchors.centerIn: parent
                        width: toolbar.toolbarIconSize
                        height: width
                        fillMode: Image.PreserveAspectFit
                        visible: !!modelData.icon && (toolbar.expanded || index === toolbar.highlightedOption)
                        source: modelData.icon || ""
                        color: index === toolbar.highlightedOption ? Theme.primaryColor : Theme.secondaryColor
                    }
                }
            }
        }
    }
}
