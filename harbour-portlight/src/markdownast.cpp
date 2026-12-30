#include "markdownast.h"

namespace {

QVariantMap toVariant(const MarkdownNode &node)
{
    QVariantMap result;
    result.insert(QStringLiteral("type"), node.type);
    result.insert(QStringLiteral("block"), node.block);
    if (node.type == QStringLiteral("text"))
        result.insert(QStringLiteral("text"), node.text);
    if (!node.attributes.isEmpty())
        result.insert(QStringLiteral("attributes"), node.attributes);
    if (!node.children.isEmpty()) {
        QVariantList children;
        for (const MarkdownNode &child : node.children)
            children.append(toVariant(child));
        result.insert(QStringLiteral("children"), children);
    }
    return result;
}

} // namespace

MarkdownRegion::MarkdownRegion(int id, QObject *parent)
    : QObject(parent), m_id(id)
{
}

int MarkdownRegion::id() const { return m_id; }
int MarkdownRegion::sourceStart() const { return m_start; }
int MarkdownRegion::sourceLength() const { return m_length; }

QVariantList MarkdownRegion::children() const
{
    QVariantList result;
    for (const MarkdownNode &child : m_children)
        result.append(toVariant(child));
    return result;
}

MarkdownAst::MarkdownAst(QObject *parent)
    : QObject(parent)
{
}

QVariantList MarkdownAst::children() const
{
    QVariantList result;
    for (MarkdownRegion *region : m_regions)
        result.append(QVariant::fromValue(static_cast<QObject *>(region)));
    return result;
}
