#include "vaultwatchcontroller.h"

#include "vaultstore.h"

#include <QDir>
#include <QFileInfo>

VaultWatchController::VaultWatchController(VaultStore *store, QObject *parent)
    : QObject(parent),
      m_store(store)
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged,
            this, &VaultWatchController::folderChanged);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged,
            this, [this](const QString &path) {
        if (path != m_watchedNotePath) return;
        if (QFileInfo::exists(path) && !m_watcher.files().contains(path)) {
            m_watcher.addPath(path);
        }
        emit noteChanged(QDir(m_watchedNoteVault).relativeFilePath(path));
    });
}

void VaultWatchController::watchFolder(const QString &relativeFolder)
{
    const QStringList directories = m_watcher.directories();
    if (!directories.isEmpty()) {
        m_watcher.removePaths(directories);
    }
    m_watchedFolderVault.clear();

    const QString cleanedFolder = QDir::cleanPath(relativeFolder);
    if (QDir::isAbsolutePath(relativeFolder) || cleanedFolder == QStringLiteral("..")
            || cleanedFolder.startsWith(QStringLiteral("../"))) {
        return;
    }
    const QString folder = m_store->folderPath(cleanedFolder);
    if (folder.isEmpty() || !QDir(folder).isReadable()) {
        return;
    }
    if (m_watcher.addPath(folder))
        m_watchedFolderVault = m_store->vaultPath();
}

void VaultWatchController::watchNote(const QString &relativePath)
{
    const QStringList files = m_watcher.files();
    if (!files.isEmpty()) {
        m_watcher.removePaths(files);
    }

    const QString path = m_store->safeNotePath(relativePath);
    m_watchedNotePath = path;
    m_watchedNoteVault = path.isEmpty() ? QString() : m_store->vaultPath();
    if (!path.isEmpty()) {
        m_watcher.addPath(path);
    }
}

void VaultWatchController::unwatchNote()
{
    watchNote(QString());
}

void VaultWatchController::discardVault(const QString &vaultPath)
{
    if (m_watchedFolderVault == vaultPath) {
        const QStringList directories = m_watcher.directories();
        if (!directories.isEmpty())
            m_watcher.removePaths(directories);
        m_watchedFolderVault.clear();
    }
    if (m_watchedNoteVault == vaultPath)
        unwatchNote();
}
