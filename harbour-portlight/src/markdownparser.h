#ifndef MARKDOWNPARSER_H
#define MARKDOWNPARSER_H

#include "markdownast.h"
#include <QRectF>

class MarkdownParser : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(MarkdownAst *root READ root CONSTANT)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorChanged)
    Q_PROPERTY(bool asynchronous MEMBER m_asynchronous)
    Q_PROPERTY(bool parsing READ isParsing NOTIFY parsingChanged)

public:
    explicit MarkdownParser(QObject *parent = nullptr);

    QString source() const;
    void setSource(const QString &source);
    MarkdownAst *root() const;
    QString errorString() const;
    bool isParsing() const { return m_parsing; }
    Q_INVOKABLE void reparse();
    Q_INVOKABLE int sourcePositionForPreview(int start, int length, QObject *quickDocument, int position,
                                             bool preformatted = false) const;
    Q_INVOKABLE int previewPositionForSource(int start, int length, QObject *quickDocument, int position,
                                            bool preformatted) const;
    Q_INVOKABLE QVariantMap previewOverlayRects(QObject *quickDocument) const;
    Q_INVOKABLE bool isRightToLeft(const QString &text) const { return text.isRightToLeft(); }
    Q_INVOKABLE int headingPosition(const QString &fragment) const;
    static QString imageLabelWithSize(const QString &label, int width, int height);
    static QVariantMap imageSizeEdit(const QString &source, int imageIndex, int width, int height);
    static QVariantMap imageRemovalEdit(const QString &source, int imageIndex);

signals:
    void sourceChanged();
    void errorChanged();
    void parsingChanged();
    void parseFinished();

private:
    struct ParseResult;
    void rebuild();
    void applyResult(const QString &source, const ParseResult &result);

    QString m_source;
    QString m_parsedSource;
    MarkdownAst *m_root;
    QString m_errorString;
    QVector<int> m_previewOffsets;
    QVector<int> m_codeOffsets;
    int m_nextId = 1;
    unsigned int m_revision = 0;
    bool m_asynchronous = false;
    bool m_parsing = false;
};

#endif // MARKDOWNPARSER_H
