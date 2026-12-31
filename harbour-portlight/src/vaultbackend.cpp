#include "vaultbackend.h"

#include "vaultsearch.h"
#include "vaultindex.h"

#include <QDir>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QLoggingCategory>
#include <QQmlEngine>
#include <QTimer>
#include <QtConcurrent/QtConcurrentRun>

Q_LOGGING_CATEGORY(lcVault, "portlight.vault")

VaultBackend::VaultBackend(QObject *parent)
    : QObject(parent),
      m_store(QDir::home().filePath(QStringLiteral("Documents/Obsidian"))),
      m_watchController(&m_store)
{
    connect(&m_watchController, &VaultWatchController::folderChanged,
            this, &VaultBackend::folderChanged);
    connect(&m_watchController, &VaultWatchController::noteChanged,
            this, &VaultBackend::noteChanged);
}

QString VaultBackend::vaultPath() const
{
    return m_store.vaultPath();
}

bool VaultBackend::setVaultPath(const QString &path)
{
    const QString canonicalPath = QFileInfo(path).canonicalFilePath();
    if (canonicalPath.isEmpty() || !QFileInfo(canonicalPath).isDir()
            || !QFileInfo(canonicalPath).isReadable()) {
        qCWarning(lcVault) << "Rejected inaccessible vault directory";
        return false;
    }
    const QString previousPath = m_store.vaultPath();
    indexForVault(canonicalPath);
    if (previousPath == canonicalPath) return true;
    m_store.setVaultPath(canonicalPath);
    QTimer::singleShot(0, this, [this, previousPath]() {
        if (previousPath != m_store.vaultPath())
            m_watchController.discardVault(previousPath);
        discardUnusedIndex(previousPath);
    });
    qCDebug(lcVault) << "Vault directory changed";
    emit vaultPathChanged();
    emit folderChanged();
    return true;
}

VaultIndex *VaultBackend::indexForVault(const QString &path)
{
    VaultIndex *index = m_indexes.value(path);
    if (!index) {
        index = new VaultIndex(path, this);
        QQmlEngine::setObjectOwnership(index, QQmlEngine::CppOwnership);
        m_indexes.insert(path, index);
    }
    return index;
}

QObject *VaultBackend::acquireIndex(const QString &path)
{
    const QString canonical = QFileInfo(path).canonicalFilePath();
    if (canonical.isEmpty() || !QFileInfo(canonical).isDir())
        return nullptr;
    VaultIndex *index = indexForVault(canonical);
    ++m_indexUsers[index];
    return index;
}

void VaultBackend::releaseIndex(QObject *object)
{
    VaultIndex *index = qobject_cast<VaultIndex *>(object);
    if (!index || !m_indexUsers.contains(index))
        return;
    if (--m_indexUsers[index] > 0)
        return;
    m_indexUsers.remove(index);
    discardUnusedIndex(index->vaultPath());
}

void VaultBackend::discardUnusedIndex(const QString &path)
{
    VaultIndex *index = m_indexes.value(path);
    if (!index || path == m_store.vaultPath() || m_indexUsers.contains(index))
        return;
    m_indexes.remove(path);
    index->deleteLater();
}

void VaultBackend::watchFolder(const QString &relativeFolder)
{
    m_watchController.watchFolder(relativeFolder);
}

void VaultBackend::watchNote(const QString &relativePath)
{
    m_watchController.watchNote(relativePath);
}

void VaultBackend::unwatchNote()
{
    m_watchController.unwatchNote();
}

QVariantMap VaultBackend::listVaultEntries(const QString &relativeFolder) const
{
    return m_store.listVaultEntries(relativeFolder);
}

void VaultBackend::searchNotesAsync(const QString &query, int requestId)
{
    const QString vaultPath = m_store.vaultPath();
    QFutureWatcher<QVariantMap> *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this, [this, watcher, query, requestId]() {
        emit searchNotesCompleted(requestId, query, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, query]() {
        return VaultSearch::searchNotes(vaultPath, query);
    }));
}

QVariantMap VaultBackend::readNote(const QString &relativePath) const
{
    return m_store.readNote(relativePath);
}

void VaultBackend::readNoteAsync(const QString &relativePath, int requestId)
{
    const QString vaultPath = m_store.vaultPath();
    QFutureWatcher<QVariantMap> *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this,
            [this, watcher, relativePath, requestId]() {
        emit readNoteCompleted(requestId, relativePath, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, relativePath]() {
        const VaultStore store(vaultPath);
        return store.readNote(relativePath);
    }));
}

QString VaultBackend::imageUrl(const QString &relativePath) const
{
    return m_store.imageUrl(relativePath);
}

QString VaultBackend::resolveImageUrl(const QString &relativePath, bool allowFilenameSearch) const
{
    const QString exact = m_store.imageUrl(relativePath);
    if (!exact.isEmpty() || !allowFilenameSearch)
        return exact;
    VaultIndex *index = m_indexes.value(m_store.vaultPath());
    if (!index)
        return QString();
    return m_store.imageUrl(index->uniqueFile(QFileInfo(relativePath).fileName()));
}

QVariantMap VaultBackend::importImage(const QString &sourcePath,
                                      const QString &relativeFolder) const
{
    return m_store.importImage(sourcePath, relativeFolder);
}

QVariantMap VaultBackend::writeNote(const QString &relativePath, const QString &content,
                                    const QString &expectedContent) const
{
    return m_store.writeNote(relativePath, content, expectedContent);
}

QVariantMap VaultBackend::createNote(const QString &relativePath, const QString &content) const
{
    return m_store.createNote(relativePath, content);
}

QVariantMap VaultBackend::createFolder(const QString &relativePath) const
{
    return m_store.createFolder(relativePath);
}

QVariantMap VaultBackend::deleteFolder(const QString &relativePath) const
{
    return m_store.deleteFolder(relativePath);
}

QVariantMap VaultBackend::copyFolder(const QString &relativePath, const QString &destinationPath) const
{
    return m_store.copyFolder(relativePath, destinationPath);
}

QVariantMap VaultBackend::moveFolder(const QString &relativePath, const QString &destinationPath) const
{
    return m_store.moveFolder(relativePath, destinationPath);
}

QVariantMap VaultBackend::deleteNote(const QString &relativePath) const
{
    return m_store.deleteNote(relativePath);
}

QVariantMap VaultBackend::copyNote(const QString &relativePath, const QString &destinationPath) const
{
    return m_store.copyNote(relativePath, destinationPath);
}

QVariantMap VaultBackend::renameNote(const QString &relativePath, const QString &title) const
{
    return m_store.renameNote(relativePath, title);
}

QVariantMap VaultBackend::moveNote(const QString &relativePath, const QString &destinationPath) const
{
    return m_store.moveNote(relativePath, destinationPath);
}
