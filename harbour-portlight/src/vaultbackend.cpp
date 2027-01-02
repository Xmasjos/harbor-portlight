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
        connect(index, &VaultIndex::changed, this, [this, index]() {
            if (index->vaultPath() == m_store.vaultPath())
                emit folderChanged();
        });
        connect(index, &VaultIndex::scanFinished, this, [this, index]() {
            emit vaultScanFinished(index->vaultPath());
        });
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

QVariantMap VaultBackend::listBrowserEntries(const QString &relativeFolder) const
{
    return m_store.listVaultEntries(relativeFolder, m_indexes.value(m_store.vaultPath()));
}

void VaultBackend::refreshIndexParent(const QString &relativePath) const
{
    VaultIndex *index = m_indexes.value(m_store.vaultPath());
    if (index)
        index->refreshParentOf(relativePath);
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

bool VaultBackend::isTemplateFolder(const QString &vaultPath, const QString &folder) const
{
    return !VaultStore(vaultPath).templateFolderPath(folder).isEmpty();
}

int VaultBackend::listTemplatesAsync(const QString &vaultPath, const QString &folder,
                                     bool stopAfterFirst)
{
    const int requestId = ++m_templateRequestId;
    auto watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this, [this, watcher, requestId]() {
        emit templatesListed(requestId, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, folder, stopAfterFirst]() {
        return VaultStore(vaultPath).listTemplates(folder, stopAfterFirst);
    }));
    return requestId;
}

int VaultBackend::readTemplateAsync(const QString &vaultPath, const QString &folder,
                                    const QString &path)
{
    const int requestId = ++m_templateRequestId;
    auto watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this, [this, watcher, path, requestId]() {
        emit templateReadCompleted(requestId, path, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, folder, path]() {
        return VaultStore(vaultPath).readTemplate(folder, path);
    }));
    return requestId;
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
    const QVariantMap result = m_store.importImage(sourcePath, relativeFolder);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(result.value(QStringLiteral("path")).toString());
    return result;
}

QVariantMap VaultBackend::writeNote(const QString &relativePath, const QString &content,
                                    const QString &expectedContent) const
{
    return m_store.writeNote(relativePath, content, expectedContent);
}

QVariantMap VaultBackend::createNote(const QString &relativePath, const QString &content) const
{
    const QVariantMap result = m_store.createNote(relativePath, content);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(relativePath);
    return result;
}

QVariantMap VaultBackend::createFolder(const QString &relativePath) const
{
    const QVariantMap result = m_store.createFolder(relativePath);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(relativePath);
    return result;
}

QVariantMap VaultBackend::deleteFolder(const QString &relativePath) const
{
    const QVariantMap result = m_store.deleteFolder(relativePath);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(relativePath);
    return result;
}

QVariantMap VaultBackend::copyFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QVariantMap result = m_store.copyFolder(relativePath, destinationPath);
    refreshIndexParent(destinationPath);
    return result;
}

QVariantMap VaultBackend::moveFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QVariantMap result = m_store.moveFolder(relativePath, destinationPath);
    if (result.value(QStringLiteral("ok")).toBool()) {
        refreshIndexParent(relativePath);
        refreshIndexParent(destinationPath);
    }
    return result;
}

QVariantMap VaultBackend::deleteNote(const QString &relativePath) const
{
    const QVariantMap result = m_store.deleteNote(relativePath);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(relativePath);
    return result;
}

QVariantMap VaultBackend::copyNote(const QString &relativePath, const QString &destinationPath) const
{
    const QVariantMap result = m_store.copyNote(relativePath, destinationPath);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(destinationPath);
    return result;
}

QVariantMap VaultBackend::renameNote(const QString &relativePath, const QString &title) const
{
    const QVariantMap result = m_store.renameNote(relativePath, title);
    if (result.value(QStringLiteral("ok")).toBool())
        refreshIndexParent(relativePath);
    return result;
}

QVariantMap VaultBackend::moveNote(const QString &relativePath, const QString &destinationPath) const
{
    const QVariantMap result = m_store.moveNote(relativePath, destinationPath);
    if (result.value(QStringLiteral("ok")).toBool()) {
        refreshIndexParent(relativePath);
        refreshIndexParent(destinationPath);
    }
    return result;
}
