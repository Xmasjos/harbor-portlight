import QtQuick 2.6
import Sailfish.Silica 1.0
import harbour.portlight 1.0
import "../components"

Page {
    id: notePage

    property string noteVault
    property string notePath
    property string noteHeading: ""
    property var fileIndex: null
    property bool usePreview: true
    property bool focusSourceOnOpen: false
    property string notice: ""
    property bool reloadRequested: false
    property bool autoSavePending: false
    property bool renamePending: false
    property int editorPosition: 0

    allowedOrientations: Orientation.All
    backNavigation: !noteDocument.modified && !noteDocument.saving && !renamePending
                    && !(surface.item && surface.item.composing)

    function flush() {
        if (surface.item)
            surface.item.flush()
    }

    function switchEditor() {
        flush()
        if (surface.item)
            editorPosition = surface.item.sourcePosition()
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

        appWindow.currentNote = noteDocument.relativePath || notePath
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
                appWindow.currentNote = relativePath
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
                notePage.notice = ""
                notePage.editorPosition = 0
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
                enabled: noteDocument.modified && !noteDocument.busy && !noteDocument.conflict
                onClicked: notePage.save()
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
                item.start()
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
            initialSourcePosition: notePage.editorPosition
            initialHeading: notePage.noteHeading
            showToolbar: appWindow.showEditingToolbar
            loadRemoteImages: appWindow.loadRemoteImages
            pageActive: notePage.status === PageStatus.Active
            onSourceEditorRequested: notePage.switchEditor()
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
        id: wholeNoteComponent

        SilicaFlickable {
            readonly property bool composing: sourceInput.inputMethodComposing

            contentHeight: Math.max(height, sourceInput.height)
            clip: true

            function start() {
                sourceInput.startEditing(0, noteDocument.editorContents.length,
                                         noteDocument.editorPosition(notePage.editorPosition))
                if (notePage.focusSourceOnOpen) {
                    notePage.focusSourceOnOpen = false
                    sourceInput.forceActiveFocus()
                }
            }

            function flush() {
                sourceInput.flush()
            }

            function sourcePosition() {
                return sourceInput.sourcePosition()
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
