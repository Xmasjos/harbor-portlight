import QtQuick 2.0
import Sailfish.Silica 1.0
import "PreviewSourceMapper.js" as Mapper

Item {
    id: notePreviewEditor

    property string title
    property string text
    property string status
    property string notePath
    property var applicationWindow
    property bool editingSessionActive: false
    property real implicitContentHeight: titleField.implicitHeight
                                         + documentEditor.implicitHeight
                                         + statusLabel.implicitHeight
    property var sourceModel: Mapper.build(text)
    property bool applyingSourceModel: false
    property var pendingEditorSource: null
    property bool pendingLiveRender: false
    property int pendingLiveStart: 0
    property int pendingLiveEnd: 0

    signal textEdited(string text)
    signal titleEdited(string title)

    function resetTitle() {
        titleField.text = notePreviewEditor.title
    }

    function isEditing() {
        return editingSessionActive
    }

    function selectionRange() {
        return {
            start: Mapper.visibleToSource(sourceModel, documentEditor.selectionStart, "start"),
            end: Mapper.visibleToSource(sourceModel, documentEditor.selectionEnd, "end")
        }
    }

    function renderPreview() {
        sourceModel = Mapper.build(text)
        pendingLiveRender = false
        pendingLiveStart = 0
        pendingLiveEnd = 0
        applyingSourceModel = true
        Mapper.setEditorText(documentEditor, Mapper.renderHtml(sourceModel))
        applyingSourceModel = false
    }

    function renderAffectedLines(model, rangeStart, rangeEnd) {
        var update = Mapper.refreshLines(model, rangeStart, rangeEnd)
        var oldText = model.visible.substring(update.oldStart, update.oldEnd)
        var newText = update.model.visible.substring(update.oldStart, update.newEnd)
        var oldHtml = Mapper.renderHtmlRange(model, update.oldStart, update.oldEnd)
        var newHtml = Mapper.renderHtmlRange(update.model, update.oldStart, update.newEnd)

        if (oldText !== newText || oldHtml !== newHtml) {
            applyingSourceModel = true
            Mapper.replaceEditorRange(documentEditor.editor, model, update)
            applyingSourceModel = false
        }
        sourceModel = update.model
        pendingLiveRender = false
        pendingLiveStart = 0
        pendingLiveEnd = 0
    }

    function mapPendingPosition(position, diff, affinity) {
        var delta = diff.newText.length - (diff.oldEnd - diff.oldStart)
        if (position < diff.oldStart)
            return position
        if (position > diff.oldEnd)
            return position + delta
        if (position === diff.oldEnd && diff.oldStart !== diff.oldEnd)
            return diff.oldStart + diff.newText.length
        return affinity === "end" ? diff.oldStart + diff.newText.length
                                  : diff.oldStart
    }

    function deferLiveRender(diff) {
        var newEnd = diff.oldStart + diff.newText.length
        if (pendingLiveRender) {
            pendingLiveStart = Math.min(
                mapPendingPosition(pendingLiveStart, diff, "start"), diff.oldStart)
            pendingLiveEnd = Math.max(
                mapPendingPosition(pendingLiveEnd, diff, "end"), newEnd)
        } else {
            pendingLiveStart = diff.oldStart
            pendingLiveEnd = newEnd
        }
        pendingLiveRender = true
    }

    function renderPendingLines() {
        if (pendingLiveRender && !documentEditor.editor.inputMethodComposing)
            renderAffectedLines(sourceModel, pendingLiveStart, pendingLiveEnd)
    }

    function applyVisibleText(newVisibleText) {
        if (applyingSourceModel)
            return
        var edit = Mapper.applyVisibleChange(sourceModel, newVisibleText)
        if (edit.source !== text) {
            pendingEditorSource = edit.source
            if (documentEditor.editor.inputMethodComposing) {
                sourceModel = edit.model
                deferLiveRender(edit.diff)
            } else {
                renderAffectedLines(edit.model, edit.diff.oldStart,
                                    edit.diff.oldStart + edit.diff.newText.length)
            }
            textEdited(edit.source)
        }
    }

    onTextChanged: {
        var editorUpdate = Mapper.isPendingEditorUpdate(text, pendingEditorSource)
        pendingEditorSource = null
        if (editorUpdate)
            return
        renderPreview()
    }

    onTitleChanged: resetTitle()
    Component.onCompleted: renderPreview()

    Column {
        width: notePreviewEditor.width

        TextField {
            id: titleField
            width: parent.width
            text: notePreviewEditor.title
            label: "Note name"
            placeholderText: "Untitled"
            EnterKey.onClicked: notePreviewEditor.titleEdited(text)
            onActiveFocusChanged: {
                if (activeFocus)
                    notePreviewEditor.editingSessionActive = false
                else
                    notePreviewEditor.titleEdited(text)
            }
        }

        RichTextArea {
            id: documentEditor
            width: parent.width
            height: Math.max(implicitHeight, Theme.itemSizeLarge)
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.primaryColor
            wrapMode: TextEdit.Wrap
            label: "Note"
            placeholderText: "Markdown note"
            onActiveFocusChanged: {
                if (activeFocus)
                    notePreviewEditor.editingSessionActive = true
                else {
                    notePreviewEditor.editingSessionActive = false
                    notePreviewEditor.renderPreview()
                }
            }
            onTextChanged: {
                var plain = getText(0, length)
                if (notePreviewEditor.applyingSourceModel)
                    return
                if (plain !== notePreviewEditor.sourceModel.visible)
                    notePreviewEditor.applyVisibleText(plain)
            }
        }

        Connections {
            target: documentEditor.editor
            onInputMethodComposingChanged: notePreviewEditor.renderPendingLines()
        }

        Label {
            id: statusLabel
            x: Theme.horizontalPageMargin
            width: notePreviewEditor.width - Theme.horizontalPageMargin * 2
            text: status
            color: text === "Save failed" ? Theme.errorColor : Theme.highlightColor
            wrapMode: Text.Wrap
        }
    }
}
