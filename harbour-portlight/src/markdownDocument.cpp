#include "markdownDocument.h"
#include "markdownFileWorker.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTimer>

MarkdownDocument::MarkdownDocument(QObject *parent)
    : QObject(parent),
      m_worker(nullptr),
      m_operation(NoOperation),
      m_pendingExternalCheck(false)
{
}

MarkdownDocument::~MarkdownDocument()
{
    if (m_workerThread.isRunning()) {
        m_workerThread.quit();
        m_workerThread.wait();
    }
}

void MarkdownDocument::initializeWorker()
{
    if (m_worker)
        return;

    m_worker = new MarkdownFileWorker(m_filePath);
    m_worker->moveToThread(&m_workerThread);

    connect(&m_workerThread, &QThread::finished,
            m_worker, &QObject::deleteLater);

    connect(m_worker, &MarkdownFileWorker::loadFinished,
            this, &MarkdownDocument::onLoadFinished);

    connect(m_worker, &MarkdownFileWorker::saveFinished,
            this, &MarkdownDocument::onSaveFinished);

    connect(m_worker, &MarkdownFileWorker::externalCheckFinished,
            this, &MarkdownDocument::onExternalCheckFinished);

    m_workerThread.start();
}

void MarkdownDocument::startInitialLoad()
{
    load();
}

void MarkdownDocument::setFilePath(const QString &filePath)
{
    if (m_worker || filePath.isEmpty())
        return;

    m_filePath = filePath;

    initializeWorker();

    connect(&m_watcher, &QFileSystemWatcher::fileChanged,
            this, &MarkdownDocument::onFileChanged);

    connect(&m_watcher, &QFileSystemWatcher::directoryChanged,
            this, &MarkdownDocument::onDirectoryChanged);

    updateWatcher();

    QTimer::singleShot(0, this, SLOT(startInitialLoad()));
}

QString MarkdownDocument::getFilePath() const
{
    return m_filePath;
}

QString MarkdownDocument::getFileContents() const
{
    return m_fileContents;
}

QString MarkdownDocument::getEditorContents() const
{
    return m_editorContents;
}

void MarkdownDocument::setEditorContents(const QString &contents)
{
    if (m_editorContents == contents)
        return;

    const bool wasModified = isModified();

    m_editorContents = contents;

    emit editorContentsChanged();

    if (wasModified != isModified())
        emit modifiedChanged(isModified());
}

QString MarkdownDocument::getFileName() const
{
    return QFileInfo(m_filePath).fileName();
}


bool MarkdownDocument::rename(const QString &newFileName)
{
    if (isBusy()) {
        setError(QStringLiteral("Cannot rename while document is busy."));
        return false;
    }

    if (newFileName.isEmpty()) {
        setError(QStringLiteral("Filename cannot be empty."));
        return false;
    }

    if (QFileInfo(newFileName).fileName() != newFileName) {
        setError(QStringLiteral("Invalid filename."));
        return false;
    }

    const QString directory = QFileInfo(m_filePath).absolutePath();
    const QString newPath = QDir(directory).filePath(newFileName);

    if (newPath == m_filePath)
        return true;

    if (QFileInfo::exists(newPath)) {
        setError(QStringLiteral("A file with that name already exists."));
        return false;
    }

    setOperation(Renaming);

    const QString oldPath = m_filePath;

    if (!QFile::rename(oldPath, newPath)) {
        setError(QStringLiteral("Could not rename file."));
        return false;
    }

    m_watcher.removePath(oldPath);

    m_filePath = newPath;

    QMetaObject::invokeMethod(
        m_worker,
        "setFilePath",
        Qt::QueuedConnection,
        Q_ARG(QString, m_filePath)
    );

    updateWatcher();

    setOperation(NoOperation);

    emit busyChanged();
    emit fileNameChanged();

    m_errorString.clear();

    return true;
}

bool MarkdownDocument::isModified() const
{
    return m_editorContents != m_fileContents;
}

bool MarkdownDocument::isBusy() const
{
    return m_operation != NoOperation;
}

QString MarkdownDocument::errorString() const
{
    return m_errorString;
}

bool MarkdownDocument::load()
{
    if (isBusy())
        return false;

    setOperation(Loading);

    emit loadingChanged();

    m_editorContentsAtLoad = m_editorContents;

    m_errorString.clear();

    emit loadingStarted();

    QMetaObject::invokeMethod(
        m_worker,
        "loadFile",
        Qt::QueuedConnection
    );

    return true;
}

bool MarkdownDocument::reload()
{
    if (isModified()) {
        setError(QStringLiteral(
            "Cannot reload: document contains unsaved changes."
        ));

        return false;
    }

    return load();
}

bool MarkdownDocument::save()
{
    if (isBusy())
        return false;

    setOperation(Saving);

    emit savingChanged();

    m_errorString.clear();

    emit savingStarted();

    m_editorContentsAtSave = m_editorContents;

    QMetaObject::invokeMethod(
        m_worker,
        "saveFile",
        Qt::QueuedConnection,
        Q_ARG(QString, m_editorContentsAtSave)
    );

    return true;
}

bool MarkdownDocument::isLoading() const
{
    return m_operation == Loading;
}

bool MarkdownDocument::isSaving() const
{
    return m_operation == Saving;
}

void MarkdownDocument::setOperation(Operation operation)
{
    if (m_operation == operation)
        return;

    m_operation = operation;

    emit busyChanged();
}

void MarkdownDocument::onLoadFinished(
    bool success,
    const QString &contents,
    const QString &error)
{
    setOperation(NoOperation);

    emit loadingChanged();

    if (success) {
        const bool wasModified = isModified();

        m_fileContents = contents;

        // Don't discard edits made while loading.
        if (m_editorContents == m_editorContentsAtLoad) {
            const bool editorChanged = m_editorContents != contents;

            m_editorContents = contents;

            if (editorChanged)
                emit editorContentsChanged();
        }

        m_errorString.clear();

        updateWatcher();

        if (wasModified != isModified())
            emit modifiedChanged(isModified());
    } else {
        setError(error);
    }

    emit loadingFinished(success);

    processPendingExternalCheck();
}

void MarkdownDocument::onSaveFinished(
    bool success,
    const QString &error)
{
    setOperation(NoOperation);

    emit savingChanged();

    if (success) {
        const bool wasModified = isModified();

        // The worker saved the snapshot passed to save().
        // The editor may have changed since then.
        // We therefore need to remember exactly what was saved.
        //
        // See the note below about the snapshot.
        m_fileContents = m_editorContentsAtSave;

        m_errorString.clear();

        updateWatcher();

        if (wasModified != isModified())
            emit modifiedChanged(isModified());
    } else {
        setError(error);
    }

    emit savingFinished(success);

    processPendingExternalCheck();
}

void MarkdownDocument::onFileChanged(const QString &path)
{
    Q_UNUSED(path);

    updateWatcher();
    
    if (m_operation != Renaming)
        checkExternalChanges();
}

void MarkdownDocument::onDirectoryChanged(const QString &path)
{
    Q_UNUSED(path);

    updateWatcher();
    
    if (m_operation != Renaming)
        checkExternalChanges();
}

void MarkdownDocument::checkExternalChanges()
{
    if (m_operation != NoOperation) {
        m_pendingExternalCheck = true;
        return;
    }

    setOperation(CheckingExternalChanges);

    QMetaObject::invokeMethod(
        m_worker,
        "checkExternalChanges",
        Qt::QueuedConnection,
        Q_ARG(QString, m_fileContents)
    );
}

void MarkdownDocument::onExternalCheckFinished(
    bool exists,
    bool changed,
    const QString &error)
{
    setOperation(NoOperation);

    if (!exists) {
        emit fileDeleted();
    } else if (!error.isEmpty()) {
        setError(error);
    } else if (changed) {
        emit externalFileChanged();
    }

    processPendingExternalCheck();
}

void MarkdownDocument::processPendingExternalCheck()
{
    if (!m_pendingExternalCheck)
        return;

    m_pendingExternalCheck = false;

    QTimer::singleShot(
        0,
        this,
        &MarkdownDocument::checkExternalChanges
    );
}

void MarkdownDocument::updateWatcher()
{
    const QString file = m_filePath;
    const QString directory = QFileInfo(file).absolutePath();
    const QStringList watchedFiles = m_watcher.files();

    for (const QString &path : watchedFiles) {
        if (path != file)
            m_watcher.removePath(path);
    }

    if (QFileInfo::exists(file) &&
        !m_watcher.files().contains(file)) {
        m_watcher.addPath(file);
    }

    if (!m_watcher.directories().contains(directory))
        m_watcher.addPath(directory);
}

void MarkdownDocument::setError(const QString &message)
{
    m_errorString = message;
    emit errorOccurred(message);
}
