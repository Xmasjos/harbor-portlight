import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All

    property string notePath
    property string status: ""

    function titleEdited(newTitle) {
        if (markdownDocument.rename(newTitle)) {
            appWindow.currentNote = markdownDocument.filePath
            editor.forceActiveFocus()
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
                    label: "Note filename"
                    placeholderText: "Untitled"
                    
                    EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                    EnterKey.onClicked: notePage.titleEdited(text)
                    onActiveFocusChanged: {
                        if (!activeFocus) notePage.titleEdited(text)
                    }
                }
            }

            TextArea {
                id: editor
                width: parent.width
                height: parent.height - header.height
                
                placeholderText: "Write your Markdown here..."
                label: "Markdown"
                       + (markdownDocument && markdownDocument.modified ? " (pending changes)" : "")
                       + status.length ? " - " + status : ""

                enabled: markdownDocument && !markdownDocument.loading

                onTextChanged: {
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

        onEditorContentsChanged: {
            if (editor.text !== markdownDocument.editorContents)
                editor.text = markdownDocument.editorContents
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
