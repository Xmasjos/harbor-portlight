#include "markdownDocument.h"

#include "markdownFileWorker.h"
#include "markdownparser.h"
#include "vaultstore.h"
#include "vaultindex.h"
#include "vaultfileutils.h"

#include <QDir>
#include <QFileInfo>
#include <QInputMethodEvent>
#include <QKeyEvent>
#include <QLoggingCategory>
#include <QMimeDatabase>
#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextDocumentFragment>
#include <QTimer>
#include <QUrl>

Q_LOGGING_CATEGORY(lcPreviewImages, "portlight.preview")

namespace {
QString decodeImageDestination(const QString &destination)
{
    static const QRegularExpression entity(
        QStringLiteral("&(?:[a-zA-Z][a-zA-Z0-9]*|#[0-9]+|#[xX][0-9a-fA-F]+);"));
    QString result;
    int start = 0;
    auto matches = entity.globalMatch(destination);
    while (matches.hasNext()) {
        const auto match = matches.next();
        result += destination.mid(start, match.capturedStart() - start);
        result += QTextDocumentFragment::fromHtml(match.captured()).toPlainText();
        start = match.capturedEnd();
    }
    return start == 0 ? destination : result + destination.mid(start);
}

QString editorProjection(QString source)
{
    source.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    source.replace(QLatin1Char('\r'), QLatin1Char('\n'));
    source.replace(QChar(QChar::ParagraphSeparator), QLatin1Char('\n'));
    source.replace(QChar(QChar::LineSeparator), QLatin1Char('\n'));
    source.replace(QChar(0x00a0), QLatin1Char(' '));
    return source;
}

int sourceOffset(const QString &source, int offset)
{
    int pos = 0;
    for (int i = 0; i < offset && pos < source.size(); ++i) {
        if (source.at(pos++) == QLatin1Char('\r') && pos < source.size()
                && source.at(pos) == QLatin1Char('\n')) {
            ++pos;
        }
    }
    return pos;
}

QString lineEnding(const QString &source, int start)
{
    for (int i = start; i < source.size(); ++i) {
        if (source.at(i) == QLatin1Char('\n'))
            return QStringLiteral("\n");
        if (source.at(i) == QLatin1Char('\r'))
            return source.mid(i, source.mid(i, 2) == QStringLiteral("\r\n") ? 2 : 1);
    }
    return QStringLiteral("\n");
}

bool wrapsText(const QString &wrapped, const QString &text,
               const QString &opening, const QString &closing)
{
    return wrapped.size() == opening.size() + text.size() + closing.size()
            && wrapped.startsWith(opening) && wrapped.endsWith(closing)
            && wrapped.midRef(opening.size(), text.size()) == text;
}

bool preserveFormattedText(const QString &original, const QString &raw, QString &replacement)
{
    struct Delimiters {
        QString opening;
        QString closing;
    };
    static const Delimiters formats[] = {
        {QStringLiteral("*"), QStringLiteral("*")},
        {QStringLiteral("**"), QStringLiteral("**")},
        {QStringLiteral("~~"), QStringLiteral("~~")},
        {QStringLiteral("["), QStringLiteral("](url)")}
    };
    for (const Delimiters &format : formats) {
        if (wrapsText(replacement, original, format.opening, format.closing)) {
            replacement = format.opening + raw + format.closing;
            return true;
        }
        if (wrapsText(original, replacement, format.opening, format.closing)) {
            replacement = raw.mid(format.opening.size(),
                                  raw.size() - format.opening.size() - format.closing.size());
            return true;
        }
    }
    return false;
}
}

MarkdownDocument::MarkdownDocument(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &MarkdownDocument::checkFile);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &MarkdownDocument::checkFile);
}

MarkdownDocument::~MarkdownDocument()
{
    m_workerThread.quit();
    m_workerThread.wait();
}

QString MarkdownDocument::fileName() const
{
    return QFileInfo(m_relativePath).fileName();
}

QVariantMap MarkdownDocument::listAttachmentEntries(const QString &folder, QObject *fileIndex) const
{
    return VaultStore(m_vaultPath).listVaultEntries(folder, qobject_cast<VaultIndex *>(fileIndex));
}

QString MarkdownDocument::externalAttachmentUrl(const QString &source, bool embedImage) const
{
    const QUrl url(source.trimmed(), QUrl::StrictMode);
    if (!url.isValid())
        return QString();
    const QString scheme = url.scheme();
    if ((scheme == QLatin1String("http") || scheme == QLatin1String("https")) && !url.host().isEmpty())
        return url.toString(QUrl::FullyEncoded);
    if (!embedImage && (scheme == QLatin1String("mailto") || scheme == QLatin1String("tel"))
            && !url.path().isEmpty())
        return url.toString(QUrl::FullyEncoded);
    return QString();
}

QString MarkdownDocument::imageDestination(const QString &destination, bool wikiEmbed) const
{
    return wikiEmbed ? destination : decodeImageDestination(destination);
}

QString MarkdownDocument::insertAttachment(int start, int end, const QString &expectedContents,
                                           const QString &expectedPath, const QString &source,
                                           const QString &kind, QObject *fileIndex,
                                           const QString &attachmentFolder, const QVariantMap &options)
{
    if (!m_ready || isLoading() || expectedContents != m_contents || expectedPath != m_relativePath
            || start < 0 || end < start || end > m_contents.size())
        return tr("The note changed during attachment selection. Try again.");
    QString destination;
    QString fallbackLabel;
    const bool external = kind == QLatin1String("external");
    bool embedImage = external && options.value(QStringLiteral("embedImage")).toBool();
    const int width = embedImage ? options.value(QStringLiteral("width")).toInt() : 0;
    const int height = embedImage ? options.value(QStringLiteral("height")).toInt() : 0;
    if (width < 0 || height < 0 || (!width && height))
        return tr("Invalid image dimensions");
    if (external) {
        destination = externalAttachmentUrl(source, embedImage);
        if (destination.isEmpty())
            return tr("Invalid URL");
        fallbackLabel = source.trimmed();
        destination.replace(QLatin1Char('&'), QStringLiteral("&amp;"));
    } else {
        const VaultStore store(m_vaultPath);
        QString path = source;
        const QString folder = QFileInfo(m_relativePath).path();
        if (kind == QLatin1String("gallery")) {
            // Attachment paths starting with '/' are relative to the vault root.
            const QString importFolder = attachmentFolder.startsWith(QLatin1Char('/'))
                    ? attachmentFolder.mid(1) : QDir(folder).filePath(attachmentFolder);
            const QVariantMap imported = store.importImage(source, importFolder);
            if (!imported.value(QStringLiteral("ok")).toBool())
                return imported.value(QStringLiteral("error")).toString();
            path = imported.value(QStringLiteral("path")).toString();
            auto index = qobject_cast<VaultIndex *>(fileIndex);
            if (index && index->vaultPath() == QFileInfo(m_vaultPath).canonicalFilePath())
                index->refreshParentOf(path);
            embedImage = true;
        } else if (kind == QLatin1String("vault")) {
            const QString resolved = store.safeFilePath(path);
            if (resolved.isEmpty())
                return tr("Selected file is no longer available");
            embedImage = VaultFileUtils::isImageFile(QFileInfo(resolved));
        } else {
            return tr("Invalid attachment source");
        }
        fallbackLabel = QFileInfo(path).fileName();

        const QDir root(m_vaultPath);
        const QDir noteFolder(root.absoluteFilePath(folder));
        QString relative = noteFolder.relativeFilePath(root.absoluteFilePath(path));
        if (!relative.startsWith(QStringLiteral("../")))
            relative.prepend(QStringLiteral("./"));
        destination = QString::fromLatin1(QUrl::toPercentEncoding(relative, "/"));
    }

    QString text = external ? options.value(QStringLiteral("label")).toString().simplified()
                            : embedImage ? QString() : m_contents.mid(start, end - start).simplified();
    if (!embedImage && text.isEmpty())
        text = fallbackLabel.simplified();

    // Treat link and image labels as literal Markdown text.
    QString label;
    for (const QChar ch : text) {
        if (QStringLiteral("\\[]*_`~!<&>|").contains(ch))
            label += QLatin1Char('\\');
        label += ch;
    }
    if (embedImage)
        label = MarkdownParser::imageLabelWithSize(label, width, height);
    const QString markdown = embedImage ? QStringLiteral("![%1](<%2>)").arg(label, destination)
                                        : QStringLiteral("[%1](<%2>)").arg(label, destination);
    return applyEditorText(start, end - start, markdown) < 0 ? tr("Unable to insert attachment") : QString();
}

QString MarkdownDocument::resizeImage(int start, int length, int imageIndex, const QString &expectedContents,
                                      const QString &expectedPath, int width, int height)
{
    return applyImageEdit(start, length, imageIndex, expectedContents, expectedPath, false, width, height);
}

QString MarkdownDocument::removeImage(int start, int length, int imageIndex, const QString &expectedContents,
                                      const QString &expectedPath)
{
    return applyImageEdit(start, length, imageIndex, expectedContents, expectedPath, true, 0, 0);
}

QString MarkdownDocument::applyImageEdit(int start, int length, int imageIndex, const QString &expectedContents,
                                         const QString &expectedPath, bool remove, int width, int height)
{
    if (!m_ready || isLoading() || expectedContents != m_contents || expectedPath != m_relativePath
            || start < 0 || length < 0 || start > m_contents.size() || length > m_contents.size() - start)
        return tr("The note changed during image editing. Try again.");
    const QString region = m_contents.mid(start, length);
    const QVariantMap edit = remove ? MarkdownParser::imageRemovalEdit(region, imageIndex)
                                    : MarkdownParser::imageSizeEdit(region, imageIndex, width, height);
    if (edit.isEmpty())
        return remove ? tr("Unable to remove this image safely. Edit its Markdown source instead.")
                      : tr("Unable to resize this image safely. Edit its Markdown source instead.");
    if (applyEditorText(start + edit.value(QStringLiteral("start")).toInt(),
                        edit.value(QStringLiteral("length")).toInt(),
                        edit.value(QStringLiteral("text")).toString()) < 0)
        return remove ? tr("Unable to remove image") : tr("Unable to resize image");
    return QString();
}

QString MarkdownDocument::previewImageUrl(const QString &destination, bool wikiEmbed,
                                          bool loadRemoteImages, QObject *fileIndex)
{
    const QUrl url(imageDestination(destination, wikiEmbed));
    if (!url.scheme().isEmpty()) {
        const bool remote = !wikiEmbed && url.isValid() && !url.host().isEmpty()
                && (url.scheme() == QStringLiteral("http") || url.scheme() == QStringLiteral("https"));
        if (!remote)
            reportImageFailure(destination, "Image link has an unsupported or invalid URL");
        return remote && loadRemoteImages ? url.toString(QUrl::FullyEncoded) : QString();
    }

    const QString path = wikiEmbed ? destination : url.path();
    if (m_vaultPath.isEmpty() || path.isEmpty() || !url.authority().isEmpty()
            || QDir::isAbsolutePath(path) || path.startsWith(QLatin1Char('\\'))) {
        reportImageFailure(destination, "Image link has an invalid vault path");
        return QString();
    }

    const VaultStore store(m_vaultPath);
    const QString folder = QFileInfo(m_relativePath).path();
    const bool relative = path.startsWith(QStringLiteral("./"))
            || path.startsWith(QStringLiteral("../"));
    if (wikiEmbed && !relative && path.contains(QLatin1Char('/'))) {
        const QString rootMatch = store.imageUrl(path);
        if (!rootMatch.isEmpty())
            return rootMatch;
    }
    const QString nearby = store.imageUrl(folder + QLatin1Char('/') + path);
    if (!nearby.isEmpty())
        return nearby;
    if (relative) {
        reportImageFailure(destination, "Image link target could not be resolved");
        return QString();
    }

    const QString exact = store.imageUrl(path);
    if (!exact.isEmpty())
        return exact;
    const auto index = qobject_cast<VaultIndex *>(fileIndex);
    if (!index || index->vaultPath() != QFileInfo(m_vaultPath).canonicalFilePath()) {
        reportImageFailure(destination, "Image link could not be resolved because the vault index is unavailable");
        return QString();
    }
    const QString indexed = index->uniqueFile(path);
    if (!index->isReady()) {
        if (index->isIncomplete())
            reportImageFailure(destination, "Image link could not be resolved because the vault index is incomplete");
        return QString();
    }
    const QString resolved = store.imageUrl(indexed);
    if (resolved.isEmpty())
        reportImageFailure(destination, "Image link target could not be resolved");
    return resolved;
}

void MarkdownDocument::reportImageStatus(const QString &destination, bool loaded)
{
    if (loaded)
        m_reportedImageFailures.remove(destination);
    else
        reportImageFailure(destination, "Image link target could not be loaded");
}

void MarkdownDocument::reportImageFailure(const QString &destination, const char *reason)
{
    if (m_reportedImageFailures.contains(destination))
        return;
    m_reportedImageFailures.insert(destination);
    qCWarning(lcPreviewImages) << reason;
}

QVariantMap MarkdownDocument::resolvePreviewLink(const QString &destination, QObject *fileIndex) const
{
    const QUrl url(decodeImageDestination(destination));
    if (!url.isValid())
        return {{QStringLiteral("error"), QStringLiteral("Invalid link")}};
    if (!url.scheme().isEmpty()) {
        const QString scheme = url.scheme().toLower();
        if ((scheme == QLatin1String("http") || scheme == QLatin1String("https"))
                && !url.host().isEmpty()) {
            return {{QStringLiteral("type"), QStringLiteral("external")},
                    {QStringLiteral("url"), url.toString(QUrl::FullyEncoded)}};
        }
        if ((scheme == QLatin1String("mailto") || scheme == QLatin1String("tel"))
                && !url.path().isEmpty()) {
            return {{QStringLiteral("type"), QStringLiteral("external")},
                    {QStringLiteral("url"), url.toString(QUrl::FullyEncoded)}};
        }
        return {{QStringLiteral("error"), QStringLiteral("Unsupported link")}};
    }

    QString path = url.path();
    if (path.isEmpty() && url.hasFragment())
        path = m_relativePath;
    if (path.isEmpty() || !url.authority().isEmpty() || url.hasQuery()
            || QDir::isAbsolutePath(path) || path.startsWith(QLatin1Char('\\'))) {
        return {{QStringLiteral("error"), QStringLiteral("Unsupported vault link")}};
    }

    const bool relative = path.startsWith(QStringLiteral("./"))
            || path.startsWith(QStringLiteral("../"));
    QStringList names;
    names.append(path);
    if (QFileInfo(path).suffix().isEmpty())
        names.append(path + QStringLiteral(".md"));
    const VaultStore store(m_vaultPath);
    const QString folder = QFileInfo(m_relativePath).path();
    QString resolved;
    for (const QString &name : names) {
        resolved = store.safeFilePath(folder + QLatin1Char('/') + name);
        if (!resolved.isEmpty())
            break;
        if (!relative) {
            resolved = store.safeFilePath(name);
            if (!resolved.isEmpty())
                break;
        }
    }
    if (resolved.isEmpty() && !relative) {
        const auto index = qobject_cast<VaultIndex *>(fileIndex);
        if (index && index->vaultPath() == QFileInfo(m_vaultPath).canonicalFilePath()) {
            for (const QString &name : names) {
                const QString match = index->uniqueFile(name);
                if (!index->isReady())
                    return {{QStringLiteral("error"), QStringLiteral("Vault index is not ready")}};
                if (!match.isEmpty()) {
                    resolved = store.safeFilePath(match);
                    break;
                }
            }
        }
    }
    const QFileInfo file(resolved);
    if (resolved.isEmpty() || !file.isFile() || !file.isReadable())
        return {{QStringLiteral("error"), QStringLiteral("Link target is unavailable")}};
    const QString relativePath = QDir(QFileInfo(m_vaultPath).canonicalFilePath()).relativeFilePath(resolved);
    if (!file.suffix().isEmpty() && VaultFileUtils::isTextNote(file, QMimeDatabase())) {
        return {{QStringLiteral("type"), QStringLiteral("note")},
                {QStringLiteral("path"), relativePath},
                {QStringLiteral("heading"), url.fragment(QUrl::FullyDecoded)}};
    }
    if (url.hasFragment()) {
        QUrl fileUrl = QUrl::fromLocalFile(resolved);
        fileUrl.setFragment(url.fragment(QUrl::FullyDecoded));
        return {{QStringLiteral("type"), QStringLiteral("external")},
                {QStringLiteral("url"), fileUrl.toString(QUrl::FullyEncoded)}};
    }
    return {{QStringLiteral("type"), VaultFileUtils::isImageFile(file) ? QStringLiteral("image")
                                                                       : QStringLiteral("external")},
            {QStringLiteral("path"), relativePath},
            {QStringLiteral("url"), QUrl::fromLocalFile(resolved).toString(QUrl::FullyEncoded)}};
}

void MarkdownDocument::open(const QString &vaultPath, const QString &relativePath)
{
    if (m_worker || vaultPath.isEmpty() || relativePath.isEmpty())
        return;

    m_vaultPath = vaultPath;
    m_relativePath = relativePath;
    m_worker = new MarkdownFileWorker(vaultPath);
    m_worker->moveToThread(&m_workerThread);
    connect(&m_workerThread, &QThread::finished, m_worker, &QObject::deleteLater);
    connect(m_worker, &MarkdownFileWorker::loadFinished, this, &MarkdownDocument::onLoadFinished);
    connect(m_worker, &MarkdownFileWorker::saveFinished, this, &MarkdownDocument::onSaveFinished);
    connect(m_worker, &MarkdownFileWorker::checkFinished, this, &MarkdownDocument::onCheckFinished);
    m_workerThread.start();

    emit pathChanged();
    load();
}

bool MarkdownDocument::load()
{
    if (!m_worker || isBusy())
        return false;

    setOperation(Loading);
    QMetaObject::invokeMethod(m_worker, "loadFile", Qt::QueuedConnection,
                              Q_ARG(QString, m_relativePath));
    return true;
}

bool MarkdownDocument::save()
{
    if (!m_ready || !isModified() || isBusy() || m_conflict)
        return false;

    m_savingContents = m_contents;
    setOperation(Saving);
    QMetaObject::invokeMethod(m_worker, "saveFile", Qt::QueuedConnection,
                              Q_ARG(QString, m_relativePath), Q_ARG(QString, m_savingContents),
                              Q_ARG(QString, m_baseline));
    return true;
}

bool MarkdownDocument::rename(const QString &title)
{
    if (!m_ready || isBusy() || m_conflict)
        return false;

    const QVariantMap result = VaultStore(m_vaultPath).renameNote(m_relativePath, title);
    if (!result.value(QStringLiteral("ok")).toBool()) {
        emit errorOccurred(result.value(QStringLiteral("error")).toString());
        return false;
    }

    m_relativePath = result.value(QStringLiteral("path")).toString();
    updateWatcher();
    emit pathChanged();
    return true;
}

QString MarkdownDocument::saveCopy()
{
    if (!m_ready || isBusy())
        return QString();

    const QFileInfo original(m_relativePath);
    const QDir folder(original.path());
    const VaultStore store(m_vaultPath);
    for (int i = 1; i <= 999; ++i) {
        const QString label = i == 1 ? tr("copy") : tr("copy %1").arg(i);
        const QString path = QDir::cleanPath(folder.filePath(
            original.completeBaseName() + QLatin1Char(' ') + label + QLatin1Char('.') + original.suffix()));
        const QVariantMap result = store.createNote(path, m_contents);
        if (result.value(QStringLiteral("ok")).toBool()) {
            m_relativePath = path;
            m_baseline = m_contents;
            m_conflict = false;
            m_available = true;
            updateWatcher();
            emit pathChanged();
            emit stateChanged();
            return path;
        }

        const QString error = result.value(QStringLiteral("error")).toString();
        if (error != QStringLiteral("A note with that name already exists")) {
            emit errorOccurred(error);
            return QString();
        }
    }
    emit errorOccurred(tr("Could not find an unused name for the copy"));
    return QString();
}

QString MarkdownDocument::editorText(int start, int length) const
{
    return editorProjection(m_contents.mid(start, length));
}

int MarkdownDocument::editorPosition(int position) const
{
    return editorText(0, qBound(0, position, m_contents.size())).size();
}

int MarkdownDocument::sourcePosition(int start, int length, int position) const
{
    return start + sourceOffset(m_contents.mid(start, length), position);
}

void MarkdownDocument::observeEditor(QObject *quickDocument, QObject *textEdit, QObject *input)
{
    disconnect(m_editorChange);
    if (m_textEdit)
        m_textEdit->removeEventFilter(this);
    m_textEdit = textEdit;
    m_input = input;
    if (m_textEdit)
        m_textEdit->installEventFilter(this);

    m_editPosition = -1;
    const auto *quick = qobject_cast<QQuickTextDocument *>(quickDocument);
    if (quick && quick->textDocument()) {
        m_editorChange = connect(quick->textDocument(), &QTextDocument::contentsChange,
                                 this, [this](int position, int removed, int added) {
            m_editPosition = position;
            m_removed = removed;
            m_added = added;
        });
    }
}

bool MarkdownDocument::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_textEdit || !m_input)
        return false;

    // The software keyboard can deliver Return as a key or as committed text.
    bool isReturn = false;
    if (event->type() == QEvent::KeyPress) {
        const auto *key = static_cast<QKeyEvent *>(event);
        isReturn = (key->key() == Qt::Key_Return || key->key() == Qt::Key_Enter)
            && !(key->modifiers() & ~Qt::KeyboardModifiers(Qt::KeypadModifier));
    } else if (event->type() == QEvent::InputMethod) {
        const auto *input = static_cast<QInputMethodEvent *>(event);
        isReturn = input->commitString() == QLatin1String("\n") && input->preeditString().isEmpty()
            && input->replacementStart() == 0 && input->replacementLength() == 0;
    }

    if (!isReturn)
        return false;
    QVariant handled;
    QMetaObject::invokeMethod(m_input, "continueList", Qt::DirectConnection,
                              Q_RETURN_ARG(QVariant, handled));
    if (!handled.toBool())
        return false;
    event->accept();
    return true;
}

int MarkdownDocument::applyEditorText(int start, int length, const QString &text)
{
    if (!m_ready || isLoading() || start < 0 || start > m_contents.size()
            || length < 0 || length > m_contents.size() - start) {
        return -1;
    }

    const int editPosition = m_editPosition;
    m_editPosition = -1;
    const QString raw = m_contents.mid(start, length);
    const QString previous = editorProjection(raw);
    if (previous == text)
        return length;

    int prefix = 0;
    int suffix = 0;
    // Use Qt's actual edit location when available. Two adjacent line endings
    // can look identical in the editor even when their source bytes differ.
    const bool matchesQtEdit = editPosition >= 0 && editPosition + m_removed <= previous.size()
            && editPosition + m_added <= text.size()
            && previous.left(editPosition) == text.left(editPosition)
            && previous.mid(editPosition + m_removed) == text.mid(editPosition + m_added);
    if (matchesQtEdit) {
        prefix = editPosition;
        suffix = previous.size() - editPosition - m_removed;
    } else {
        while (prefix < previous.size() && prefix < text.size()
               && previous.at(prefix) == text.at(prefix)) {
            ++prefix;
        }
        while (suffix < previous.size() - prefix && suffix < text.size() - prefix
               && previous.at(previous.size() - suffix - 1) == text.at(text.size() - suffix - 1)) {
            ++suffix;
        }
    }

    const int from = sourceOffset(raw, prefix);
    const int replacedLength = previous.size() - prefix - suffix;
    const int to = sourceOffset(raw, prefix + replacedLength);
    QString replacement = text.mid(prefix, text.size() - prefix - suffix);
    // Qt reports a formatting command and its undo as replacements of the
    // whole selection. Keep the original source for the body of the markup.
    const bool preserved = matchesQtEdit && m_removed > 0 && m_added > 0
            && raw.midRef(from, to - from) != previous.midRef(prefix, replacedLength)
            && preserveFormattedText(previous.mid(prefix, replacedLength),
                                     raw.mid(from, to - from), replacement);
    if (!preserved && replacement.contains(QLatin1Char('\n')))
        replacement.replace(QStringLiteral("\n"), lineEnding(m_contents, start + from));

    m_contents.replace(start + from, to - from, replacement);
    emit editorContentsChanged();
    emit stateChanged();
    return length - (to - from) + replacement.size();
}

bool MarkdownDocument::replaceSelection(QObject *quickDocument, int start, int end,
                                        const QString &text)
{
    const auto *quick = qobject_cast<QQuickTextDocument *>(quickDocument);
    if (!quick || !quick->textDocument() || start < 0 || end < start
            || end >= quick->textDocument()->characterCount()) {
        return false;
    }

    QTextCursor cursor(quick->textDocument());
    cursor.setPosition(start);
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    cursor.beginEditBlock();
    cursor.insertText(text);
    cursor.endEditBlock();
    return true;
}

void MarkdownDocument::setOperation(Operation operation)
{
    m_operation = operation;
    emit stateChanged();
}

void MarkdownDocument::onLoadFinished(const QVariantMap &result)
{
    const bool success = result.value(QStringLiteral("ok")).toBool();
    if (success) {
        m_contents = result.value(QStringLiteral("content")).toString();
        m_baseline = m_contents;
        m_ready = true;
        m_available = true;
        m_conflict = false;
        emit editorContentsChanged();
    } else {
        emit errorOccurred(result.value(QStringLiteral("error")).toString());
    }

    finishOperation();
    emit loadingFinished(success);
}

void MarkdownDocument::onSaveFinished(const QVariantMap &result)
{
    const bool success = result.value(QStringLiteral("ok")).toBool();
    if (success) {
        m_baseline = m_savingContents;
    } else {
        m_conflict = result.value(QStringLiteral("conflict")).toBool();
        m_pendingCheck = m_pendingCheck || m_conflict;
        emit errorOccurred(result.value(QStringLiteral("error")).toString());
    }

    m_savingContents.clear();
    finishOperation();
    emit savingFinished(success);
}

void MarkdownDocument::onCheckFinished(bool available, bool changed)
{
    m_available = available;
    m_conflict = !available || changed;
    finishOperation();
}

void MarkdownDocument::checkFile()
{
    if (!m_ready)
        return;
    if (isBusy()) {
        m_pendingCheck = true;
        return;
    }

    setOperation(Checking);
    QMetaObject::invokeMethod(m_worker, "checkFile", Qt::QueuedConnection,
                              Q_ARG(QString, m_relativePath), Q_ARG(QString, m_baseline));
}

void MarkdownDocument::updateWatcher()
{
    const QString file = VaultStore(m_vaultPath).safeNotePath(m_relativePath);
    const QStringList files = m_watcher.files();
    for (const QString &watched : files) {
        if (watched != file)
            m_watcher.removePath(watched);
    }

    const QString directory = QFileInfo(QDir(m_vaultPath).filePath(m_relativePath)).absolutePath();
    const QStringList directories = m_watcher.directories();
    for (const QString &watched : directories) {
        if (watched != directory)
            m_watcher.removePath(watched);
    }
    if ((m_ready || !file.isEmpty()) && !directories.contains(directory)
            && QFileInfo(directory).isDir()) {
        m_watcher.addPath(directory);
    }
    if (!file.isEmpty() && !files.contains(file))
        m_watcher.addPath(file);
}

void MarkdownDocument::finishOperation()
{
    updateWatcher();
    setOperation(Idle);
    if (m_pendingCheck) {
        m_pendingCheck = false;
        QTimer::singleShot(0, this, &MarkdownDocument::checkFile);
    }
}
