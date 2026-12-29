import QtQuick 2.6
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Item {
    id: preview

    property var document
    property bool showToolbar: true
    property bool finishOnKeyboardHide: false
    property bool pageActive: true
    property int initialSourcePosition: -1
    property int activeRegionId: -1
    property var activeInput: null
    property int editStart: 0
    property int editLength: 0
    property int pendingAnchor: -1
    property bool pendingEdit: false
    property var toolbarSelection: null
    readonly property bool editing: activeRegionId >= 0
    readonly property bool composing: activeInput && activeInput.inputMethodComposing
    readonly property bool emptyNote: document && document.editorContents.length === 0

    signal sourceEditorRequested()

    function start() {
        pendingAnchor = initialSourcePosition
        pendingEdit = false
        refresh()
        if (!parser.parsing)
            openPendingRegion()
    }

    function refresh() {
        if (document.ready && !editing)
            parser.source = document.editorContents
    }

    function beginRegion(region) {
        if (region) {
            editStart = region.sourceStart
            editLength = region.sourceLength
            activeRegionId = region.id
        } else {
            editStart = 0
            editLength = 0
            activeRegionId = 0
        }
    }

    function mountInput(input) {
        activeInput = input
        input.startEditing(editStart, editLength, 0)
        input.forceActiveFocus()
    }

    function flush() {
        if (activeInput)
            activeInput.flush()
    }

    function sourcePosition() {
        if (activeInput)
            return activeInput.sourcePosition()
        var row = regionList.indexAt(0, regionList.contentY + Theme.paddingSmall)
        var regions = parser.root.children
        return row >= 0 && row < regions.length ? regions[row].sourceStart : 0
    }

    function finishEditing(keepPending) {
        if (!keepPending) {
            pendingAnchor = -1
            pendingEdit = false
        }
        if (!editing)
            return
        flush()
        activeInput = null
        activeRegionId = -1
        toolbarSelection = null
        toolbar.closeOptions()
        refresh()
    }

    function selectRegion(region) {
        if (parser.parsing)
            return
        if (!editing) {
            beginRegion(region)
            return
        }
        flush()
        var length = activeInput ? activeInput.sourceLength : editLength
        var shift = region.sourceStart > editStart ? length - editLength : 0
        pendingAnchor = region.sourceStart + shift
        pendingEdit = true
        finishEditing(true)
        if (!parser.parsing)
            openPendingRegion()
    }

    function openPendingRegion() {
        if (pendingAnchor < 0)
            return
        var anchor = pendingAnchor
        var activate = pendingEdit
        pendingAnchor = -1
        pendingEdit = false
        var regions = parser.root.children
        for (var i = 0; i < regions.length; ++i) {
            var region = regions[i]
            if (anchor < region.sourceStart + region.sourceLength || i === regions.length - 1) {
                regionList.positionViewAtIndex(i, ListView.Contain)
                if (activate)
                    beginRegion(region)
                return
            }
        }
        if (activate && emptyNote)
            beginRegion(null)
    }

    function focusMayHaveLeft() {
        focusExitTimer.restart()
    }

    Timer {
        id: focusExitTimer
        interval: 30
        onTriggered: {
            if (!preview.editing || !preview.pageActive || !Qt.application.active || toolbar.interacting)
                return
            if (!preview.activeInput || (!preview.activeInput.activeFocus
                    && (Qt.inputMethod.visible || preview.finishOnKeyboardHide))) {
                preview.finishEditing()
            }
        }
    }

    Connections {
        target: Qt.inputMethod
        onVisibleChanged: {
            if (!Qt.inputMethod.visible && !toolbar.interacting
                    && preview.finishOnKeyboardHide && preview.pageActive
                    && Qt.application.active)
                preview.finishEditing()
        }
    }

    Connections {
        target: preview.document
        onEditorContentsChanged: preview.refresh()
    }

    MarkdownParser {
        id: parser
        asynchronous: true
        onParseFinished: preview.openPendingRegion()
    }

    function escapeHtml(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function renderChildren(nodes) {
        var result = ""
        for (var i = 0; i < nodes.length; ++i)
            result += renderNode(nodes[i])
        return result
    }

    function renderNode(node) {
        if (node.type === "text")
            return escapeHtml(node.text)
        if (node.type === "hardBreak" || node.type === "softBreak")
            return "<br/>"
        if (node.type === "thematicBreak")
            return "<hr/>"

        var content = renderChildren(node.children || [])
        var attributes = node.attributes || {}
        var tags = {
            paragraph: "p", emphasis: "em", strong: "strong", strikethrough: "s",
            orderedList: "ol", unorderedList: "ul", listItem: "li", inlineCode: "code",
            codeBlock: "pre", quote: "blockquote"
        }
        var tag = tags[node.type]
        if (node.type === "heading")
            tag = "h" + attributes.level
        if (node.type === "listItem" && attributes.task)
            content = (attributes.checked ? "☑ " : "☐ ") + content
        if (node.type === "orderedList")
            return "<ol start='" + attributes.start + "'>" + content + "</ol>"
        return tag ? "<" + tag + ">" + content + "</" + tag + ">" : content
    }

    function beginToolbarCommand() {
        if (!activeInput)
            return
        activeInput.flush()
        toolbarSelection = {
            input: activeInput,
            text: activeInput.committedText,
            start: activeInput.selectionStart,
            end: activeInput.selectionEnd,
            keyboardVisible: Qt.inputMethod.visible
        }
    }

    function endToolbarCommand() {
        var selection = toolbarSelection
        toolbarSelection = null
        if (!selection || !activeInput || selection.input !== activeInput
                || !pageActive || !Qt.application.active)
            return

        if (!activeInput.activeFocus)
            activeInput.forceActiveFocus()
        if (selection.keyboardVisible && !Qt.inputMethod.visible)
            Qt.inputMethod.show()
    }

    function applyCommand(command) {
        if (!activeInput)
            return
        var draft = activeInput.committedText
        var start = activeInput.selectionStart
        var end = activeInput.selectionEnd
        if (toolbarSelection && toolbarSelection.input === activeInput && toolbarSelection.text === draft) {
            start = toolbarSelection.start
            end = toolbarSelection.end
        }

        if (command === "bold" || command === "italic" || command === "strike") {
            var marker = "*"
            if (command === "bold")
                marker = "**"
            else if (command === "strike")
                marker = "~~"
            var selected = draft.substring(start, end)
            activeInput.replaceRange(start, end, marker + selected + marker,
                         start + marker.length, end + marker.length)
            return
        }

        if (command === "link") {
            var label = draft.substring(start, end)
            if (!label.length) {
                activeInput.replaceRange(start, end, "[text](url)", start + 1, start + 5)
            } else {
                var urlStart = start + label.length + 3
                activeInput.replaceRange(start, end, "[" + label + "](url)", urlStart, urlStart + 3)
            }
            return
        }

        var lineStart = start === 0 ? 0 : draft.lastIndexOf("\n", start - 1) + 1
        var lastPosition = end > start && draft.charAt(end - 1) === "\n" ? end - 1 : end
        var lineEnd = draft.indexOf("\n", lastPosition)
        if (lineEnd < 0)
            lineEnd = draft.length
        var lines = draft.substring(lineStart, lineEnd).split("\n")
        var originalLength = lineEnd - lineStart
        if (/^heading[1-6]$/.test(command)) {
            lineEnd = draft.indexOf("\n", lineStart)
            if (lineEnd < 0)
                lineEnd = draft.length
            lines = [draft.substring(lineStart, lineEnd)]
            originalLength = lineEnd - lineStart
            lines[0] = lines[0].replace(/^ {0,3}#{1,6}(?:[ \t]+|$)/, "")
            lines[0] = "######".substring(0, Number(command.slice(-1))) + " " + lines[0]
        } else {
            var anyMarker = /^([ \t]*)(?:[-+*]|\d+[.)])[ \t]+(?:\[([ xX])\](?:[ \t]+|$))?/
            var matches = []
            var remove = true
            for (var i = 0; i < lines.length; ++i) {
                var match = lines[i].match(anyMarker)
                matches.push(match)
                var kind = ""
                if (match) {
                    if (match[2] !== undefined)
                        kind = "task"
                    else if (/^\d/.test(match[0].substring(match[1].length)))
                        kind = "number"
                    else
                        kind = "bullet"
                }
                if (kind !== command)
                    remove = false
            }

            for (var j = 0; j < lines.length; ++j) {
                var lineMatch = matches[j]
                var indent = lineMatch ? lineMatch[1] : (lines[j].match(/^[ \t]*/) || [""])[0]
                var content = lineMatch ? lines[j].substring(lineMatch[0].length) : lines[j].substring(indent.length)
                var prefix = ""
                if (!remove) {
                    if (command === "number")
                        prefix = (j + 1) + ". "
                    else if (command === "task")
                        prefix = "- [" + (lineMatch && lineMatch[2] ? lineMatch[2] : " ") + "] "
                    else
                        prefix = "- "
                }
                lines[j] = indent + prefix + content
            }
        }
        var replacement = lines.join("\n")
        if (start !== end) {
            activeInput.replaceRange(lineStart, lineEnd, replacement, lineStart, lineStart + replacement.length)
        } else {
            var cursor = lineStart + Math.max(0, Math.min(replacement.length,
                                       start - lineStart + replacement.length - originalLength))
            activeInput.replaceRange(lineStart, lineEnd, replacement, cursor, cursor)
        }
    }

    SilicaListView {
        id: regionList
        anchors.fill: parent
        anchors.bottomMargin: toolbar.visible ? toolbar.height : 0
        clip: true
        model: parser.root.children
        spacing: Theme.paddingMedium

        MouseArea {
            parent: regionList.contentItem
            y: regionList.contentY
            width: regionList.width
            height: regionList.height
            z: -1
            enabled: preview.editing && !toolbar.interacting
            onClicked: preview.finishEditing()
        }

        delegate: Item {
            id: row
            property var region: modelData
            property bool editing: preview.activeRegionId === region.id
            width: ListView.view.width
            height: editing ? Math.max(Theme.itemSizeMedium, editorLoader.height) : rendered.height

            Text {
                id: rendered
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !row.editing
                text: preview.renderChildren(row.region.children)
                textFormat: Text.RichText
                wrapMode: Text.Wrap
                color: Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium

                MouseArea {
                    anchors.fill: parent
                    onClicked: preview.selectRegion(row.region)
                }
            }

            Loader {
                id: editorLoader
                width: parent.width
                active: row.editing
                sourceComponent: regionInput
                onLoaded: preview.mountInput(item)
            }
        }

        footer: Item {
            width: regionList.width
            height: emptyEditor.active ? Math.max(Theme.itemSizeMedium, emptyEditor.height)
                                       : Math.max(Theme.itemSizeLarge, actionButton.height)

            Button {
                id: actionButton
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !preview.editing && !parser.parsing && regionList.count === 0
                text: preview.emptyNote ? qsTr("Start writing") : qsTr("Use source editor")
                onClicked: {
                    if (preview.emptyNote)
                        preview.beginRegion(null)
                    else
                        preview.sourceEditorRequested()
                }
            }

            Loader {
                id: emptyEditor
                width: parent.width
                active: preview.activeRegionId === 0
                sourceComponent: regionInput
                onLoaded: preview.mountInput(item)
            }
        }

        VerticalScrollDecorator {}
    }

    Component {
        id: regionInput

        TextArea {
            id: editInput

            property int sourceStart: 0
            property int sourceLength: 0
            property bool initialized: false
            readonly property string committedText: editor.text

            placeholderText: qsTr("Write your Markdown here")
            inputMethodHints: Qt.ImhNoAutoUppercase
            focusOutBehavior: FocusBehavior.KeepFocus
            // Silica otherwise treats a toolbar press as an outside click.
            softwareInputPanelEnabled: !toolbar.interacting

            function startEditing(start, length, cursorAt) {
                sourceStart = start
                sourceLength = length
                editor.text = preview.document.editorText(start, length)
                cursorPosition = Math.min(cursorAt, committedText.length)
                preview.document.observeEditor(editor.textDocument)
                initialized = true
            }

            function syncText() {
                if (!initialized)
                    return
                var length = preview.document.applyEditorText(sourceStart, sourceLength, committedText)
                if (length >= 0)
                    sourceLength = length
            }

            function flush() {
                if (activeFocus && inputMethodComposing)
                    Qt.inputMethod.commit()
                syncText()
            }

            function sourcePosition() {
                return preview.document.sourcePosition(sourceStart, sourceLength, cursorPosition)
            }

            function replaceRange(start, end, replacement, selectionStart, selectionEnd) {
                if (preview.document.replaceSelection(editor.textDocument, start, end, replacement))
                    select(selectionStart, selectionEnd)
            }

            onCommittedTextChanged: syncText()

            onActiveFocusChanged: {
                if (!activeFocus && preview.activeInput === editInput)
                    preview.focusMayHaveLeft()
            }
            Component.onDestruction: {
                if (preview.activeInput === editInput) {
                    preview.activeInput = null
                    preview.focusMayHaveLeft()
                }
            }
        }
    }

    MarkdownKeyboardToolbar {
        id: toolbar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: preview.showToolbar && preview.editing && (Qt.inputMethod.visible || interacting)
        onInteractingChanged: {
            if (!interacting)
                preview.endToolbarCommand()
        }
        onCommandStarted: preview.beginToolbarCommand()
        onCommandRequested: preview.applyCommand(command)
    }
}
