import QtQuick 2.6
import Sailfish.Silica 1.0

TextArea {
    id: input

    property var document
    property int sourceStart: 0
    property int sourceLength: 0
    property bool initialized: false
    readonly property string committedText: editor.text

    placeholderText: qsTr("Write your Markdown here")
    inputMethodHints: Qt.ImhNoAutoUppercase

    function startEditing(start, length, cursorAt) {
        initialized = false
        sourceStart = start
        sourceLength = length
        editor.text = document.editorText(start, length)
        cursorPosition = Math.min(Math.max(0, cursorAt), committedText.length)
        document.observeEditor(editor.textDocument)
        initialized = true
    }

    function syncText() {
        if (!initialized)
            return
        var length = document.applyEditorText(sourceStart, sourceLength, committedText)
        if (length >= 0)
            sourceLength = length
    }

    function flush() {
        if (activeFocus)
            Qt.inputMethod.commit()
        syncText()
    }

    function sourcePosition() {
        return document.sourcePosition(sourceStart, sourceLength, cursorPosition)
    }

    onCommittedTextChanged: syncText()
}
