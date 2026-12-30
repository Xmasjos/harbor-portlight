#include "markdownFileWorker.h"

MarkdownFileWorker::MarkdownFileWorker(const QString &vaultPath)
    : m_store(vaultPath)
{
}

void MarkdownFileWorker::loadFile(const QString &relativePath)
{
    emit loadFinished(m_store.readNote(relativePath));
}

void MarkdownFileWorker::saveFile(const QString &relativePath, const QString &contents,
                                  const QString &baseline)
{
    emit saveFinished(m_store.writeNote(relativePath, contents, baseline));
}

void MarkdownFileWorker::checkFile(const QString &relativePath, const QString &baseline)
{
    const QVariantMap result = m_store.readNote(relativePath);
    const bool available = result.value(QStringLiteral("ok")).toBool();
    emit checkFinished(available,
                       available && result.value(QStringLiteral("content")).toString() != baseline);
}
