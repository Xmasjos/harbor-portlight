#ifndef MARKDOWNPARSER_H
#define MARKDOWNPARSER_H

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class MarkdownParser : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList chunks READ chunks NOTIFY chunksChanged)
    Q_PROPERTY(int chunkCount READ chunkCount NOTIFY chunksChanged)
    Q_PROPERTY(bool parsing READ parsing NOTIFY parsingChanged)

public:
    explicit MarkdownParser(QObject *parent = nullptr);
    ~MarkdownParser();

    QVariantList chunks() const;
    int chunkCount() const;
    bool parsing() const;

    Q_INVOKABLE bool parse(const QString &markdown);
    Q_INVOKABLE bool parseFile(const QString &path);
    Q_INVOKABLE QVariantMap chunkAt(int index) const;

signals:
    void chunksChanged();
    void parsingChanged();
    void parseReady(bool success, const QString &error);

private:
    void setParsing(bool parsing);

    QVariantList m_chunks;
    bool m_parsing;
    int m_requestId;
};

#endif // MARKDOWNPARSER_H
