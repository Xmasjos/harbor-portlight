import QtQuick 2.6
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Item {
    id: preview

    property var document
    property var fileIndex
    property bool showToolbar: true
    property bool loadRemoteImages: true
    property bool pageActive: true
    property int initialSourcePosition: -1
    property string initialHeading: ""
    property string pendingHeading: ""
    property int activeRegionId: -1
    property var activeInput: null
    property int editStart: 0
    property int editLength: 0
    property int editCursor: 0
    property int pendingAnchor: -1
    property bool pendingEdit: false
    property var toolbarSelection: null
    readonly property bool editing: activeRegionId >= 0
    readonly property bool composing: activeInput && activeInput.inputMethodComposing
    readonly property bool emptyNote: document && document.editorContents.length === 0
    readonly property string openTaskIcon: taskIcon(false, Theme.primaryColor)
    readonly property string checkedTaskIcon: taskIcon(true, Theme.highlightColor)
    readonly property string transparentImage: "data:image/svg+xml;base64,"
            + Qt.btoa("<svg xmlns='http://www.w3.org/2000/svg' width='1' height='1'/>")
    readonly property int imageDecodeLimit: Math.max(Screen.width, Screen.height)

    signal sourceEditorRequested()
    signal imageActivated(string source, string label, string linkDestination, bool invert)
    signal attachmentInsertionRequested(string kind, int start, int end)
    signal imageResizeRequested(var imageTarget)
    signal imageRemoveRequested(var imageTarget, var imageItem)
    signal headingNotFound()

    function start() {
        pendingAnchor = initialSourcePosition
        pendingHeading = initialHeading
        pendingEdit = false
        refresh()
        if (!parser.parsing)
            openPendingRegion()
    }

    function refresh() {
        if (document.ready && !editing)
            parser.source = document.editorContents
    }

    function beginRegion(region, anchor) {
        if (region) {
            editStart = region.sourceStart
            editLength = region.sourceLength
            var offset = Math.max(0, Math.min(anchor - editStart, editLength))
            editCursor = document.editorText(editStart, offset).length
            activeRegionId = region.id
        } else {
            editStart = 0
            editLength = 0
            editCursor = 0
            activeRegionId = 0
        }
    }

    function mountInput(input) {
        activeInput = input
        input.startEditing(editStart, editLength, editCursor)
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

    function selectRegion(region, anchor) {
        if (parser.parsing)
            return
        if (!editing) {
            beginRegion(region, anchor)
            return
        }
        flush()
        var length = activeInput ? activeInput.sourceLength : editLength
        var shift = region.sourceStart > editStart ? length - editLength : 0
        pendingAnchor = anchor + shift
        pendingEdit = true
        finishEditing(true)
        if (!parser.parsing)
            openPendingRegion()
    }

    function toggleTask(region, offset) {
        if (parser.parsing || !document.ready)
            return

        var start = region.sourceStart
        var length = region.sourceLength
        if (offset <= start || offset + 1 >= start + length)
            return

        // The rendered region still uses the snapshot from before the active edit.
        flush()
        var shift = activeInput && start > editStart ? activeInput.sourceLength - editLength : 0
        var source = document.editorContents
        if (source.substr(start + shift, length) !== parser.source.substr(start, length))
            return
        offset += shift
        var marker = source.substr(offset - 1, 3)
        if (!/^\[[ xX]\]$/.test(marker))
            return

        document.applyEditorText(offset, 1, marker === "[ ]" ? "x" : " ")
        finishEditing()
    }

    function imageContextTarget(region, entry, index, image, availableWidth, anchor) {
        if (parser.parsing || !document.ready)
            return null
        flush()
        var contents = document.editorContents
        // Changes to a different region can alter this image's parsed context.
        // Do not offer source-changing actions against a stale rendered tree.
        if (contents !== parser.source) {
            finishEditing()
            return null
        }
        var loaded = image && image.status === Image.Ready && image.implicitWidth > 0
        var initialWidth = entry.width || (loaded ? imageSize(image, entry, availableWidth).width : 0)
        var ratio = loaded ? image.implicitHeight / image.implicitWidth : 0
        var target = {
            start: region.sourceStart, length: region.sourceLength, imageIndex: index, anchor: anchor,
            expectedContents: contents, expectedPath: document.relativePath,
            destination: entry.displayDestination,
            width: entry.width, height: entry.height,
            initialWidth: initialWidth,
            initialHeight: entry.height || Math.round(initialWidth * ratio),
            naturalRatio: ratio
        }
        finishEditing()
        return target
    }

    function editImageSource(target) {
        if (!target || target.expectedContents !== document.editorContents
                || target.expectedPath !== document.relativePath)
            return
        pendingAnchor = target.anchor
        pendingEdit = true
        if (!parser.parsing)
            openPendingRegion()
    }

    function openPendingRegion() {
        if (pendingHeading) {
            var headingPosition = parser.headingPosition(pendingHeading)
            pendingHeading = ""
            if (headingPosition >= 0)
                pendingAnchor = headingPosition
            else
                headingNotFound()
        }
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
                    beginRegion(region, anchor)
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
            if (!preview.activeInput || !preview.activeInput.activeFocus) {
                preview.finishEditing()
            }
        }
    }

    Connections {
        target: Qt.inputMethod
        onVisibleChanged: {
            if (!Qt.inputMethod.visible && !toolbar.interacting
                    && preview.pageActive && Qt.application.active)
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

    function taskIcon(checked, color) {
        var size = Math.round(Theme.fontSizeMedium * 1.25)
        // Qt centers the whole image. Extra canvas below the square raises its artwork.
        var imageHeight = Math.round(size * 30 / 24)
        var rgb = "#" + color.toString().slice(-6)
        var shape
        if (checked) {
            // The second contour cuts the tick out so it shows the note background.
            shape = "<path fill='" + rgb + "' fill-rule='evenodd'"
                    + " d='M5 1H19Q23 1 23 5V19Q23 23 19 23H5Q1 23 1 19V5Q1 1 5 1Z"
                    + " M6.5 12.25L8 10.75L10.5 13.25L16 7.75L17.5 9.25L10.5 16.25Z'/>"
        } else {
            shape = "<rect x='2' y='2' width='20' height='20' rx='3'"
                    + " fill='none' stroke='" + rgb + "' stroke-width='2'/>"
        }
        var svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 30'"
                + " width='" + size + "' height='" + imageHeight + "'>" + shape + "</svg>"
        return "<img src='data:image/svg+xml;base64," + Qt.btoa(svg)
                + "' align='middle' width='" + size + "' height='" + imageHeight + "'/>"
    }

    function imageLayout(attributes, listDepth) {
        var dimensions = (attributes.sizeHint || "").split("x")
        var width = Number(dimensions[0])
        var height = Number(dimensions[1] || 0)
        return {
            width: isFinite(width) && isFinite(height) ? width : 0,
            height: isFinite(width) && isFinite(height) ? height : 0,
            listDepth: listDepth
        }
    }

    function renderImage(node, images, listDepth, linkDestination) {
        var attributes = node.attributes
        var wikiEmbed = !!attributes.wikiEmbed
        var destination = attributes.destination
        var label = attributes.caption
        if (wikiEmbed && !label)
            label = destination.substring(destination.lastIndexOf("/") + 1)
        var index = images.length
        var entry = imageLayout(attributes, listDepth)
        entry.destination = destination
        entry.wikiEmbed = wikiEmbed
        entry.displayDestination = document.imageDestination(destination, wikiEmbed)
                + (wikiEmbed && attributes.invert ? "#invert" : "")
        entry.linkDestination = linkDestination || ""
        entry.invert = !!attributes.invert || /#invert$/.test(destination)
        entry.label = label
        images.push(entry)
        return "<portlight-image-" + index + ">"
    }

    function resolveImage(entry) {
        if (!document.relativePath)
            return ""
        return document.previewImageUrl(entry.destination, entry.wikiEmbed, loadRemoteImages, fileIndex)
    }

    function indentedWidth(availableWidth, listDepth) {
        // Qt's rich text layout indents each list level by 40 pixels.
        return Math.max(1, availableWidth - listDepth * 40)
    }

    function imageSize(image, entry, availableWidth) {
        var maxWidth = indentedWidth(availableWidth, entry.listDepth)
        var requestedWidth = entry.width || (image ? image.implicitWidth : maxWidth)
        var width = Math.min(maxWidth, requestedWidth)
        // Use a stable 4:3 estimate when intrinsic dimensions are unavailable.
        var height = width * 0.75
        if (entry.height)
            height = entry.height * (width / requestedWidth)
        else if (image)
            height = image.implicitHeight * (width / image.implicitWidth)
        return {
            width: Math.max(1, Math.round(width)),
            height: Math.max(1, Math.round(height))
        }
    }

    function animatedImage(entry) {
        return /\.gif(?:[?#]|$)/i.test(entry.destination)
    }

    function renderChildren(nodes, parentType, listDepth, images, strikeTaskText, linkDestination) {
        var result = ""
        for (var i = 0; i < nodes.length; ++i) {
            var node = nodes[i]
            var content = renderNode(node, parentType, listDepth, images,
                                     strikeTaskText && node.type === "paragraph", linkDestination)
            result += strikeTaskText && !node.block ? "<s>" + content + "</s>" : content
        }
        return result
    }

    function renderNode(node, parentType, listDepth, images, strikeParagraph, linkDestination) {
        if (node.type === "text")
            return escapeHtml(node.text)
        if (node.type === "hardBreak" || node.type === "softBreak")
            return "<br/>"
        if (node.type === "thematicBreak")
            return "<hr/>"
        if (node.type === "image")
            return renderImage(node, images, listDepth, linkDestination)

        var attributes = node.attributes || {}
        var isTask = node.type === "listItem" && attributes.task
        var isList = node.type === "orderedList" || node.type === "unorderedList"
        if (node.type === "link")
            linkDestination = attributes.destination
        var content = renderChildren(node.children || [], node.type, listDepth + (isList ? 1 : 0), images,
                                     isTask && attributes.checked, linkDestination)
        if (strikeParagraph)
            content = "<s>" + content + "</s>"
        var tags = {
            paragraph: "p", emphasis: "em", strong: "strong", strikethrough: "s",
            orderedList: "ol", unorderedList: "ul", listItem: "li", inlineCode: "code",
            codeBlock: "pre", quote: "blockquote"
        }
        var tag = tags[node.type]
        var style = ""
        if (node.type === "heading")
            tag = "h" + attributes.level
        if (isTask) {
            // The checkbox is the marker. Only nested task rows need a list indent.
            if (parentType === "unorderedList") {
                tag = "div"
                style = "-qt-block-indent:" + (listDepth - 1) + ";"
            }
            var icon = attributes.checked ? checkedTaskIcon : openTaskIcon
            var checkbox = "<a href='task:" + attributes.taskOffset
                    + "' style='text-decoration:none'>" + icon + "&nbsp;</a>"
            // Keep the first paragraph of a loose task item as compact as a tight item.
            if (content.indexOf("<p>") === 0)
                content = "<p style='" + style + "margin-top:0;margin-bottom:0'>"
                        + checkbox + content.substring(3)
            else
                content = checkbox + content
        }
        if (node.type === "orderedList")
            return "<ol start='" + attributes.start + "'>" + content + "</ol>"
        if (!tag)
            return content
        return "<" + tag + (style ? " style='" + style + "'" : "") + ">" + content + "</" + tag + ">"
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
        var attachmentKind = ({ attachVault: "vault", attachGallery: "gallery", attachUrl: "external" })[command]
        if (attachmentKind)
            activeInput.flush()
        var draft = activeInput.committedText
        var start = activeInput.selectionStart
        var end = activeInput.selectionEnd
        if (toolbarSelection && toolbarSelection.input === activeInput && toolbarSelection.text === draft) {
            start = toolbarSelection.start
            end = toolbarSelection.end
        }

        if (attachmentKind) {
            var sourceStart = document.sourcePosition(activeInput.sourceStart, activeInput.sourceLength, start)
            var sourceEnd = document.sourcePosition(activeInput.sourceStart, activeInput.sourceLength, end)
            finishEditing()
            attachmentInsertionRequested(attachmentKind, sourceStart, sourceEnd)
            return
        }

        if (command === "bold" || command === "italic" || command === "strike" || command === "inlineCode") {
            var marker = "*"
            if (command === "bold")
                marker = "**"
            else if (command === "strike")
                marker = "~~"
            var selected = draft.substring(start, end)
            var padding = 0
            if (command === "inlineCode") {
                var runs = selected.match(/`+/g) || []
                marker = "`"
                for (var r = 0; r < runs.length; ++r) {
                    while (marker.length <= runs[r].length)
                        marker += "`"
                }
                if (selected.length && (selected.charAt(0) === "`" || selected.charAt(selected.length - 1) === "`")) {
                    selected = " " + selected + " "
                    padding = 1
                }
            }
            activeInput.replaceRange(start, end, marker + selected + marker,
                         start + marker.length + padding, end + marker.length + padding)
            return
        }

        var lineStart = start === 0 ? 0 : draft.lastIndexOf("\n", start - 1) + 1
        var lastPosition = end > start && draft.charAt(end - 1) === "\n" ? end - 1 : end
        var lineEnd = draft.indexOf("\n", lastPosition)
        if (lineEnd < 0)
            lineEnd = draft.length
        var lines = draft.substring(lineStart, lineEnd).split("\n")
        var originalLength = lineEnd - lineStart
        if (command === "codeBlock") {
            var content = lines.join("\n")
            var fences = content.match(/`+/g) || []
            var fence = "```"
            for (var f = 0; f < fences.length; ++f) {
                while (fence.length <= fences[f].length)
                    fence += "`"
            }
            var wrapped = fence + "\n" + content + "\n" + fence
            activeInput.replaceRange(lineStart, lineEnd, wrapped,
                                     lineStart + fence.length + 1,
                                     lineStart + fence.length + 1 + content.length)
            return
        } else if (command === "quote") {
            var unquote = lines.every(function(line) { return /^ {0,3}>/.test(line) })
            for (var q = 0; q < lines.length; ++q)
                lines[q] = unquote ? lines[q].replace(/^( {0,3})> ?/, "$1") : "> " + lines[q]
        } else if (/^heading[1-6]$/.test(command)) {
            lineEnd = draft.indexOf("\n", lineStart)
            if (lineEnd < 0)
                lineEnd = draft.length
            lines = [draft.substring(lineStart, lineEnd)]
            originalLength = lineEnd - lineStart
            lines[0] = lines[0].replace(/^ {0,3}#{1,6}(?:[ \t]+|$)/, "")
            lines[0] = "######".substring(0, Number(command.slice(-1))) + " " + lines[0]
        } else {
            var matches = []
            var remove = true
            for (var i = 0; i < lines.length; ++i) {
                var match = activeInput.listMarker(lines[i])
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

        delegate: ListItem {
            id: row
            property var region: modelData
            readonly property int scrollRegionIndex: index
            property bool editing: preview.activeRegionId === region.id
            property int imageRevision: 0
            property var contextImage: null
            readonly property var content: {
                if (!preview.document.relativePath)
                    return { markup: "", images: [] }
                var images = []
                var markup = preview.renderChildren(region.children, "", 0, images)
                return { markup: markup, images: images }
            }
            width: ListView.view.width
            contentHeight: editing ? Math.max(Theme.itemSizeMedium, editorLoader.height) : rendered.height
            openMenuOnPressAndHold: false

            menu: ContextMenu {
                id: imageMenu
                onClosed: row.contextImage = null

                MenuLabel {
                    visible: row.contextImage && row.contextImage.destination
                    text: row.contextImage ? row.contextImage.destination : ""
                }
                MenuItem {
                    text: qsTr("Edit source")
                    onClicked: if (row.contextImage) preview.editImageSource(row.contextImage)
                }
                MenuItem {
                    text: qsTr("Resize image")
                    onClicked: if (row.contextImage) preview.imageResizeRequested(row.contextImage)
                }
                MenuItem {
                    text: qsTr("Copy image path")
                    enabled: !!row.contextImage && row.contextImage.destination.length > 0
                    onClicked: {
                        if (!row.contextImage)
                            return
                        var path = row.contextImage.destination
                        Clipboard.text = path
                        Notices.show(qsTr("Copied image path: %1").arg(path), Notice.Short, Notice.Top)
                    }
                }
                MenuItem {
                    text: qsTr("Remove image")
                    onClicked: {
                        if (row.contextImage)
                            preview.imageRemoveRequested(row.contextImage,
                                                         imageOverlays.itemAt(row.contextImage.imageIndex))
                    }
                }
            }

            TextEdit {
                id: rendered
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !row.editing
                text: {
                    // Repeater.itemAt() itself has no change notification.
                    var revision = row.imageRevision
                    var availableWidth = width
                    var images = row.content.images
                    return row.content.markup.replace(/<portlight-image-(\d+)>/g, function(tag, index) {
                        var entry = images[Number(index)]
                        var overlay = imageOverlays.itemAt(Number(index))
                        var image = overlay ? overlay.stillImage : null
                        if (image && image.status === Image.Ready && image.implicitWidth > 0) {
                            var size = preview.imageSize(image, entry, availableWidth)
                            return "<a href='preview-image:" + index + "'><img src='" + preview.transparentImage
                                    + "' width='" + size.width + "' height='" + size.height + "'/></a>"
                        }
                        var label = entry.label
                        if (overlay && (overlay.gifFailed || image.status === Image.Error)) {
                            var unavailable = qsTr("Image unavailable or unsupported")
                            label = label ? unavailable + ": " + label : unavailable
                        }
                        if (!label)
                            label = overlay && (overlay.gifLoading || image.status === Image.Loading)
                                    ? qsTr("Loading image…") : qsTr("Image unavailable")
                        return "<a href='preview-image:" + index + "' style='text-decoration:none;color:"
                                + Theme.secondaryColor + "'>" + preview.escapeHtml(label) + "</a>"
                    })
                }
                textFormat: TextEdit.RichText
                wrapMode: TextEdit.Wrap
                readOnly: true
                activeFocusOnPress: false
                color: Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium

                MouseArea {
                    anchors.fill: parent
                    property bool held: false
                    onPressed: held = false
                    function editRegion(x, y) {
                        if (parser.parsing)
                            return
                        var position = rendered.positionAt(x, y)
                        var children = row.region.children
                        var preformatted = children.length === 1 && children[0].type === "codeBlock"
                        var anchor = parser.sourcePositionForPreview(row.region.sourceStart,
                                row.region.sourceLength, rendered.textDocument, position, preformatted)
                        preview.selectRegion(row.region, anchor)
                    }

                    onClicked: {
                        if (held)
                            return
                        var link = rendered.linkAt(mouse.x, mouse.y)
                        var task = /^task:(\d+)$/.exec(link)
                        var image = /^preview-image:(\d+)$/.exec(link)
                        if (task) {
                            preview.toggleTask(row.region, Number(task[1]))
                        } else if (image && !parser.parsing) {
                            var entry = row.content.images[Number(image[1])]
                            var url = entry ? preview.resolveImage(entry) : ""
                            if (entry && (url || entry.linkDestination))
                                preview.imageActivated(url, entry.label, entry.linkDestination, entry.invert)
                            else
                                editRegion(mouse.x, mouse.y)
                        } else {
                            editRegion(mouse.x, mouse.y)
                        }
                    }
                    onPressAndHold: {
                        held = true
                        var match = /^preview-image:(\d+)$/.exec(rendered.linkAt(mouse.x, mouse.y))
                        if (!match) {
                            editRegion(mouse.x, mouse.y)
                            return
                        }
                        var index = Number(match[1])
                        var entry = row.content.images[index]
                        if (!entry)
                            return
                        var anchor = parser.sourcePositionForPreview(row.region.sourceStart,
                                row.region.sourceLength, rendered.textDocument, rendered.positionAt(mouse.x, mouse.y))
                        var overlay = imageOverlays.itemAt(index)
                        var target = preview.imageContextTarget(row.region, entry, index,
                                                               overlay ? overlay.stillImage : null,
                                                               rendered.width, anchor)
                        if (target) {
                            row.contextImage = target
                            row.openMenu({})
                        }
                    }
                }
            }

            Repeater {
                id: imageOverlays
                model: row.content.images
                onItemAdded: ++row.imageRevision
                onItemRemoved: ++row.imageRevision
                delegate: Item {
                    id: imageOverlay
                    property alias stillImage: stillImage
                    property var entry: modelData
                    readonly property string imageUrl: {
                        // Keep the displayed image during a rescan. A fresh lookup still checks readiness.
                        var scanRevision = preview.fileIndex ? preview.fileIndex.scanRevision : 0
                        return preview.resolveImage(entry)
                    }
                    property bool animated: preview.animatedImage(entry)
                    property bool inverted: entry.invert && Theme.colorScheme === Theme.LightOnDark
                    readonly property bool gifLoading: gif.status === GifSource.Loading
                    readonly property bool gifFailed: gif.status === GifSource.Error
                    property rect imageRect: {
                        var text = rendered.text
                        var layoutWidth = rendered.width
                        var layoutHeight = rendered.height
                        var revision = row.imageRevision
                        return parser.previewImageRect(rendered.textDocument, index)
                    }
                    x: rendered.x + imageRect.x
                    y: rendered.y + imageRect.y
                    width: imageRect.width
                    height: imageRect.height
                    visible: !row.editing && width > 0 && height > 0
                    GifSource {
                        id: gif
                        source: imageOverlay.animated ? imageOverlay.imageUrl : ""
                        onChanged: {
                            if (status === GifSource.Error)
                                preview.document.reportImageStatus(imageOverlay.entry.destination, false)
                        }
                    }
                    Image {
                        id: stillImage
                        anchors.fill: parent
                        source: imageOverlay.animated ? gif.fileUrl : imageOverlay.imageUrl
                        sourceSize.width: preview.imageDecodeLimit
                        sourceSize.height: preview.imageDecodeLimit
                        fillMode: Image.Stretch
                        asynchronous: true
                        visible: !effects.item || effects.item.showStill
                        onStatusChanged: {
                            if (status === Image.Ready || status === Image.Error)
                                preview.document.reportImageStatus(imageOverlay.entry.destination,
                                                                   status === Image.Ready)
                        }
                    }
                    Loader {
                        id: effects
                        anchors.fill: parent
                        active: imageOverlay.visible && (imageOverlay.animated || imageOverlay.inverted)
                        sourceComponent: Component {
                            Item {
                                property bool showStill: (!imageOverlay.animated || animation.status === Image.Error)
                                                         && (!imageOverlay.inverted || inversion.status === ShaderEffect.Error)
                                AnimatedImage {
                                    id: animation
                                    anchors.fill: parent
                                    visible: imageOverlay.animated && status !== Image.Error
                                             && (!imageOverlay.inverted || inversion.status === ShaderEffect.Error)
                                    source: gif.fileUrl
                                    fillMode: Image.Stretch
                                    playing: preview.pageActive && !row.editing
                                    cache: false
                                }
                                ImageInversion {
                                    id: inversion
                                    anchors.fill: parent
                                    visible: imageOverlay.inverted && status !== ShaderEffect.Error
                                    source: imageOverlay.animated && animation.status !== Image.Error
                                            ? animation : stillImage
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: animationNotice.height + 2 * Theme.paddingSmall
                                    color: "#b0000000"
                                    visible: (imageOverlay.animated && animation.status === Image.Error)
                                             || (imageOverlay.inverted && inversion.status === ShaderEffect.Error)
                                    Label {
                                        id: animationNotice
                                        anchors.centerIn: parent
                                        width: parent.width - 2 * Theme.paddingSmall
                                        text: imageOverlay.animated && animation.status === Image.Error
                                              ? qsTr("Animation unavailable") : qsTr("Image inversion unavailable")
                                        color: "white"
                                        truncationMode: TruncationMode.Fade
                                    }
                                }
                            }
                        }
                    }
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
    }

    Rectangle {
        id: scrollIndicator
        readonly property var regionOffsets: buildRegionOffsets(parser.root.children,
            Math.max(1, regionList.width - 2 * Theme.horizontalPageMargin), Theme.fontSizeMedium)
        readonly property real progress: scrollProgress()

        anchors.right: regionList.right
        anchors.rightMargin: Math.round(Theme.paddingSmall / 2)
        y: regionList.y + (regionList.height - height) * Math.max(0, progress)
        width: Math.max(2, Math.round(Theme.paddingSmall / 3))
        height: Math.min(Theme.itemSizeExtraSmall, regionList.height / 4)
        radius: width / 2
        color: Theme.highlightColor
        opacity: regionList.moving && progress >= 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        function buildRegionOffsets(regions, availableWidth, fontSize) {
            var offsets = [0]
            for (var i = 0; i < regions.length; ++i) {
                var height = estimateNodesHeight(regions[i].children, availableWidth, fontSize, 0)
                offsets.push(offsets[i] + Math.max(fontSize, height) + regionList.spacing)
            }
            return offsets
        }

        function estimateNodesHeight(nodes, availableWidth, fontSize, listDepth) {
            var height = 0
            for (var i = 0; i < nodes.length; ++i)
                height += estimateNodeHeight(nodes[i], availableWidth, fontSize, listDepth)
            return height
        }

        function estimateNodeHeight(node, availableWidth, fontSize, listDepth) {
            var type = node.type
            var lineHeight = fontSize * 1.25
            if (type === "text") {
                var lines = node.text.split("\n")
                var charsPerLine = Math.max(1, preview.indentedWidth(availableWidth, listDepth) / (fontSize / 2))
                var lineCount = 0
                for (var i = 0; i < lines.length - 1; ++i)
                    lineCount += Math.max(1, Math.ceil(lines[i].length / charsPerLine))
                return (lineCount + lines[lines.length - 1].length / charsPerLine) * lineHeight
            }
            if (type === "softBreak" || type === "hardBreak" || type === "thematicBreak")
                return lineHeight
            if (type === "image") {
                var attributes = node.attributes
                if (!preview.loadRemoteImages && /^https?:\/\//i.test(attributes.destination))
                    return lineHeight
                return preview.imageSize(null, preview.imageLayout(attributes, listDepth), availableWidth).height
            }

            var children = node.children || []
            if (type === "heading") {
                var scale = [2, 1.5, 1.25, 1, 0.85, 0.75][node.attributes.level - 1] || 1
                var headingFont = fontSize * scale
                var headingLine = lineHeight * scale
                var headingHeight = estimateNodesHeight(children, availableWidth, headingFont, listDepth)
                return Math.max(1, Math.ceil(headingHeight / headingLine)) * headingLine + fontSize / 2
            }
            if (type === "orderedList" || type === "unorderedList")
                return estimateNodesHeight(children, availableWidth, fontSize, listDepth + 1)

            var height = estimateNodesHeight(children, availableWidth, fontSize, listDepth)
            if (type === "paragraph" || type === "listItem" || type === "codeBlock")
                return Math.max(1, Math.ceil(height / lineHeight)) * lineHeight
            return height
        }

        function estimatedOffsetAt(y, offsets) {
            var footer = regionList.footerItem
            if (footer && y >= footer.y)
                return offsets[offsets.length - 1]

            var items = regionList.contentItem.children
            for (var i = 0; i < items.length; ++i) {
                var row = items[i]
                var index = row.scrollRegionIndex
                if (index === undefined || index < 0 || index + 1 >= offsets.length)
                    continue
                var span = row.height + regionList.spacing
                if (y >= row.y && y < row.y + span) {
                    var fraction = (y - row.y) / span
                    return offsets[index] + fraction * (offsets[index + 1] - offsets[index])
                }
            }
            return -1
        }

        function scrollProgress() {
            var offsets = regionOffsets
            if (offsets.length <= 1 || (regionList.atYBeginning && regionList.atYEnd))
                return -1
            if (regionList.atYBeginning)
                return 0
            if (regionList.atYEnd)
                return 1

            // Use off-screen estimates and interpolate within the rendered rows at the viewport edges.
            var end = offsets[offsets.length - 1]
            var top = estimatedOffsetAt(regionList.contentY, offsets)
            var bottom = estimatedOffsetAt(regionList.contentY + regionList.height, offsets)
            if (top < 0 || bottom < 0)
                return -1
            var after = Math.max(0, end - bottom)
            return top + after > 0 ? top / (top + after) : 0
        }
    }

    Component {
        id: regionInput

        SourceEditor {
            id: editInput

            document: preview.document
            focusOutBehavior: FocusBehavior.KeepFocus
            // Silica otherwise treats a toolbar press as an outside click.
            softwareInputPanelEnabled: !toolbar.interacting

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
