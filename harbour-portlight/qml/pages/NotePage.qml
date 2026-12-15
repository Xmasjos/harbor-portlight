import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All

    property string notePath

    function titleEdited(newTitle) {
        if (markdownDocument.rename(newTitle)) {
            appWindow.currentNote = markdownDocument.filePath
            editor.forceActiveFocus()
        } else {
            notePage.showError(markdownDocument.errorString)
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
                height: parent.height - header.height //- fileNameField.height
                
                placeholderText: "Write your Markdown here..."
                label: "Markdown" //+ 

                enabled: markdownDocument && !markdownDocument.loading

                onTextChanged: {
                    // if (markdownDocument && !markdownDocument.loading) {
                    markdownDocument.editorContents = text
                    // }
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
            if (success)
                notePage.showMessage("Document saved")
            else
                notePage.showError("Could not save document")
        }

        onLoadingFinished: {
            if (success)
                fileNameField.text = markdownDocument.fileName
            else
                notePage.showError("Could not load document")
        }

        onExternalFileChanged: {
            notePage.showMessage("File changed externally")
        }

        onFileDeleted: {
            notePage.showError("File was deleted")
        }

        onErrorOccurred: {
            notePage.showError(message)
        }
    }

    function showMessage(message) {
        console.log(message)
    }

    function showError(message) {
        console.warn(message)
    }
}
