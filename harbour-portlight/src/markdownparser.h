//#ifndef MARKDOWNPARSER_H
//#define MARKDOWNPARSER_H

//#include <QObject>
//#include <QVariantList>
//#include <QVariantMap>

//class MarkdownParser : public QObject
//{
//    // Q_OBJECT
//    // Q_PROPERTY(QVariantList chunks READ chunks NOTIFY chunksChanged)
//    // Q_PROPERTY(int chunkCount READ chunkCount NOTIFY chunksChanged)
//    // Q_PROPERTY(bool parsing READ parsing NOTIFY parsingChanged)

//public:
//    MarkdownParseResult parse(const QString &markdown);

////     explicit MarkdownParser(QObject *parent = nullptr);
////     ~MarkdownParser();

////     QVariantList chunks() const;
////     int chunkCount() const;
////     bool parsing() const;

////     Q_INVOKABLE bool parse(const QString &markdown);
////     Q_INVOKABLE bool parseFile(const QString &path);
////     Q_INVOKABLE QVariantMap chunkAt(int index) const;

//// signals:
////     void chunksChanged();
////     void parsingChanged();
////     void parseReady(bool success, const QString &error);

//// private:
////     void setParsing(bool parsing);

////     QVariantList m_chunks;
////     bool m_parsing;
////     int m_requestId;
//};

//struct MarkdownParseResult
//{
//    quint64 revision;

//    QVector<MarkdownBlock> blocks;
//};

//enum class MarkdownNodeType {
//    Document,

//    Paragraph,
//    Heading,
//    BlockQuote,
//    List,
//    ListItem,
//    CodeBlock,
//    ThematicBreak,
//    Table,
//    TableRow,
//    TableCell,

//    Emphasis,
//    Strong,
//    Strikethrough,
//    Link,
//    Image,
//    InlineCode,

//    Text,
//    SoftBreak,
//    HardBreak
//};

//struct MarkdownNode {
//    MarkdownNodeType type;

//    QString text;
//    QVariantMap attributes;

//    QVector<MarkdownNode> children;
//};

//struct MarkdownBlock
//{
//    quint64 id;

//    MarkdownNode node;

//    QString source;

//    qsizetype sourceStart;
//    qsizetype sourceLength;
//};



//#endif // MARKDOWNPARSER_H
