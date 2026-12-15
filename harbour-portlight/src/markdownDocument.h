#pragma once

#include "markdownFileWorker.h"

#include <QObject>
#include <QFileSystemWatcher>
#include <QThread>

class MarkdownDocument : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString filePath READ getFilePath WRITE setFilePath NOTIFY fileNameChanged)
    Q_PROPERTY(QString fileName READ getFileName NOTIFY fileNameChanged)
    Q_PROPERTY(bool busy READ isBusy NOTIFY busyChanged)
    Q_PROPERTY(bool loading READ isLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool saving READ isSaving NOTIFY savingChanged)
    Q_PROPERTY(bool modified READ isModified NOTIFY modifiedChanged)
    Q_PROPERTY(QString editorContents READ getEditorContents WRITE setEditorContents NOTIFY editorContentsChanged)
    Q_PROPERTY(QString fileContents READ getFileContents)

public:
    explicit MarkdownDocument(QObject *parent = nullptr);

    ~MarkdownDocument();

    QString getFilePath() const;
    QString getFileName() const;
    QString getFileContents() const;
    QString getEditorContents() const;
    QString errorString() const;

    void setFilePath(const QString &filePath);
    void setEditorContents(const QString &contents);

    bool isModified() const;
    bool isBusy() const;

    // Asynchronous operations.
    Q_INVOKABLE bool save();
    Q_INVOKABLE bool load();
    Q_INVOKABLE bool reload();
    Q_INVOKABLE bool rename(const QString &newFileName);

    bool isLoading() const;
    bool isSaving() const;

signals:
    void editorContentsChanged();
    void modifiedChanged(bool modified);
    void fileNameChanged();

    void busyChanged();
    void loadingStarted();
    void loadingChanged();
    void loadingFinished(bool success);

    void savingStarted();
    void savingChanged();
    void savingFinished(bool success);

    void externalFileChanged();
    void fileDeleted();

    void errorOccurred(const QString &message);

private slots:
    void startInitialLoad();

    void onLoadFinished(bool success,
                        const QString &contents,
                        const QString &error);

    void onSaveFinished(bool success,
                        const QString &error);

    void onExternalCheckFinished(bool exists,
                                 bool changed,
                                 const QString &error);

    void onFileChanged(const QString &path);
    void onDirectoryChanged(const QString &path);

private:
    enum Operation {
        NoOperation,
        Loading,
        Saving,
        Renaming,
        CheckingExternalChanges
    };

    void initializeWorker();
    void updateWatcher();
    void checkExternalChanges();
    void processPendingExternalCheck();

    void setOperation(Operation operation);
    void setError(const QString &message);

    QString m_filePath;

    QString m_fileContents;
    QString m_editorContents;
    QString m_editorContentsAtLoad;
    QString m_editorContentsAtSave;

    QString m_errorString;

    QFileSystemWatcher m_watcher;

    QThread m_workerThread;
    MarkdownFileWorker *m_worker;

    Operation m_operation;
    bool m_pendingExternalCheck;
};
