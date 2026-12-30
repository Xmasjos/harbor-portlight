#include "vaultsearch.h"

#include "vaultfileutils.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLoggingCategory>
#include <QMimeDatabase>
#include <QVariantList>

Q_LOGGING_CATEGORY(lcVaultSearch, "portlight.vault")

QVariantMap VaultSearch::searchNotes(const QString &vaultPath, const QString &query)
{
    const QString needle = query.trimmed();
    if (needle.isEmpty()) {
        return {{QStringLiteral("ok"), true}, {QStringLiteral("matches"), QVariantList()}};
    }

    const QDir vaultDir(vaultPath);
    if (!vaultDir.exists() || !vaultDir.isReadable()) {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("Vault folder is not readable")}};
    }

    QVariantList matches;
    // ponytail: scan files per settled query; add an index only if this becomes slow on the target phone.
    const QMimeDatabase mimeDatabase;
    QDirIterator it(vaultPath,
                    QStringList() << QStringLiteral("*"),
                    QDir::Files | QDir::Readable | QDir::NoSymLinks,
                    QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString path = it.next();
        const QString relativePath = vaultDir.relativeFilePath(path);
        if (relativePath.startsWith(QStringLiteral(".obsidian/"), Qt::CaseInsensitive)
                || relativePath.contains(QStringLiteral("/.obsidian/"), Qt::CaseInsensitive)) {
            continue;
        }
        if (!VaultFileUtils::isTextNote(QFileInfo(path), mimeDatabase)) {
            continue;
        }
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            continue;
        }
        const QString content = QString::fromUtf8(file.readAll());
        const int matchAt = content.indexOf(needle, 0, Qt::CaseInsensitive);
        const bool pathMatches = relativePath.contains(needle, Qt::CaseInsensitive);
        if (matchAt < 0 && !pathMatches) {
            continue;
        }

        QString excerpt;
        if (matchAt >= 0) {
            const int start = qMax(0, matchAt - 50);
            excerpt = content.mid(start, needle.length() + 120).simplified();
            if (start > 0) excerpt.prepend(QStringLiteral("…"));
            if (start + needle.length() + 120 < content.length()) excerpt.append(QStringLiteral("…"));
        } else {
            excerpt = QStringLiteral("Title match");
        }
        matches.append(QVariantMap{
            {QStringLiteral("type"), QStringLiteral("note")},
            {QStringLiteral("hasItems"), false},
            {QStringLiteral("name"), QFileInfo(path).fileName()},
            {QStringLiteral("path"), relativePath},
            {QStringLiteral("excerpt"), excerpt}
        });
    }
    qCDebug(lcVaultSearch) << "Note search completed; matches:" << matches.size();
    return {{QStringLiteral("ok"), true}, {QStringLiteral("matches"), matches}};
}
