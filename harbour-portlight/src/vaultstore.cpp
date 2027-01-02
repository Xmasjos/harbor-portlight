#include "vaultstore.h"

#include "vaultfileutils.h"
#include "vaultindex.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLoggingCategory>
#include <QMimeDatabase>
#include <QSaveFile>
#include <QStringList>
#include <QTemporaryDir>
#include <QUrl>
#include <QVariantList>

#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <sys/syscall.h>
#include <unistd.h>

// Q_LOGGING_CATEGORY(lcVault, "portlight.vault")
Q_LOGGING_CATEGORY(lcStorage, "portlight.storage")

namespace {
int writeNewNoteExclusively(const QByteArray &path, const QByteArray &bytes, bool &incomplete)
{
    const int fd = ::open(path.constData(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0666);
    if (fd < 0)
        return errno;

    int error = 0;
    for (int written = 0; written < bytes.size();) {
        const ssize_t count = ::write(fd, bytes.constData() + written, bytes.size() - written);
        if (count < 0 && errno == EINTR)
            continue;
        if (count <= 0) {
            error = count == 0 ? EIO : errno;
            break;
        }
        written += count;
    }
    if (!error && ::fsync(fd) != 0)
        error = errno;
    if (::close(fd) != 0 && !error)
        error = errno;

    // On failure the new file may be incomplete. Removing its pathname could
    // delete a replacement that sync installed while the descriptor was open.
    incomplete = error != 0;
    return error;
}

int publishNewNote(const QString &temporaryPath, const QString &path,
                   const QByteArray &bytes, bool &incomplete)
{
    const QByteArray source = QFile::encodeName(temporaryPath);
    const QByteArray destination = QFile::encodeName(path);
#ifdef SYS_renameat2
    // Older Sailfish toolchains can lack the libc wrapper and flag declaration.
    constexpr unsigned int noReplace = 1; // RENAME_NOREPLACE
    if (::syscall(SYS_renameat2, AT_FDCWD, source.constData(),
                  AT_FDCWD, destination.constData(), noReplace) == 0) {
        return 0;
    }
    const int renameError = errno;
    if (renameError != ENOSYS && renameError != EINVAL && renameError != EOPNOTSUPP)
        return renameError;
#endif
    if (::link(source.constData(), destination.constData()) == 0)
        return 0;
    const int linkError = errno;
    if (linkError != EPERM && linkError != EOPNOTSUPP && linkError != ENOSYS)
        return linkError;

    // Older FAT mounts support neither no-replace rename nor hard links.
    QFile::remove(temporaryPath);
    return writeNewNoteExclusively(destination, bytes, incomplete);
}

QVariantMap templateError(const QString &message)
{
    return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), message}};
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

QString resolveSafeFilePath(const QString &vaultPath, const QString &relativePath)
{
    const QString cleanedPath = QDir::cleanPath(relativePath);
    if (relativePath.isEmpty() || QDir::isAbsolutePath(relativePath)
            || cleanedPath == QStringLiteral("..")
            || cleanedPath.startsWith(QStringLiteral("../"))) {
        return QString();
    }
    const QString root = QFileInfo(vaultPath).canonicalFilePath();
    const QString path = QFileInfo(QDir(vaultPath).filePath(cleanedPath)).canonicalFilePath();
    return isWithinVault(root, path) && path != root ? path : QString();
}

QString resolveSafeNotePath(const QString &vaultPath, const QString &relativePath)
{
    return QFileInfo(QDir::cleanPath(relativePath)).suffix().isEmpty()
            ? QString() : resolveSafeFilePath(vaultPath, relativePath);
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

QString resolveSafeFolderPath(const QString &vaultPath, const QString &relativePath)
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

QString ensureAttachmentFolder(const QString &root, const QString &relativeFolder)
{
    if (QDir::isAbsolutePath(relativeFolder))
        return QString();
    const QStringList parts = relativeFolder.split(QLatin1Char('/'), QString::SkipEmptyParts);
    for (const QString &part : parts) {
        if (part == QLatin1String("..") || part.compare(QLatin1String(".obsidian"), Qt::CaseInsensitive) == 0)
            return QString();
    }

    // Validate each parent before creating the next directory. Never follow symlinks.
    QString folder = root;
    for (const QString &part : parts) {
        if (part == QLatin1String(".")) continue;
        const QFileInfo entry(QDir(folder).filePath(part));
        if (entry.isSymLink() || (!entry.exists() && !QDir(folder).mkdir(part)))
            return QString();
        const QFileInfo created(entry.filePath());
        folder = created.canonicalFilePath();
        if (!created.isDir() || created.isSymLink() || !isWithinVault(root, folder))
            return QString();
    }
    return folder;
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

VaultStore::VaultStore(const QString &vaultPath)
    : m_vaultPath(vaultPath)
{
}

QString VaultStore::vaultPath() const
{
    return m_vaultPath;
}

void VaultStore::setVaultPath(const QString &vaultPath)
{
    m_vaultPath = vaultPath;
}

QString VaultStore::safeFilePath(const QString &relativePath) const
{
    const QString path = resolveSafeFilePath(m_vaultPath, relativePath);
    const QFileInfo file(path);
    return !path.isEmpty() && file.isFile() && file.isReadable() ? path : QString();
}

QString VaultStore::safeNotePath(const QString &relativePath) const
{
    return resolveSafeNotePath(m_vaultPath, relativePath);
}

QString VaultStore::folderPath(const QString &relativePath) const
{
    const QString cleanedFolder = QDir::cleanPath(relativePath);
    if (QDir::isAbsolutePath(relativePath) || cleanedFolder == QStringLiteral("..")
            || cleanedFolder.startsWith(QStringLiteral("../"))) {
        return QString();
    }

    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString path = relativePath.isEmpty()
            ? root : QFileInfo(QDir(m_vaultPath).filePath(cleanedFolder)).canonicalFilePath();
    return isWithinVault(root, path) && QFileInfo(path).isDir() ? path : QString();
}

QString VaultStore::safeFolderPath(const QString &relativePath) const
{
    return resolveSafeFolderPath(m_vaultPath, relativePath);
}

QVariantMap VaultStore::listVaultEntries(const QString &relativeFolder, const VaultIndex *index) const
{
    const QString cleanedFolder = QDir::cleanPath(relativeFolder);
    if (QDir::isAbsolutePath(relativeFolder) || cleanedFolder == QStringLiteral("..")
            || cleanedFolder.startsWith(QStringLiteral("../"))) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid folder path")}};
    }

    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString resolvedFolderPath = folderPath(relativeFolder);
    if (resolvedFolderPath.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Folder is outside the vault or does not exist")}};
    }

    const QDir folder(resolvedFolderPath);
    if (!folder.isReadable()) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("Folder is not readable")}};
    }

    QVariantList entries;
    QFileInfoList folders;
    QFileInfoList files;
    QHash<QString, bool> indexedHasItems;
    const bool indexed = index && index->vaultPath() == root
            && index->folderEntries(relativeFolder, folders, files, indexedHasItems);
    if (!indexed) {
        folders = folder.entryInfoList(
                    QDir::Dirs | QDir::NoDotAndDotDot | QDir::Readable | QDir::NoSymLinks, QDir::Name);
        files = folder.entryInfoList(
                    QDir::Files | QDir::Readable | QDir::NoSymLinks, QDir::Name);
    }
    for (const QFileInfo &entry : folders) {
        if (entry.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) == 0) {
            continue;
        }
        bool hasItems = indexed && indexedHasItems.value(entry.absoluteFilePath());
        if (!indexed) {
            const QDir childFolder(entry.filePath());
            const QFileInfoList childEntries = childFolder.entryInfoList(
                        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable | QDir::NoSymLinks,
                        QDir::NoSort);
            for (const QFileInfo &child : childEntries) {
                if (child.fileName().compare(QStringLiteral(".obsidian"), Qt::CaseInsensitive) != 0) {
                    hasItems = true;
                    break;
                }
            }
        }
        entries.append(QVariantMap{
            {QStringLiteral("type"), QStringLiteral("folder")},
            {QStringLiteral("hasItems"), hasItems},
            {QStringLiteral("name"), entry.fileName()},
            {QStringLiteral("path"), QDir(root).relativeFilePath(entry.filePath())}
        });
    }

    const QMimeDatabase mimeDatabase;
    for (const QFileInfo &entry : files) {
        const bool textNote = VaultFileUtils::isTextNote(entry, mimeDatabase);
        const bool image = VaultFileUtils::isImageFile(entry);
        entries.append(QVariantMap{
            {QStringLiteral("type"), textNote ? QStringLiteral("note")
                                              : image ? QStringLiteral("image")
                                                      : QStringLiteral("unsupported")},
            {QStringLiteral("hasItems"), false},
            {QStringLiteral("name"), entry.fileName()},
            {QStringLiteral("path"), QDir(root).relativeFilePath(entry.filePath())}
        });
    }

    qCDebug(lcStorage) << "Listed vault entries:" << entries.size();
    return {{QStringLiteral("ok"), true}, {QStringLiteral("entries"), entries}};
}

QString VaultStore::templateFolderPath(const QString &relativeFolder) const
{
    if (m_vaultPath.isEmpty() || relativeFolder.isEmpty()
            || relativeFolder != QDir::cleanPath(relativeFolder)
            || QDir::isAbsolutePath(relativeFolder))
        return QString();

    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QString resolved = folderPath(relativeFolder);
    if (resolved.isEmpty() || !QDir(resolved).isReadable())
        return QString();
    if (relativeFolder == QLatin1String("."))
        return resolved == root ? resolved : QString();

    const QStringList parts = relativeFolder.split(QLatin1Char('/'));
    for (const QString &part : parts) {
        if (part.startsWith(QLatin1Char('.')))
            return QString();
    }
    return resolved == QDir(root).filePath(relativeFolder) ? resolved : QString();
}

QVariantMap VaultStore::listTemplates(const QString &relativeFolder, bool stopAfterFirst) const
{
    const QString folder = templateFolderPath(relativeFolder);
    if (folder.isEmpty())
        return templateError(QStringLiteral("Template folder is unavailable"));

    QStringList paths;
    const QDir root(folder);
    QDirIterator entries(folder, QDir::Files | QDir::Readable | QDir::NoSymLinks,
                         QDirIterator::Subdirectories);
    while (entries.hasNext()) {
        entries.next();
        if (!VaultFileUtils::isMarkdownFile(entries.fileInfo()))
            continue;
        paths.append(root.relativeFilePath(entries.filePath()));
        if (stopAfterFirst)
            break;
    }
    paths.sort(Qt::CaseInsensitive);
    return {{QStringLiteral("ok"), true}, {QStringLiteral("paths"), paths}};
}

QVariantMap VaultStore::readTemplate(const QString &relativeFolder, const QString &relativePath) const
{
    const QString folder = templateFolderPath(relativeFolder);
    if (folder.isEmpty())
        return templateError(QStringLiteral("Template folder is unavailable"));
    if (relativePath.isEmpty() || relativePath != QDir::cleanPath(relativePath)
            || QDir::isAbsolutePath(relativePath))
        return templateError(QStringLiteral("Invalid template path"));
    const QStringList parts = relativePath.split(QLatin1Char('/'));
    for (const QString &part : parts) {
        if (part.startsWith(QLatin1Char('.')))
            return templateError(QStringLiteral("Invalid template path"));
    }

    const QString path = QDir(relativeFolder).filePath(relativePath);
    const QString resolved = safeFilePath(path);
    if (resolved.isEmpty() || resolved != QDir(folder).filePath(relativePath)
            || !VaultFileUtils::isMarkdownFile(QFileInfo(resolved)))
        return templateError(QStringLiteral("Template is unavailable"));
    return readNote(path);
}

QVariantMap VaultStore::readNote(const QString &relativePath) const
{
    const QString path = resolveSafeNotePath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Note is outside the vault")}};
    }

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        qCWarning(lcStorage) << "Unable to read note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }

    const QByteArray bytes = file.readAll();
    if (file.error() != QFileDevice::NoError)
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};

    QString content = QString::fromUtf8(bytes);
    if (bytes.startsWith("\xef\xbb\xbf") && content.toUtf8() != bytes)
        content.prepend(QChar(0xfeff));
    if (content.toUtf8() != bytes) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("This note is not valid UTF-8")}};
    }

    qCDebug(lcStorage) << "Note read";
    return {{QStringLiteral("ok"), true},
            {QStringLiteral("content"), content}};
}

QString VaultStore::imageUrl(const QString &relativePath) const
{
    const QString path = resolveSafeNotePath(m_vaultPath, relativePath);
    const QFileInfo file(path);
    return !path.isEmpty() && file.isFile() && file.isReadable()
            ? QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded) : QString();
}

QVariantMap VaultStore::importImage(const QString &sourcePath,
                                      const QString &relativeFolder) const
{
    const QString root = QFileInfo(m_vaultPath).canonicalFilePath();
    const QFileInfo sourceInfo(sourcePath);
    const QString source = sourceInfo.canonicalFilePath();
    const QFileInfo sourceFile(source);
    if (root.isEmpty() || source.isEmpty() || !sourceFile.isFile()
            || !sourceFile.isReadable() || !VaultFileUtils::isImageFile(sourceFile)) {
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("error"), QStringLiteral("Selected file is not a readable image")}};
    }

    if (isWithinVault(root, source)) {
        return {{QStringLiteral("ok"), true},
                {QStringLiteral("path"), QDir(root).relativeFilePath(source)}};
    }

    const QString folder = ensureAttachmentFolder(root, relativeFolder);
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

QVariantMap VaultStore::writeNote(const QString &relativePath, const QString &content,
                                    const QString &expectedContent) const
{
    const QString path = resolveSafeNotePath(m_vaultPath, relativePath);
    if (path.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("conflict"), true},
                {QStringLiteral("error"), QStringLiteral("The note is no longer available")}};
    }
    QSaveFile file(path);
    const QByteArray bytes = content.toUtf8();
    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size()) {
        qCWarning(lcStorage) << "Unable to write note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }

    QFile current(path);
    if (resolveSafeNotePath(m_vaultPath, relativePath) != path || !current.open(QIODevice::ReadOnly)
            || current.readAll() != expectedContent.toUtf8() || current.error() != QFileDevice::NoError) {
        file.cancelWriting();
        qCWarning(lcStorage) << "Note save blocked by an external change";
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("conflict"), true},
                {QStringLiteral("error"), QStringLiteral("The note changed outside this app")}};
    }
    current.close();
    if (!file.commit()) {
        qCWarning(lcStorage) << "Unable to save note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }
    qCDebug(lcStorage) << "Note saved";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultStore::createNote(const QString &relativePath, const QString &content) const
{
    const QString path = safeDestinationPath(m_vaultPath, relativePath);
    if (path.isEmpty() || QFileInfo(path).suffix().isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    const QFileInfo target(path);
    if (target.exists() || target.isSymLink()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("A note with that name already exists")}};
    }
    QTemporaryDir staging(target.dir().filePath(QStringLiteral(".portlight-note-XXXXXX")));
    if (!staging.isValid()) {
        qCWarning(lcStorage) << "Unable to stage note:" << staging.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), staging.errorString()}};
    }

    QFile file(QDir(staging.path()).filePath(QStringLiteral("note")));
    const QByteArray bytes = content.toUtf8();
    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.flush()) {
        qCWarning(lcStorage) << "Unable to create note:" << file.errorString();
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), file.errorString()}};
    }
    bool incomplete = false;
    int error = ::fsync(file.handle()) == 0 ? 0 : errno;
    file.close();
    if (error == 0)
        error = publishNewNote(file.fileName(), path, bytes, incomplete);
    if (error == EEXIST) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("A note with that name already exists")}};
    }
    if (error != 0) {
        QString message = QString::fromLocal8Bit(std::strerror(error));
        if (incomplete)
            message = QStringLiteral("New note %1 may be incomplete. %2").arg(relativePath, message);
        qCWarning(lcStorage) << "Unable to create note:" << message;
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), message}};
    }
    qCDebug(lcStorage) << "Note created";
    return {{QStringLiteral("ok"), true}};
}

QVariantMap VaultStore::createFolder(const QString &relativePath) const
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

QVariantMap VaultStore::deleteFolder(const QString &relativePath) const
{
    const QString path = resolveSafeFolderPath(m_vaultPath, relativePath);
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

QVariantMap VaultStore::copyFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = resolveSafeFolderPath(m_vaultPath, relativePath);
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

QVariantMap VaultStore::moveFolder(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = resolveSafeFolderPath(m_vaultPath, relativePath);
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

QVariantMap VaultStore::deleteNote(const QString &relativePath) const
{
    const QString path = resolveSafeNotePath(m_vaultPath, relativePath);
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

QVariantMap VaultStore::copyNote(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = resolveSafeNotePath(m_vaultPath, relativePath);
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

QVariantMap VaultStore::renameNote(const QString &relativePath, const QString &title) const
{
    QString cleanName = title.trimmed();
    QString extension = QFileInfo(relativePath).suffix();
    if (extension.isEmpty()) extension = QStringLiteral("md");
    const QString extensionWithDot = QStringLiteral(".") + extension;
    if (cleanName.endsWith(extensionWithDot, Qt::CaseInsensitive))
        cleanName.chop(extensionWithDot.length());
    if (cleanName.isEmpty() || cleanName == QStringLiteral(".")
            || cleanName == QStringLiteral("..")
            || cleanName.contains(QLatin1Char('/'))
            || cleanName.contains(QLatin1Char('\\'))) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note name")}};
    }
    for (int i = 0; i < cleanName.length(); ++i) {
        if (cleanName.at(i).unicode() <= 0x1f) {
            return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note name")}};
        }
    }

    const QString fileName = cleanName + extensionWithDot;
    if (fileName.toUtf8().size() > 255) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note name")}};
    }

    const QString source = resolveSafeNotePath(m_vaultPath, relativePath);
    if (source.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    const QString sourceFolder = QFileInfo(relativePath).path();
    const QString destinationPath = QDir::cleanPath(QDir(sourceFolder).filePath(fileName));
    const QString destination = safeDestinationPath(m_vaultPath, destinationPath);
    if (destination.isEmpty()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Invalid note path")}};
    }
    if (destination == source) {
        return {{QStringLiteral("ok"), true}, {QStringLiteral("path"), relativePath}};
    }
    return moveNote(relativePath, destinationPath);
}

QVariantMap VaultStore::moveNote(const QString &relativePath, const QString &destinationPath) const
{
    const QString source = resolveSafeNotePath(m_vaultPath, relativePath);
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
