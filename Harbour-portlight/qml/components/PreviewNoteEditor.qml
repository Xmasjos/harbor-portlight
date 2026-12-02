import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: notePreviewEditor

    property string title
    property string text
    property string status
    property string notePath
    property var applicationWindow
    
    signal textEdited(string text)
    signal titleEdited(string title)
    signal linkActivated(string url)

    function isEditing() {
        return editingSessionActive
    }
}
