#pragma once

#include <QObject>
#include <QString>

class MarkdownFileWorker : public QObject
{
    Q_OBJECT

public:
    explicit MarkdownFileWorker(const QString &filePath);

public slots:
    void loadFile();
    void saveFile(const QString &contents);
    void checkExternalChanges(const QString &knownContents);
    void setFilePath(const QString &path);

signals:
    void loadFinished(bool success,
                      const QString &contents,
                      const QString &error);

    void saveFinished(bool success,
                      const QString &error);

    void externalCheckFinished(bool exists,
                               bool changed,
                               const QString &error);

private:
    QString m_filePath;
};