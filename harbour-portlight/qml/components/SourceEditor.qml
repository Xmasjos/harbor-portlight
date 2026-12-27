import QtQuick 2.0
import Sailfish.Silica 1.0


Item {
    id: sourceEditor

    property alias text: editor.text
    property string label: "Markdown"

    signal textEdited(string text)

    TextArea {
        id: editor
        width: parent.width
        height: parent.height
        
        placeholderText: "Write your Markdown here..."
        label: sourceEditor.label
        enabled: parent.enabled

        onTextChanged: {
            if (activeFocus)
                sourceEditor.textEdited(text)
        }
    }
}
