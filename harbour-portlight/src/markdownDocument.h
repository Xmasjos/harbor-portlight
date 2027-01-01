#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QThread>
#include <QVariantMap>

class MarkdownFileWorker;

class MarkdownDocument : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString relativePath READ relativePath NOTIFY pathChanged)
    Q_PROPERTY(QString fileName READ fileName NOTIFY pathChanged)
    Q_PROPERTY(QString editorContents READ editorContents NOTIFY editorContentsChanged)
    Q_PROPERTY(bool ready READ isReady NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ isBusy NOTIFY stateChanged)
    Q_PROPERTY(bool loading READ isLoading NOTIFY stateChanged)
    Q_PROPERTY(bool saving READ isSaving NOTIFY stateChanged)
    Q_PROPERTY(bool modified READ isModified NOTIFY stateChanged)
    Q_PROPERTY(bool conflict READ hasConflict NOTIFY stateChanged)
    Q_PROPERTY(bool fileAvailable READ isFileAvailable NOTIFY stateChanged)

public:
    explicit MarkdownDocument(QObject *parent = nullptr);
    ~MarkdownDocument();

    QString relativePath() const { return m_relativePath; }
    QString fileName() const;
    QString editorContents() const { return m_contents; }
    bool isReady() const { return m_ready; }
    bool isModified() const { return m_contents != m_baseline; }
    bool hasConflict() const { return m_conflict; }
    bool isFileAvailable() const { return m_available; }
    bool isBusy() const { return m_operation != Idle; }
    bool isLoading() const { return m_operation == Loading; }
    bool isSaving() const { return m_operation == Saving; }

    Q_INVOKABLE void open(const QString &vaultPath, const QString &relativePath);
    Q_INVOKABLE bool load();
    Q_INVOKABLE bool save();
    Q_INVOKABLE bool rename(const QString &title);
    Q_INVOKABLE QString saveCopy();
    Q_INVOKABLE QString editorText(int start, int length) const;
    Q_INVOKABLE int editorPosition(int sourcePosition) const;
    Q_INVOKABLE int sourcePosition(int start, int length, int editorPosition) const;
    Q_INVOKABLE QString previewImageUrl(const QString &destination, bool wikiEmbed,
                                        bool loadRemoteImages, QObject *fileIndex);
    Q_INVOKABLE void reportImageStatus(const QString &destination, bool loaded);
    Q_INVOKABLE QVariantMap resolvePreviewLink(const QString &destination, QObject *fileIndex) const;
    Q_INVOKABLE QVariantMap listAttachmentEntries(const QString &folder, QObject *fileIndex) const;
    Q_INVOKABLE QString externalAttachmentUrl(const QString &source, bool embedImage) const;
    Q_INVOKABLE QString imageDestination(const QString &destination, bool wikiEmbed) const;
    Q_INVOKABLE QString insertAttachment(int start, int end, const QString &expectedContents,
                                         const QString &expectedPath, const QString &source,
                                         const QString &kind, QObject *fileIndex,
                                         const QString &attachmentFolder, const QVariantMap &options);
    Q_INVOKABLE QString resizeImage(int start, int length, int imageIndex, const QString &expectedContents,
                                    const QString &expectedPath, int width, int height);
    Q_INVOKABLE QString removeImage(int start, int length, int imageIndex, const QString &expectedContents,
                                    const QString &expectedPath);
    Q_INVOKABLE void observeEditor(QObject *quickDocument, QObject *textEdit, QObject *input);
    Q_INVOKABLE int applyEditorText(int start, int length, const QString &text);
    Q_INVOKABLE bool replaceSelection(QObject *quickDocument, int start, int end,
                                      const QString &text);

signals:
    void pathChanged();
    void editorContentsChanged();
    void stateChanged();
    void loadingFinished(bool success);
    void savingFinished(bool success);
    void errorOccurred(const QString &message);

private:
    QString applyImageEdit(int start, int length, int imageIndex, const QString &expectedContents,
                           const QString &expectedPath, bool remove, int width, int height);
    bool eventFilter(QObject *watched, QEvent *event) override;
    enum Operation { Idle, Loading, Saving, Checking };

    void setOperation(Operation operation);
    void onLoadFinished(const QVariantMap &result);
    void onSaveFinished(const QVariantMap &result);
    void onCheckFinished(bool available, bool changed);
    void checkFile();
    void updateWatcher();
    void finishOperation();
    void reportImageFailure(const QString &destination, const char *reason);

    QString m_vaultPath;
    QString m_relativePath;
    QString m_contents;
    QString m_baseline;
    QString m_savingContents;
    QSet<QString> m_reportedImageFailures;
    QMetaObject::Connection m_editorChange;
    QPointer<QObject> m_textEdit;
    QPointer<QObject> m_input;
    int m_editPosition = -1;
    int m_removed = 0;
    int m_added = 0;

    QFileSystemWatcher m_watcher;
    QThread m_workerThread;
    MarkdownFileWorker *m_worker = nullptr;
    Operation m_operation = Idle;
    bool m_ready = false;
    bool m_conflict = false;
    bool m_available = false;
    bool m_pendingCheck = false;
};
