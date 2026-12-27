import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.portlight 1.0

Item {
    id: previewEditor

    property string text

    MarkdownParser {
        id: parser
        source: previewEditor.text
    }

    SilicaListView {
        anchors.fill: parent
        clip: true
        model: parser.blocks
        spacing: Theme.paddingMedium

        delegate: Item {
            width: ListView.view.width
            height: blockText.implicitHeight

            Text {
                id: blockText
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: modelData.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium
            }
        }

        VerticalScrollDecorator {}
    }

    Text {
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * x
        visible: parser.errorString.length > 0
        text: parser.errorString
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Theme.errorColor
        font.pixelSize: Theme.fontSizeMedium
    }
}
