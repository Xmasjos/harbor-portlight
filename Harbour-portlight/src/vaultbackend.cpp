#include "vaultbackend.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QLoggingCategory>
#include <QMimeDatabase>
#include <QMimeType>
#include <QSaveFile>
#include <QVariantList>
#include <QUrl>
#include <QtConcurrent/QtConcurrentRun>

Q_LOGGING_CATEGORY(lcVault, "portlight.vault")
Q_LOGGING_CATEGORY(lcStorage, "portlight.storage")

namespace {
bool isTextNote(const QFileInfo &file, const QMimeDatabase &mimeDatabase);

QVariantMap searchNotesInVault(const QString &vaultPath, const QString &query)
{
    const QString needle = query.trimmed();
    if (needle.isEmpty()) {
        return {{QStringLiteral("ok"), true}, {QStringLiteral("matches"), QVariantList()}};
    }

    const QDir vaultDir(vaultPath);
    if (!vaultDir.exists() || !vaultDir.isReadable()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Vault folder is not readable")}};
    }

    QVariantList matches;
    // ponytail: scan files per settled query; add an index only if this becomes slow on the target phone.
    const QMimeDatabase mimeDatabase;
    QDirIterator it(vaultPath,
                    QStringList() << QStringLiteral("*"),
                    QDir::Files | QDir::Readable | QDir::NoSymLinks,
                    QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString path = it.next();
        const QString relativePath = vaultDir.relativeFilePath(path);
        if (relativePath.startsWith(QStringLiteral(".obsidian/"), Qt::CaseInsensitive)
                || relativePath.contains(QStringLiteral("/.obsidian/"), Qt::CaseInsensitive)) {
            continue;
        }
        if (!isTextNote(QFileInfo(path), mimeDatabase)) {
            continue;
        }
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            continue;
        }
        const QString content = QString::fromUtf8(file.readAll());
        const int matchAt = content.indexOf(needle, 0, Qt::CaseInsensitive);
        const bool pathMatches = relativePath.contains(needle, Qt::CaseInsensitive);
        if (matchAt < 0 && !pathMatches) {
            continue;
        }

        QString excerpt;
        if (matchAt >= 0) {
            const int start = qMax(0, matchAt - 50);
            excerpt = content.mid(start, needle.length() + 120).simplified();
            if (start > 0) excerpt.prepend(QStringLiteral("…"));
            if (start + needle.length() + 120 < content.length()) excerpt.append(QStringLiteral("…"));
        } else {
            excerpt = QStringLiteral("Title match");
        }
        matches.append(QVariantMap{
            {QStringLiteral("type"), QStringLiteral("note")},
            {QStringLiteral("hasItems"), false},
            {QStringLiteral("name"), QFileInfo(path).fileName()},
            {QStringLiteral("path"), relativePath},
            {QStringLiteral("excerpt"), excerpt}
        });
    }
    qCDebug(lcVault) << "Note search completed; matches:" << matches.size();
    return {{QStringLiteral("ok"), true}, {QStringLiteral("matches"), matches}};
}

bool isWithinVault(const QString &root, const QString &path)
{
    return !root.isEmpty() && (path == root || path.startsWith(root + QDir::separator()));
}

bool isValidFolderDestination(const QString &source, const QString &destination)
{
    return !source.isEmpty() && !destination.isEmpty()
            && destination != source
            && !destination.startsWith(source + QDir::separator())
            && !QFileInfo::exists(destination);
}

bool isTextNote(const QFileInfo &file, const QMimeDatabase &mimeDatabase)
{
    const QString suffix = file.suffix().toLower();
    if (suffix == QStringLiteral("md") || suffix == QStringLiteral("markdown")) {
        return true;
    }
    const QString mimeType = mimeDatabase.mimeTypeForFile(file.fileName(), QMimeDatabase::MatchExtension).name();
    if (mimeType.startsWith(QStringLiteral("text/"))
            || mimeType == QStringLiteral("application/json")
            || mimeType == QStringLiteral("application/xml")
            || mimeType.endsWith(QStringLiteral("+json"))
            || mimeType.endsWith(QStringLiteral("+xml"))) {
        return true;
    }
    return mimeType == QStringLiteral("application/octet-stream")
            && (file.size() == 0
                || mimeDatabase.mimeTypeForFile(file.filePath(), QMimeDatabase::MatchContent).name()
                        .startsWith(QStringLiteral("text/")));
}

bool isImageFile(const QFileInfo &file)
{
    static const QStringList imageExtensions = {
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("gif"), QStringLiteral("bmp"), QStringLiteral("webp"),
        QStringLiteral("svg"), QStringLiteral("heic"), QStringLiteral("tif"),
        QStringLiteral("tiff")
    };
    return imageExtensions.contains(file.suffix().toLower());
}

QString safeNotePath(const QString &vaultPath, const QString &relativePath)
{
    const QString cleanedPath = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleanedPath == QStringLiteral("..")
            || cleanedPath.startsWith(QStringLiteral("../"))
            || QFileInfo(cleanedPath).suffix().isEmpty()) {
        return QString();
    }
    const QString root = QFileInfo(vaultPath).canonicalFilePath();
    const QString path = QFileInfo(QDir(vaultPath).filePath(cleanedPath)).canonicalFilePath();
    return isWithinVault(root, path) && path != root ? path : QString();
}

QString safeDestinationPath(const QString &vaultPath, const QString &relativePath)
{
    const QString cleaned = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleaned == QStringLiteral("..") || cleaned.startsWith(QStringLiteral("../"))) {
        return QString();
    }
    const QString root = QFileInfo(vaultPath).canonicalFilePath();
    const QString parent = QFileInfo(QDir(vaultPath).filePath(QFileInfo(cleaned).path())).canonicalFilePath();
    if (!isWithinVault(root, parent)) {
        return QString();
    }
    const QString path = QDir(parent).filePath(QFileInfo(cleaned).fileName());
    const QString existing = QFileInfo(path).canonicalFilePath();
    return existing.isEmpty() || existing.startsWith(root + QDir::separator()) ? path : QString();
}

QString safeFolderPath(const QString &vaultPath, const QString &relativePath)
{
    const QString cleaned = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleaned == QStringLiteral("..") || cleaned.startsWith(QStringLiteral("../"))) {
        return QString();
    }
    const QString root = QFileInfo(vaultPath).canonicalFilePath();
    const QString path = QFileInfo(QDir(vaultPath).filePath(cleaned)).canonicalFilePath();
    return isWithinVault(root, path) && path != root
            && QFileInfo(path).isDir() && !QFileInfo(path).isSymLink() ? path : QString();
}

bool copyDirectory(const QString &source, const QString &destination)
{
    if (!QDir().mkdir(destination)) {
        return false;
    }
    const QFileInfoList entries = QDir(source).entryInfoList(
            QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System, QDir::Name);
    for (const QFileInfo &entry : entries) {
        const QString target = QDir(destination).filePath(entry.fileName());
        if (entry.isSymLink()
                || (entry.isDir() ? !copyDirectory(entry.filePath(), target)
                                  : !QFile::copy(entry.filePath(), target))) {
            QDir(destination).removeRecursively();
            return false;
        }
    }
    return true;
}
}

VaultBackend::VaultBackend(QObject *parent)
    : QObject(parent),
      m_vaultPath(QDir::home().filePath(QStringLiteral("Documents/Obsidian")))
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged,
            this, &VaultBackend::folderChanged);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged,
            this, [this](const QString &path) {
        if (path != m_watchedNotePath) return;
        if (QFileInfo::exists(path) && !m_watcher.files().contains(path)) {
            m_watcher.addPath(path);
        }
        emit noteChanged(QDir(m_vaultPath).relativeFilePath(path));
    });
}

QString VaultBackend::vaultPath() const
{
    return m_vaultPath;
}

bool VaultBackend::setVaultPath(const QString &path)
{
    const QString canonicalPath = QFileInfo(path).canonicalFilePath();
    if (canonicalPath.isEmpty() || !QFileInfo(canonicalPath).isDir()
            || !QFileInfo(canonicalPath).isReadable()) {
        qCWarning(lcVault) << "Rejected inaccessible vault directory";
        return false;
    }
    if (m_vaultPath == canonicalPath) return true;
    m_vaultPath = canonicalPath;
    qCDebug(lcVault) << "Vault directory changed";
    emit vaultPathChanged();
    emit folderChanged();
    return true;
}

void VaultBackend::watchFolder(const QString &relativeFolder)
{
    const QStringList directories = m_watcher.directories();
    if (directories.size() > 0) {
        m_watcher.removePaths(directories);
    }

    const QString cleanedFolder = QDir::cleanPath(relativeFolder);
    if (QDir::isAbsolutePath(relativeFolder) || cleanedFolder == QStringLiteral("..")
            || cleanedFolder.startsWith(QStringLiteral("../"))) {
        return;
    }
    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString folder = relativeFolder.isEmpty()
            ? root : QFileInfo(QDir(m_vaultPath).filePath(cleanedFolder)).canonicalFilePath();
    if (!isWithinVault(root, folder)
            || !QFileInfo(folder).isDir() || !QDir(folder).isReadable()) {
        return;
    }
    m_watcher.addPath(folder);
}

void VaultBackend::watchNote(const QString &relativePath)
{
    const QStringList files = m_watcher.files();
    if (!files.isEmpty()) {
        m_watcher.removePaths(files);
    }

    const QString path = safeNotePath(m_vaultPath, relativePath);
    m_watchedNotePath = path;
    if (!path.isEmpty()) {
        m_watcher.addPath(path);
    }
}

void VaultBackend::unwatchNote()
{
    watchNote(QString());
}

QVariantMap VaultBackend::listVaultEntries(const QString &relativeFolder) const
{
    const QString cleanedFolder = QDir::cleanPath(relativeFolder);
    if (QDir::isAbsolutePath(relativeFolder) || cleanedFolder == QStringLiteral("..")
            || cleanedFolder.startsWith(QStringLiteral("../"))) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid folder path")}};
    }

    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString folderPath = relativeFolder.isEmpty()
            ? root : QFileInfo(QDir(m_vaultPath).filePath(cleanedFolder)).canonicalFilePath();
    if (!isWithinVault(root, folderPath)
            || !QFileInfo(folderPath).isDir()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder is outside the vault or does not exist")}};
    }

    const QDir folder(folderPath);
    if (!folder.isReadable()) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("Folder is not readable")}};
    }

    QVariantList entries;
    const QFileInfoList folders = folder.entryInfoList(
            QDir::Dirs | QDir::NoDotAndDotDot | QDir::Readable | QDir::NoSymLinks, QDir::Name);
    for (const QFileInfo &entry : folders) {
        if (entry.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) == 0) {
            continue;
        }
        const QDir childFolder(entry.filePath());
        const QFileInfoList childEntries = childFolder.entryInfoList(
                QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable | QDir::NoSymLinks,
                QDir::NoSort);
        bool hasItems = false;
        for (const QFileInfo &child : childEntries) {
            if (child.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) != 0) {
                hasItems = true;
                break;
            }
        }
        entries.append(QVariantMap{
            {QStringLiteral("type"), QStringLiteral("folder")},
            {QStringLiteral("hasItems"), hasItems},
            {QStringLiteral("name"), entry.fileName()},
            {QStringLiteral("path"), QDir(root).relativeFilePath(entry.filePath())}
        });
    }

    const QFileInfoList files = folder.entryInfoList(
            QDir::Files | QDir::Readable | QDir::NoSymLinks, QDir::Name);
    const QMimeDatabase mimeDatabase;
    for (const QFileInfo &entry : files) {
        const bool textNote = isTextNote(entry, mimeDatabase);
        const bool image = isImageFile(entry);
        entries.append(QVariantMap{
            {QStringLiteral("type"), textNote ? QStringLiteral("note")
                                              : image ? QStringLiteral("image")
                                                      : QStringLiteral("unsupported")},
            {QStringLiteral("hasItems"), false},
            {QStringLiteral("name"), entry.fileName()},
            {QStringLiteral("path"), QDir(root).relativeFilePath(entry.filePath())}
        });
    }

    qCDebug(lcVault) << "Listed vault entries:" << entries.size();
    return {{QStringLiteral("ok"), true}, {QStringLiteral("entries"), entries}};
}

void VaultBackend::searchNotesAsync(const QString &query, int requestId)
{
    const QString vaultPath = m_vaultPath;
    QFutureWatcher<QVariantMap> *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this, [this, watcher, query, requestId]() {
        emit searchNotesCompleted(requestId, query, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, query]() {
        return searchNotesInVault(vaultPath, query);
    }));
}

QVariantMap VaultBackend::readNote(const QString &relativePath) const
{
    const QString path = safeNotePath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Note is outside the vault")}};
    }

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        qCWarning(lcStorage) << "Unable to read note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }

    qCDebug(lcStorage) << "Note read";
    return {{QStringLiteral("ok"), true},
            {QStringLiteral("content"), QString::fromUtf8(file.readAll())}};
}

void VaultBackend::readNoteAsync(const QString &relativePath, int requestId)
{
    const QString vaultPath = m_vaultPath;
    QFutureWatcher<QVariantMap> *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this,
            [this, watcher, relativePath, requestId]() {
        emit readNoteCompleted(requestId, relativePath, watcher->result());
        watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run([vaultPath, relativePath]() {
        const QString path = safeNotePath(vaultPath, relativePath);
        if (path.isEmpty()) {
            return QVariantMap{{QStringLiteral("ok"), false},
                               {QStringLiteral("error"), QStringLiteral("Note is outside the vault")}};
        }
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            return QVariantMap{{QStringLiteral("ok"), false},
                               {QStringLiteral("error"), file.errorString()}};
        }
        return QVariantMap{{QStringLiteral("ok"), true},
                           {QStringLiteral("content"), QString::fromUtf8(file.readAll())}};
    }));
}

QString VaultBackend::imageUrl(const QString &relativePath) const
{
    const QString path = safeNotePath(m_vaultPath, relativePath);
    const QFileInfo file(path);
    return !path.isEmpty() && file.isFile() && file.isReadable()
            ? QUrl::fromLocalFile(path).toString() : QString();
}

QString VaultBackend::resolveImageUrl(const QString &relativePath, bool allowFilenameSearch) const
{
    const QString exactMatch = imageUrl(relativePath);
    if (!exactMatch.isEmpty()) return exactMatch;
    if (!allowFilenameSearch) return QString();

    const QString fileName = QFileInfo(relativePath).fileName();
    if (fileName.isEmpty()) return QString();

    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    QDirIterator it(root, QDir::Files | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
    QString match;
    while (it.hasNext()) {
        const QString path = it.next();
        const QString relative = QDir(root).relativeFilePath(path);
        if (relative.startsWith(QStringLiteral(".obsidian/"))
                || QFileInfo(path).fileName() != fileName) {
            continue;
        }
        if (!match.isEmpty()) return QString();
        match = relative;
    }
    return match.isEmpty() ? QString() : imageUrl(match);
}

QVariantMap VaultBackend::importImage(const QString &sourcePath,
                                      const QString &relativeFolder) const
{
    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QFileInfo sourceInfo(sourcePath);
    const QString source = sourceInfo.canonicalFilePath();
    const QFileInfo sourceFile(source);
    if (root.isEmpty() || source.isEmpty() || !sourceFile.isFile()
            || !sourceFile.isReadable() || !isImageFile(sourceFile)) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("Selected file is not a readable image")}};
    }

    if (isWithinVault(root, source)) {
        return {{QStringLiteral("ok"), true},
                {QStringLiteral("path"), QDir(root).relativeFilePath(source)}};
    }

    const QString folder = relativeFolder.isEmpty()
            ? root : safeFolderPath(m_vaultPath, relativeFolder);
    if (folder.isEmpty()) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("Image destination folder is invalid")}};
    }

    QString fileName = sourceFile.fileName();
    fileName.replace(QLatin1Char('<'), QLatin1Char('_'));
    fileName.replace(QLatin1Char('>'), QLatin1Char('_'));
    QFileInfo nameInfo(fileName);
    QString baseName = nameInfo.completeBaseName();
    const QString suffix = nameInfo.suffix();
    if (baseName.isEmpty()) baseName = QStringLiteral("image");

    // shortcut: stop after 999 collisions; raise if vaults hit this filename limit.
    for (int index = 0; index < 1000; ++index) {
        const QString candidate = baseName
                + (index ? QStringLiteral(" %1").arg(index) : QString())
                + (suffix.isEmpty() ? QString() : QStringLiteral(".") + suffix);
        const QString destination = QDir(folder).filePath(candidate);
        const QFileInfo destinationInfo(destination);
        if (destinationInfo.exists() || destinationInfo.isSymLink()) continue;
        if (!QFile::copy(source, destination)) {
            qCWarning(lcStorage) << "Unable to import image";
            return {{QStringLiteral("ok"), false},
                    {QStringLiteral("error"), QStringLiteral("Image could not be copied into the vault")}};
        }
        qCDebug(lcStorage) << "Image imported";
        return {{QStringLiteral("ok"), true},
                {QStringLiteral("path"), QDir(root).relativeFilePath(destination)}};
    }

    return {{QStringLiteral("ok"), false},
            {QStringLiteral("error"), QStringLiteral("Unable to find an unused image filename")}};
}

QVariantMap VaultBackend::writeNote(const QString &relativePath, const QString &content,
                                    const QString &expectedContent) const
{
    const QString path = safeDestinationPath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Note is outside the vault")}};
    }
    QFile current(path);
    if (current.open(QIODevice::ReadOnly)) {
        if (QString::fromUtf8(current.readAll()) != expectedContent) {
            qCWarning(lcStorage) << "Note save blocked by an external change";
            return {{QStringLiteral("ok"), false},
                    {QStringLiteral("conflict"), true},
                    {QStringLiteral("error"), QStringLiteral("The note changed outside this app")}};
        }
    } else {
        qCWarning(lcStorage) << "Note save blocked because the current note could not be read";
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("conflict"), true},
                {QStringLiteral("error"), QStringLiteral("The note changed outside this app")}};
    }
    QSaveFile file(path);
    const QByteArray bytes = content.toUtf8();
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)
            || file.write(bytes) != bytes.size() || !file.commit()) {
        qCWarning(lcStorage) << "Unable to save note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }
    qCDebug(lcStorage) << "Note saved";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::createNote(const QString &relativePath, const QString &content) const
{
    const QString path = safeDestinationPath(m_vaultPath, relativePath);
    if (path.isEmpty() || QFileInfo(path).suffix().isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    if (QFileInfo::exists(path)) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("A note with that name already exists")}};
    }
    QSaveFile file(path);
    const QByteArray bytes = content.toUtf8();
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)
            || file.write(bytes) != bytes.size() || !file.commit()) {
        qCWarning(lcStorage) << "Unable to create note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }
    qCDebug(lcStorage) << "Note created";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::createFolder(const QString &relativePath) const
{
    const QString cleaned = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleaned == QStringLiteral("..") || cleaned.startsWith(QStringLiteral("../"))) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid folder name")}};
    }
    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString parent = QFileInfo(QDir(m_vaultPath).filePath(QFileInfo(cleaned).path())).canonicalFilePath();
    if (!isWithinVault(root, parent)) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder is outside the vault")}};
    }
    const QString path = QDir(parent).filePath(QFileInfo(cleaned).fileName());
    if (QFileInfo::exists(path) || !QDir().mkdir(path)) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder already exists or could not be created")}};
    }
    qCDebug(lcStorage) << "Folder created";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::deleteFolder(const QString &relativePath) const
{
    const QString path = safeFolderPath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid folder path")}};
    }
    if (!QDir(path).removeRecursively()) {
        qCWarning(lcStorage) << "Unable to delete folder";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder could not be deleted")}};
    }
    qCDebug(lcStorage) << "Folder deleted";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::copyFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = safeFolderPath(m_vaultPath, relativePath);
    const QString destination = safeDestinationPath(m_vaultPath, destinationPath);
    if (!isValidFolderDestination(source, destination)) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid or existing destination folder")}};
    }
    if (!copyDirectory(source, destination)) {
        qCWarning(lcStorage) << "Unable to copy folder";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder could not be copied")}};
    }
    qCDebug(lcStorage) << "Folder copied";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::moveFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = safeFolderPath(m_vaultPath, relativePath);
    const QString destination = safeDestinationPath(m_vaultPath, destinationPath);
    if (!isValidFolderDestination(source, destination)) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid or existing destination folder")}};
    }
    if (!QDir().rename(source, destination)) {
        qCWarning(lcStorage) << "Unable to move folder";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder could not be moved")}};
    }
    qCDebug(lcStorage) << "Folder moved";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::deleteNote(const QString &relativePath) const
{
    const QString path = safeNotePath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Note is outside the vault")}};
    }
    if (!QFile::remove(path)) {
        qCWarning(lcStorage) << "Unable to delete note";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Note could not be deleted")}};
    }
    qCDebug(lcStorage) << "Note deleted";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultBackend::copyNote(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = safeNotePath(m_vaultPath, relativePath);
    const QString destination = safeDestinationPath(m_vaultPath, destinationPath);
    if (source.isEmpty() || destination.isEmpty() || QFileInfo(destination).suffix().isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    if (QFileInfo::exists(destination) || !QFile::copy(source, destination)) {
        qCWarning(lcStorage) << "Unable to copy note";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Destination exists or note could not be copied")}};
    }
    qCDebug(lcStorage) << "Note copied";
    return {{QStringLiteral("ok"), true}, {QStringLiteral("path"), QDir(m_vaultPath).relativeFilePath(destination)}};
}

QVariantMap VaultBackend::moveNote(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = safeNotePath(m_vaultPath, relativePath);
    const QString destination = safeDestinationPath(m_vaultPath, destinationPath);
    if (source.isEmpty() || destination.isEmpty() || QFileInfo(destination).suffix().isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    if (QFileInfo::exists(destination) || !QFile::rename(source, destination)) {
        qCWarning(lcStorage) << "Unable to move note";
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Destination exists or note could not be moved")}};
    }
    qCDebug(lcStorage) << "Note moved";
    return {{QStringLiteral("ok"), true}, {QStringLiteral("path"), QDir(m_vaultPath).relativeFilePath(destination)}};
}
