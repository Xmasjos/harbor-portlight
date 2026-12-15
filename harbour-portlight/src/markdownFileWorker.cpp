#include "markdownFileWorker.h"

#include <QFile>
#include <QFileInfo>
#include <QSaveFile>

MarkdownFileWorker::MarkdownFileWorker(const QString &filePath)
    : m_filePath(filePath)
{
}

void MarkdownFileWorker::loadFile()
{
    QFile file(m_filePath);

    if (!file.open(QIODevice::ReadOnly)) {
        emit loadFinished(false, QString(), file.errorString());
        return;
    }

    const QString contents = QString::fromUtf8(file.readAll());

    emit loadFinished(true, contents, QString());
}

void MarkdownFileWorker::saveFile(const QString &contents)
{
    QSaveFile file(m_filePath);

    if (!file.open(QIODevice::WriteOnly)) {
        emit saveFinished(false, file.errorString());
        return;
    }

    const QByteArray data = contents.toUtf8();

    if (file.write(data) != data.size()) {
        const QString error = file.errorString();
        file.cancelWriting();

        emit saveFinished(false, error);
        return;
    }

    if (!file.commit()) {
        emit saveFinished(false, file.errorString());
        return;
    }

    emit saveFinished(true, QString());
}

void MarkdownFileWorker::checkExternalChanges(
    const QString &knownContents)
{
    if (!QFileInfo::exists(m_filePath)) {
        emit externalCheckFinished(false, false, QString());
        return;
    }

    QFile file(m_filePath);

    if (!file.open(QIODevice::ReadOnly)) {
        emit externalCheckFinished(true, false, file.errorString());
        return;
    }

    const QString contents = QString::fromUtf8(file.readAll());

    emit externalCheckFinished(
        true,
        contents != knownContents,
        QString()
    );
}

void MarkdownFileWorker::setFilePath(const QString &path)
{
    m_filePath = path;
}