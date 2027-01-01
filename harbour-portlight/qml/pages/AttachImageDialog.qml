import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog

    property var document
    property var fileIndex
    property int insertionStart
    property int insertionEnd
    property string expectedContents
    property string expectedPath
    property string kind: ""

    signal insertionFailed(string message)

    allowedOrientations: Orientation.All
    canAccept: document && document.externalImageUrl(urlField.text).length > 0

    onAccepted: {
        var error = document.insertImage(insertionStart, insertionEnd, expectedContents,
                                         expectedPath, urlField.text, kind, fileIndex)
        if (error)
            insertionFailed(error)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: form.height + Theme.paddingLarge

        Column {
            id: form
            width: parent.width

            DialogHeader { title: qsTr("Insert image") }

            TextField {
                id: urlField
                width: parent.width
                label: qsTr("Image URL")
                placeholderText: "https://"
                description: qsTr("Paste a direct image URL")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: if (dialog.canAccept) dialog.accept()
            }
        }

        VerticalScrollDecorator {}
    }

    Component.onCompleted: urlField.forceActiveFocus()
}
