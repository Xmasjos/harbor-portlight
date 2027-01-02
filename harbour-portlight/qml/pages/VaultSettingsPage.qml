import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0

Page {
    id: vaultSettingsPage
    allowedOrientations: Orientation.All
    property string vaultRoot
    readonly property var vaultPaths: appWindow.registeredVaultPaths()
    readonly property var attachmentPreferences: appWindow.attachmentPreferences(vaultRoot)
    readonly property var attachmentLocations: ["root", "note", "subfolder", "vaultFolder"]
    readonly property string templateFolder: appWindow.templateFolder(vaultRoot)
    readonly property bool templatesEnabled: appWindow.templatesEnabled(vaultRoot)
    readonly property bool templateConfigured: templatesEnabled && templateFolder.length > 0
    readonly property var defaultTemplate: appWindow.defaultTemplatePreference(vaultRoot)
    property string templateFolderError: ""

    function saveVaultName() {
        if (vaultNameField.text === appWindow.vaultName(vaultRoot)) return
        appWindow.setVaultName(vaultRoot, vaultNameField.text)
        vaultNameField.text = appWindow.vaultName(vaultRoot)
    }

    function selectVault(path) {
        if (path === vaultRoot || vaultPaths.indexOf(path) < 0) return
        vaultNameField.focus = false
        saveVaultName()
        vaultRoot = path
        templateFolderError = ""
        vaultNameField.text = appWindow.vaultName(vaultRoot)
    }

    onStatusChanged: {
        if (status === PageStatus.Deactivating)
            saveVaultName()
    }

    function normalizedAttachmentFolder(text, vaultRelative) {
        var path = text.trim()
        if (!vaultRelative && path.charAt(0) === "/") return ""
        if (vaultRelative) path = path.replace(/^\/+/, "")
        path = path.replace(/\/+$/, "")
        if (!path.length || /(?:^|\/)(?:\.{1,2}|\.obsidian)(?:\/|$)/i.test(path)
                || /[\\\x00-\x1f]/.test(path) || path.indexOf("//") >= 0)
            return ""
        return vaultRelative ? "/" + path : path
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height

        Column {
            id: column
            width: parent.width
            PageHeader {
                title: qsTr("Vault settings")
                description: vaultSettingsPage.vaultPaths.length > 1
                             ? "" : appWindow.vaultName(vaultSettingsPage.vaultRoot)
            }

            ComboBox {
                width: parent.width
                visible: vaultSettingsPage.vaultPaths.length > 1
                label: qsTr("Vault")
                currentIndex: vaultSettingsPage.vaultPaths.indexOf(vaultSettingsPage.vaultRoot)
                menu: ContextMenu {
                    Repeater {
                        model: vaultSettingsPage.vaultPaths
                        MenuItem {
                            text: appWindow.vaultName(modelData)
                            onClicked: vaultSettingsPage.selectVault(modelData)
                        }
                    }
                }
            }

            TextField {
                id: vaultNameField
                width: parent.width
                label: qsTr("Vault name")
                placeholderText: label
                description: qsTr("Leave empty to use the folder name")
                text: appWindow.vaultName(vaultSettingsPage.vaultRoot)
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: {
                    vaultSettingsPage.saveVaultName()
                    focus = false
                }
                onActiveFocusChanged: {
                    if (!activeFocus)
                        vaultSettingsPage.saveVaultName()
                }
            }

            SectionHeader { text: qsTr("Attachments") }
            ComboBox {
                id: attachmentLocationSelector
                label: qsTr("Save attachments in")
                function selectedIndex() {
                    var index = vaultSettingsPage.attachmentLocations.indexOf(vaultSettingsPage.attachmentPreferences.location)
                    return index < 0 ? 1 : index
                }
                currentIndex: selectedIndex()
                Connections {
                    target: vaultSettingsPage
                    onAttachmentPreferencesChanged: attachmentLocationSelector.currentIndex = attachmentLocationSelector.selectedIndex()
                }
                menu: ContextMenu {
                    Repeater {
                        model: [qsTr("Vault root"), qsTr("Same folder as current note"),
                                qsTr("Subfolder of current folder"), qsTr("Specified vault folder")]
                        MenuItem {
                            text: modelData
                            onClicked: appWindow.setAttachmentPreference(vaultSettingsPage.vaultRoot,
                                                                         "location", vaultSettingsPage.attachmentLocations[index])
                        }
                    }
                }
            }
            ValueButton {
                width: parent.width
                visible: vaultSettingsPage.attachmentPreferences.location === "subfolder"
                         || vaultSettingsPage.attachmentPreferences.location === "vaultFolder"
                label: qsTr("Folder")
                value: vaultSettingsPage.attachmentPreferences[vaultSettingsPage.attachmentPreferences.location] || ""
                onClicked: pageStack.push(attachmentFolderDialog, {
                    vaultRoot: vaultSettingsPage.vaultRoot,
                    folderKind: vaultSettingsPage.attachmentPreferences.location,
                    initialFolder: value
                })
            }

            SectionHeader { text: qsTr("Templates") }
            TextSwitch {
                text: qsTr("Enable templates")
                automaticCheck: false
                checked: vaultSettingsPage.templatesEnabled
                onClicked: {
                    appWindow.setTemplatesEnabled(vaultSettingsPage.vaultRoot, !checked)
                    vaultSettingsPage.templateFolderError = ""
                }
            }
            ValueButton {
                width: parent.width
                label: qsTr("Template folder")
                enabled: vaultSettingsPage.templatesEnabled
                value: {
                    var folder = vaultSettingsPage.templateFolder
                    if (folder === ".") return qsTr("Vault root")
                    return folder || qsTr("None")
                }
                onClicked: pageStack.push(templateFolderPicker, { vaultRoot: vaultSettingsPage.vaultRoot })
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text.length > 0
                color: Theme.highlightColor
                wrapMode: Text.Wrap
                text: vaultSettingsPage.templateFolderError || (vaultSettingsPage.templateConfigured
                      ? qsTr("Template actions appear when this folder or a subfolder contains a readable Markdown file.")
                      : "")
            }
            TextSwitch {
                text: qsTr("Use default template")
                description: qsTr("Apply a template when creating a new note")
                automaticCheck: false
                enabled: vaultSettingsPage.templateConfigured
                checked: vaultSettingsPage.defaultTemplate.enabled
                onClicked: appWindow.setDefaultTemplatePreference(
                               vaultSettingsPage.vaultRoot, "enabled", !checked)
            }
            ValueButton {
                width: parent.width
                label: qsTr("Default template")
                value: vaultSettingsPage.defaultTemplate.path || qsTr("Select template")
                enabled: vaultSettingsPage.templateConfigured && vaultSettingsPage.defaultTemplate.enabled
                onClicked: {
                    var root = vaultSettingsPage.vaultRoot
                    appWindow.chooseTemplate(root, qsTr("Default template for new notes"), function(path) {
                        appWindow.setDefaultTemplatePreference(root, "path", path)
                    })
                }
            }
        }
        VerticalScrollDecorator {}
    }

    Component {
        id: templateFolderPicker
        FolderPickerDialog {
            property string vaultRoot
            title: qsTr("Choose template folder")
            path: vaultRoot
            onAccepted: {
                var root = vaultRoot.replace(/\/+$/, "")
                var selected = selectedPath.replace(/\/+$/, "")
                var relative = ""
                if (selected === root)
                    relative = "."
                else if (selected.indexOf(root + "/") === 0)
                    relative = selected.substring(root.length + 1)

                if (!relative || !vault.isTemplateFolder(vaultRoot, relative)) {
                    vaultSettingsPage.templateFolderError = qsTr("Choose an accessible folder inside this vault")
                    return
                }
                appWindow.setTemplateFolder(vaultRoot, relative)
                vaultSettingsPage.templateFolderError = ""
            }
        }
    }

    Component {
        id: attachmentFolderDialog
        Dialog {
            id: folderDialog
            allowedOrientations: Orientation.All
            property string vaultRoot
            property string folderKind
            property string initialFolder
            readonly property bool vaultRelative: folderKind === "vaultFolder"
            readonly property string normalizedFolder: vaultSettingsPage.normalizedAttachmentFolder(attachmentFolderField.text, vaultRelative)
            canAccept: normalizedFolder.length > 0
            onAccepted: appWindow.setAttachmentPreference(vaultRoot, folderKind, normalizedFolder)

            SilicaFlickable {
                anchors.fill: parent
                contentHeight: folderForm.height + Theme.paddingLarge
                Column {
                    id: folderForm
                    width: parent.width
                    DialogHeader { title: qsTr("Attachment folder") }
                    TextField {
                        id: attachmentFolderField
                        width: parent.width
                        label: qsTr("Folder path")
                        text: folderDialog.initialFolder
                        placeholderText: folderDialog.vaultRelative ? "/Attachments" : "Attachments"
                        errorHighlight: text.length > 0 && !folderDialog.canAccept
                        description: folderDialog.vaultRelative ? qsTr("Relative to the vault root") : qsTr("Relative to the note's folder")
                        inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                        EnterKey.onClicked: if (folderDialog.canAccept) folderDialog.accept()
                    }
                }
                VerticalScrollDecorator {}
            }
            Component.onCompleted: attachmentFolderField.forceActiveFocus()
        }
    }
}
