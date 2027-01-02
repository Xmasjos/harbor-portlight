import QtQuick 2.0
import Sailfish.Silica 1.0

CoverBackground {
    id: coverPage
    property string vaultName: ""
    property string locationText: ""
    signal createNoteRequested()
    signal quickCaptureRequested()

    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.horizontalPageMargin
        spacing: Theme.paddingSmall

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: coverPage.vaultName || "Portlight"
            textFormat: Text.PlainText
            color: Theme.highlightColor
            font.pixelSize: Theme.fontSizeMedium
            truncationMode: TruncationMode.Fade
        }

        Label {
            width: parent.width
            visible: text.length > 0
            horizontalAlignment: Text.AlignHCenter
            text: coverPage.locationText
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeSmall
            maximumLineCount: 2
            wrapMode: Text.Wrap
            truncationMode: TruncationMode.Fade
        }
    }

    CoverActionList {
        id: coverAction

        CoverAction {
            iconSource: "image://theme/icon-cover-new"
            onTriggered: createNoteRequested()
        }
        CoverAction {
            iconSource: "image://theme/icon-cover-favorite"
            onTriggered: quickCaptureRequested()
        }
    }
}
