#ifndef VAULTFILEUTILS_H
#define VAULTFILEUTILS_H

#include <QFileInfo>
#include <QMimeDatabase>

namespace VaultFileUtils {

inline bool isTextNote(const QFileInfo &file, const QMimeDatabase &mimeDatabase)
{
    const QString suffix = file.suffix().toLower();
    if (suffix == QStringLiteral("md") || suffix == QStringLiteral("markdown")) {
        return true;
    }
    const QString mimeType = mimeDatabase.mimeTypeForFile(file.fileName(), QMimeDatabase::MatchExtension).name();
    if (mimeType.startsWith(QStringLiteral("text/"))
            || mimeType == QStringLiteral("application/json")
            || mimeType == QStringLiteral("application/xml")
            || mimeType.endsWith(QStringLiteral("+json"))
            || mimeType.endsWith(QStringLiteral("+xml"))) {
        return true;
    }
    return mimeType == QStringLiteral("application/octet-stream")
            && (file.size() == 0
                || mimeDatabase.mimeTypeForFile(file.filePath(), QMimeDatabase::MatchContent).name()
                        .startsWith(QStringLiteral("text/")));
}

}

#endif // VAULTFILEUTILS_H
