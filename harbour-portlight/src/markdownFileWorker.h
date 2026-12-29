#pragma once

#include <QObject>
#include <QVariantMap>

#include "vaultstore.h"

class MarkdownFileWorker : public QObject
{
    Q_OBJECT

public:
    explicit MarkdownFileWorker(const QString &vaultPath);

public slots:
    void loadFile(const QString &relativePath);
    void saveFile(const QString &relativePath, const QString &contents, const QString &baseline);
    void checkFile(const QString &relativePath, const QString &baseline);

signals:
    void loadFinished(const QVariantMap &result);
    void saveFinished(const QVariantMap &result);
    void checkFinished(bool available, bool changed);

private:
    VaultStore m_store;
};
