import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Dialog {
    id: dialog

    property var document
    property var fileIndex
    property int insertionStart
    property int insertionEnd
    property string expectedContents
    property string expectedPath
    property string kind: ""
    readonly property bool embedImage: attachmentType.currentIndex === 1

    signal insertionFailed(string message)

    allowedOrientations: Orientation.All
    canAccept: document && document.externalAttachmentUrl(urlField.text, dialog.embedImage).length > 0
               && (!dialog.embedImage || sizeEditor.acceptableInput)

    onAccepted: {
        var error = document.insertAttachment(insertionStart, insertionEnd, expectedContents,
                                              expectedPath, urlField.text, kind, fileIndex, "", {
            embedImage: dialog.embedImage,
            label: dialog.embedImage ? altField.text : linkField.text,
            width: dialog.embedImage ? sizeEditor.widthPixels : 0,
            height: dialog.embedImage ? sizeEditor.heightPixels : 0
        })
        if (error)
            insertionFailed(error)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: form.height + Theme.paddingLarge

        Column {
            id: form
            width: parent.width

            DialogHeader { title: qsTr("Insert URL") }

            TextField {
                id: urlField
                width: parent.width
                label: qsTr("URL")
                placeholderText: "https://"
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: {
                    if (dialog.embedImage)
                        altField.forceActiveFocus()
                    else
                        linkField.forceActiveFocus()
                }
            }

            ComboBox {
                id: attachmentType
                width: parent.width
                label: qsTr("Insert as")
                currentIndex: 0
                menu: ContextMenu {
                    MenuItem { text: qsTr("Link") }
                    MenuItem { text: qsTr("Image") }
                }
            }

            TextField {
                id: linkField
                width: parent.width
                visible: !dialog.embedImage
                label: qsTr("Link text")
                placeholderText: qsTr("Optional link text")
                text: dialog.expectedContents.substring(dialog.insertionStart, dialog.insertionEnd)
                      .replace(/\s+/g, " ").trim()
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: if (dialog.canAccept) dialog.accept()
            }

            TextField {
                id: altField
                width: parent.width
                visible: dialog.embedImage
                label: qsTr("Alt text")
                placeholderText: qsTr("Optional image description")
                EnterKey.iconSource: sizeEditor.automaticSize ? "image://theme/icon-m-enter-accept"
                                                               : "image://theme/icon-m-enter-next"
                EnterKey.onClicked: {
                    if (!sizeEditor.automaticSize)
                        sizeEditor.focusWidth()
                    else if (dialog.canAccept)
                        dialog.accept()
                }
            }

            ImageSizeEditor {
                id: sizeEditor
                width: parent.width
                visible: dialog.embedImage
                onAcceptRequested: if (dialog.canAccept) dialog.accept()
            }
        }

        VerticalScrollDecorator {}
    }

    Component.onCompleted: urlField.forceActiveFocus()
}
