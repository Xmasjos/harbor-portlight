import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog

    property var target
    signal resizeAccepted(int widthPixels, int heightPixels)

    allowedOrientations: Orientation.All
    canAccept: !!target && (automaticSize.checked || (widthField.acceptableInput
               && (keepRatio.checked || heightField.acceptableInput)))
    onAccepted: {
        if (automaticSize.checked)
            resizeAccepted(0, 0)
        else
            resizeAccepted(Number(widthField.text), keepRatio.checked ? 0 : Number(heightField.text))
    }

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

            TextSwitch {
                id: automaticSize
                text: qsTr("Automatic size")
                checked: !dialog.target || !dialog.target.width
            }

            TextField {
                id: widthField
                width: parent.width
                enabled: !automaticSize.checked
                label: qsTr("Width (px)")
                placeholderText: qsTr("Image width")
                text: dialog.target && dialog.target.initialWidth > 0 ? String(dialog.target.initialWidth) : ""
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegExpValidator { regExp: /[1-9][0-9]{0,8}/ }
                EnterKey.iconSource: keepRatio.checked ? "image://theme/icon-m-enter-accept" : "image://theme/icon-m-enter-next"
                EnterKey.onClicked: {
                    if (!keepRatio.checked)
                        heightField.forceActiveFocus()
                    else if (dialog.canAccept)
                        dialog.accept()
                }
            }

            TextSwitch {
                id: keepRatio
                text: qsTr("Keep aspect ratio")
                enabled: !automaticSize.checked
                checked: !dialog.target || !dialog.target.height
                onClicked: {
                    if (!checked && dialog.target && dialog.target.naturalRatio > 0
                            && !dialog.target.height && widthField.acceptableInput) {
                        heightField.text = String(Math.max(1, Math.round(Number(widthField.text) * dialog.target.naturalRatio)))
                    }
                }
            }

            TextField {
                id: heightField
                width: parent.width
                visible: !automaticSize.checked && !keepRatio.checked
                label: qsTr("Height (px)")
                placeholderText: qsTr("Image height")
                text: dialog.target && dialog.target.initialHeight > 0 ? String(dialog.target.initialHeight) : ""
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegExpValidator { regExp: /[1-9][0-9]{0,8}/ }
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: if (dialog.canAccept) dialog.accept()
            }
        }

        VerticalScrollDecorator {}
    }
}
