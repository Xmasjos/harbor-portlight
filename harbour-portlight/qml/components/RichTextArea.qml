import QtQuick 2.0
import Sailfish.Silica 1.0

TextArea {
    id: richTextArea

    property int textFormat: TextEdit.RichText

    // shortcut: relies on TextArea's deprecated editor alias; replace if rich-text preedit fails.
    Binding {
        target: richTextArea.editor
        property: "textFormat"
        value: richTextArea.textFormat
    }

    function getText(start, end) {
        return editor.getText(start, end)
    }
}
