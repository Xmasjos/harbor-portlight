#ifndef VAULTFILEUTILS_H
#define VAULTFILEUTILS_H

#include <QFileInfo>
#include <QMimeDatabase>
#include <QStringList>

namespace VaultFileUtils {

inline bool isImageFile(const QFileInfo &file)
{
    static const QStringList imageExtensions = {
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("avif"),
        QStringLiteral("gif"), QStringLiteral("bmp"), QStringLiteral("webp"),
        QStringLiteral("svg"), QStringLiteral("heic"), QStringLiteral("tif"),
        QStringLiteral("tiff")
    };
    return imageExtensions.contains(file.suffix().toLower());
}

inline bool isMarkdownFile(const QFileInfo &file)
{
    const QString suffix = file.suffix().toLower();
    return suffix == QLatin1String("md") || suffix == QLatin1String("markdown");
}

inline bool isTextNote(const QFileInfo &file, const QMimeDatabase &mimeDatabase)
{
    if (isImageFile(file))
        return false;
    if (isMarkdownFile(file))
        return true;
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
