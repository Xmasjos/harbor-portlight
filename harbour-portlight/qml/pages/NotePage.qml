import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All

    property string notePath

    function titleEdited(newTitle) {
        if (markdownDocument.rename(newTitle)) {
            editor.forceActiveFocus()
        } else {
            notePage.showError(markdownDocument.errorString)
            text = markdownDocument.fileName
        }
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
                enabled: markdownDocument
                         && markdownDocument.modified
                         && !markdownDocument.loading
                         && !markdownDocument.saving

                onClicked: markdownDocument.save()
            }
        }

        Column {
            id: column
            width: parent.width
            height: parent.height

            PageHeader {
                id: header

                // title: "Markdown editor"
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
                height: parent.height - header.height - fileNameField.height
                
                placeholderText: "Write your Markdown here..."
                label: "Markdown"

                enabled: markdownDocument && !markdownDocument.loading

                // text: markdownDocument.editorContents
                // text: markdownDocument
                //       ? markdownDocument.editorContents
                //       : ""

                onTextChanged: {
                    if (markdownDocument && !markdownDocument.loading) {
                        markdownDocument.editorContents = text
                    }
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
