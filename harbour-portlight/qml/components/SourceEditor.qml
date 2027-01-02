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
    Component.onCompleted: editor.persistentSelection = true

    function startEditing(start, length, cursorAt) {
        initialized = false
        sourceStart = start
        sourceLength = length
        editor.text = document.editorText(start, length)
        cursorPosition = Math.min(Math.max(0, cursorAt), committedText.length)
        document.observeEditor(editor.textDocument, editor, input)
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
        if (activeFocus && inputMethodComposing)
            Qt.inputMethod.commit()
        syncText()
    }

    function sourceSelection() {
        return {
            start: document.sourcePosition(sourceStart, sourceLength, selectionStart),
            end: document.sourcePosition(sourceStart, sourceLength, selectionEnd)
        }
    }

    function sourceCursorPosition() {
        return document.sourcePosition(sourceStart, sourceLength, cursorPosition)
    }

    function viewportSourcePosition(viewport) {
        var top = editor.mapFromItem(viewport, 0, 0).y
        var position = editor.positionAt(0, Math.max(0, top))
        return document.sourcePosition(sourceStart, sourceLength, position)
    }

    function viewportOffset(flickable, sourcePosition) {
        var position = document.editorPosition(sourcePosition)
        var rect = editor.positionToRectangle(position)
        return editor.mapToItem(flickable.contentItem, 0, rect.y).y
    }

    function replaceRange(start, end, replacement, selectionStart, selectionEnd) {
        if (!document.replaceSelection(editor.textDocument, start, end, replacement))
            return false
        select(selectionStart, selectionEnd)
        return true
    }

    function listMarker(line) {
        return line.match(/^([ \t]*)(?:[-+*]|\d+[.)])[ \t]+(?:\[([ xX])\](?:[ \t]+|$))?/)
    }

    function continueList() {
        if (!initialized || readOnly || inputMethodComposing)
            return false

        var start = selectionStart
        var end = selectionEnd
        var draft = committedText
        var lineStart = start === 0 ? 0 : draft.lastIndexOf("\n", start - 1) + 1
        var lineEnd = draft.indexOf("\n", start)
        if (lineEnd < 0)
            lineEnd = draft.length
        var line = draft.substring(lineStart, lineEnd)
        var marker = listMarker(line)
        if (!marker || start < lineStart + marker[0].length || end > lineEnd)
            return false
        if (/^[ \t]*(?:(?:-[ \t]*){3,}|(?:\*[ \t]*){3,})$/.test(line)
                || inFencedCode(draft, lineStart))
            return false

        if (!line.substring(marker[0].length).trim())
            return replaceRange(lineStart, lineEnd, "", lineStart, lineStart)

        var prefix = marker[0]
        var number = prefix.match(/^([ \t]*)(\d+)(?=[.)])/)
        if (number)
            prefix = number[1] + (Number(number[2]) + 1) + prefix.substring(number[0].length)
        if (marker[2] !== undefined) {
            prefix = prefix.replace(/\[[xX]\]/, "[ ]")
            if (!/[ \t]$/.test(prefix))
                prefix += " "
        }
        var replacement = "\n" + prefix
        var cursor = start + replacement.length
        return replaceRange(start, end, replacement, cursor, cursor)
    }

    function inFencedCode(draft, lineStart) {
        var fences = /^[ \t]*(`{3,}|~{3,})([^\n]*)/gm
        var opening = ""
        var match
        while ((match = fences.exec(draft)) && match.index < lineStart) {
            var fence = match[1]
            if (!opening) {
                if (fence.charAt(0) !== "`" || match[2].indexOf("`") === -1)
                    opening = fence
            } else if (fence.charAt(0) === opening.charAt(0)
                       && fence.length >= opening.length && !match[2].trim()) {
                opening = ""
            }
        }
        return opening.length > 0
    }

    onCommittedTextChanged: syncText()
}
