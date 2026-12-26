import QtQuick 2.0
import Sailfish.Silica 1.0


Item {
    id: previewEditor

    property alias text: editor.text
    property string label: "Markdown"
    property bool enabled: false

    signal textEdited(string text)

    TextArea {
        id: editor
        width: parent.width
        height: parent.height
        
        placeholderText: "Write your Markdown here..."
        label: "Markdown"
        enabled: parent.enabled

        onTextChanged: parent.textEdited(text)
    }
}
