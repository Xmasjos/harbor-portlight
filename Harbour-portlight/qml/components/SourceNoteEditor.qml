import QtQuick 2.0
import Sailfish.Silica 1.0
import "MarkdownEditing.js" as MarkdownEditing

Item {
    id: editor

    property string title
    property string text
    property string status
    property var applicationWindow
    property bool noteTextEditing: false
    property real implicitContentHeight: titleField.implicitHeight + noteText.implicitHeight
                                         + statusLabel.implicitHeight

    signal textEdited(string text)
    signal titleEdited(string title)

    function resetTitle() {
        titleField.text = editor.title
    }

    function isEditing() {
        return noteTextEditing
    }

    function applyAction(action) {
        var result = MarkdownEditing.apply(noteText.text, noteText.selectionStart,
                                           noteText.selectionEnd, action)
        noteText.text = result.text
        noteText.select(result.start, result.end)
        noteText.forceActiveFocus()
        Qt.inputMethod.show()
    }

    function selectionRange() {
        return { start: noteText.selectionStart, end: noteText.selectionEnd }
    }

    onTextChanged: {
        if (noteText.text !== text) noteText.text = text
    }
    onTitleChanged: resetTitle()

    TextField {
        id: titleField
        width: editor.width
        text: editor.title
        label: "Note name"
        placeholderText: "Untitled"
        EnterKey.onClicked: editor.titleEdited(text)
        onActiveFocusChanged: {
            if (activeFocus) editor.noteTextEditing = false
            else editor.titleEdited(text)
        }
    }

    TextArea {
        id: noteText
        y: titleField.height
        width: editor.width
        height: Math.max(0, editor.height - titleField.height - statusLabel.implicitHeight)
        text: editor.text
        placeholderText: "Markdown note"
        label: "Note"
        onTextChanged: {
            if (editor.text !== text) editor.textEdited(text)
        }
        onActiveFocusChanged: if (activeFocus) editor.noteTextEditing = true
    }

    Label {
        id: statusLabel
        x: Theme.horizontalPageMargin
        y: noteText.y + noteText.height
        width: editor.width - Theme.horizontalPageMargin * 2
        text: editor.status
        color: Theme.highlightColor
        wrapMode: Text.Wrap
    }
}
