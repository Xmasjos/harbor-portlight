import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: editor

    property bool initiallyAutomatic: true
    property bool initiallyKeepAspectRatio: true
    property int initialWidth: 0
    property int initialHeight: 0
    property real naturalRatio: 0
    property bool heightPrepared: false

    readonly property bool automaticSize: sizeMode.currentIndex === 0
    readonly property bool fixedDimensions: sizeMode.currentIndex === 2
    readonly property bool acceptableInput: automaticSize || (widthField.acceptableInput
                                            && (!fixedDimensions || heightField.acceptableInput))
    readonly property int widthPixels: automaticSize ? 0 : Number(widthField.text)
    readonly property int heightPixels: fixedDimensions ? Number(heightField.text) : 0
    signal acceptRequested()

    function focusWidth() {
        widthField.forceActiveFocus()
    }

    ComboBox {
        id: sizeMode
        width: parent.width
        label: qsTr("Size")
        currentIndex: editor.initiallyAutomatic ? 0 : editor.initiallyKeepAspectRatio ? 1 : 2
        menu: ContextMenu {
            MenuItem { text: qsTr("Automatic") }
            MenuItem { text: qsTr("Fixed width") }
            MenuItem {
                text: qsTr("Fixed dimensions")
                onClicked: {
                    if (!editor.heightPrepared && editor.initiallyKeepAspectRatio
                            && editor.naturalRatio > 0 && widthField.acceptableInput) {
                        heightField.text = String(Math.max(1, Math.round(Number(widthField.text) * editor.naturalRatio)))
                    }
                    editor.heightPrepared = true
                }
            }
        }
    }

    Row {
        width: parent.width
        visible: !editor.automaticSize

        TextField {
            id: widthField
            width: editor.fixedDimensions ? parent.width / 2 : parent.width
            label: qsTr("Width (px)")
            placeholderText: qsTr("Image width")
            text: editor.initialWidth > 0 ? String(editor.initialWidth) : ""
            inputMethodHints: Qt.ImhDigitsOnly
            validator: RegExpValidator { regExp: /[1-9][0-9]{0,8}/ }
            EnterKey.iconSource: editor.fixedDimensions ? "image://theme/icon-m-enter-next" : "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: {
                if (editor.fixedDimensions)
                    heightField.forceActiveFocus()
                else if (editor.acceptableInput)
                    editor.acceptRequested()
            }
        }

        TextField {
            id: heightField
            width: parent.width / 2
            visible: editor.fixedDimensions
            label: qsTr("Height (px)")
            placeholderText: qsTr("Image height")
            text: editor.initialHeight > 0 ? String(editor.initialHeight) : ""
            inputMethodHints: Qt.ImhDigitsOnly
            validator: RegExpValidator { regExp: /[1-9][0-9]{0,8}/ }
            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: if (editor.acceptableInput) editor.acceptRequested()
        }
    }
}
