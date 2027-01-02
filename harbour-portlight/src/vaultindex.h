#ifndef VAULTINDEX_H
#define VAULTINDEX_H

#include <QFileSystemWatcher>
#include <QFileInfo>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QStringList>
#include <QTimer>

class VaultIndex : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool ready READ isReady NOTIFY changed)
    Q_PROPERTY(int scanRevision READ scanRevision NOTIFY scanFinished)

public:
    explicit VaultIndex(const QString &vaultPath, QObject *parent = nullptr);

    QString vaultPath() const { return m_vaultPath; }
    bool isReady() const { return m_ready; }
    bool isIncomplete() const { return !m_unwatched.isEmpty() || !m_unreadable.isEmpty(); }
    int scanRevision() const { return m_scanRevision; }
    Q_INVOKABLE QStringList filesNamed(const QString &fileName);
    QString uniqueFile(const QString &relativePath);
    Q_INVOKABLE QStringList files();
    bool folderEntries(const QString &relativeFolder, QFileInfoList &folders,
                       QFileInfoList &files, QHash<QString, bool> &hasItems) const;
    void refreshParentOf(const QString &relativePath);

signals:
    void changed();
    void scanFinished();

private:
    struct Directory {
        QSet<QString> files;
        QSet<QString> children;
    };
    struct Snapshot {
        QString path;
        QSet<QString> files;
        QSet<QString> children;
        bool exists = false;
        bool readable = false;
    };

    static Snapshot scanDirectory(const QString &vaultPath, const QString &path);
    void requestDirectory(const QString &path);
    void startScan();
    void applySnapshot(const Snapshot &snapshot);
    void removeDirectory(const QString &path);
    void retryIncomplete();
    bool ensureReady();
    void updateReady();

    QString m_vaultPath;
    QHash<QString, Directory> m_directories;
    QHash<QString, QSet<QString>> m_byName;
    QSet<QString> m_pending;
    QSet<QString> m_unscanned;
    QSet<QString> m_unwatched;
    QSet<QString> m_unreadable;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    int m_scanRevision = 0;
    bool m_ready = false;
    bool m_scanning = false;
    QString m_scanningPath;
    bool m_lookupRetried = false;
};

#endif
