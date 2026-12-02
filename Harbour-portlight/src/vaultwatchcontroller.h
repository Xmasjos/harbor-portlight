#ifndef VAULTWATCHCONTROLLER_H
#define VAULTWATCHCONTROLLER_H

#include <QObject>
#include <QFileSystemWatcher>

class VaultStore;

class VaultWatchController : public QObject
{
    Q_OBJECT

public:
    explicit VaultWatchController(VaultStore *store, QObject *parent = nullptr);

    void watchFolder(const QString &relativeFolder);
    void watchNote(const QString &relativePath);
    void unwatchNote();

signals:
    void folderChanged();
    void noteChanged(const QString &relativePath);

private:
    VaultStore *m_store;
    QString m_watchedNotePath;
    QFileSystemWatcher m_watcher;
};

#endif // VAULTWATCHCONTROLLER_H
