#include "markdownparser.h"

#include <md4c.h>
#include <QByteArray>
#include <QString>
#include <QVector>

namespace {

struct Node
{
    QString type;
    QString text;
    QVariantMap attributes;
    QVector<Node> children;
    bool block = false;
};

struct ParseState
{
    QVector<Node> stack;
    Node root;
};

QString blockName(MD_BLOCKTYPE type)
{
    switch (type) {
    case MD_BLOCK_DOC: return QStringLiteral("document");
    case MD_BLOCK_QUOTE: return QStringLiteral("quote");
    case MD_BLOCK_UL: return QStringLiteral("unorderedList");
    case MD_BLOCK_OL: return QStringLiteral("orderedList");
    case MD_BLOCK_LI: return QStringLiteral("listItem");
    case MD_BLOCK_HR: return QStringLiteral("thematicBreak");
    case MD_BLOCK_H: return QStringLiteral("heading");
    case MD_BLOCK_CODE: return QStringLiteral("codeBlock");
    case MD_BLOCK_HTML: return QStringLiteral("htmlBlock");
    case MD_BLOCK_P: return QStringLiteral("paragraph");
    default: return QStringLiteral("block");
    }
}

QString spanName(MD_SPANTYPE type)
{
    switch (type) {
    case MD_SPAN_EM: return QStringLiteral("emphasis");
    case MD_SPAN_STRONG: return QStringLiteral("strong");
    case MD_SPAN_A: return QStringLiteral("link");
    case MD_SPAN_IMG: return QStringLiteral("image");
    case MD_SPAN_CODE: return QStringLiteral("inlineCode");
    default: return QStringLiteral("span");
    }
}

QString attributeText(const MD_ATTRIBUTE &attribute)
{
    return attribute.text
        ? QString::fromUtf8(attribute.text, int(attribute.size)) : QString();
}

int enterBlock(MD_BLOCKTYPE type, void *detail, void *userdata)
{
    ParseState *state = static_cast<ParseState *>(userdata);
    Node node;
    node.type = blockName(type);
    node.block = true;
    if (type == MD_BLOCK_H)
        node.attributes.insert(QStringLiteral("level"), int(static_cast<MD_BLOCK_H_DETAIL *>(detail)->level));
    else if (type == MD_BLOCK_OL)
        node.attributes.insert(QStringLiteral("start"), int(static_cast<MD_BLOCK_OL_DETAIL *>(detail)->start));
    else if (type == MD_BLOCK_CODE)
        node.attributes.insert(QStringLiteral("language"), attributeText(static_cast<MD_BLOCK_CODE_DETAIL *>(detail)->lang));
    state->stack.append(node);
    return 0;
}

int enterSpan(MD_SPANTYPE type, void *detail, void *userdata)
{
    ParseState *state = static_cast<ParseState *>(userdata);
    Node node;
    node.type = spanName(type);
    if (type == MD_SPAN_A)
        node.attributes.insert(QStringLiteral("destination"), attributeText(static_cast<MD_SPAN_A_DETAIL *>(detail)->href));
    else if (type == MD_SPAN_IMG)
        node.attributes.insert(QStringLiteral("destination"), attributeText(static_cast<MD_SPAN_IMG_DETAIL *>(detail)->src));
    state->stack.append(node);
    return 0;
}

int finishNode(void *userdata)
{
    ParseState *state = static_cast<ParseState *>(userdata);
    if (state->stack.isEmpty())
        return 1;
    Node node = state->stack.takeLast();
    if (state->stack.isEmpty())
        state->root = node;
    else
        state->stack.last().children.append(node);
    return 0;
}

int leaveBlock(MD_BLOCKTYPE, void *, void *userdata)
{
    return finishNode(userdata);
}

int leaveSpan(MD_SPANTYPE, void *, void *userdata)
{
    return finishNode(userdata);
}

int textCallback(MD_TEXTTYPE type, const MD_CHAR *text, MD_SIZE size, void *userdata)
{
    ParseState *state = static_cast<ParseState *>(userdata);
    if (state->stack.isEmpty())
        return 1;
    Node node;
    if (type == MD_TEXT_SOFTBR)
        node.type = QStringLiteral("softBreak");
    else if (type == MD_TEXT_BR)
        node.type = QStringLiteral("hardBreak");
    else {
        node.type = QStringLiteral("text");
        node.text = type == MD_TEXT_NULLCHAR ? QString(QChar(0xfffd))
                                             : QString::fromUtf8(text, int(size));
    }
    state->stack.last().children.append(node);
    return 0;
}

QVariantMap toVariant(const Node &node)
{
    QVariantMap result;
    result.insert(QStringLiteral("type"), node.type);
    if (node.type == QStringLiteral("text"))
        result.insert(QStringLiteral("text"), node.text);
    if (!node.attributes.isEmpty())
        result.insert(QStringLiteral("attributes"), node.attributes);
    if (!node.children.isEmpty()) {
        QVariantList children;
        for (const Node &child : node.children)
            children.append(toVariant(child));
        result.insert(QStringLiteral("children"), children);
    }
    return result;
}

void appendInlineText(const Node &node, QString &text)
{
    if (node.type == QStringLiteral("text"))
        text += node.text;
    else if (node.type == QStringLiteral("softBreak") || node.type == QStringLiteral("hardBreak"))
        text += QLatin1Char('\n');
    else
        for (const Node &child : node.children)
            appendInlineText(child, text);
}

void appendBlock(QVariantList &blocks, const QString &text)
{
    if (text.isEmpty())
        return;
    QVariantMap block;
    block.insert(QStringLiteral("text"), text);
    blocks.append(block);
}

// Tight lists can contain inline nodes directly alongside nested blocks.
void collectBlocks(const Node &node, QVariantList &blocks)
{
    QString text;
    for (const Node &child : node.children) {
        if (child.block) {
            appendBlock(blocks, text);
            text.clear();
            collectBlocks(child, blocks);
        } else {
            appendInlineText(child, text);
        }
    }
    appendBlock(blocks, text);
}

} // namespace

MarkdownParser::MarkdownParser(QObject *parent)
    : QObject(parent)
{
    m_root.insert(QStringLiteral("type"), QStringLiteral("document"));
}

QString MarkdownParser::source() const { return m_source; }
QVariantMap MarkdownParser::root() const { return m_root; }
QVariantList MarkdownParser::blocks() const { return m_blocks; }
QString MarkdownParser::errorString() const { return m_errorString; }

void MarkdownParser::setSource(const QString &source)
{
    if (source == m_source)
        return;

    m_source = source;
    m_root.clear();
    m_blocks.clear();
    m_errorString.clear();

    MD_PARSER parser = {};
    parser.enter_block = enterBlock;
    parser.leave_block = leaveBlock;
    parser.enter_span = enterSpan;
    parser.leave_span = leaveSpan;
    parser.text = textCallback;
    ParseState state;
    const QByteArray utf8 = source.toUtf8();
    const int result = md_parse(utf8.constData(), MD_SIZE(utf8.size()), &parser, &state);
    if (result != 0) {
        m_errorString = QStringLiteral("Markdown parsing failed (%1)").arg(result);
    } else {
        m_root = toVariant(state.root);
        collectBlocks(state.root, m_blocks);
    }

    emit sourceChanged();
    emit resultChanged();
}
