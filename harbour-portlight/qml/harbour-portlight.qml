import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import "pages"
import "cover"

ApplicationWindow {
    id: appWindow
    allowedOrientations: Orientation.All
    property string currentFolder: ""
    //TODO: Rename to currentPath
    property string currentNote: ""
    property string currentNoteVault: ""
    property bool configurationReady: false
    property bool captureVaultSwitch: false
    property alias vaultPath: persistedSettings.vaultPath
    property alias registeredVaults: persistedSettings.registeredVaults
    property alias openOnLaunchPath: persistedSettings.openOnLaunchPath
    property alias autoSave: persistedSettings.autoSave
    property alias saveDelay: persistedSettings.saveDelay
    property alias showUnsupportedFiles: persistedSettings.showUnsupportedFiles
    property alias showEditingToolbar: persistedSettings.showEditingToolbar
    property alias loadRemoteImages: persistedSettings.loadRemoteImages
    property alias quickNoteFolder: persistedSettings.quickNoteFolder
    property alias quickNoteVaultPath: persistedSettings.quickNoteVaultPath

    function registeredVaultPaths() {
        try {
            var paths = JSON.parse(registeredVaults)
            return Array.isArray(paths) ? paths : []
        } catch (error) { return [] }
    }

    function defaultVaultName(path) {
        var clean = path.replace(/\\+$/, "").replace(/\/+$/, "")
        return clean.substring(Math.max(clean.lastIndexOf("/"), clean.lastIndexOf("\\")) + 1)
    }

    function vaultName(path) {
        var name = settingsMap(persistedSettings.vaultNames)[path]
        return typeof name === "string" && name.length ? name : defaultVaultName(path)
    }

    function setVaultName(path, name) {
        if (!path.length) return
        var names = settingsMap(persistedSettings.vaultNames)
        name = name.trim()
        if (name === defaultVaultName(path)) name = ""
        if ((names[path] || "") === name) return
        if (name.length)
            names[path] = name
        else
            delete names[path]
        persistedSettings.vaultNames = JSON.stringify(names)
    }

    function openVaultSettings(path) {
        if (path.length)
            pageStack.push(Qt.resolvedUrl("pages/VaultSettingsPage.qml"), { vaultRoot: path })
    }

    function settingsMap(json) {
        try {
            var settings = JSON.parse(json)
            return settings && typeof settings === "object" && !Array.isArray(settings) ? settings : {}
        } catch (error) { return {} }
    }

    function attachmentSettingsByVault() {
        return settingsMap(persistedSettings.attachmentSettings)
    }

    function attachmentPreferences(vaultRoot) {
        var saved = attachmentSettingsByVault()[vaultRoot] || {}
        return {
            location: saved.location || "note",
            subfolder: saved.subfolder || "Attachments",
            vaultFolder: saved.vaultFolder || "/Attachments"
        }
    }

    function setAttachmentPreference(vaultRoot, key, value) {
        if (!vaultRoot.length) return
        var settings = attachmentSettingsByVault()
        var preferences = attachmentPreferences(vaultRoot)
        preferences[key] = value
        settings[vaultRoot] = preferences
        persistedSettings.attachmentSettings = JSON.stringify(settings)
    }

    function templateFolder(vaultRoot) {
        var folder = settingsMap(persistedSettings.templateFolders)[vaultRoot]
        return typeof folder === "string" ? folder : ""
    }

    function setTemplateFolder(vaultRoot, folder) {
        if (!vaultRoot.length) return
        var folders = settingsMap(persistedSettings.templateFolders)
        if (folder.length)
            folders[vaultRoot] = folder
        else
            delete folders[vaultRoot]
        persistedSettings.templateFolders = JSON.stringify(folders)
    }

    function chooseTemplate(vaultRoot, title, applyTemplate) {
        pageStack.push(Qt.resolvedUrl("pages/TemplatePickerPage.qml"), {
            vaultRoot: vaultRoot,
            templateFolder: templateFolder(vaultRoot),
            pickerTitle: title,
            applyTemplate: applyTemplate
        })
    }

    // A leading slash refers to the vault root, not the filesystem root.
    function attachmentFolder(vaultRoot) {
        var preferences = attachmentPreferences(vaultRoot)
        switch (preferences.location) {
        case "root": return "/"
        case "subfolder": return preferences.subfolder
        case "vaultFolder": return preferences.vaultFolder
        default: return "."
        }
    }

    function createNoteWithUniqueName(pathForSuffix, createNote) {
        var suffix = 0
        var path = pathForSuffix(suffix)
        var result = createNote(path)
        while (!result.ok && result.error === "A note with that name already exists" && suffix < 999) {
            suffix++
            path = pathForSuffix(suffix)
            result = createNote(path)
        }
        return { path: path, result: result }
    }

    function setCurrentNoteLocation(vaultRoot, relativePath) {
        currentNoteVault = vaultRoot
        currentNote = relativePath
    }

    function openVaultNote(vaultRoot, relativePath, openInSourceEditor, heading) {
        setCurrentNoteLocation(vaultRoot, relativePath)
        pageStack.push(notePage, {
            noteVault: vaultRoot,
            notePath: relativePath,
            noteHeading: heading || "",
            usePreview: !openInSourceEditor,
            focusSourceOnOpen: !!openInSourceEditor
        })
    }

    ConfigurationGroup {
        id: persistedSettings
        path: portlightSettingsPath
        synchronous: true

        property string vaultPath: ""
        property string registeredVaults: "[]"
        property string openOnLaunchPath: ""
        property bool autoSave: true
        property int saveDelay: 300
        property bool showUnsupportedFiles: false
        property bool showEditingToolbar: true
        property bool loadRemoteImages: true
        property string quickNoteFolder: "quick-notes"
        property string quickNoteVaultPath: ""
        property string vaultNames: "{}"
        property string attachmentSettings: "{}"
        property string templateFolders: "{}"
    }

    function openQuickCapture() {
        var originalVaultPath = vault.vaultPath
        var targetVaultPath = quickNoteVaultPath.length ? quickNoteVaultPath : originalVaultPath
        captureVaultSwitch = true
        if (!vault.setVaultPath(targetVaultPath)) {
            captureVaultSwitch = false
            pageStack.push(quickCaptureErrorPage, {
                statusText: "Quick note vault is unavailable. Choose another vault in Settings."
            })
            return
        }
        try {
            var captureVaultRoot = vault.vaultPath
            var folder = quickNoteFolder
            var folderResult = vault.listVaultEntries(folder)
            if (!folderResult.ok && folder.length) {
                var createFolderResult = vault.createFolder(folder)
                if (createFolderResult.ok) folderResult = vault.listVaultEntries(folder)
            }
            if (!folderResult.ok) {
                pageStack.push(quickCaptureErrorPage, {
                    statusText: "Quick note folder is unavailable. Choose an accessible folder in Settings."
                })
                return
            }
            var now = new Date()
            function twoDigits(value) { return value < 10 ? "0" + value : value }
            var base = "Quick note " + now.getFullYear() + "-" + twoDigits(now.getMonth() + 1)
                    + "-" + twoDigits(now.getDate()) + " " + twoDigits(now.getHours())
                    + "-" + twoDigits(now.getMinutes()) + "-" + twoDigits(now.getSeconds())
            var created = appWindow.createNoteWithUniqueName(function(suffix) {
                return (folder.length ? folder + "/" : "") + base
                        + (suffix ? " " + suffix : "") + ".md"
            }, function(path) { return vault.createNote(path, "") })
            var result = created.result
            if (!result.ok) {
                pageStack.push(quickCaptureErrorPage, {
                    statusText: "Unable to create quick note: " + result.error
                })
                return
            }
            openVaultNote(captureVaultRoot, created.path, true)
            appWindow.activate()
        } finally {
            if (originalVaultPath.length) vault.setVaultPath(originalVaultPath)
            captureVaultSwitch = false
        }
    }

    function createNoteFromCover() {
        var base = currentFolder.length ? currentFolder + "/" : ""
        var created = appWindow.createNoteWithUniqueName(function(suffix) {
            return base + "Untitled" + (suffix ? " " + suffix : "") + ".md"
        }, function(path) { return vault.createNote(path, "") })
        if (created.result.ok) {
            openVaultNote(vault.vaultPath, created.path, true)
            appWindow.activate()
        }
    }

    initialPage: vaultsPageFactory
    cover: Component {
        CoverPage {
            vaultName: appWindow.vaultName(appWindow.currentNote.length
                                           ? appWindow.currentNoteVault : appWindow.vaultPath)
            locationText: {
                if (!vaultName.length) return ""
                if (appWindow.currentNote.length) return appWindow.currentNote
                return appWindow.currentFolder.length ? appWindow.currentFolder : "Vault root"
            }
            onCreateNoteRequested: appWindow.createNoteFromCover()
            onQuickCaptureRequested: appWindow.openQuickCapture()
        }
    }

    Component.onCompleted: {
        var paths = registeredVaultPaths()
        persistedSettings.registeredVaults = JSON.stringify(paths)
        if (paths.length === 1 && vault.setVaultPath(paths[0])) {
            persistedSettings.vaultPath = vault.vaultPath
            pageStack.push(vaultBrowserPageFactory, { vaultBrowserPageComponent: vaultBrowserPageFactory })
        } else if (persistedSettings.openOnLaunchPath.length
                && vault.setVaultPath(persistedSettings.openOnLaunchPath)) {
            persistedSettings.vaultPath = vault.vaultPath
            pageStack.push(vaultBrowserPageFactory, { vaultBrowserPageComponent: vaultBrowserPageFactory })
        } else if (!persistedSettings.vaultPath.length) {
            persistedSettings.vaultPath = vault.vaultPath
        }

        appWindow.configurationReady = true
    }

    Component {
        id: quickCaptureErrorPage
        QuickCaptureErrorPage {}
    }

    Component {
        id: notePage
        NotePage {}
    }

    Component {
        id: vaultsPageFactory
        VaultsPage { vaultBrowserPageComponent: vaultBrowserPageFactory }
    }

    Component {
        id: vaultBrowserPageFactory
        VaultBrowserPage {
            vaultBrowserPageComponent: vaultBrowserPageFactory
        }
    }
}
