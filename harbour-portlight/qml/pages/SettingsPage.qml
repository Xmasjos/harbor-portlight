import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0

Page {
    allowedOrientations: Orientation.All
    id: settingsPage
    property string statusText: ""
    readonly property var saveDelays: [0, 300, 500, 1000, 2000, 3000, 5000, 10000, 20000, 30000]
    property var vaultPaths: []

    function vaultName(path) {
        var clean = path.replace(/\\+$/, "").replace(/\/+$/, "")
        return clean.substring(Math.max(clean.lastIndexOf("/"), clean.lastIndexOf("\\")) + 1)
    }

    function selectedVaultPath() {
        var configured = appWindow.quickNoteVaultPath
        if (configured.length && vaultPaths.indexOf(configured) >= 0) return configured
        if (vaultPaths.indexOf(appWindow.vaultPath) >= 0) return appWindow.vaultPath
        return vaultPaths.length ? vaultPaths[0] : ""
    }

    Component.onCompleted: {
        try { vaultPaths = JSON.parse(appWindow.registeredVaults) }
        catch (error) { vaultPaths = [] }
        if (!appWindow.quickNoteVaultPath.length && vaultPaths.length > 1)
            appWindow.quickNoteVaultPath = selectedVaultPath()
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
                        appWindow.quickNoteVaultPath = settingsPage.vaultPaths[currentIndex]
                }
            }
            ValueButton {
                width: parent.width
                label: "Folder"
                value: appWindow.quickNoteFolder.length ? appWindow.quickNoteFolder : "Vault root"
                onClicked: pageStack.push(quickNoteFolderPicker)
            }

            SectionHeader { text: "Notes" }
            TextSwitch {
                text: "Load remote images"
                description: "Allow images linked from the internet to load in notes"
                automaticCheck: false
                checked: appWindow.loadRemoteImages
                onClicked: appWindow.loadRemoteImages = !appWindow.loadRemoteImages
            }
            TextSwitch {
                text: "Show editing toolbar"
                description: "Show formatting actions above the keyboard"
                automaticCheck: false
                checked: appWindow.showEditingToolbar
                onClicked: appWindow.showEditingToolbar = !appWindow.showEditingToolbar
            }
            TextSwitch {
                text: "Note autosave"
                description: "Save edits after a short pause"
                automaticCheck: false
                checked: appWindow.autoSave
                onClicked: appWindow.autoSave = !appWindow.autoSave
            }

            Slider {
                id: saveDelaySlider
                width: parent.width
                height: Math.max(implicitHeight, Theme.itemSizeSmall)
                enabled: appWindow.autoSave
                opacity: enabled ? 1.0 : Theme.opacityLow
                minimumValue: 0
                maximumValue: settingsPage.saveDelays.length - 1
                stepSize: 1
                animateValue: false
                readonly property int previewDelay: settingsPage.saveDelays[Math.round(sliderValue)]
                valueText: settingsPage.saveDelayLabel(down || saveDelayCommit.running
                                                       ? previewDelay : appWindow.saveDelay)

                function syncPosition() {
                    var delays = settingsPage.saveDelays
                    var savedDelay = appWindow.saveDelay
                    var closest = 0
                    for (var index = 1; index < delays.length; ++index) {
                        if (Math.abs(delays[index] - savedDelay) < Math.abs(delays[closest] - savedDelay))
                            closest = index
                    }
                    value = closest
                }

                Component.onCompleted: syncPosition()
                Connections {
                    target: appWindow
                    onSaveDelayChanged: saveDelaySlider.syncPosition()
                }

                // Silica can update the value in its own release handler, including on a tap.
                onReleased: saveDelayCommit.restart()

                Timer {
                    id: saveDelayCommit
                    interval: 0
                    onTriggered: {
                        if (saveDelaySlider.enabled)
                            appWindow.saveDelay = saveDelaySlider.previewDelay
                        else
                            saveDelaySlider.syncPosition()
                    }
                }
            }

            // Silica's inline caption can create a binding loop in the slider's implicit height.
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Save delay"
                font.pixelSize: Theme.fontSizeSmall
                color: saveDelaySlider.down ? Theme.secondaryHighlightColor : Theme.secondaryColor
                opacity: saveDelaySlider.opacity
            }

            SectionHeader { text: "Theme colors" }
            Grid {
                id: themeColors
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                columns: 3
                spacing: Theme.paddingMedium

                Repeater {
                    model: [
                        { name: "Primary", value: Theme.primaryColor },
                        { name: "Dark primary", value: Theme.darkPrimaryColor },
                        { name: "Light primary", value: Theme.lightPrimaryColor },
                        { name: "Secondary", value: Theme.secondaryColor },
                        { name: "Dark secondary", value: Theme.darkSecondaryColor },
                        { name: "Light secondary", value: Theme.lightSecondaryColor },
                        { name: "Highlight", value: Theme.highlightColor },
                        { name: "Secondary highlight", value: Theme.secondaryHighlightColor },
                        { name: "Highlight dimmer", value: Theme.highlightDimmerColor },
                        { name: "Highlight background", value: Theme.highlightBackgroundColor },
                        { name: "Background glow", value: Theme.backgroundGlowColor },
                        { name: "Error", value: Theme.errorColor },
                        { name: "Hightlight dimmer", value: Theme.highlightDimmerColor },
                        { name: "Overlay background", value: Theme.overlayBackgroundColor }
                    ]
                    Column {
                        width: (themeColors.width - 2 * themeColors.spacing) / 3
                        spacing: Theme.paddingSmall
                        Rectangle {
                            width: Theme.itemSizeSmall
                            height: width
                            color: modelData.value
                            border.color: Theme.secondaryColor
                        }
                        Label {
                            width: parent.width
                            text: modelData.name
                            wrapMode: Text.Wrap
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.primaryColor
                        }
                        Label {
                            text: String(modelData.value)
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                        }
                    }
                }
            }
            TextField {
                label: "test"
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
                appWindow.captureVaultSwitch = true
                if (!vault.setVaultPath(root)) {
                    appWindow.captureVaultSwitch = false
                    settingsPage.statusText = "Choose an accessible vault"
                    return
                }
                var selected = selectedPath.replace(/\/$/, "")
                if (selected === root) {
                    appWindow.quickNoteFolder = ""
                    settingsPage.statusText = ""
                    if (original.length) vault.setVaultPath(original)
                    appWindow.captureVaultSwitch = false
                    return
                }
                var prefix = root + "/"
                if (selected.indexOf(prefix) !== 0) {
                    settingsPage.statusText = "Choose a folder inside the configured vault"
                    if (original.length) vault.setVaultPath(original)
                    appWindow.captureVaultSwitch = false
                    return
                }
                var relative = selected.substring(prefix.length).replace(/\/$/, "")
                var result = vault.listVaultEntries(relative)
                if (!result.ok) {
                    settingsPage.statusText = "Choose an accessible folder inside the vault"
                    if (original.length) vault.setVaultPath(original)
                    appWindow.captureVaultSwitch = false
                    return
                }
                appWindow.quickNoteFolder = relative
                settingsPage.statusText = ""
                if (original.length) vault.setVaultPath(original)
                appWindow.captureVaultSwitch = false
            }
        }
    }

    Component {
        id: aboutPage
        AboutPage {}
    }
}
