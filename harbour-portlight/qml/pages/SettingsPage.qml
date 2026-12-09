import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0

Page {
    allowedOrientations: Orientation.All
    id: settingsPage
    property var applicationWindow
    property string statusText: ""
    property var saveDelays: [0, 300, 500, 1000, 2000, 3000, 5000, 10000, 20000, 30000]
    property var vaultPaths: []

    function vaultName(path) {
        var clean = path.replace(/\\+$/, "").replace(/\/+$/, "")
        return clean.substring(Math.max(clean.lastIndexOf("/"), clean.lastIndexOf("\\")) + 1)
    }

    function selectedVaultPath() {
        var configured = applicationWindow.quickNoteVaultPath
        if (configured.length && vaultPaths.indexOf(configured) >= 0) return configured
        if (vaultPaths.indexOf(applicationWindow.vaultPath) >= 0) return applicationWindow.vaultPath
        return vaultPaths.length ? vaultPaths[0] : ""
    }

    Component.onCompleted: {
        try { vaultPaths = JSON.parse(applicationWindow.registeredVaults) }
        catch (error) { vaultPaths = [] }
        if (!applicationWindow.quickNoteVaultPath.length && vaultPaths.length > 1)
            applicationWindow.quickNoteVaultPath = selectedVaultPath()
    }

    function saveDelayLabel(milliseconds) {
        if (milliseconds === 0) return "Instant"
        if (milliseconds < 1000) return milliseconds + " ms"
        return (milliseconds / 1000) + " s"
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height

        PullDownMenu {
            MenuItem {
                text: "About"
                onClicked: pageStack.push(aboutPage)
            }
        }

        Column {
            id: column
            width: settingsPage.width
            PageHeader { title: "Settings" }

            SectionHeader { text: "Quick notes" }
            ComboBox {
                id: quickNoteVaultSelector
                visible: settingsPage.vaultPaths.length > 1
                label: "Save quick notes in"
                currentIndex: Math.max(0, settingsPage.vaultPaths.indexOf(settingsPage.selectedVaultPath()))
                menu: ContextMenu {
                    Repeater {
                        model: settingsPage.vaultPaths
                        MenuItem { text: settingsPage.vaultName(modelData) }
                    }
                }
                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex < settingsPage.vaultPaths.length)
                        settingsPage.applicationWindow.quickNoteVaultPath = settingsPage.vaultPaths[currentIndex]
                }
            }
            ValueButton {
                width: parent.width
                label: "Folder"
                value: settingsPage.applicationWindow.quickNoteFolder.length
                        ? settingsPage.applicationWindow.quickNoteFolder : "Vault root"
                onClicked: pageStack.push(quickNoteFolderPicker)
            }

            SectionHeader { text: "Notes" }
            TextSwitch {
                text: "Load remote images"
                description: "Allow images linked from the internet to load in notes"
                automaticCheck: false
                checked: settingsPage.applicationWindow.loadRemoteImages
                onClicked: settingsPage.applicationWindow.loadRemoteImages
                          = !settingsPage.applicationWindow.loadRemoteImages
            }
            TextSwitch {
                text: "Show editing toolbar"
                description: "Show formatting actions above the keyboard"
                automaticCheck: false
                checked: settingsPage.applicationWindow.showEditingToolbar
                onClicked: settingsPage.applicationWindow.showEditingToolbar = !settingsPage.applicationWindow.showEditingToolbar
            }
            TextSwitch {
                text: "Save notes automatically"
                description: "Save edits after a short pause"
                automaticCheck: false
                checked: settingsPage.applicationWindow.autoSave
                onClicked: settingsPage.applicationWindow.autoSave = !settingsPage.applicationWindow.autoSave
            }
            Slider {
                // width: parent.width
                label: "Save delay"
                // minimumValue: 0
                // maximumValue: settingsPage.saveDelays.length - 1
                // stepSize: 1
                // Component.onCompleted: value = Math.max(0, settingsPage.saveDelays.indexOf(settingsPage.applicationWindow.saveDelay))
                // valueText: settingsPage.saveDelayLabel(settingsPage.saveDelays[Math.round(value)])
                // enabled: settingsPage.applicationWindow.autoSave
                // onReleased: settingsPage.applicationWindow.saveDelay = settingsPage.saveDelays[Math.round(value)]
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: settingsPage.statusText
                visible: text.length > 0
                color: Theme.highlightColor
            }
        }
        VerticalScrollDecorator {}
    }

    Component {
        id: quickNoteFolderPicker
        FolderPickerDialog {
            title: "Choose quick note folder"
            path: settingsPage.selectedVaultPath()
            onAccepted: {
                var original = vault.vaultPath
                var root = settingsPage.selectedVaultPath()
                settingsPage.applicationWindow.captureVaultSwitch = true
                if (!vault.setVaultPath(root)) {
                    settingsPage.applicationWindow.captureVaultSwitch = false
                    settingsPage.statusText = "Choose an accessible vault"
                    return
                }
                var selected = selectedPath.replace(/\/$/, "")
                if (selected === root) {
                    settingsPage.applicationWindow.quickNoteFolder = ""
                    settingsPage.statusText = ""
                    if (original.length) vault.setVaultPath(original)
                    settingsPage.applicationWindow.captureVaultSwitch = false
                    return
                }
                var prefix = root + "/"
                if (selected.indexOf(prefix) !== 0) {
                    settingsPage.statusText = "Choose a folder inside the configured vault"
                    if (original.length) vault.setVaultPath(original)
                    settingsPage.applicationWindow.captureVaultSwitch = false
                    return
                }
                var relative = selected.substring(prefix.length).replace(/\/$/, "")
                var result = vault.listVaultEntries(relative)
                if (!result.ok) {
                    settingsPage.statusText = "Choose an accessible folder inside the vault"
                    if (original.length) vault.setVaultPath(original)
                    settingsPage.applicationWindow.captureVaultSwitch = false
                    return
                }
                settingsPage.applicationWindow.quickNoteFolder = relative
                settingsPage.statusText = ""
                if (original.length) vault.setVaultPath(original)
                settingsPage.applicationWindow.captureVaultSwitch = false
            }
        }
    }

    Component {
        id: aboutPage
        AboutPage {}
    }
}
