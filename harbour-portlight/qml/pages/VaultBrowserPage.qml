import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import "../components"
import "../components/NoteTemplates.js" as NoteTemplates

Page {
    allowedOrientations: Orientation.All
    id: vaultBrowserPage
    property Component vaultBrowserPageComponent
    property string currentFolder: ""
    property string scanStatus: "Loading vault…"
    property string searchQuery: ""
    property bool searchActive: searchQuery.trim().length >= 2
    property bool searchLoading: false
    property bool refreshPending: true
    property bool fileSelectionMode: false
    property var fileSelectionCallback
    property var fileSelectionDocument: null
    property var fileSelectionIndex: null
    property int searchRequestId: 0
    property string pendingTemplateNote: ""
    property string pendingTemplateVault: ""
    property string folderTitle: currentFolder.length
            ? currentFolder.slice(currentFolder.lastIndexOf("/") + 1)
            : (appWindow.vaultName(vault.vaultPath) || "Obsidian notes")
    signal clearSearchRequested()

    ListModel {
        id: notesModel
    }

    function updateNotes(entries, resetPosition) {
        for (var i = notesModel.count - 1; i >= 0; i--) {
            var found = -1
            for (var j = 0; j < entries.length; j++) {
                if (notesModel.get(i).path === entries[j].path) {
                    found = j
                    break
                }
            }
            if (found < 0) notesModel.remove(i)
        }

        for (var target = 0; target < entries.length; target++) {
            var row = -1
            for (var current = target; current < notesModel.count; current++) {
                if (notesModel.get(current).path === entries[target].path) {
                    row = current
                    break
                }
            }
            if (row < 0) notesModel.insert(target, entries[target])
            else {
                if (row !== target) notesModel.move(row, target, 1)
                var entry = entries[target]
                for (var key in entry) {
                    if (notesModel.get(target)[key] !== entry[key])
                        notesModel.setProperty(target, key, entry[key])
                }
            }
        }
        if (resetPosition) positionResetTimer.restart()
    }

    function replaceNotes(entries, resetPosition) {
        notesModel.clear()
        for (var i = 0; i < entries.length; i++) notesModel.append(entries[i])
        if (resetPosition) positionResetTimer.restart()
    }

    function refreshFolder(resetPosition) {
        var result = fileSelectionDocument
                ? fileSelectionDocument.listAttachmentEntries(currentFolder, fileSelectionIndex)
                : vault.listBrowserEntries(currentFolder)
        refreshPending = false
        if (!result.ok) {
            updateNotes([], resetPosition)
            scanStatus = result.error
            console.warn("[VaultBrowserPage] Unable to list vault entries:", result.error)
            return
        }

        var entries = []
        for (var i = 0; i < result.entries.length; i++) {
            var entry = result.entries[i]
            if (!fileSelectionMode && entry.type === "unsupported" && !appWindow.showUnsupportedFiles) continue
            entry.excerpt = entry.excerpt || ""
            entries.push(entry)
        }
        updateNotes(entries, resetPosition)
        scanStatus = entries.length + " items"
    }

    function openImage(path) {
        var source = vault.imageUrl(path)
        if (!source.length) {
            scanStatus = "Unable to open image"
            return
        }

        //TODO: Currently misses the extension in the cover page
        appWindow.setCurrentNoteLocation(vault.vaultPath, path)

        pageStack.push(imagePage, {
            imagePath: path,
            imageSource: source
        })
    }

    function createUntitledNote() {
        var base = currentFolder.length ? currentFolder + "/" : ""
        var created = appWindow.createNoteWithUniqueName(function(suffix) {
            return base + "Untitled" + (suffix ? " " + suffix : "") + ".md"
        }, function(path) { return vault.createNote(path, "") })
        var result = created.result
        if (result.ok) {
            appWindow.openVaultNote(vault.vaultPath, created.path, true)
        } else {
            scanStatus = result.error
            console.warn("[VaultBrowserPage] Unable to create note:", result.error)
        }
    }

    function chooseTemplate() {
        var root = vault.vaultPath
        var folder = currentFolder
        appWindow.chooseTemplate(root, qsTr("Create from template"),
            function(path, content) {
                if (vault.vaultPath !== root)
                    return qsTr("The active vault changed")

                var now = new Date()
                var title = NoteTemplates.initialTitle(path, now)
                if (!title)
                    return qsTr("The template produces an invalid note filename")

                var prefix = folder ? folder + "/" : ""
                var created = appWindow.createNoteWithUniqueName(function(suffix) {
                    return prefix + title + (suffix ? " " + suffix : "") + ".md"
                }, function(destination) {
                    var finalTitle = NoteTemplates.titleFromFilename(destination)
                    return vault.createNote(destination, NoteTemplates.expand(content, finalTitle, now))
                })
                if (!created.result.ok)
                    return created.result.error
                vaultBrowserPage.pendingTemplateVault = root
                vaultBrowserPage.pendingTemplateNote = created.path
                return ""
            })
    }

    Timer {
        interval: 50
        repeat: true
        running: vaultBrowserPage.pendingTemplateNote.length > 0
        onTriggered: {
            if (pageStack.currentPage !== vaultBrowserPage || pageStack.busy) return
            var path = vaultBrowserPage.pendingTemplateNote
            vaultBrowserPage.pendingTemplateNote = ""
            appWindow.openVaultNote(vaultBrowserPage.pendingTemplateVault, path, true)
        }
    }

    function parentFolder(path) {
        var slash = path.lastIndexOf("/")
        return slash < 0 ? "" : path.substring(0, slash)
    }

    function clearSearch() {
        clearSearchRequested()
        searchQuery = ""
        searchTimer.stop()
    }

    function askPath(title, initialText, placeholder, callback, destination, destinationType, properties) {
        properties = properties || ({})
        pageStack.push(pathDialog, {
            dialogTitle: title,
            initialText: initialText,
            pathPlaceholder: placeholder,
            acceptCallback: callback,
            sourcePage: vaultBrowserPage,
            destinationType: destinationType,
            acceptDestination: destination,
            acceptDestinationProperties: properties,
            acceptDestinationAction: PageStackAction.Replace,
            acceptDestinationReplaceTarget: vaultBrowserPage
        })
    }

    function notePath(name) {
        var fileName = name.substring(name.lastIndexOf("/") + 1)
        var dot = fileName.lastIndexOf(".")
        if (dot <= 0 || dot === fileName.length - 1) name += ".md"
        return currentFolder.length ? currentFolder + "/" + name : name
    }

    function deleteNote(path) {
        var result = vault.deleteNote(path)
        if (result.ok) refreshFolder()
        else scanStatus = result.error
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: height

        PullDownMenu {
            busy: vaultBrowserPage.searchLoading
            visible: !vaultBrowserPage.fileSelectionMode

            MenuItem {
                text: "Settings"
                visible: !vaultBrowserPage.fileSelectionMode
                onClicked: pageStack.push(settingsPage)
            }
            MenuItem {
                text: "Create folder"
                visible: !vaultBrowserPage.fileSelectionMode
                onClicked: vaultBrowserPage.askPath("New folder", "", "Folder name or vault path", function(name, dialog) {
                    var path = vaultBrowserPage.currentFolder.length ? vaultBrowserPage.currentFolder + "/" + name : name
                    var result = vault.createFolder(path)
                    if (result.ok) dialog.acceptDestinationInstance.refreshFolder()
                    else dialog.returnToSource(result.error)
                }, vaultBrowserPageComponent, "folder", { currentFolder: vaultBrowserPage.currentFolder })
            }
            MenuItem {
                text: qsTr("Create from template")
                visible: !vaultBrowserPage.fileSelectionMode
                         && appWindow.templateFolder(vault.vaultPath).length > 0
                onClicked: vaultBrowserPage.chooseTemplate()
            }
            MenuItem {
                text: "Create note"
                visible: !vaultBrowserPage.fileSelectionMode
                onClicked: vaultBrowserPage.createUntitledNote()
            }
        }

        Column {
            id: mainColumn
            width: parent.width
            height: parent.height

            Column {
                id: browserHeader
                width: parent.width
                height: implicitHeight
                PageHeader {
                    title: vaultBrowserPage.fileSelectionMode
                            ? qsTr("Choose file") : vaultBrowserPage.folderTitle
                    description: vaultBrowserPage.currentFolder.length ? vaultBrowserPage.currentFolder : "Vault root"
                }
                SearchField {
                    id: searchField
                    width: parent.width
                    visible: !vaultBrowserPage.fileSelectionMode
                    placeholderText: "Search notes"
                    onTextChanged: {
                        vaultBrowserPage.searchRequestId++
                        vaultBrowserPage.searchQuery = text
                        vaultBrowserPage.searchLoading = vaultBrowserPage.searchActive
                        searchTimer.restart()
                    }
                    rightItem: Row {
                        width: implicitWidth
                        IconButton {
                            id: clearSearchButton
                            icon.source: "image://theme/icon-m-clear"
                            enabled: searchField.text.length > 0
                            opacity: enabled ? 1.0 : 0.0
                            Behavior on opacity { FadeAnimation {} }
                            onClicked: searchField.text = ""
                        }
                    }
                }
                Connections {
                    target: vaultBrowserPage
                    onClearSearchRequested: searchField.text = ""
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    text: vaultBrowserPage.scanStatus
                    color: Theme.highlightColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    truncationMode: TruncationMode.Fade
                }
            }

            SilicaListView {
                id: listView
                width: parent.width
                height: parent.height - browserHeader.height
                clip: true
                model: notesModel
                delegate: VaultEntryDelegate {
                    entry: ({ type: type, name: name, path: path, excerpt: excerpt, hasItems: hasItems })
                    width: listView.width
                    searchActive: vaultBrowserPage.searchActive
                    actionsEnabled: !vaultBrowserPage.fileSelectionMode
                    onRenameRequested: {
                        var sourcePath = selectedEntry.path
                        var isFolder = selectedEntry.type === "folder"
                        vaultBrowserPage.askPath(isFolder ? "Rename folder" : "Rename note", sourcePath,
                                     "Name and extension", function(path, dialog) {
                            var result = isFolder ? vault.moveFolder(sourcePath, path)
                                                  : vault.moveNote(sourcePath, path)
                            if (result.ok) dialog.acceptDestinationInstance.refreshFolder()
                            else dialog.returnToSource(result.error)
                        }, vaultBrowserPageComponent, "destination",
                        { currentFolder: vaultBrowserPage.parentFolder(sourcePath) })
                    }
                    onCopyRequested: {
                        pageStack.push(copyFolderPicker, {
                            sourcePath: selectedEntry.path,
                            isFolder: selectedEntry.type === "folder"
                        })
                    }
                    onMoveRequested: {
                        pageStack.push(moveFolderPicker, {
                            sourcePath: selectedEntry.path,
                            isFolder: selectedEntry.type === "folder"
                        })
                    }
                    onDeleteRequested: {
                        if (selectedEntry.type !== "folder") {
                            vaultBrowserPage.deleteNote(selectedEntry.path)
                        } else {
                            var result = vault.deleteFolder(selectedEntry.path)
                            if (result.ok) vaultBrowserPage.refreshFolder()
                            else vaultBrowserPage.scanStatus = result.error
                        }
                    }
                    onActivateRequested: {
                        if (selectedEntry.type === "folder") {
                            pageStack.animatorPush(vaultBrowserPageComponent, {
                                currentFolder: selectedEntry.path,
                                vaultBrowserPageComponent: vaultBrowserPage.vaultBrowserPageComponent,
                                fileSelectionMode: vaultBrowserPage.fileSelectionMode,
                                fileSelectionCallback: vaultBrowserPage.fileSelectionCallback,
                                fileSelectionDocument: vaultBrowserPage.fileSelectionDocument,
                                fileSelectionIndex: vaultBrowserPage.fileSelectionIndex
                            })
                        } else if (vaultBrowserPage.fileSelectionMode) {
                            if (typeof vaultBrowserPage.fileSelectionCallback === "function")
                                vaultBrowserPage.fileSelectionCallback(selectedEntry.path)
                        } else if (selectedEntry.type === "image") {
                            vaultBrowserPage.openImage(selectedEntry.path)
                        } else if (selectedEntry.type === "note") {
                            appWindow.openVaultNote(vault.vaultPath, selectedEntry.path)
                        } else {
                            vaultBrowserPage.scanStatus = "Unsupported file type"
                        }
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }

    Timer {
        id: positionResetTimer
        interval: 1
        onTriggered: listView.positionViewAtBeginning()
    }

    Timer {
        id: searchTimer
        interval: 300
        onTriggered: {
            if (vaultBrowserPage.status !== PageStatus.Active) {
                vaultBrowserPage.refreshPending = true
                vaultBrowserPage.searchLoading = false
                return
            }
            if (!vaultBrowserPage.searchActive) {
                vaultBrowserPage.searchLoading = false
                vaultBrowserPage.refreshFolder(true)
                return
            }

            var query = vaultBrowserPage.searchQuery.trim()
            vaultBrowserPage.refreshPending = false
            vault.searchNotesAsync(query, vaultBrowserPage.searchRequestId)
        }
    }

    Connections {
        target: vault
        onSearchNotesCompleted: {
            if (requestId !== vaultBrowserPage.searchRequestId
                    || query !== vaultBrowserPage.searchQuery.trim()) return
            vaultBrowserPage.searchLoading = false
            if (!result.ok) {
                vaultBrowserPage.replaceNotes([], true)
                vaultBrowserPage.scanStatus = result.error
                console.warn("[VaultBrowserPage] Note search failed:", result.error)
                return
            }
            var matches = result.matches
            for (var i = 0; i < matches.length; i++)
                matches[i].excerpt = matches[i].excerpt || ""
            vaultBrowserPage.replaceNotes(matches, true)
            vaultBrowserPage.scanStatus = matches.length
                    ? matches.length + " matches across vault"
                    : "No matching notes"
            console.debug("[VaultBrowserPage] Note search completed; matches:", matches.length)
        }
    }

    Component {
        id: imagePage
        ImagePage {}
    }

    Component {
        id: settingsPage
        SettingsPage {}
    }

    Component {
        id: copyFolderPicker
        FolderPickerDialog {
            property string sourcePath: ""
            property bool isFolder: false
            title: isFolder ? "Copy folder to" : "Copy note to"
            path: vault.vaultPath

            onAccepted: {
                var root = vault.vaultPath
                var selected = selectedPath.replace(/\/$/, "")
                var destinationFolder
                if (selected === root) {
                    destinationFolder = ""
                } else if (selected.indexOf(root + "/") === 0) {
                    destinationFolder = selected.substring(root.length + 1)
                } else {
                    vaultBrowserPage.scanStatus = "Choose a folder inside the configured vault"
                    return
                }

                var name = sourcePath.substring(sourcePath.lastIndexOf("/") + 1)
                var extension = isFolder ? "" : ".md"
                var base = isFolder ? name : name.replace(/\.md$/i, "")
                var result
                var destination
                if (isFolder) {
                    var copyName = base + " (copy)"
                    destination = destinationFolder.length ? destinationFolder + "/" + copyName : copyName
                    result = vault.copyFolder(sourcePath, destination)
                } else {
                    var created = appWindow.createNoteWithUniqueName(function(suffix) {
                        var copyName = base + " (copy" + (suffix ? " " + suffix : "") + ")" + extension
                        return destinationFolder.length ? destinationFolder + "/" + copyName : copyName
                    }, function(path) { return vault.copyNote(sourcePath, path) })
                    destination = created.path
                    result = created.result
                }
                if (result.ok) {
                    vaultBrowserPage.currentFolder = destinationFolder
                    vaultBrowserPage.refreshFolder(true)
                } else {
                    vaultBrowserPage.scanStatus = result.error
                }
            }
        }
    }

    Component {
        id: moveFolderPicker
        FolderPickerDialog {
            property string sourcePath: ""
            property bool isFolder: false
            title: isFolder ? "Move folder to" : "Move note to"
            path: vault.vaultPath

            onAccepted: {
                var root = vault.vaultPath
                var selected = selectedPath.replace(/\/$/, "")
                var destinationFolder
                if (selected === root) {
                    destinationFolder = ""
                } else if (selected.indexOf(root + "/") === 0) {
                    destinationFolder = selected.substring(root.length + 1)
                } else {
                    vaultBrowserPage.scanStatus = "Choose a folder inside the configured vault"
                    return
                }

                var name = sourcePath.substring(sourcePath.lastIndexOf("/") + 1)
                var destination = destinationFolder.length
                        ? destinationFolder + "/" + name : name
                var result = isFolder ? vault.moveFolder(sourcePath, destination)
                                      : vault.moveNote(sourcePath, destination)
                if (result.ok) {
                    vaultBrowserPage.clearSearch()
                    vaultBrowserPage.currentFolder = destinationFolder
                    vaultBrowserPage.refreshFolder(true)
                } else {
                    vaultBrowserPage.scanStatus = result.error
                }
            }
        }
    }

    Component {
        id: pathDialog
        Dialog {
            id: inputDialog
            property string dialogTitle: ""
            property string initialText: ""
            property string pathPlaceholder: ""
            property var acceptCallback
            property var sourcePage
            property string destinationType: ""
            property alias enteredText: nameField.text
            canAccept: enteredText.trim().length > 0

            function updateDestination() {
                var destinationPage = acceptDestinationInstance
                var value = enteredText.trim()
                if (!destinationPage || !value.length) return
                if (destinationType === "note") {
                    destinationPage.notePath = sourcePage.notePath(value)
                } else if (destinationType === "folder") {
                    destinationPage.currentFolder = sourcePage.currentFolder.length
                            ? sourcePage.currentFolder + "/" + value : value
                } else if (destinationType === "destination") {
                    destinationPage.currentFolder = sourcePage.parentFolder(value)
                }
            }

            function returnToSource(error) {
                sourcePage.scanStatus = error
                acceptDestination = sourcePage
                acceptDestinationAction = PageStackAction.Pop
            }

            onAccepted: {
                var value = enteredText.trim()
                if (value.length) acceptCallback(value, inputDialog)
            }
            onOpened: updateDestination()

            Column {
                width: parent.width
                DialogHeader { title: inputDialog.dialogTitle }
                TextField {
                    id: nameField
                    width: parent.width
                    text: inputDialog.initialText
                    placeholderText: inputDialog.pathPlaceholder
                    label: "Name or path"
                    onTextChanged: inputDialog.updateDestination()
                    EnterKey.onClicked: inputDialog.accept()
                }
            }

            Component.onCompleted: nameField.forceActiveFocus()
        }
    }

    function enterPage() {
        if (!appWindow.configurationReady) return
        if (fileSelectionMode) {
            refreshFolder(true)
            return
        }
        appWindow.currentFolder = currentFolder
        appWindow.setCurrentNoteLocation("", "")
        vault.watchFolder(currentFolder)
        if (refreshPending) refreshTimer.restart()
    }

    Component.onCompleted: {
        if (visible) enterPage()
    }
    onVisibleChanged: {
        if (visible) enterPage()
    }

    onCurrentFolderChanged: {
        if (visible && !fileSelectionMode) appWindow.currentFolder = currentFolder
    }

    Connections {
        target: vault
        onVaultPathChanged: {
            if (appWindow.captureVaultSwitch || vaultBrowserPage.fileSelectionMode) return
            vaultBrowserPage.currentFolder = ""
            vaultBrowserPage.clearSearch()
            vaultBrowserPage.refreshPending = true
            if (vaultBrowserPage.visible && appWindow.configurationReady) vaultBrowserPage.enterPage()
        }
        onFolderChanged: {
            if (appWindow.captureVaultSwitch || vaultBrowserPage.fileSelectionMode) return
            if (!appWindow.configurationReady) return
            if (vaultBrowserPage.searchActive) {
                if (vaultBrowserPage.status === PageStatus.Active) {
                    vaultBrowserPage.searchLoading = true
                    searchTimer.restart()
                }
                else vaultBrowserPage.refreshPending = true
            } else {
                vaultBrowserPage.refreshPending = true
                if (vaultBrowserPage.status === PageStatus.Active) refreshTimer.restart()
            }
        }
    }

    Connections {
        target: vaultBrowserPage.fileSelectionIndex
        onChanged: {
            vaultBrowserPage.refreshPending = true
            if (vaultBrowserPage.status === PageStatus.Active) refreshTimer.restart()
        }
    }

    onStatusChanged: {
        if (status === PageStatus.Active && refreshPending) refreshTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 1
        onTriggered: {
            if (!vaultBrowserPage.visible || !vaultBrowserPage.refreshPending) return
            if (vaultBrowserPage.searchActive) {
                vaultBrowserPage.searchLoading = true
                searchTimer.restart()
            } else {
                vaultBrowserPage.refreshFolder(true)
            }
        }
    }

    Connections {
        target: appWindow
        onConfigurationReadyChanged: if (appWindow.configurationReady && vaultBrowserPage.visible) vaultBrowserPage.enterPage()
        onShowUnsupportedFilesChanged: {
            if (vaultBrowserPage.fileSelectionMode || vaultBrowserPage.searchActive) return
            vaultBrowserPage.refreshPending = true
            if (vaultBrowserPage.status === PageStatus.Active) refreshTimer.restart()
        }
    }
}
