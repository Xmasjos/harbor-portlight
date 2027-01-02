#ifndef VAULTBACKEND_H
#define VAULTBACKEND_H

#include <QObject>
#include <QHash>
#include <QVariantMap>

#include "vaultstore.h"
#include "vaultwatchcontroller.h"

class VaultIndex;

class VaultBackend : public QObject
{
    Q_OBJECT

public:
    explicit VaultBackend(QObject *parent = nullptr);

    Q_PROPERTY(QString vaultPath READ vaultPath NOTIFY vaultPathChanged)

    QString vaultPath() const;
    Q_INVOKABLE bool setVaultPath(const QString &path);
    Q_INVOKABLE QObject *acquireIndex(const QString &path);
    Q_INVOKABLE void releaseIndex(QObject *index);

    Q_INVOKABLE void watchFolder(const QString &relativeFolder);
    Q_INVOKABLE void watchNote(const QString &relativePath);
    Q_INVOKABLE void unwatchNote();

    Q_INVOKABLE QVariantMap listVaultEntries(const QString &relativeFolder) const;
    Q_INVOKABLE QVariantMap listBrowserEntries(const QString &relativeFolder) const;
    Q_INVOKABLE void searchNotesAsync(const QString &query, int requestId);
    Q_INVOKABLE QVariantMap readNote(const QString &relativePath) const;
    Q_INVOKABLE bool isTemplateFolder(const QString &vaultPath, const QString &folder) const;
    Q_INVOKABLE int listTemplatesAsync(const QString &vaultPath, const QString &folder,
                                       bool stopAfterFirst);
    Q_INVOKABLE int readTemplateAsync(const QString &vaultPath, const QString &folder,
                                     const QString &path);
    Q_INVOKABLE void readNoteAsync(const QString &relativePath, int requestId);
    Q_INVOKABLE QString imageUrl(const QString &relativePath) const;
    Q_INVOKABLE QString resolveImageUrl(const QString &relativePath, bool allowFilenameSearch) const;
    Q_INVOKABLE QVariantMap importImage(const QString &sourcePath,
                                        const QString &relativeFolder) const;
    Q_INVOKABLE QVariantMap writeNote(const QString &relativePath, const QString &content,
                                      const QString &expectedContent) const;
    Q_INVOKABLE QVariantMap createNote(const QString &relativePath, const QString &content) const;
    Q_INVOKABLE QVariantMap createFolder(const QString &relativePath) const;
    Q_INVOKABLE QVariantMap deleteFolder(const QString &relativePath) const;
    Q_INVOKABLE QVariantMap copyFolder(const QString &relativePath, const QString &destinationPath) const;
    Q_INVOKABLE QVariantMap moveFolder(const QString &relativePath, const QString &destinationPath) const;
    Q_INVOKABLE QVariantMap deleteNote(const QString &relativePath) const;
    Q_INVOKABLE QVariantMap copyNote(const QString &relativePath, const QString &destinationPath) const;
    Q_INVOKABLE QVariantMap renameNote(const QString &relativePath, const QString &title) const;
    Q_INVOKABLE QVariantMap moveNote(const QString &relativePath, const QString &destinationPath) const;

private:
    VaultIndex *indexForVault(const QString &path);
    void discardUnusedIndex(const QString &path);
    void refreshIndexParent(const QString &relativePath) const;

    VaultStore m_store;
    VaultWatchController m_watchController;
    QHash<QString, VaultIndex *> m_indexes;
    QHash<VaultIndex *, int> m_indexUsers;
    int m_templateRequestId = 0;

signals:
    void folderChanged();
    void noteChanged(const QString &relativePath);
    void searchNotesCompleted(int requestId, const QString &query, const QVariantMap &result);
    void readNoteCompleted(int requestId, const QString &relativePath, const QVariantMap &result);
    void templatesListed(int requestId, const QVariantMap &result);
    void templateReadCompleted(int requestId, const QString &path, const QVariantMap &result);
    void vaultScanFinished(const QString &vaultPath);
    void vaultPathChanged();
};

#endif // VAULTBACKEND_H
