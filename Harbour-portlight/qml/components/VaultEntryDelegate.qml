import QtQuick 2.0
import Sailfish.Silica 1.0

ListItem {
    id: entryDelegate
    property var entry
    property bool searchActive: false
    property bool actionsEnabled: true

    signal renameRequested(var selectedEntry)
    signal copyRequested(var selectedEntry)
    signal moveRequested(var selectedEntry)
    signal deleteRequested(var selectedEntry)
    signal activateRequested(var selectedEntry)

    function iconNameForEntry(entry) {
        if (entry.type === "folder") return entry.hasItems ? "icon-m-file-folder" : "icon-m-folder"
        var extension = entry.name.substring(entry.name.lastIndexOf(".") + 1).toLowerCase()
        if (extension === "md" || extension === "markdown") return "icon-m-file-note"
        if (["png", "jpg", "jpeg", "gif", "bmp", "webp", "svg", "heic", "tif", "tiff"].indexOf(extension) >= 0)
            return "icon-m-file-image"
        if (extension === "pdf") return "icon-m-file-pdf"
        if (["doc", "docx", "odt", "rtf"].indexOf(extension) >= 0) return "icon-m-file-formatted"
        if (["ppt", "pptx", "odp", "key"].indexOf(extension) >= 0) return "icon-m-file-presentation"
        if (["xls", "xlsx", "ods", "csv"].indexOf(extension) >= 0) return "icon-m-file-spreadsheet"
        if (["zip", "gz", "bz2", "xz", "7z", "rar", "tar"].indexOf(extension) >= 0)
            return "icon-m-file-compressed"
        if (["mp3", "wav", "ogg", "flac", "m4a", "aac"].indexOf(extension) >= 0)
            return "icon-m-file-audio"
        if (["mp4", "mkv", "avi", "mov", "webm", "m4v"].indexOf(extension) >= 0)
            return "icon-m-file-video"
        return entry.type === "note" ? "icon-m-file-document" : "icon-m-file-other"
    }

    contentHeight: resultColumn.height + 2 * Theme.paddingMedium

    menu: ContextMenu {
        visible: entryDelegate.actionsEnabled
        MenuItem {
            text: "Rename"
            onClicked: entryDelegate.renameRequested(entryDelegate.entry)
        }
        MenuItem {
            text: "Copy"
            onClicked: entryDelegate.copyRequested(entryDelegate.entry)
        }
        MenuItem {
            text: "Move"
            onClicked: entryDelegate.moveRequested(entryDelegate.entry)
        }
        MenuItem {
            text: "Delete"
            onClicked: {
                var entry = entryDelegate.entry
                entryDelegate.remorseDelete(function() {
                    entryDelegate.deleteRequested(entry)
                })
            }
        }
    }

    Column {
        id: resultColumn
        x: Theme.horizontalPageMargin + itemIcon.width + Theme.paddingMedium
        width: parent.width - x - Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        Label {
            width: parent.width
            text: entryDelegate.searchActive ? entryDelegate.entry.path : entryDelegate.entry.name
            truncationMode: TruncationMode.Fade
            color: entryDelegate.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            text: entryDelegate.entry.excerpt || ""
            visible: text.length > 0
            font.pixelSize: Theme.fontSizeExtraSmall
            color: entryDelegate.highlighted ? Theme.highlightColor : Theme.primaryColor
            truncationMode: TruncationMode.Fade
        }
    }

    Image {
        id: itemIcon
        x: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSizeMedium
        height: Theme.iconSizeMedium
        source: "image://theme/" + entryDelegate.iconNameForEntry(entryDelegate.entry)
                + "?" + (entryDelegate.highlighted ? Theme.highlightColor : Theme.primaryColor)
    }

    onClicked: entryDelegate.activateRequested(entryDelegate.entry)
}
