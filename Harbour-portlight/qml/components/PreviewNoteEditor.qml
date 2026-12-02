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
            start: Mapper.visibleToSource(sourceModel, documentEditor.selectionStart),
            end: Mapper.visibleToSource(sourceModel, documentEditor.selectionEnd)
        }
    }

    function applyVisibleText(newVisibleText) {
        if (applyingSourceModel)
            return
        var edit = Mapper.applyVisibleChange(sourceModel, newVisibleText)
        if (edit.source !== text) {
            pendingEditorSource = edit.source
            sourceModel = edit.model
            textEdited(edit.source)
        }
    }

    onTextChanged: {
        var editorUpdate = Mapper.isPendingEditorUpdate(text, pendingEditorSource)
        pendingEditorSource = null
        if (editorUpdate)
            return
        sourceModel = Mapper.build(text)
        applyingSourceModel = true
        Mapper.setEditorText(documentEditor, Mapper.renderHtml(sourceModel))
        applyingSourceModel = false
    }

    onTitleChanged: resetTitle()
    Component.onCompleted: {
        sourceModel = Mapper.build(text)
        applyingSourceModel = true
        Mapper.setEditorText(documentEditor, Mapper.renderHtml(sourceModel))
        applyingSourceModel = false
    }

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

        TextEdit {
            id: documentEditor
            width: parent.width
            height: Math.max(implicitHeight, Theme.itemSizeLarge)
            textFormat: TextEdit.RichText
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.primaryColor
            wrapMode: TextEdit.Wrap
            onActiveFocusChanged: {
                if (activeFocus)
                    notePreviewEditor.editingSessionActive = true
            }
            onTextChanged: {
                if (notePreviewEditor.applyingSourceModel)
                    return
                var plain = getText(0, length)
                if (plain !== notePreviewEditor.sourceModel.visible)
                    notePreviewEditor.applyVisibleText(plain)
            }
        }

        Label {
            id: statusLabel
            x: Theme.horizontalPageMargin
            width: notePreviewEditor.width - Theme.horizontalPageMargin * 2
            text: {
                if (status.indexOf("Rename") === 0
                        || status.indexOf("Renamed") === 0) return "Renamed"
                if (status.indexOf("Save failed") === 0) return "Save failed"
                if (status.indexOf("Saving") === 0) return "Saving"
                if (status.indexOf("Unsaved") === 0) return "Unsaved changes"
                if (status.indexOf("Not saved") === 0) return "Save failed"
                if (status.indexOf("Saved") === 0 || status === "") return "Saved"
                return status
            }
            color: text === "Save failed" ? Theme.errorColor : Theme.highlightColor
            wrapMode: Text.Wrap
        }
    }
}
