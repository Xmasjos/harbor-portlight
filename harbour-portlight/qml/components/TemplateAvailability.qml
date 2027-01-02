import QtQuick 2.0

Item {
    id: availability
    visible: false

    property string vaultRoot
    property bool active: false
    readonly property string folder: appWindow.activeTemplateFolder(vaultRoot)
    property bool available: false
    property int requestId: 0

    function reset() {
        requestId = 0
        available = false
        refreshTimer.stop()
        if (active && vaultRoot.length && folder.length)
            refreshTimer.restart()
    }

    onActiveChanged: reset()
    onVaultRootChanged: reset()
    onFolderChanged: reset()

    Timer {
        id: refreshTimer
        interval: 100
        onTriggered: availability.requestId = vault.listTemplatesAsync(
                         availability.vaultRoot, availability.folder, true)
    }

    Connections {
        target: vault
        onVaultScanFinished: {
            if (availability.active && availability.folder.length && vaultPath === availability.vaultRoot)
                refreshTimer.restart()
        }
        onTemplatesListed: {
            if (requestId === availability.requestId)
                availability.available = result.ok && result.paths.length > 0
        }
    }
}
