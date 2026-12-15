import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import "pages"
import "cover"

ApplicationWindow {
    id: app
    allowedOrientations: Orientation.All
    property string currentFolder: ""
    property string currentNote: ""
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

    ConfigurationGroup {
        id: persistedSettings
        path: "/apps/harbour-portlight"
        synchronous: true

        property string vaultPath: ""
        property string registeredVaults: "[]"
        property string openOnLaunchPath: ""
        property bool autoSave: false
        property int saveDelay: 3000
        property bool showUnsupportedFiles: false
        property bool showEditingToolbar: true
        property bool loadRemoteImages: true
        property string quickNoteFolder: "quick-notes"
        property string quickNoteVaultPath: ""
    }

    function openQuickCapture() {
        var originalVaultPath = vault.vaultPath
        var targetVaultPath = quickNoteVaultPath.length ? quickNoteVaultPath : originalVaultPath
        captureVaultSwitch = true
        if (!vault.setVaultPath(targetVaultPath)) {
            captureVaultSwitch = false
            pageStack.push(quickCaptureErrorPage, {
                applicationWindow: app,
                statusText: "Quick note vault is unavailable. Choose another vault in Settings."
            })
            return
        }
        try {
            var folder = quickNoteFolder
            var folderResult = vault.listVaultEntries(folder)
            if (!folderResult.ok && folder.length) {
                var createFolderResult = vault.createFolder(folder)
                if (createFolderResult.ok) folderResult = vault.listVaultEntries(folder)
            }
            if (!folderResult.ok) {
                pageStack.push(quickCaptureErrorPage, {
                    applicationWindow: app,
                    statusText: "Quick note folder is unavailable. Choose an accessible folder in Settings."
                })
                return
            }
            var now = new Date()
            function twoDigits(value) { return value < 10 ? "0" + value : value }
            var base = "Quick note " + now.getFullYear() + "-" + twoDigits(now.getMonth() + 1)
                    + "-" + twoDigits(now.getDate()) + " " + twoDigits(now.getHours())
                    + "-" + twoDigits(now.getMinutes()) + "-" + twoDigits(now.getSeconds())
            var created = app.createNoteWithUniqueName(function(suffix) {
                return (folder.length ? folder + "/" : "") + base
                        + (suffix ? " " + suffix : "") + ".md"
            }, function(path) { return vault.createNote(path, "") })
            var path = created.path
            var result = created.result
            if (!result.ok) {
                pageStack.push(quickCaptureErrorPage, {
                    applicationWindow: app,
                    statusText: "Unable to create quick note: " + result.error
                })
                return
            }
            pageStack.push(notePage, {
                notePath: path,
                noteContent: "",
                applicationWindow: app,
                vaultBrowserPageComponent: vaultBrowserPageFactory,
                quickCapture: true
            })
            app.activate()
        } finally {
            if (originalVaultPath.length) vault.setVaultPath(originalVaultPath)
            captureVaultSwitch = false
        }
    }

    function createNoteFromCover() {
        var base = currentFolder.length ? currentFolder + "/" : ""
        var created = app.createNoteWithUniqueName(function(suffix) {
            return base + "Untitled" + (suffix ? " " + suffix : "") + ".md"
        }, function(path) { return vault.createNote(path, "") })
        var path = created.path
        var result = created.result
        if (result.ok) {
            currentNote = path
            pageStack.push(notePage, {
                notePath: path,
                noteContent: "",
                applicationWindow: app,
                vaultBrowserPageComponent: vaultBrowserPageFactory
            })
            app.activate()
        }
    }

    initialPage: vaultsPageFactory
    cover: Component {
        CoverPage {
            locationText: app.currentNote.length ? app.currentNote
                                                 : (app.currentFolder.length ? app.currentFolder : "Vault root")
            onCreateNoteRequested: app.createNoteFromCover()
            onQuickCaptureRequested: app.openQuickCapture()
        }
    }

    Component.onCompleted: {
        var paths = []
        try { paths = JSON.parse(persistedSettings.registeredVaults) }
        catch (error) { paths = [] }
        persistedSettings.registeredVaults = JSON.stringify(paths)
        if (paths.length === 1 && vault.setVaultPath(paths[0])) {
            persistedSettings.vaultPath = vault.vaultPath
            pageStack.push(vaultBrowserPageFactory, { applicationWindow: app,
                vaultBrowserPageComponent: vaultBrowserPageFactory })
        } else if (persistedSettings.openOnLaunchPath.length
                && vault.setVaultPath(persistedSettings.openOnLaunchPath)) {
            persistedSettings.vaultPath = vault.vaultPath
            pageStack.push(vaultBrowserPageFactory, { applicationWindow: app,
                vaultBrowserPageComponent: vaultBrowserPageFactory })
        } else if (!persistedSettings.vaultPath.length) {
            persistedSettings.vaultPath = vault.vaultPath
        }

        app.configurationReady = true
    }

    Component {
        id: quickCaptureErrorPage
        QuickCaptureErrorPage {}
    }

    Component {
        id: notePage
        NotePage { /*applicationWindow: app; vaultBrowserPageComponent: vaultBrowserPageFactory*/ }
    }

    Component {
        id: vaultsPageFactory
        VaultsPage { applicationWindow: app; vaultBrowserPageComponent: vaultBrowserPageFactory }
    }

    Component {
        id: vaultBrowserPageFactory
        VaultBrowserPage {
            applicationWindow: app
            vaultBrowserPageComponent: vaultBrowserPageFactory
        }
    }
}
