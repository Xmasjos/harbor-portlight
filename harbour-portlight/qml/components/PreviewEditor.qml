import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Item {
    id: previewEditor

    property string text

    function inlineText(node) {
        if (node.type === "text")
            return node.text
        if (node.type === "softBreak" || node.type === "hardBreak")
            return "\n"
        var result = ""
        var children = node.children || []
        for (var i = 0; i < children.length; ++i)
            result += inlineText(children[i])
        return result
    }

    function appendBlocks(node, blocks) {
        var children = node.children || []
        var text = ""
        for (var i = 0; i < children.length; ++i) {
            var child = children[i]
            if (child.block) {
                if (text.length)
                    blocks.push(text)
                text = ""
                appendBlocks(child, blocks)
            } else {
                text += inlineText(child)
            }
        }
        if (text.length)
            blocks.push(text)
    }

    function displayBlocks(children) {
        var blocks = []
        for (var i = 0; i < children.length; ++i)
            appendBlocks(children[i], blocks)
        return blocks
    }

    MarkdownParser {
        id: parser
        source: previewEditor.text
    }

    SilicaListView {
        anchors.fill: parent
        clip: true
        model: parser.root.children
        spacing: Theme.paddingMedium

        delegate: Column {
            property var region: modelData
            width: ListView.view.width
            spacing: Theme.paddingMedium

            Repeater {
                model: previewEditor.displayBlocks(region.children)
                delegate: Text {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: modelData
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theme.primaryColor
                    font.pixelSize: Theme.fontSizeMedium
                }
            }
        }

        VerticalScrollDecorator {}
    }

    Text {
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * x
        visible: parser.errorString.length > 0
        text: parser.errorString
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Theme.errorColor
        font.pixelSize: Theme.fontSizeMedium
    }
}
