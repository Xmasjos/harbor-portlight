#ifndef VAULTSTORE_H
#define VAULTSTORE_H

#include <QVariantMap>

class VaultStore
{
public:
    explicit VaultStore(const QString &vaultPath);

    QString vaultPath() const;
    void setVaultPath(const QString &vaultPath);
    QString folderPath(const QString &relativePath) const;
    QString safeNotePath(const QString &relativePath) const;
    QString safeFolderPath(const QString &relativePath) const;

    QVariantMap listVaultEntries(const QString &relativeFolder) const;
    QVariantMap readNote(const QString &relativePath) const;
    QString imageUrl(const QString &relativePath) const;
    QString resolveImageUrl(const QString &relativePath, bool allowFilenameSearch) const;
    QVariantMap importImage(const QString &sourcePath, const QString &relativeFolder) const;
    QVariantMap writeNote(const QString &relativePath, const QString &content,
                          const QString &expectedContent) const;
    QVariantMap createNote(const QString &relativePath, const QString &content) const;
    QVariantMap createFolder(const QString &relativePath) const;
    QVariantMap deleteFolder(const QString &relativePath) const;
    QVariantMap copyFolder(const QString &relativePath, const QString &destinationPath) const;
    QVariantMap moveFolder(const QString &relativePath, const QString &destinationPath) const;
    QVariantMap deleteNote(const QString &relativePath) const;
    QVariantMap copyNote(const QString &relativePath, const QString &destinationPath) const;
    QVariantMap renameNote(const QString &relativePath, const QString &title) const;
    QVariantMap moveNote(const QString &relativePath, const QString &destinationPath) const;

private:
    QString m_vaultPath;
};

#endif // VAULTSTORE_H
