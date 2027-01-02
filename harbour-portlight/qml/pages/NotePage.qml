import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import harbour.portlight 1.0
import "../components"
import "../components/NoteTemplates.js" as NoteTemplates

Page {
    id: notePage

    property string noteVault
    property string notePath
    property string noteHeading: ""
    property var fileIndex: null
    property bool usePreview: true
    property bool focusSourceOnOpen: false
    property string creationNotice: ""
    property string notice: ""
    property bool reloadRequested: false
    property bool autoSavePending: false
    property bool renamePending: false
    property int pendingViewportPosition: -1

    allowedOrientations: Orientation.All
    backNavigation: !noteDocument.modified && !noteDocument.saving && !renamePending
                    && !(surface.item && surface.item.composing)

    TemplateAvailability {
        id: templateAvailability
        vaultRoot: notePage.noteVault
        active: notePage.status === PageStatus.Active && Qt.application.active
    }

    function flush() {
        if (surface.item)
            surface.item.flush()
    }

    function chooseTemplate() {
        flush()
        var editor = surface.item
        if (!editor || editor.composing || noteDocument.conflict) return
        var range = editor.sourceSelection()
        var contents = noteDocument.editorContents
        var path = noteDocument.relativePath
        appWindow.chooseTemplate(noteVault, qsTr("Insert template"),
            function(templatePath, content) {
                if (surface.item !== editor || noteDocument.conflict
                        || noteDocument.editorContents !== contents || noteDocument.relativePath !== path)
                    return { error: qsTr("The note changed. Reopen the picker to insert the template.") }

                var title = NoteTemplates.titleFromFilename(path)
                var text = NoteTemplates.expand(content, title, new Date())
                        .replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n")
                // An empty template leaves the current selection intact.
                if (text && !editor.replaceSourceSelection(range, text))
                    return { error: qsTr("Unable to insert template") }
            })
    }

    function beginAttachmentInsertion(kind, start, end) {
        var target = {
            kind: kind,
            insertionStart: start,
            insertionEnd: end,
            expectedContents: noteDocument.editorContents,
            expectedPath: noteDocument.relativePath
        }
        if (kind === "vault") {
            var page = notePage
            pageStack.push(vaultFilePicker, {
                fileSelectionCallback: function(path) {
                    page.insertSelectedAttachment(target, path)
                    pageStack.pop(page)
                }
            })
        } else if (kind === "gallery") {
            pageStack.push(galleryImagePicker, { insertionTarget: target })
        } else if (kind === "external") {
            pageStack.push(attachUrlDialog, target)
        }
    }

    function insertSelectedAttachment(target, path) {
        var error = noteDocument.insertAttachment(target.insertionStart, target.insertionEnd,
                                                  target.expectedContents, target.expectedPath,
                                                  path, target.kind, fileIndex,
                                                  appWindow.attachmentFolder(noteVault), {})
        if (error)
            notice = error
    }

    function resizeImage(target, width, height) {
        var error = noteDocument.resizeImage(target.start, target.length, target.imageIndex,
                                             target.expectedContents, target.expectedPath, width, height)
        if (error)
            notice = error
    }

    function requestImageRemoval(target, imageItem) {
        var page = notePage
        var action = function() {
            if (page)
                page.removeImage(target)
        }
        var message = qsTr("Removing image")
        // Missing images and thumbnails leave too little room for the countdown.
        if (imageItem && imageItem.visible && imageItem.width >= 2 * Theme.itemSizeLarge
                && imageItem.height >= Theme.itemSizeMedium)
            Remorse.itemAction(imageItem, message, action)
        else
            Remorse.popupAction(page, message, action)
    }

    function removeImage(target) {
        // A remorse callback can run after the user has left the preview.
        if (status !== PageStatus.Active || !usePreview || !surface.item)
            return
        surface.item.finishEditing()
        var error = noteDocument.removeImage(target.start, target.length, target.imageIndex,
                                             target.expectedContents, target.expectedPath)
        if (error)
            notice = error
    }

    function switchEditor() {
        flush()
        pendingViewportPosition = surface.item ? surface.item.viewportSourcePosition() : -1
        usePreview = !usePreview
    }

    function save() {
        flush()
        if (noteDocument.conflict || !noteDocument.modified || noteDocument.busy)
            return false
        notice = ""
        autoSaveTimer.stop()
        autoSavePending = false
        return noteDocument.save()
    }

    function renameNote() {
        renamePending = fileNameField.text !== noteDocument.fileName
        renameIfReady(false)
    }

    function renameIfReady(deferred) {
        if (noteDocument.conflict)
            renamePending = false
        if (!renamePending || !noteDocument.ready || noteDocument.busy
                || (deferred && status !== PageStatus.Active))
            return

        renamePending = false
        if (noteDocument.rename(fileNameField.text)) {
            if (!deferred || !notice)
                notice = qsTr("Renamed")
        } else {
            fileNameField.text = noteDocument.fileName
        }
    }

    function reloadIfReady() {
        if (reloadRequested && status === PageStatus.Active && !noteDocument.busy) {
            reloadRequested = false
            noteDocument.load()
        }
    }

    function statusText() {
        if (noteDocument.loading)
            return qsTr("Loading")
        if (noteDocument.saving)
            return qsTr("Saving")
        if (renamePending)
            return qsTr("Rename pending")
        if (notice)
            return notice
        if (noteDocument.conflict)
            return noteDocument.fileAvailable ? qsTr("File changed externally") : qsTr("File is unavailable")
        if (noteDocument.modified)
            return qsTr("Unsaved changes")
        return noteDocument.ready ? qsTr("Saved") : ""
    }

    onStatusChanged: {
        if (status !== PageStatus.Active)
            return

        appWindow.setCurrentNoteLocation(noteVault, noteDocument.relativePath || notePath)
        reloadIfReady()
        renameIfReady(true)
    }

    Component.onCompleted: {
        fileIndex = vault.acquireIndex(noteVault)
        noteDocument.open(noteVault, notePath)
    }
    Component.onDestruction: vault.releaseIndex(fileIndex)

    MarkdownDocument {
        id: noteDocument

        onPathChanged: {
            fileNameField.text = fileName
            if (notePage.status === PageStatus.Active)
                appWindow.setCurrentNoteLocation(notePage.noteVault, relativePath)
        }
        onEditorContentsChanged: {
            if (noteDocument.ready && !noteDocument.loading) {
                notePage.notice = ""
                if (appWindow.autoSave && !noteDocument.conflict) {
                    notePage.autoSavePending = true
                    autoSaveTimer.restart()
                }
            }
        }
        onStateChanged: {
            notePage.reloadIfReady()
            notePage.renameIfReady(true)
            if (notePage.autoSavePending && !noteDocument.busy && !autoSaveTimer.running
                    && !noteDocument.conflict)
                autoSaveTimer.restart()
        }
        onLoadingFinished: {
            if (success) {
                fileNameField.text = noteDocument.fileName
                notePage.notice = notePage.creationNotice
                notePage.creationNotice = ""
            }
        }
        onErrorOccurred: notePage.notice = message
    }

    Timer {
        id: autoSaveTimer
        interval: appWindow.saveDelay
        onTriggered: {
            if (!appWindow.autoSave || !noteDocument.modified || noteDocument.conflict) {
                notePage.autoSavePending = false
            } else if (!noteDocument.busy) {
                notePage.notice = ""
                notePage.autoSavePending = false
                noteDocument.save()
            }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: height

        PullDownMenu {
            busy: noteDocument.loading || noteDocument.saving

            MenuItem {
                text: notePage.usePreview ? qsTr("Use source editor") : qsTr("Use preview editor")
                enabled: noteDocument.ready && !noteDocument.loading
                onClicked: notePage.switchEditor()
            }
            MenuItem {
                text: qsTr("Save")
                visible: noteDocument.ready && !noteDocument.conflict
                enabled: noteDocument.modified && !noteDocument.busy && !noteDocument.conflict
                onClicked: notePage.save()
            }
            MenuItem {
                text: qsTr("Insert template")
                visible: noteDocument.ready && !noteDocument.conflict && templateAvailability.available
                enabled: !noteDocument.loading && !!surface.item
                onClicked: notePage.chooseTemplate()
            }
            MenuItem {
                text: qsTr("Save draft as a copy")
                visible: noteDocument.conflict && noteDocument.modified
                enabled: !noteDocument.busy
                onClicked: {
                    notePage.flush()
                    var path = noteDocument.saveCopy()
                    if (path)
                        notePage.notice = qsTr("Draft saved as %1").arg(path)
                }
            }
            MenuItem {
                text: qsTr("Load file from disk")
                visible: (noteDocument.conflict && noteDocument.fileAvailable) || !noteDocument.ready
                enabled: !noteDocument.busy
                onClicked: {
                    notePage.flush()
                    if (noteDocument.modified)
                        pageStack.push(reloadDialog)
                    else
                        noteDocument.load()
                }
            }
        }

        PageHeader {
            id: header

            MouseArea {
                anchors.fill: parent
                enabled: notePage.usePreview && !!surface.item && surface.item.editing
                onClicked: surface.item.finishEditing()
            }

            TextField {
                id: fileNameField
                width: parent.width
                enabled: noteDocument.ready && !noteDocument.loading && !noteDocument.conflict
                label: {
                    var state = notePage.statusText()
                    return state.length ? qsTr("Note filename · %1").arg(state) : qsTr("Note filename")
                }
                placeholderText: qsTr("Untitled")
                onTextChanged: notePage.renamePending = false
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: notePage.renameNote()
                onActiveFocusChanged: {
                    if (activeFocus && notePage.usePreview && surface.item)
                        surface.item.finishEditing()
                    else if (!activeFocus && enabled)
                        notePage.renameNote()
                }
            }
        }

        Loader {
            id: surface
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            active: noteDocument.ready && !noteDocument.loading
            sourceComponent: notePage.usePreview ? previewComponent : wholeNoteComponent
            onLoaded: {
                item.start(notePage.pendingViewportPosition)
                notePage.pendingViewportPosition = -1
                if (notePage.usePreview)
                    notePage.noteHeading = ""
            }
        }
    }

    Component {
        id: previewComponent

        PreviewEditor {
            document: noteDocument
            fileIndex: notePage.fileIndex
            initialHeading: notePage.noteHeading
            showToolbar: appWindow.showEditingToolbar
            loadRemoteImages: appWindow.loadRemoteImages
            pageActive: notePage.status === PageStatus.Active
            onSourceEditorRequested: notePage.switchEditor()
            onAttachmentInsertionRequested: notePage.beginAttachmentInsertion(kind, start, end)
            onImageResizeRequested: pageStack.push(resizeImageDialog, { target: imageTarget })
            onImageRemoveRequested: notePage.requestImageRemoval(imageTarget, imageItem)
            onHeadingNotFound: notePage.notice = qsTr("Linked heading not found")
            onImageActivated: {
                if (linkDestination) {
                    var target = noteDocument.resolvePreviewLink(linkDestination, notePage.fileIndex)
                    if (target.type === "note") {
                        appWindow.openVaultNote(notePage.noteVault, target.path, false, target.heading)
                    } else if (target.type === "image") {
                        pageStack.push(imagePage, { imagePath: target.path, imageSource: target.url })
                    } else if (target.type === "external") {
                        if (!Qt.openUrlExternally(target.url))
                            notePage.notice = qsTr("Unable to open image link")
                    } else if (target.error === "Vault index is not ready") {
                        notePage.notice = qsTr("Vault is still indexing")
                    } else {
                        notePage.notice = qsTr("Unable to open image link")
                    }
                } else {
                    pageStack.push(imagePage, { imagePath: label || source, imageSource: source, invert: invert })
                }
            }
        }
    }

    Component {
        id: imagePage
        ImagePage {}
    }

    Component {
        id: attachUrlDialog
        AttachUrlDialog {
            document: noteDocument
            fileIndex: notePage.fileIndex
            onInsertionFailed: notePage.notice = message
        }
    }

    Component {
        id: resizeImageDialog
        ResizeImageDialog {
            onResizeAccepted: notePage.resizeImage(target, widthPixels, heightPixels)
        }
    }

    Component {
        id: vaultFilePicker
        VaultBrowserPage {
            vaultBrowserPageComponent: vaultFilePicker
            fileSelectionMode: true
            fileSelectionDocument: noteDocument
            fileSelectionIndex: notePage.fileIndex
        }
    }

    Component {
        id: galleryImagePicker
        ImagePickerPage {
            property var insertionTarget

            onSelectedContentPropertiesChanged: {
                if (!insertionTarget || !selectedContentProperties || !selectedContentProperties.filePath)
                    return
                notePage.insertSelectedAttachment(insertionTarget, selectedContentProperties.filePath)
                insertionTarget = null
            }
        }
    }

    Component {
        id: wholeNoteComponent

        SilicaFlickable {
            id: sourceView
            readonly property bool composing: sourceInput.inputMethodComposing

            contentHeight: Math.max(height, sourceInput.height)
            clip: true

            function start(viewportPosition) {
                sourceInput.startEditing(0, noteDocument.editorContents.length, 0)
                if (viewportPosition >= 0) {
                    var top = sourceInput.viewportOffset(sourceView, viewportPosition)
                    contentY = Math.max(0, Math.min(top, contentHeight - height))
                }
                if (notePage.focusSourceOnOpen) {
                    notePage.focusSourceOnOpen = false
                    sourceInput.forceActiveFocus()
                }
            }

            function flush() {
                sourceInput.flush()
            }

            function viewportSourcePosition() {
                return sourceInput.viewportSourcePosition(sourceView)
            }

            function sourceSelection() {
                return sourceInput.sourceSelection()
            }

            function replaceSourceSelection(range, text) {
                var start = noteDocument.editorPosition(range.start)
                var end = noteDocument.editorPosition(range.end)
                var cursor = start + text.length
                return sourceInput.replaceRange(start, end, text, cursor, cursor)
            }

            SourceEditor {
                id: sourceInput
                width: parent.width
                document: noteDocument
            }

            VerticalScrollDecorator {}
        }
    }

    Component {
        id: reloadDialog

        Dialog {
            onAccepted: notePage.reloadRequested = true

            DialogHeader {
                title: qsTr("Discard draft and load file?")
                acceptText: qsTr("Load file")
                cancelText: qsTr("Keep draft")
            }
        }
    }
}
