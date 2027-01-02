import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import "pages"
import "cover"
import "components/NoteTemplates.js" as NoteTemplates

ApplicationWindow {
    id: appWindow
    allowedOrientations: Orientation.All
    property string currentFolder: ""
    //TODO: Rename to currentPath
    property string currentNote: ""
    property string currentNoteVault: ""
    property bool configurationReady: false
    property bool captureVaultSwitch: false
    property int noteTemplateReadId: 0
    property var noteTemplateCallback: null
    readonly property bool loadingNoteTemplate: noteTemplateReadId !== 0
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

    onRegisteredVaultsChanged: {
        if (configurationReady)
            migrateQuickNoteTemplate(registeredVaultPaths())
    }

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

    function templatesEnabled(vaultRoot) {
        var enabled = settingsMap(persistedSettings.templatesEnabledByVault)[vaultRoot]
        return typeof enabled === "boolean" ? enabled : templateFolder(vaultRoot).length > 0
    }

    function setTemplatesEnabled(vaultRoot, enabled) {
        if (!vaultRoot.length) return
        var settings = settingsMap(persistedSettings.templatesEnabledByVault)
        settings[vaultRoot] = enabled
        persistedSettings.templatesEnabledByVault = JSON.stringify(settings)
    }

    function activeTemplateFolder(vaultRoot) {
        return templatesEnabled(vaultRoot) ? templateFolder(vaultRoot) : ""
    }

    function defaultTemplatePreference(vaultRoot) {
        var folder = templateFolder(vaultRoot)
        var saved = settingsMap(persistedSettings.defaultNoteTemplates)[vaultRoot]
        if (!folder || !saved || saved.folder !== folder)
            return { enabled: false, path: "" }

        var path = typeof saved.path === "string" ? saved.path : ""
        return { enabled: typeof saved.enabled === "boolean" ? saved.enabled : !!path, path: path }
    }

    function setDefaultTemplatePreference(vaultRoot, key, value) {
        var folder = templateFolder(vaultRoot)
        if (!folder) return
        var defaults = settingsMap(persistedSettings.defaultNoteTemplates)
        var preference = defaultTemplatePreference(vaultRoot)
        preference.folder = folder
        preference[key] = value
        defaults[vaultRoot] = preference
        persistedSettings.defaultNoteTemplates = JSON.stringify(defaults)
    }

    function defaultNoteTemplate(vaultRoot) {
        var preference = defaultTemplatePreference(vaultRoot)
        return preference.enabled ? preference.path : ""
    }

    function quickNoteTemplate(vaultRoot) {
        var saved = settingsMap(persistedSettings.quickNoteTemplate)[vaultRoot]
        if (!saved) return { mode: "none" }
        if (saved.mode === "default")
            return saved
        if (saved.mode === "selected"
                && saved.folder === templateFolder(vaultRoot) && typeof saved.path === "string")
            return saved
        return { mode: "none" }
    }

    function setQuickNoteTemplate(vaultRoot, mode, path) {
        if (!vaultRoot.length) return
        var settings = settingsMap(persistedSettings.quickNoteTemplate)
        var preference = { mode: mode }
        if (mode === "selected") {
            preference.folder = templateFolder(vaultRoot)
            preference.path = path
        }
        settings[vaultRoot] = preference
        persistedSettings.quickNoteTemplate = JSON.stringify(settings)
    }

    function migrateQuickNoteTemplate(vaultPaths) {
        var saved = settingsMap(persistedSettings.quickNoteTemplate)
        if (typeof saved.mode !== "string") return
        var settings = {}
        if (saved.mode === "selected" && typeof saved.vaultRoot === "string" && saved.vaultRoot.length) {
            settings[saved.vaultRoot] = { mode: "selected", folder: saved.folder, path: saved.path }
        } else if (saved.mode === "default") {
            // Without a fixed destination, the old default applied to every registered vault.
            var destinations = quickNoteVaultPath ? [quickNoteVaultPath] : vaultPaths
            if (!destinations.length) return
            for (var i = 0; i < destinations.length; ++i)
                settings[destinations[i]] = { mode: "default" }
        }
        persistedSettings.quickNoteTemplate = JSON.stringify(settings)
    }

    function chooseTemplate(vaultRoot, title, applyTemplate) {
        var folder = activeTemplateFolder(vaultRoot)
        if (!folder) return
        pageStack.push(Qt.resolvedUrl("pages/TemplatePickerPage.qml"), {
            vaultRoot: vaultRoot,
            templateFolder: folder,
            pickerTitle: title,
            applyTemplate: function(path, content) {
                if (activeTemplateFolder(vaultRoot) !== folder)
                    return { error: qsTr("The template folder changed. Reopen the picker.") }
                return applyTemplate(path, content)
            }
        })
    }

    function loadNoteTemplate(vaultRoot, path, complete) {
        var folder = activeTemplateFolder(vaultRoot)
        if (!path || !folder) {
            complete({ ok: true, content: "" })
            return
        }
        noteTemplateCallback = complete
        noteTemplateReadId = vault.readTemplateAsync(vaultRoot, folder, path)
    }

    Connections {
        target: vault
        onTemplateReadCompleted: {
            if (requestId !== appWindow.noteTemplateReadId) return
            var complete = appWindow.noteTemplateCallback
            appWindow.noteTemplateCallback = null
            appWindow.noteTemplateReadId = 0
            if (result.ok) {
                complete(result)
            } else {
                console.warn("[Portlight] Unable to load template:", result.error)
                complete({ ok: false,
                    error: qsTr("Unable to load template “%1”. Check the template setting.").arg(path) })
            }
        }
    }

    function createNamedNote(folder, title, content, timestamp) {
        var prefix = folder ? folder + "/" : ""
        return createNoteWithUniqueName(function(suffix) {
            return prefix + title + (suffix ? " " + suffix : "") + ".md"
        }, function(path) {
            return vault.createNote(path, NoteTemplates.expand(
                                        content, NoteTemplates.titleFromFilename(path), timestamp))
        })
    }

    function createDefaultNote(folder, onError) {
        if (loadingNoteTemplate) return
        var root = vault.vaultPath
        var sourcePage = pageStack.currentPage
        var timestamp = new Date()
        loadNoteTemplate(root, defaultNoteTemplate(root), function(template) {
            if (vault.vaultPath !== root || pageStack.currentPage !== sourcePage) return
            var created = createNamedNote(folder, "Untitled", template.ok ? template.content : "", timestamp)
            if (created.result.ok) {
                var notice = template.ok ? "" : qsTr("Created an empty note. %1").arg(template.error)
                openVaultNote(root, created.path, true, "", false, notice)
            } else {
                onError(created.result.error)
            }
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

    function openVaultNote(vaultRoot, relativePath, openInSourceEditor, heading, replaceCurrentPage, creationNotice) {
        setCurrentNoteLocation(vaultRoot, relativePath)
        var properties = {
            noteVault: vaultRoot,
            notePath: relativePath,
            noteHeading: heading || "",
            creationNotice: creationNotice || "",
            usePreview: !openInSourceEditor,
            focusSourceOnOpen: !!openInSourceEditor
        }
        if (replaceCurrentPage)
            pageStack.replace(notePage, properties)
        else
            pageStack.push(notePage, properties)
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
        property string templatesEnabledByVault: "{}"
        property string defaultNoteTemplates: "{}"
        property string quickNoteTemplate: "{}"
    }

    function openQuickCapture() {
        if (loadingNoteTemplate) return
        var targetVaultPath = quickNoteVaultPath || vault.vaultPath
        var preference = quickNoteTemplate(targetVaultPath)
        var templatePath = preference.mode === "default"
                ? defaultNoteTemplate(targetVaultPath) : preference.path
        var folder = quickNoteFolder
        var timestamp = new Date()
        loadNoteTemplate(targetVaultPath, templatePath, function(template) {
            finishQuickCapture(targetVaultPath, folder, timestamp, template)
        })
    }

    function finishQuickCapture(targetVaultPath, folder, timestamp, template) {
        var originalVaultPath = vault.vaultPath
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
            if (!template.ok) {
                pageStack.push(quickCaptureErrorPage, { statusText: template.error })
                appWindow.activate()
                return
            }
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
            var base = "Quick note " + NoteTemplates.formatDateTime(timestamp, "YYYY-MM-DD HH-mm-ss")
            var created = createNamedNote(folder, base, template.content, timestamp)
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
        createDefaultNote(currentFolder, function(error) {
            pageStack.push(quickCaptureErrorPage, {
                heading: qsTr("Unable to create note"),
                statusText: error
            })
        })
        appWindow.activate()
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

        migrateQuickNoteTemplate(paths)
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
