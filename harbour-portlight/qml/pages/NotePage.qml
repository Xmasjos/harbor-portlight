import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All

    property string notePath: ""
    property string noteContent: ""
    property string savedContent: noteContent
    property string baselineContent: noteContent
    property bool noteLoading: false
    property var applicationWindow
    property Component vaultBrowserPageComponent
    property bool quickCapture: false
    property string parseError: ""

    MarkdownParser {
        id: markdownParser
    }

    function noteFolder(path) {
        var slash = path.lastIndexOf("/")
        return slash < 0 ? "" : path.substring(0, slash)
    }

    function noteTitle(path) {
        var slash = path.lastIndexOf("/")
        var fileName = slash < 0 ? path : path.substring(slash + 1)
        var title = fileName.replace(/\.md$/i, "")
        return title.length ? title : "Note"
    }

    function chunkFontSize(type, level) {
        if (type === "heading") {
            if (level <= 1) return Theme.fontSizeExtraLarge
            if (level === 2) return Theme.fontSizeLarge
            return Theme.fontSizeMedium
        }
        if (type === "codeBlock" || type === "htmlBlock" || type === "table") {
            return Theme.fontSizeSmall
        }
        return Theme.fontSizeMedium
    }

    function chunkColor(type, quoteDepth, admonition) {
        if (type === "heading") return Theme.highlightColor
        if (admonition && admonition.length) return Theme.highlightColor
        if (quoteDepth > 0 || type === "codeBlock" || type === "htmlBlock") {
            return Theme.secondaryColor
        }
        return Theme.primaryColor
    }

    function listPrefix(chunk) {
        if (chunk.type !== "listItem") return ""
        if (chunk.task) return chunk.checked ? "\u2611 " : "\u2610 "
        if (chunk.ordered) return (chunk.index || 1) + ". "
        return "\u2022 "
    }

    function isPlainTextBlock(type) {
        return type === "codeBlock" || type === "htmlBlock"
    }

    function chunkDisplayText(chunk, plainTextBlock) {
        if (plainTextBlock) return chunk.text || ""
        return chunk.richText || chunk.text || ""
    }

    function placeholderText() {
        if (noteLoading) return "Loading note\u2026"
        if (parseError.length) return parseError
        return "Empty note"
    }

    function parseNote() {
        if (noteLoading) return
        parseError = markdownParser.parse(noteContent) ? "" : "Unable to parse note"
    }

    function syncLocation() {
        if (visible && applicationWindow) {
            applicationWindow.currentNote = notePath
            applicationWindow.currentFolder = noteFolder(notePath)
        }
    }

    onNoteContentChanged: parseNote()
    onNoteLoadingChanged: parseNote()
    onVisibleChanged: syncLocation()
    onNotePathChanged: syncLocation()
    Component.onCompleted: {
        savedContent = noteContent
        parseNote()
        syncLocation()
    }

    SilicaListView {
        id: chunkList
        anchors.fill: parent
        spacing: Theme.paddingMedium
        model: (notePage.noteLoading || notePage.parseError.length > 0)
               ? [] : markdownParser.chunks

        header: PageHeader {
            title: notePage.noteTitle(notePage.notePath)
            description: notePage.noteFolder(notePage.notePath) || "Vault root"
        }

        footer: Item {
            width: 1
            height: Theme.paddingLarge
        }

        delegate: Item {
            property string chunkType: modelData.type || "paragraph"
            property int headingLevel: modelData.level || 1
            property int quoteDepth: modelData.quoteDepth || 0
            property int listLevel: modelData.listLevel || 0
            property string admonitionType: modelData.admonition || ""
            property bool plainTextBlock: notePage.isPlainTextBlock(chunkType)
            property string markerPrefix: notePage.listPrefix(modelData)
            property int indentPx: (quoteDepth + Math.max(0, listLevel - 1)) * Theme.paddingMedium
            property bool showQuoteBar: quoteDepth > 0 || admonitionType.length > 0

            width: chunkList.width
            height: chunkType === "thematicBreak"
                    ? Theme.paddingLarge
                    : chunkLabel.height

            Rectangle {
                visible: chunkType === "thematicBreak"
                anchors.verticalCenter: parent.verticalCenter
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: 1
                color: Theme.secondaryHighlightColor
            }

            Rectangle {
                visible: showQuoteBar && chunkType !== "thematicBreak"
                x: Theme.horizontalPageMargin + Math.max(0, indentPx - Theme.paddingMedium)
                y: 0
                width: 3
                height: chunkLabel.height
                color: Theme.highlightColor
                opacity: 0.6
            }

            Label {
                id: prefixLabel
                visible: markerPrefix.length > 0 && chunkType !== "thematicBreak"
                x: Theme.horizontalPageMargin + indentPx
                text: markerPrefix
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.highlightColor
            }

            Label {
                id: chunkLabel
                visible: chunkType !== "thematicBreak"
                x: Theme.horizontalPageMargin + indentPx + (markerPrefix.length > 0 ? prefixLabel.width : 0)
                width: Math.max(0, parent.width - x - Theme.horizontalPageMargin)
                text: notePage.chunkDisplayText(modelData, plainTextBlock)
                textFormat: plainTextBlock ? Text.PlainText : Text.RichText
                wrapMode: Text.Wrap
                linkColor: Theme.highlightColor
                font.pixelSize: notePage.chunkFontSize(chunkType, headingLevel)
                font.bold: chunkType === "heading"
                font.italic: quoteDepth > 0
                font.family: plainTextBlock ? "monospace" : Theme.fontFamily
                color: notePage.chunkColor(chunkType, quoteDepth, admonitionType)
                onLinkActivated: {
                    if (link.indexOf("http://") === 0 || link.indexOf("https://") === 0) {
                        Qt.openUrlExternally(link)
                    }
                }
            }
        }

        ViewPlaceholder {
            enabled: notePage.noteLoading
                     || notePage.parseError.length > 0
                     || markdownParser.chunkCount === 0
            text: notePage.placeholderText()
        }

        VerticalScrollDecorator {}
    }
}
