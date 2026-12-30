#ifndef MARKDOWNAST_H
#define MARKDOWNAST_H

#include <QObject>
#include <QVariant>
#include <QVector>

// Semantic Markdown nodes below a region are value types.
struct MarkdownNode
{
    QString type;
    QString text;
    QVariantMap attributes;
    QVector<MarkdownNode> children;
    bool block = false;
};

class MarkdownRegion : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int id READ id CONSTANT)
    Q_PROPERTY(int sourceStart READ sourceStart NOTIFY sourceRangeChanged)
    Q_PROPERTY(int sourceLength READ sourceLength NOTIFY sourceRangeChanged)
    Q_PROPERTY(QVariantList children READ children NOTIFY childrenChanged)

public:
    int id() const;
    int sourceStart() const;
    int sourceLength() const;
    QVariantList children() const;

signals:
    void sourceRangeChanged();
    void childrenChanged();

private:
    friend class MarkdownParser;
    explicit MarkdownRegion(int id, QObject *parent);

    int m_id;
    int m_start = 0;
    int m_length = 0;
    QVector<MarkdownNode> m_children;
};

class MarkdownAst : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList children READ children NOTIFY childrenChanged)

public:
    QVariantList children() const;

signals:
    void childrenChanged();

private:
    friend class MarkdownParser;
    explicit MarkdownAst(QObject *parent);
    QList<MarkdownRegion *> m_regions;
};

#endif // MARKDOWNAST_H
