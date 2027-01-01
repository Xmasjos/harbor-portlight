#include "vaultindex.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QLoggingCategory>
#include <algorithm>
#include <QtConcurrent/QtConcurrentRun>

Q_LOGGING_CATEGORY(lcVaultIndex, "portlight.vault.index")

VaultIndex::VaultIndex(const QString &vaultPath, QObject *parent)
    : QObject(parent), m_vaultPath(vaultPath)
{
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(250);
    connect(&m_debounce, &QTimer::timeout, this, &VaultIndex::startScan);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged,
            this, &VaultIndex::requestDirectory);
    auto app = qobject_cast<QGuiApplication *>(QCoreApplication::instance());
    if (app) {
        connect(app, &QGuiApplication::applicationStateChanged, this,
                [this](Qt::ApplicationState state) {
            if (state == Qt::ApplicationActive)
                retryIncomplete();
        });
    }
    requestDirectory(m_vaultPath);
}

QStringList VaultIndex::filesNamed(const QString &fileName)
{
    if (!ensureReady())
        return QStringList();
    QStringList matches = m_byName.value(fileName).values();
    matches.sort();
    return matches;
}

QStringList VaultIndex::files()
{
    if (!ensureReady())
        return QStringList();
    QStringList result;
    for (auto it = m_byName.cbegin(); it != m_byName.cend(); ++it)
        result.append(it.value().values());
    result.sort();
    return result;
}

bool VaultIndex::folderEntries(const QString &relativeFolder, QFileInfoList &folders,
                               QFileInfoList &files, QHash<QString, bool> &hasItems) const
{
    const QString cleaned = QDir::cleanPath(relativeFolder);
    if (!m_ready || QDir::isAbsolutePath(relativeFolder) || cleaned == QLatin1String("..")
            || cleaned.startsWith(QLatin1String("../")))
        return false;
    const QString path = QDir::cleanPath(QDir(m_vaultPath).filePath(cleaned));
    if (!m_directories.contains(path) || m_pending.contains(path) || m_scanningPath == path)
        return false;

    const QFileInfo folderInfo(path);
    if (!folderInfo.isDir() || !folderInfo.isReadable() || folderInfo.canonicalFilePath() != path)
        return false;
    const Directory directory = m_directories.value(path);
    for (const QString &child : directory.children) {
        const QFileInfo info(child);
        if (info.isHidden() || info.isSymLink() || !info.isDir() || !info.isReadable()
                || info.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) == 0)
            continue;
        if (!m_directories.contains(child) || m_pending.contains(child) || m_scanningPath == child)
            return false;
        folders.append(info);
        const Directory contents = m_directories.value(child);
        bool populated = false;
        for (const QString &entryPath : contents.children) {
            const QFileInfo entry(entryPath);
            if (!entry.isHidden() && !entry.isSymLink() && entry.isDir() && entry.isReadable()
                    && entry.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) != 0) {
                populated = true;
                break;
            }
        }
        if (!populated) {
            for (const QString &entryPath : contents.files) {
                const QFileInfo entry(QDir(m_vaultPath).filePath(entryPath));
                if (!entry.isHidden() && !entry.isSymLink() && entry.isFile() && entry.isReadable()) {
                    populated = true;
                    break;
                }
            }
        }
        hasItems.insert(child, populated);
    }
    for (const QString &file : directory.files) {
        const QFileInfo info(QDir(m_vaultPath).filePath(file));
        if (!info.isHidden() && !info.isSymLink() && info.isFile() && info.isReadable())
            files.append(info);
    }
    const auto byName = [](const QFileInfo &a, const QFileInfo &b) {
        return QString::compare(a.fileName(), b.fileName(), Qt::CaseSensitive) < 0;
    };
    std::sort(folders.begin(), folders.end(), byName);
    std::sort(files.begin(), files.end(), byName);
    return true;
}

QString VaultIndex::uniqueFile(const QString &relativePath)
{
    const QString path = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || path == QLatin1String("..") || path.startsWith(QLatin1String("../")))
        return QString();

    const QStringList candidates = filesNamed(QFileInfo(path).fileName());
    QString match;
    for (const QString &candidate : candidates) {
        if (candidate != path && !candidate.endsWith(QLatin1Char('/') + path))
            continue;
        if (!match.isEmpty())
            return QString();
        match = candidate;
    }
    return match;
}

void VaultIndex::refreshParentOf(const QString &relativePath)
{
    const QString cleaned = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleaned == QLatin1String("..") || cleaned.startsWith(QLatin1String("../")))
        return;
    QString parent = QFileInfo(QDir(m_vaultPath).filePath(cleaned)).absolutePath();
    // Newly created folder trees are not indexed yet; refresh their known ancestor.
    while (parent != m_vaultPath && !m_directories.contains(parent)) {
        if (!parent.startsWith(m_vaultPath + QDir::separator()))
            return;
        parent = QFileInfo(parent).absolutePath();
    }
    requestDirectory(parent);
}

VaultIndex::Snapshot VaultIndex::scanDirectory(const QString &vaultPath, const QString &path)
{
    Snapshot snapshot;
    snapshot.path = path;
    const QFileInfo info(path);
    snapshot.exists = info.exists() && info.isDir() && !info.isSymLink()
            && info.canonicalFilePath() == path;
    if (!snapshot.exists || !info.isReadable())
        return snapshot;

    snapshot.readable = true;
    const QDir folder(path);
    const QDir root(vaultPath);
    const QFileInfoList entries = folder.entryInfoList(
                QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
    for (const QFileInfo &entry : entries) {
        const QString entryPath = entry.absoluteFilePath();
        const QString relative = root.relativeFilePath(entryPath);
        if (relative == QLatin1String(".obsidian"))
            continue;
        if (entry.isDir() && !entry.isSymLink())
            snapshot.children.insert(entryPath);
        else if (entry.isFile())
            snapshot.files.insert(relative);
    }
    return snapshot;
}

void VaultIndex::requestDirectory(const QString &path)
{
    if (path != m_vaultPath && !m_directories.contains(path))
        return;
    if (!m_directories.contains(path)) {
        m_directories.insert(path, Directory());
        m_unscanned.insert(path);
    }
    if (m_unwatched.contains(path) || m_unreadable.contains(path))
        m_unscanned.insert(path);

    if (!m_watcher.directories().contains(path)) {
        if (m_watcher.addPath(path))
            m_unwatched.remove(path);
        else {
            if (!m_unwatched.contains(path))
                qCWarning(lcVaultIndex) << "Unable to watch a vault directory";
            m_unwatched.insert(path);
        }
    }
    m_pending.insert(path);
    updateReady();
    if (!m_scanning)
        m_debounce.start();
}

void VaultIndex::startScan()
{
    if (m_scanning || m_pending.isEmpty())
        return;
    const QString path = *m_pending.constBegin();
    m_pending.remove(path);
    m_scanning = true;
    m_scanningPath = path;
    auto watcher = new QFutureWatcher<Snapshot>(this);
    connect(watcher, &QFutureWatcher<Snapshot>::finished, this, [this, watcher]() {
        const Snapshot snapshot = watcher->result();
        watcher->deleteLater();
        if (m_directories.contains(snapshot.path))
            applySnapshot(snapshot);
        m_scanning = false;
        m_scanningPath.clear();
        updateReady();
        if (!m_pending.isEmpty())
            startScan();
    });
    const QString vaultPath = m_vaultPath;
    watcher->setFuture(QtConcurrent::run([vaultPath, path]() {
        return scanDirectory(vaultPath, path);
    }));
}

void VaultIndex::applySnapshot(const Snapshot &snapshot)
{
    const QString path = snapshot.path;
    if (!snapshot.exists && path != m_vaultPath) {
        const QString parent = QFileInfo(path).absolutePath();
        const bool removedFiles = removeDirectory(path);
        requestDirectory(parent);
        if (m_ready && removedFiles)
            notifyChanged();
        return;
    }
    if (!snapshot.readable) {
        m_unreadable.insert(path);
        return;
    }
    m_unreadable.remove(path);

    const Directory old = m_directories.value(path);
    const QSet<QString> removedFiles = old.files - snapshot.files;
    const QSet<QString> addedFiles = snapshot.files - old.files;
    for (const QString &file : removedFiles) {
        const QString name = QFileInfo(file).fileName();
        m_byName[name].remove(file);
        if (m_byName.value(name).isEmpty())
            m_byName.remove(name);
    }
    for (const QString &file : addedFiles)
        m_byName[QFileInfo(file).fileName()].insert(file);

    const QSet<QString> removedDirs = old.children - snapshot.children;
    const QSet<QString> addedDirs = snapshot.children - old.children;
    bool removedDescendants = false;
    for (const QString &child : removedDirs)
        removedDescendants = removeDirectory(child) || removedDescendants;

    Directory &directory = m_directories[path];
    directory.files = snapshot.files;
    directory.children = snapshot.children;
    if (!m_pending.contains(path))
        m_unscanned.remove(path);
    for (const QString &child : addedDirs) {
        m_directories.insert(child, Directory());
        m_unscanned.insert(child);
        // Watch before scanning so changes during discovery schedule another scan.
        requestDirectory(child);
    }
    const QSet<QString> watched = QSet<QString>::fromList(m_watcher.directories());
    for (const QString &child : snapshot.children - addedDirs) {
        if (!watched.contains(child) && !m_unwatched.contains(child))
            requestDirectory(child);
    }

    if (m_ready && (!removedFiles.isEmpty() || !addedFiles.isEmpty() || removedDescendants
                    || !removedDirs.isEmpty() || !addedDirs.isEmpty()))
        notifyChanged();
}

bool VaultIndex::removeDirectory(const QString &path)
{
    if (!m_directories.contains(path))
        return false;
    const Directory directory = m_directories.take(path);
    const QString parent = QFileInfo(path).absolutePath();
    if (m_directories.contains(parent))
        m_directories[parent].children.remove(path);
    bool removedFiles = !directory.files.isEmpty();
    for (const QString &child : directory.children)
        removedFiles = removeDirectory(child) || removedFiles;
    for (const QString &file : directory.files) {
        const QString name = QFileInfo(file).fileName();
        m_byName[name].remove(file);
        if (m_byName.value(name).isEmpty())
            m_byName.remove(name);
    }
    m_pending.remove(path);
    m_unscanned.remove(path);
    m_unwatched.remove(path);
    m_unreadable.remove(path);
    if (m_watcher.directories().contains(path))
        m_watcher.removePath(path);
    return removedFiles;
}

void VaultIndex::retryIncomplete()
{
    const QSet<QString> incomplete = m_unwatched | m_unreadable;
    if (incomplete.isEmpty())
        return;
    // Changes under an unwatched folder may have been missed in any descendant.
    QSet<QString> paths;
    for (const QString &path : m_directories.keys()) {
        for (const QString &folder : incomplete) {
            if (path == folder || path.startsWith(folder + QLatin1Char('/'))) {
                paths.insert(path);
                break;
            }
        }
    }
    m_unscanned.unite(paths);
    for (const QString &path : paths)
        requestDirectory(path);
}

bool VaultIndex::ensureReady()
{
    if (!m_ready && !m_lookupRetried && (!m_unwatched.isEmpty() || !m_unreadable.isEmpty())) {
        m_lookupRetried = true;
        retryIncomplete();
    }
    return m_ready;
}

void VaultIndex::updateReady()
{
    const bool ready = m_unwatched.isEmpty() && m_unreadable.isEmpty() && m_unscanned.isEmpty();
    if (m_ready == ready)
        return;
    m_ready = ready;
    if (ready)
        m_lookupRetried = false;
    notifyChanged();
}

void VaultIndex::notifyChanged()
{
    ++m_revision;
    emit changed();
}
