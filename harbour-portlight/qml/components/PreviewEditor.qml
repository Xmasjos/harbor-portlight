import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Item {
    id: previewEditor

    property string text
    property var editingRegion: null
    property string frozenSource: ""
    property string workingSource: ""
    property string draft: ""
    property int editStart: 0
    property int editLength: 0
    property int originalLength: 0
    property int pendingStart: -1
    property int pendingEnd: -1
    property string pendingSource: ""

    signal textEdited(string text)

    function beginEditing(region) {
        if (editingRegion || !region)
            return
        frozenSource = text
        workingSource = text
        editStart = region.sourceStart
        editLength = region.sourceLength
        originalLength = editLength
        draft = text.substring(editStart, editStart + editLength).replace(/\r\n|\r/g, "\n")
        editingRegion = region
    }

    function rawOffset(raw, visibleOffset) {
        var index = 0
        var visible = 0
        while (index < raw.length && visible < visibleOffset) {
            if (raw.charAt(index) === "\r" && raw.charAt(index + 1) === "\n")
                ++index
            ++index
            ++visible
        }
        return index
    }

    function updateDraft(value) {
        if (!editingRegion || value === draft || text !== workingSource)
            return

        // Preserve the original line endings outside the changed text.
        var prefix = 0
        while (prefix < draft.length && prefix < value.length
               && draft.charAt(prefix) === value.charAt(prefix))
            ++prefix
        var suffix = 0
        while (suffix < draft.length - prefix && suffix < value.length - prefix
               && draft.charAt(draft.length - 1 - suffix) === value.charAt(value.length - 1 - suffix))
            ++suffix
        var raw = workingSource.substring(editStart, editStart + editLength)
        var newline = raw.indexOf("\r\n") >= 0 ? "\r\n"
                    : raw.indexOf("\r") >= 0 && raw.indexOf("\n") < 0 ? "\r" : "\n"
        var replacement = value.substring(prefix, value.length - suffix).replace(/\n/g, newline)
        var updated = raw.substring(0, rawOffset(raw, prefix)) + replacement
                      + raw.substring(rawOffset(raw, draft.length - suffix))
        draft = value
        workingSource = workingSource.substring(0, editStart) + updated
                        + workingSource.substring(editStart + editLength)
        editLength = updated.length
        textEdited(workingSource)
    }

    function finishEditing() {
        editingRegion = null
        frozenSource = ""
        workingSource = ""
        draft = ""
    }

    function selectRegion(region) {
        if (!editingRegion) {
            beginEditing(region)
            return
        }
        if (editingRegion === region)
            return

        // The displayed ranges refer to the frozen source. Translate the
        // target into the current source before reparsing.
        var shift = region.sourceStart >= editStart + originalLength
                    ? editLength - originalLength : 0
        var start = region.sourceStart + shift
        var end = start + region.sourceLength
        finishEditing()
        pendingStart = start
        pendingEnd = end
        pendingSource = text
        openRegionTimer.restart()
    }

    Timer {
        id: openRegionTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (!previewEditor.visible || previewEditor.editingRegion
                    || previewEditor.text !== previewEditor.pendingSource)
                return

            var regions = parser.root.children
            for (var i = 0; i < regions.length; ++i) {
                var region = regions[i]
                if (region.sourceStart < previewEditor.pendingEnd
                        && region.sourceStart + region.sourceLength > previewEditor.pendingStart) {
                    previewEditor.beginEditing(region)
                    return
                }
            }
        }
    }

    onTextChanged: {
        // A change from outside this editor invalidates the active range.
        if (editingRegion && text !== workingSource)
            finishEditing()
    }

    onVisibleChanged: {
        if (!visible) {
            openRegionTimer.stop()
            if (editingRegion)
                finishEditing()
        }
    }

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
        source: previewEditor.editingRegion ? previewEditor.frozenSource : previewEditor.text
    }

    SilicaListView {
        id: regionList
        anchors.fill: parent
        clip: true
        model: parser.root.children
        spacing: Theme.paddingMedium

        delegate: Item {
            id: regionDelegate
            property var region: modelData
            property bool editing: previewEditor.editingRegion === region
            width: ListView.view.width
            height: editing ? editColumn.height : displayColumn.height

            Column {
                id: displayColumn
                width: parent.width
                visible: !regionDelegate.editing
                spacing: Theme.paddingMedium

                Repeater {
                    model: previewEditor.displayBlocks(regionDelegate.region.children)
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

            MouseArea {
                anchors.fill: displayColumn
                enabled: !regionDelegate.editing
                onClicked: previewEditor.selectRegion(regionDelegate.region)
            }

            Column {
                id: editColumn
                width: parent.width
                visible: regionDelegate.editing

                TextArea {
                    id: regionEditor
                    width: parent.width
                    height: implicitHeight
                    label: "Markdown"
                    text: previewEditor.draft
                    onVisibleChanged: {
                        if (visible)
                            forceActiveFocus()
                    }
                    onTextChanged: {
                        if (activeFocus && regionDelegate.editing)
                            previewEditor.updateDraft(text)
                    }
                }

            }
        }

        footer: Item {
            width: regionList.width
            height: Math.max(Theme.itemSizeMedium, regionList.height - y)

            MouseArea {
                anchors.fill: parent
                enabled: previewEditor.editingRegion !== null
                onClicked: previewEditor.finishEditing()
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
