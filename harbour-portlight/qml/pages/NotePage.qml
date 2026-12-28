import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0
import "../components"

Page {
    id: notePage
    allowedOrientations: Orientation.All

    property string notePath
    property string status: ""
    property bool isPreviewEnabled: true

    function titleEdited(newTitle) {
        if (markdownDocument.rename(newTitle)) {
            appWindow.currentNote = markdownDocument.filePath
            if (!isPreviewEnabled) sourceEditor.forceActiveFocus()
        } else {
            notePage.status = markdownDocument.errorString
            text = markdownDocument.fileName
        }
    }

    function noteFolder() {
        var path = markdownDocument.filePath
        var root = vault.vaultPath + "/"

        if (path.indexOf(root) === 0)
            path = path.substring(root.length)

        var lastSlash = path.lastIndexOf("/")
        return lastSlash < 0 ? "Vault root" : path.substring(0, lastSlash)
    }

    function getNoteNameContent() {
        var pending = markdownDocument && markdownDocument.modified ? " (pending changes)" : ""
        var status = notePage.status.length ? " - " + notePage.status : ""

        return "Note filename" + pending + status
    }

    MarkdownDocument {
        id: markdownDocument
        filePath: notePage.notePath
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: height

        PullDownMenu {
            busy: markdownDocument && (markdownDocument.loading || markdownDocument.saving)

            MenuItem {
                text: isPreviewEnabled ? "Use source editor" : "Use preview editor"
                onClicked: notePage.isPreviewEnabled = !notePage.isPreviewEnabled
            }

            MenuItem {
                text: "Save"
                enabled: markdownDocument && markdownDocument.modified && !markdownDocument.busy
                onClicked: markdownDocument.save()
            }

            MenuLabel {
                visible: markdownDocument
                text: (markdownDocument.saved ? "Saved · " : "")
                      + notePage.noteFolder()
            }
        }

        Column {
            id: column
            width: parent.width
            height: parent.height

            PageHeader {
                id: header

                TextField {
                    id: fileNameField
                    width: parent.width

                    text: markdownDocument.fileName
                    label: getNoteNameContent()

                    placeholderText: "Untitled"
                    
                    EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                    EnterKey.onClicked: notePage.titleEdited(text)
                    onActiveFocusChanged: {
                        if (activeFocus && previewEditor && previewEditor.editingRegion)
                            previewEditor.finishEditing()
                        if (!activeFocus)
                            notePage.titleEdited(text)
                    }
                }
            }

            SourceEditor {
                id: sourceEditor

                visible: !isPreviewEnabled
                text: markdownDocument.editorContents

                width: parent.width
                height: parent.height - header.height

                enabled: markdownDocument && !markdownDocument.loading

                onTextEdited: {
                    markdownDocument.editorContents = text
                }
            }

            PreviewEditor {
                id: previewEditor

                visible: isPreviewEnabled
                showToolbar: appWindow.showEditingToolbar
                text: isPreviewEnabled ? markdownDocument.editorContents : ""

                width: parent.width
                height: parent.height - header.height

                onTextEdited: {
                    markdownDocument.editorContents = text
                }
            }
        }

        VerticalScrollDecorator {}
    }

    BusyIndicator {
        anchors.centerIn: parent
        running: markdownDocument && markdownDocument.loading
        size: BusyIndicatorSize.Large
    }

    Connections {
        target: markdownDocument

        onFileNameChanged: {
            fileNameField.text = markdownDocument.fileName
        }

        onSavingFinished: {
            notePage.status = success ? "Document saved" : "Could not save document"
        }

        onLoadingFinished: {
            if (success)
                fileNameField.text = markdownDocument.fileName
            else
                notePage.status = "Could not load document"
        }

        onExternalFileChanged: {
            //TODO: Handle more intrusively - the user needs to make a choice
            notePage.status = "File changed externally"
        }

        onFileDeleted: {
            //TODO: Handle more intrusively - the user needs to make a choice
            notePage.status = "File was deleted"
        }

        onErrorOccurred: {
            notePage.status = message;
        }
    }
}
