import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: delegateRoot

    property var chunk: ({})
    property real viewWidth: 0

    property string chunkType: chunk.type || "paragraph"
    property int headingLevel: chunk.level || 1
    property int quoteDepth: chunk.quoteDepth || 0
    property int listLevel: chunk.listLevel || 0
    property string admonitionType: chunk.admonition || ""
    property bool isCodeOrHtml: chunkType === "codeBlock" || chunkType === "htmlBlock"
    property bool isTable: chunkType === "table"
    property bool isRule: chunkType === "thematicBreak"
    property bool isListItem: chunkType === "listItem"
    property bool isTask: isListItem && !!chunk.task
    property bool isChecked: isTask && !!chunk.checked
    property int quoteBarCount: Math.max(quoteDepth, admonitionType.length > 0 ? 1 : 0)
    property real quoteIndentPx: quoteBarCount * Theme.paddingLarge
    property real listIndentPx: isListItem
                                ? Math.max(0, listLevel - 1) * Theme.paddingLarge
                                : listLevel * Theme.paddingLarge
    property real baseX: Theme.horizontalPageMargin + quoteIndentPx + listIndentPx
    property real markerWidth: isTask
                               ? Theme.itemSizeSmall
                               : (isListItem ? Math.max(Theme.fontSizeLarge, prefixLabel.implicitWidth) : 0)
    property real contentX: baseX + (isListItem ? markerWidth + Theme.paddingSmall : 0)

    signal linkActivated(string url)

    width: viewWidth
    height: delegateHeight()

    function headingPixelSize(level) {
        if (level <= 1) return Theme.fontSizeHuge
        if (level === 2) return Theme.fontSizeExtraLarge
        if (level === 3) return Theme.fontSizeLarge
        if (level === 4) return Theme.fontSizeMedium
        if (level === 5) return Theme.fontSizeSmall
        return Theme.fontSizeTiny
    }

    function chunkFontSize() {
        if (chunkType === "heading") return headingPixelSize(headingLevel)
        return Theme.fontSizeMedium
    }

    function listMarker() {
        if (!isListItem || isTask) return ""
        if (chunk.ordered) return (chunk.index || 1) + "."
        return "-"
    }

    function displayText() {
        if (isRule || isTable) return ""
        if (isCodeOrHtml) return chunk.text || ""
        var rich = chunk.richText || chunk.text || ""
        return isChecked ? ("<s>" + rich + "</s>") : rich
    }

    function delegateHeight() {
        if (isRule) return Theme.itemSizeSmall
        if (isTable) return tableColumn.implicitHeight
        if (isCodeOrHtml) return Math.max(Theme.itemSizeSmall, chunkLabel.implicitHeight + Theme.paddingSmall * 2)
        if (chunkType === "heading") return Math.max(Theme.itemSizeSmall, chunkLabel.implicitHeight)
        if (isTask) return Math.max(Theme.fontSizeLarge, chunkLabel.implicitHeight) + Theme.paddingSmall
        if (isListItem) return Math.max(Theme.fontSizeLarge, chunkLabel.implicitHeight)
        return chunkLabel.implicitHeight
    }

    Rectangle {
        visible: delegateRoot.isRule
        anchors.verticalCenter: parent.verticalCenter
        x: delegateRoot.baseX
        width: Math.max(0, parent.width - x - Theme.horizontalPageMargin)
        height: 2
        color: Theme.secondaryHighlightColor
    }

    Repeater {
        model: delegateRoot.isRule ? 0 : delegateRoot.quoteBarCount
        delegate: Rectangle {
            x: Theme.horizontalPageMargin + index * Theme.paddingLarge
            y: 0
            width: 3
            height: delegateRoot.height
            color: Theme.highlightColor
        }
    }

    Rectangle {
        visible: delegateRoot.isCodeOrHtml
        anchors.fill: chunkLabel
        anchors.margins: -Theme.paddingSmall
        color: Theme.rgba(Theme.secondaryColor, 0.12)
        radius: Theme.paddingSmall
    }

    Rectangle {
        visible: delegateRoot.isTask
        x: delegateRoot.baseX + (Theme.itemSizeSmall - width) / 2
        anchors.verticalCenter: chunkLabel.verticalCenter
        width: Theme.fontSizeLarge - 4
        height: width
        color: "transparent"
        border.color: Theme.primaryColor
        border.width: 2
        radius: 3

        Label {
            anchors.centerIn: parent
            visible: delegateRoot.isChecked
            text: "\u2713"
            color: Theme.primaryColor
            font.pixelSize: Theme.fontSizeMedium
            font.bold: true
        }
    }

    Label {
        id: prefixLabel
        visible: delegateRoot.isListItem && !delegateRoot.isTask
        x: delegateRoot.baseX
        y: 0
        text: delegateRoot.listMarker()
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.primaryColor
    }

    Label {
        id: chunkLabel
        visible: !delegateRoot.isRule && !delegateRoot.isTable
        x: delegateRoot.contentX
        y: delegateRoot.isCodeOrHtml ? Theme.paddingSmall : 0
        width: Math.max(0, parent.width - x - Theme.horizontalPageMargin)
        height: delegateRoot.isTask ? Math.max(Theme.fontSizeLarge, implicitHeight) : implicitHeight
        text: delegateRoot.displayText()
        textFormat: delegateRoot.isCodeOrHtml ? Text.PlainText : Text.RichText
        wrapMode: delegateRoot.isCodeOrHtml ? Text.WrapAnywhere : Text.Wrap
        verticalAlignment: delegateRoot.isTask ? Text.AlignVCenter : Text.AlignTop
        linkColor: Theme.highlightColor
        font.pixelSize: delegateRoot.chunkFontSize()
        font.bold: delegateRoot.chunkType === "heading"
        font.family: delegateRoot.isCodeOrHtml ? "monospace" : Theme.fontFamily
        color: delegateRoot.admonitionType.length > 0 ? Theme.highlightColor : Theme.primaryColor
        onLinkActivated: delegateRoot.linkActivated(link)
    }

    Column {
        id: tableColumn
        visible: delegateRoot.isTable
        x: delegateRoot.baseX
        width: Math.max(0, parent.width - x - Theme.horizontalPageMargin)

        Repeater {
            model: delegateRoot.isTable ? (delegateRoot.chunk.richRows || delegateRoot.chunk.rows || []) : []

            delegate: Item {
                id: tableRow
                property var cells: modelData
                property int rowIndex: index
                width: tableColumn.width
                height: Math.max(Theme.itemSizeSmall, cellRow.contentHeight)

                Row {
                    id: cellRow
                    property real contentHeight: Theme.itemSizeSmall
                    width: parent.width
                    height: parent.height

                    function updateContentHeight() {
                        var tallest = Theme.itemSizeSmall
                        for (var i = 0; i < cellRepeater.count; i++) {
                            var cell = cellRepeater.itemAt(i)
                            if (cell) tallest = Math.max(tallest, cell.implicitHeight)
                        }
                        contentHeight = tallest
                    }

                    Repeater {
                        id: cellRepeater
                        model: tableRow.cells
                        delegate: Label {
                            width: tableRow.cells.length ? cellRow.width / tableRow.cells.length : 0
                            height: implicitHeight
                            text: modelData
                            textFormat: Text.RichText
                            color: Theme.primaryColor
                            linkColor: Theme.highlightColor
                            font.bold: tableRow.rowIndex === 0
                            wrapMode: Text.Wrap
                            verticalAlignment: Text.AlignVCenter
                            onLinkActivated: delegateRoot.linkActivated(link)
                            onImplicitHeightChanged: cellRow.updateContentHeight()
                        }
                        onItemAdded: cellRow.updateContentHeight()
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.secondaryColor
                    opacity: 0.35
                }
            }
        }
    }
}
