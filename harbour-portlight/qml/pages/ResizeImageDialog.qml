import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Dialog {
    id: dialog

    property var target
    signal resizeAccepted(int widthPixels, int heightPixels)

    allowedOrientations: Orientation.All
    canAccept: !!target && sizeEditor.acceptableInput
    onAccepted: resizeAccepted(sizeEditor.widthPixels, sizeEditor.heightPixels)

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: form.height + Theme.paddingLarge

        Column {
            id: form
            width: parent.width

            DialogHeader { title: qsTr("Resize image") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: dialog.target ? dialog.target.destination : ""
                textFormat: Text.PlainText
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideMiddle
            }

            ImageSizeEditor {
                id: sizeEditor
                width: parent.width
                initiallyAutomatic: !dialog.target || !dialog.target.width
                initiallyKeepAspectRatio: !dialog.target || !dialog.target.height
                initialWidth: dialog.target ? Math.round(dialog.target.initialWidth) : 0
                initialHeight: dialog.target ? Math.round(dialog.target.initialHeight) : 0
                naturalRatio: dialog.target ? dialog.target.naturalRatio : 0
                onAcceptRequested: if (dialog.canAccept) dialog.accept()
            }
        }

        VerticalScrollDecorator {}
    }
}
