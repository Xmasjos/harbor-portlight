import QtQuick 2.0
import Sailfish.Silica 1.0

PullDownMenu {
    id: menu

    property var notePage

    busy: notePage ? (notePage.noteLoading || notePage.parsing) : false

    MenuItem {
        text: "Use source editor"
        visible: notePage && notePage.editorMode !== "source"
        onClicked: notePage.editorMode = "source"
    }

    MenuItem {
        text: "Use preview"
        visible: notePage && notePage.editorMode !== "preview"
        onClicked: {
            notePage.commitTitleEdit()
            notePage.editorMode = "preview"
        }
    }

    MenuItem {
        text: "Save"
        visible: notePage && !notePage.noteLoading && notePage.noteContent !== notePage.savedContent
        onClicked: {
            notePage.commitTitleEdit()
            notePage.saveNote(false)
        }
    }

    MenuLabel {
        text: notePage
              ? ((notePage.noteContent === notePage.savedContent ? "Saved \u00b7 " : "")
                 + (notePage.noteFolder(notePage.notePath) || "Vault root"))
              : ""
    }
}
