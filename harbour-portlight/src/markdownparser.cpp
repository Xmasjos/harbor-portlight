#include "markdownparser.h"
#include "vaultfileutils.h"

#include <md4c.h>
#include <QByteArray>
#include <QAbstractTextDocumentLayout>
#include <QFutureWatcher>
#include <QHash>
#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QSet>
#include <QString>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextLayout>
#include <QVector>
#include <QtConcurrent/QtConcurrentRun>
#include <algorithm>

namespace {

using Node = MarkdownNode;

bool countsForPreview(QChar character)
{
    // Rich text can collapse whitespace and insert objects such as task icons.
    // A replacement character can also stand for a NUL emitted by md4c.
    return !character.isSpace() && character != QChar::ObjectReplacementCharacter
        && character != QChar::ReplacementCharacter;
}

QRegularExpressionMatch imageSizeMatch(const QString &label)
{
    static const QRegularExpression dimensions(QStringLiteral(R"((?:^\s*|\|)([1-9][0-9]*(?:x[1-9][0-9]*)?)\s*$)"));
    const auto match = dimensions.match(label);
    if (!match.hasMatch())
        return match;

    int start = match.capturedStart();
    int backslashes = 0;
    while (start > 0 && label.at(--start) == QLatin1Char('\\'))
        ++backslashes;
    return backslashes % 2 == 0 ? match : QRegularExpressionMatch();
}

void setImageLabel(Node &image, const QString &caption, const QString &syntax)
{
    const auto match = imageSizeMatch(syntax);
    image.attributes.insert(QStringLiteral("caption"),
                            (match.hasMatch() ? caption.left(match.capturedStart()) : caption).trimmed());
    image.attributes.insert(QStringLiteral("sizeHint"), match.captured(1));
}

QString inlineText(const Node &node)
{
    if (node.type == QLatin1String("text"))
        return node.text;
    if (node.type == QLatin1String("softBreak") || node.type == QLatin1String("hardBreak"))
        return QStringLiteral(" ");
    QString text;
    for (const Node &child : node.children)
        text += inlineText(child);
    return text;
}

struct ParseState
{
    QVector<Node> stack;
    Node root;
    QByteArray utf8;
    int byteOffset = 0;
    int sourceOffset = 0;
    QVector<QString> imageLabels;
    QVector<int> *previewOffsets = nullptr;
    QVector<int> *codeOffsets = nullptr;

    int utf16Offset(int offset)
    {
        // The input is valid UTF-8 from QString. Count one UTF-16 unit per
        // leading byte, or two for a supplementary character.
        for (; byteOffset < offset; ++byteOffset) {
            const auto byte = static_cast<unsigned char>(utf8.at(byteOffset));
            if ((byte & 0xc0) != 0x80)
                sourceOffset += byte >= 0xf0 ? 2 : 1;
        }
        return sourceOffset;
    }

    void recordPreviewText(const char *text, int size, const QString &decoded, bool code)
    {
        if (!previewOffsets)
            return;

        // md4c also emits synthetic text, such as code indent and line breaks.
        const quintptr address = reinterpret_cast<quintptr>(text);
        const quintptr input = reinterpret_cast<quintptr>(utf8.constData());
        if (size > utf8.size() || address < input
                || address - input > quintptr(utf8.size() - size)) {
            // Verbatim blocks contain synthetic newlines and sometimes indentation.
            if (code && codeOffsets) {
                for (int i = 0; i < decoded.size(); ++i)
                    codeOffsets->append(sourceOffset);
            }
            return;
        }

        const int offset = int(address - input);
        const int start = utf16Offset(offset);
        for (int i = 0; i < decoded.size(); ++i) {
            if (countsForPreview(decoded.at(i)))
                previewOffsets->append(start + i);
            if (code && codeOffsets)
                codeOffsets->append(start + i);
        }
        byteOffset = offset + size;
        sourceOffset = start + decoded.size();
    }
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
    case MD_SPAN_DEL: return QStringLiteral("strikethrough");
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
    else if (type == MD_BLOCK_LI) {
        const MD_BLOCK_LI_DETAIL *item = static_cast<MD_BLOCK_LI_DETAIL *>(detail);
        if (item->is_task) {
            node.attributes.insert(QStringLiteral("task"), true);
            node.attributes.insert(QStringLiteral("checked"), item->task_mark == 'x' || item->task_mark == 'X');
            node.attributes.insert(QStringLiteral("taskOffset"), state->utf16Offset(int(item->task_mark_offset)));
        }
    }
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
    else if (type == MD_SPAN_IMG) {
        const auto image = static_cast<MD_SPAN_IMG_DETAIL *>(detail);
        node.attributes.insert(QStringLiteral("destination"), attributeText(image->src));
        node.attributes.insert(QStringLiteral("title"), attributeText(image->title));
    }
    if (type == MD_SPAN_IMG)
        state->imageLabels.append(QString());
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

int leaveSpan(MD_SPANTYPE type, void *, void *userdata)
{
    if (type == MD_SPAN_IMG) {
        auto &state = *static_cast<ParseState *>(userdata);
        const QString syntax = state.imageLabels.takeLast();
        Node &image = state.stack.last();
        setImageLabel(image, inlineText(image), syntax);
        if (!state.imageLabels.isEmpty())
            state.imageLabels.last() += syntax;
    }
    return finishNode(userdata);
}

void appendText(ParseState &state, const char *text, int size, const QString &decoded,
                MD_TEXTTYPE type)
{
    if (decoded.isEmpty())
        return;
    if (type != MD_TEXT_NULLCHAR && state.imageLabels.isEmpty()) {
        state.recordPreviewText(text, size, decoded,
                                type == MD_TEXT_CODE && state.stack.last().type == QLatin1String("codeBlock"));
    }

    QVector<Node> &children = state.stack.last().children;
    if (!children.isEmpty() && children.last().type == QLatin1String("text")) {
        children.last().text += decoded;
    } else {
        Node node;
        node.type = QStringLiteral("text");
        node.text = decoded;
        children.append(node);
    }
}

void appendNormalText(ParseState &state, const char *text, int size, const QString &decoded)
{
    if (!state.imageLabels.isEmpty() || !decoded.contains(QStringLiteral("![["))) {
        appendText(state, text, size, decoded, MD_TEXT_NORMAL);
        return;
    }

    // Work on md4c's normal text runs so code and escaped embed markers stay literal.
    static const QRegularExpression embed(
        QStringLiteral(R"(!\[\[([^\[\]|\r\n]+)(?:\|([^\[\]\r\n]*))?\]\])"));
    auto matches = embed.globalMatch(decoded);
    int previous = 0;
    int bytePosition = 0;
    while (matches.hasNext()) {
        const auto match = matches.next();
        const QString destination = match.captured(1).trimmed();
        const bool invert = destination.endsWith(QLatin1String("#invert"));
        const QString imagePath = invert ? destination.left(destination.size() - 7) : destination;
        if (!VaultFileUtils::isImageFile(QFileInfo(imagePath)))
            continue;

        const QString leading = decoded.mid(previous, match.capturedStart() - previous);
        const int leadingBytes = leading.toUtf8().size();
        appendText(state, text + bytePosition, leadingBytes, leading, MD_TEXT_NORMAL);

        Node image;
        image.type = QStringLiteral("image");
        image.attributes.insert(QStringLiteral("wikiEmbed"), true);
        image.attributes.insert(QStringLiteral("destination"), imagePath);
        image.attributes.insert(QStringLiteral("invert"), invert);
        const QString label = match.captured(2).trimmed();
        setImageLabel(image, label, label);
        state.stack.last().children.append(image);

        previous = match.capturedEnd();
        bytePosition += leadingBytes + match.captured().toUtf8().size();
    }
    appendText(state, text + bytePosition, size - bytePosition, decoded.mid(previous), MD_TEXT_NORMAL);
}

int textCallback(MD_TEXTTYPE type, const MD_CHAR *text, MD_SIZE size, void *userdata)
{
    ParseState *state = static_cast<ParseState *>(userdata);
    if (state->stack.isEmpty())
        return 1;
    Node node;
    if (type == MD_TEXT_SOFTBR || type == MD_TEXT_BR) {
        node.type = type == MD_TEXT_SOFTBR ? QStringLiteral("softBreak") : QStringLiteral("hardBreak");
        state->stack.last().children.append(node);
        if (!state->imageLabels.isEmpty())
            state->imageLabels.last() += QLatin1Char(' ');
    } else {
        QString decoded = type == MD_TEXT_NULLCHAR ? QString(QChar(0xfffd))
                                                 : QString::fromUtf8(text, int(size));
        if (!state->imageLabels.isEmpty()) {
            QString &label = state->imageLabels.last();
            // md4c reports an escaped pipe as a one-byte run starting after the backslash.
            const char *input = state->utf8.constData();
            const quintptr offset = reinterpret_cast<quintptr>(text) - reinterpret_cast<quintptr>(input);
            int backslashes = 0;
            if (type == MD_TEXT_NORMAL && size == 1 && *text == '|' && offset < quintptr(state->utf8.size())) {
                for (int i = int(offset); i > 0 && input[i - 1] == '\\'; --i)
                    ++backslashes;
            }
            static const QRegularExpression digitEntity(QStringLiteral(R"(^&#(4[89]|5[0-7]);$)"));
            const auto digit = type == MD_TEXT_ENTITY ? digitEntity.match(decoded) : QRegularExpressionMatch();
            if (digit.hasMatch())
                decoded = QChar(ushort(digit.captured(1).toInt()));

            // Keep the offsets aligned while excluding escaped delimiters and digits from size syntax.
            if (backslashes % 2 != 0 || digit.hasMatch())
                label += QLatin1Char('!');
            else
                label += QString(decoded).replace(QLatin1Char('\\'), QLatin1Char('!'));
        }
        if (type == MD_TEXT_NORMAL)
            appendNormalText(*state, text, int(size), decoded);
        else
            appendText(*state, text, int(size), decoded, type);
    }
    return 0;
}

int parseMarkdown(const QString &source, Node &root, int sourceStart = 0,
                  QVector<int> *previewOffsets = nullptr, QVector<int> *codeOffsets = nullptr)
{
    MD_PARSER parser = {};
    parser.flags = MD_FLAG_STRIKETHROUGH | MD_FLAG_TASKLISTS;
    parser.enter_block = enterBlock;
    parser.leave_block = leaveBlock;
    parser.enter_span = enterSpan;
    parser.leave_span = leaveSpan;
    parser.text = textCallback;
    ParseState state;
    state.previewOffsets = previewOffsets;
    state.codeOffsets = codeOffsets;
    // Keep a file's BOM in source ranges, but treat it as metadata in Markdown.
    const int bomLength = sourceStart == 0 && source.startsWith(QChar(QChar::ByteOrderMark)) ? 1 : 0;
    state.utf8 = source.mid(bomLength).toUtf8();
    state.sourceOffset = sourceStart + bomLength;
    const int result = md_parse(state.utf8.constData(), MD_SIZE(state.utf8.size()), &parser, &state);
    if (result == 0)
        root = state.root;
    return result;
}

bool sameNode(const Node &left, const Node &right, bool ignoreTaskOffsets = false)
{
    if (left.type != right.type || left.text != right.text
            || left.children.size() != right.children.size())
        return false;
    if (left.attributes != right.attributes) {
        if (!ignoreTaskOffsets)
            return false;
        QVariantMap leftAttributes = left.attributes;
        QVariantMap rightAttributes = right.attributes;
        leftAttributes.remove(QStringLiteral("taskOffset"));
        rightAttributes.remove(QStringLiteral("taskOffset"));
        if (leftAttributes != rightAttributes)
            return false;
    }
    for (int i = 0; i < left.children.size(); ++i) {
        if (!sameNode(left.children.at(i), right.children.at(i), ignoreTaskOffsets))
            return false;
    }
    return true;
}

bool findHeading(const QVector<Node> &nodes, const QString &fragment, int regionStart,
                 QHash<QString, int> &slugs, int &literalMatch)
{
    static const QRegularExpression punctuation(QStringLiteral(R"([^\p{L}\p{M}\p{N}_ -])"));
    for (const Node &node : nodes) {
        if (node.type == QLatin1String("heading")) {
            const QString title = inlineText(node).trimmed().toLower();
            if (literalMatch < 0 && title == fragment)
                literalMatch = regionStart;

            QString base = title;
            base.remove(punctuation);
            base.replace(QLatin1Char(' '), QLatin1Char('-'));
            QString slug = base;
            if (slugs.contains(base)) {
                int suffix = slugs.value(base);
                do {
                    slug = base + QLatin1Char('-') + QString::number(++suffix);
                } while (slugs.contains(slug));
                slugs[base] = suffix;
            }
            slugs.insert(slug, 0);
            if (slug == fragment)
                return true;
        }
        if (findHeading(node.children, fragment, regionStart, slugs, literalMatch))
            return true;
    }
    return false;
}

const Node *imageAt(const Node &node, int &index)
{
    if (node.type == QLatin1String("image"))
        return index-- == 0 ? &node : nullptr;
    for (const Node &child : node.children) {
        if (const Node *image = imageAt(child, index))
            return image;
    }
    return nullptr;
}

bool replaceImageWithProbe(Node &node, int &index, const QString &probe)
{
    if (node.type == QLatin1String("image")) {
        if (index-- != 0)
            return false;
        node = Node();
        node.type = QStringLiteral("text");
        node.text = probe;
        return true;
    }
    for (int i = 0; i < node.children.size(); ++i) {
        if (!replaceImageWithProbe(node.children[i], index, probe))
            continue;
        // The text callback combines adjacent text leaves.
        if (node.children.at(i).type == QLatin1String("text")) {
            if (i > 0 && node.children.at(i - 1).type == QLatin1String("text")) {
                node.children[i - 1].text += node.children.at(i).text;
                node.children.removeAt(i);
                --i;
            }
            if (i + 1 < node.children.size() && node.children.at(i + 1).type == QLatin1String("text")) {
                node.children[i].text += node.children.at(i + 1).text;
                node.children.removeAt(i + 1);
            }
        }
        return true;
    }
    return false;
}

bool matchesImageEdit(const Node &before, const Node &after, int target, int &index, const QString &size)
{
    if (before.type != after.type || before.text != after.text)
        return false;
    QVariantMap left = before.attributes;
    QVariantMap right = after.attributes;
    // Source offsets of subsequent task markers legitimately shift.
    left.remove(QStringLiteral("taskOffset"));
    right.remove(QStringLiteral("taskOffset"));
    if (before.type == QLatin1String("image")) {
        if (index++ == target) {
            left.remove(QStringLiteral("sizeHint"));
            right.remove(QStringLiteral("sizeHint"));
            return left == right && after.attributes.value(QStringLiteral("sizeHint")).toString() == size;
        }
        return sameNode(before, after);
    }
    if (left != right || before.children.size() != after.children.size())
        return false;
    for (int i = 0; i < before.children.size(); ++i) {
        if (!matchesImageEdit(before.children.at(i), after.children.at(i), target, index, size))
            return false;
    }
    return true;
}

int closingImageBracket(const QString &source, int start, qint64 &budget)
{
    int depth = 1;
    for (int i = start; i < source.size() && budget > 0; ++i, --budget) {
        const QChar ch = source.at(i);
        if (ch == QLatin1Char('\\')) {
            ++i;
        } else if (ch == QLatin1Char('[')) {
            ++depth;
        } else if (ch == QLatin1Char(']') && --depth == 0) {
            return i;
        }
    }
    return -1;
}

QString imageSizeText(int width, int height)
{
    QString size = width ? QString::number(width) : QString();
    if (height)
        size += QLatin1Char('x') + QString::number(height);
    return size;
}

QString appendImageSize(const QString &label, const QString &size)
{
    return label + (size.isEmpty() || label.trimmed().isEmpty() ? QString() : QStringLiteral("|")) + size;
}

QString literalImageLabel(QString label)
{
    const auto match = imageSizeMatch(label);
    if (match.hasMatch()) {
        const int start = match.capturedStart(1);
        if (start > 0 && label.at(start - 1) == QLatin1Char('|'))
            label.insert(start - 1, QLatin1Char('\\'));
        // A bare number is also a size hint. Markdown cannot backslash-escape digits.
        else
            label.replace(start, 1, QStringLiteral("&#%1;").arg(label.at(start).unicode()));
    }
    return label;
}

QString sizedImageLabel(const QString &raw, const QString &size, bool wiki)
{
    const auto match = imageSizeMatch(raw);
    const QString caption = match.hasMatch() ? raw.left(match.capturedStart()) : raw;
    return appendImageSize(!wiki && size.isEmpty() ? literalImageLabel(caption) : caption, size);
}

qint64 imageEditBudget(const QString &source)
{
    return qMin<qint64>(qMax<qint64>(qint64(source.size()) * 8, 2 * 1024 * 1024), 8 * 1024 * 1024);
}

// Both resizing and removal must prove which source occurrence corresponds to
// the selected rendered image. Enumerate possible labels within the same budget.
template <typename Candidate>
QVariantMap findImageEdit(const QString &source, const Node &image, qint64 &budget, Candidate candidate)
{
    const bool wiki = image.attributes.value(QStringLiteral("wikiEmbed")).toBool();
    int opening = -1;
    while ((opening = source.indexOf(QStringLiteral("!["), opening + 1)) >= 0
           && budget >= source.size()) {
        int start;
        int close;
        if (wiki) {
            if (source.midRef(opening, 3) != QLatin1String("![["))
                continue;
            close = source.indexOf(QStringLiteral("]]"), opening + 3);
            if (close < 0)
                break;
            const QString embed = source.mid(opening + 3, close - opening - 3);
            budget -= embed.size();
            const int pipe = embed.indexOf(QLatin1Char('|'));
            start = pipe >= 0 ? opening + 3 + pipe : close;
            const QString destination = source.mid(opening + 3, start - opening - 3).trimmed();
            const QString expected = image.attributes.value(QStringLiteral("destination")).toString()
                    + (image.attributes.value(QStringLiteral("invert")).toBool() ? QStringLiteral("#invert") : QString());
            if (destination != expected)
                continue;
        } else {
            start = opening + 2;
            close = closingImageBracket(source, start, budget);
            if (close < 0)
                continue;
        }
        const auto edit = candidate(opening, start, close, wiki);
        if (!edit.isEmpty())
            return edit;
    }
    return {};
}

struct SourceRange
{
    int start;
    int end;
};

// Propose boundaries at blank lines. These are only candidates until the
// independently parsed nodes agree with the full-document parse.
QVector<SourceRange> candidateRanges(const QString &source)
{
    QVector<SourceRange> ranges;
    int regionStart = -1;
    int pos = 0;
    while (pos < source.size()) {
        const int lineStart = pos;
        bool blank = true;
        while (pos < source.size() && source.at(pos) != QLatin1Char('\n')
               && source.at(pos) != QLatin1Char('\r')) {
            if (source.at(pos) != QLatin1Char(' ') && source.at(pos) != QLatin1Char('\t'))
                blank = false;
            ++pos;
        }
        if (pos < source.size()) {
            const QChar newline = source.at(pos++);
            if (newline == QLatin1Char('\r') && pos < source.size() && source.at(pos) == QLatin1Char('\n'))
                ++pos;
        }
        if (blank) {
            if (regionStart >= 0) {
                ranges.append(SourceRange{regionStart, lineStart});
                regionStart = -1;
            }
        } else if (regionStart < 0) {
            regionStart = lineStart;
        }
    }
    if (regionStart >= 0)
        ranges.append(SourceRange{regionStart, source.size()});
    return ranges;
}

struct RegionData
{
    int start;
    int length;
    QVector<Node> children;
};

RegionData region(const Node &root, int first, int count, int start, int end)
{
    RegionData result;
    result.start = start;
    result.length = end - start;
    for (int i = first; i < first + count; ++i)
        result.children.append(root.children.at(i));
    return result;
}

QVector<RegionData> wholeDocumentRegion(const Node &root, int length)
{
    QVector<RegionData> regions;
    if (!root.children.isEmpty())
        regions.append(region(root, 0, root.children.size(), 0, length));
    return regions;
}

QVector<RegionData> sourceRegions(const QString &source, const Node &root)
{
    const QVector<SourceRange> candidates = candidateRanges(source);
    QVector<RegionData> regions;
    int nodeIndex = 0;
    int candidateIndex = 0;
    qint64 parsedUnits = 0;
    const qint64 budget = qint64(source.size()) * 6 + 4096;

    while (candidateIndex < candidates.size()) {
        const int start = candidates.at(candidateIndex).start;
        bool matched = false;
        while (candidateIndex < candidates.size()) {
            const int end = candidates.at(candidateIndex).end;
            parsedUnits += end - start;
            if (parsedUnits > budget)
                return wholeDocumentRegion(root, source.size());

            Node local;
            if (parseMarkdown(source.mid(start, end - start), local, start) != 0)
                return wholeDocumentRegion(root, source.size());

            bool equal = nodeIndex + local.children.size() <= root.children.size();
            for (int i = 0; equal && i < local.children.size(); ++i)
                equal = sameNode(local.children.at(i), root.children.at(nodeIndex + i));

            if (equal) {
                // A definition-only candidate has no rendered nodes. Its source
                // remains in the gap between regions.
                if (!local.children.isEmpty()) {
                    regions.append(region(root, nodeIndex, local.children.size(), start, end));
                    nodeIndex += local.children.size();
                }
                ++candidateIndex;
                matched = true;
                break;
            }
            ++candidateIndex;
        }
        if (!matched)
            return wholeDocumentRegion(root, source.size());
    }
    if (nodeIndex != root.children.size())
        return wholeDocumentRegion(root, source.size());
    return regions;
}

} // namespace

struct MarkdownParser::ParseResult
{
    QVector<RegionData> regions;
    QVector<int> previewOffsets;
    QVector<int> codeOffsets;
    QString error;
};

MarkdownParser::MarkdownParser(QObject *parent)
    : QObject(parent), m_root(new MarkdownAst(this))
{
}

QString MarkdownParser::source() const { return m_source; }
MarkdownAst *MarkdownParser::root() const { return m_root; }
QString MarkdownParser::errorString() const { return m_errorString; }

int MarkdownParser::headingPosition(const QString &fragment) const
{
    const QString target = fragment.trimmed().toLower();
    if (target.isEmpty())
        return -1;
    QHash<QString, int> slugs;
    int literalMatch = -1;
    for (const MarkdownRegion *region : m_root->m_regions) {
        if (findHeading(region->m_children, target, region->m_start, slugs, literalMatch))
            return region->m_start;
    }
    return literalMatch;
}

QString MarkdownParser::imageLabelWithSize(const QString &label, int width, int height)
{
    return appendImageSize(literalImageLabel(label), imageSizeText(width, height));
}

QVariantMap MarkdownParser::imageSizeEdit(const QString &source, int imageIndex, int width, int height)
{
    if (imageIndex < 0 || width < 0 || height < 0 || (!width && height))
        return {};
    Node original;
    if (parseMarkdown(source, original) != 0)
        return {};
    int lookup = imageIndex;
    const Node *image = imageAt(original, lookup);
    if (!image)
        return {};
    const QString size = imageSizeText(width, height);
    if (image->attributes.value(QStringLiteral("sizeHint")).toString() == size)
        return {{QStringLiteral("start"), 0}, {QStringLiteral("length"), 0},
                {QStringLiteral("text"), QString()}};

    // md4c does not expose image span offsets. Verify candidate label edits
    // against the region's parsed tree, including the rendered image ordinal.
    // Do not guess when unusual markup cannot be mapped within the budget.
    qint64 budget = imageEditBudget(source);
    const auto tryEdit = [&](int start, int length, const QString &replacement) -> QVariantMap {
        const QString raw = source.mid(start, length);
        if (raw == replacement || budget < source.size())
            return {};
        budget -= source.size();
        QString changed = source;
        changed.replace(start, length, replacement);
        Node updated;
        int index = 0;
        if (parseMarkdown(changed, updated) != 0
                || !matchesImageEdit(original, updated, imageIndex, index, size))
            return {};

        // Only replace the differing characters, not the surrounding label.
        int prefix = 0;
        while (prefix < raw.size() && prefix < replacement.size()
                && raw.at(prefix) == replacement.at(prefix))
            ++prefix;
        int suffix = 0;
        while (suffix < raw.size() - prefix && suffix < replacement.size() - prefix
                && raw.at(raw.size() - suffix - 1) == replacement.at(replacement.size() - suffix - 1))
            ++suffix;
        return {{QStringLiteral("start"), start + prefix},
                {QStringLiteral("length"), raw.size() - prefix - suffix},
                {QStringLiteral("text"), replacement.mid(prefix, replacement.size() - prefix - suffix)}};
    };

    return findImageEdit(source, *image, budget, [&](int, int start, int close, bool wiki) -> QVariantMap {
        if (wiki) {
            const QString raw = start < close ? source.mid(start + 1, close - start - 1) : QString();
            const QString label = sizedImageLabel(raw, size, true);
            return tryEdit(start, close - start, label.isEmpty() ? QString() : QLatin1Char('|') + label);
        } else {
            const QString raw = source.mid(start, close - start);
            const QString label = sizedImageLabel(raw, size, false);
            const int following = close + 1;
            const bool collapsed = source.midRef(following, 2) == QLatin1String("[]");
            const bool explicitDestination = source.midRef(following, 1) == QLatin1String("(")
                    || (source.midRef(following, 1) == QLatin1String("[") && !collapsed);
            if (explicitDestination) {
                const auto edit = tryEdit(start, close - start, label);
                if (!edit.isEmpty())
                    return edit;
            }
            // A shortcut or collapsed reference uses the original label as its
            // reference key. Make it explicit rather than changing the definition.
            if (!raw.isEmpty() && !raw.contains(QLatin1Char('[')) && !raw.contains(QLatin1Char(']'))
                    && !raw.contains(QLatin1Char('\n')) && !raw.contains(QLatin1Char('\r'))) {
                if (!explicitDestination) {
                    const auto edit = tryEdit(start, close - start + 1 + (collapsed ? 2 : 0),
                                   label + QStringLiteral("][") + raw + QLatin1Char(']'));
                    if (!edit.isEmpty())
                        return edit;
                }
            }
        }
        return {};
    });
}

QVariantMap MarkdownParser::imageRemovalEdit(const QString &source, int imageIndex)
{
    if (imageIndex < 0)
        return {};
    Node original;
    if (parseMarkdown(source, original) != 0)
        return {};
    int lookup = imageIndex;
    const Node *image = imageAt(original, lookup);
    if (!image)
        return {};

    // Prove the exact occurrence and both boundaries using a temporary text
    // marker. Comparing just the result of deletion is ambiguous for identical
    // adjacent images; the marker pins the selected image ordinal instead.
    QString probe = QStringLiteral("PortlightImageRemovalProbe");
    while (source.contains(probe))
        probe += QLatin1Char('X');
    Node expected = original;
    lookup = imageIndex;
    if (!replaceImageWithProbe(expected, lookup, probe))
        return {};

    qint64 budget = imageEditBudget(source);
    const auto tryRange = [&](int start, int end) -> QVariantMap {
        if (end <= start || budget < source.size())
            return {};
        budget -= source.size();
        QString changed = source;
        changed.replace(start, end - start, probe);
        Node updated;
        if (parseMarkdown(changed, updated) != 0 || !sameNode(expected, updated, true))
            return {};
        return {{QStringLiteral("start"), start}, {QStringLiteral("length"), end - start},
                {QStringLiteral("text"), QString()}};
    };

    return findImageEdit(source, *image, budget, [&](int opening, int, int close, bool wiki) -> QVariantMap {
        if (wiki)
            return tryRange(opening, close + 2);

        const int following = close + 1;
        if (source.midRef(following, 1) == QLatin1String("(")) {
            // Reparse possible destination closers instead of guessing at
            // nested parentheses, angle destinations or quoted titles.
            int end = following;
            while (budget >= source.size() && (end = source.indexOf(QLatin1Char(')'), end + 1)) >= 0) {
                const QString raw = source.mid(opening, end + 1 - opening);
                budget -= raw.size();
                Node span;
                if (parseMarkdown(raw, span) != 0 || span.children.size() != 1
                        || span.children.first().children.size() != 1
                        || span.children.first().children.first().type != QLatin1String("image"))
                    continue;
                const auto edit = tryRange(opening, end + 1);
                if (!edit.isEmpty())
                    return edit;
                // This was already a complete image, not the selected one.
                // Don't extend the candidate into later Markdown.
                break;
            }
        } else if (source.midRef(following, 1) == QLatin1String("[")) {
            const int end = closingImageBracket(source, following + 1, budget);
            if (end >= 0) {
                const auto edit = tryRange(opening, end + 1);
                if (!edit.isEmpty())
                    return edit;
            }
        }
        // A shortcut reference may be followed by unrelated punctuation.
        return tryRange(opening, following);
    });
}

int MarkdownParser::sourcePositionForPreview(int start, int length, QObject *quickDocument, int position,
                                             bool preformatted) const
{
    const auto quick = qobject_cast<QQuickTextDocument *>(quickDocument);
    if (!quick)
        return start;

    QTextDocument *document = quick->textDocument();
    QString beforeTap;
    if (preformatted) {
        QTextCursor cursor(document);
        cursor.setPosition(position, QTextCursor::KeepAnchor);
        beforeTap = cursor.selectedText();
    } else {
        // Image placeholders and their fallback labels have no visible source text.
        for (auto block = document->begin(); block.isValid() && block.position() < position;
             block = block.next()) {
            if (block.position() > 0)
                beforeTap += QLatin1Char('\n');
            for (auto it = block.begin(); !it.atEnd(); ++it) {
                const auto fragment = it.fragment();
                if (fragment.position() >= position)
                    break;
                if (!fragment.charFormat().anchorHref().startsWith(QLatin1String("preview-image:")))
                    beforeTap += fragment.text().left(position - fragment.position());
            }
        }
    }

    if (preformatted) {
        const auto firstCode = std::lower_bound(m_codeOffsets.cbegin(), m_codeOffsets.cend(), start);
        const auto endCode = std::lower_bound(firstCode, m_codeOffsets.cend(), start + length);
        if (firstCode != endCode) {
            const auto next = firstCode + qMin(beforeTap.size(), int(endCode - firstCode));
            return next != endCode ? *next : *(endCode - 1) + 1;
        }
    }
    const auto first = std::lower_bound(m_previewOffsets.cbegin(), m_previewOffsets.cend(), start);
    const auto end = std::lower_bound(first, m_previewOffsets.cend(), start + length);
    if (first == end)
        return start;

    // Between visible characters, use the preceding character's end. After a
    // space or a line break, prefer the start of the next visible character.
    const auto visible = std::count_if(beforeTap.cbegin(), beforeTap.cend(), countsForPreview);
    const auto next = first + qMin(visible, end - first);
    const bool afterText = !beforeTap.isEmpty() && countsForPreview(beforeTap.at(beforeTap.size() - 1));
    if (next != end && (next == first || !afterText))
        return *next;
    return *(next - 1) + 1;
}

int MarkdownParser::previewPositionForSource(int start, int length, QObject *quickDocument, int position,
                                             bool preformatted) const
{
    const auto quick = qobject_cast<QQuickTextDocument *>(quickDocument);
    if (!quick)
        return 0;

    const auto &offsets = preformatted ? m_codeOffsets : m_previewOffsets;
    const auto first = std::lower_bound(offsets.cbegin(), offsets.cend(), start);
    const auto end = std::lower_bound(first, offsets.cend(), start + length);
    if (first == end || position <= start)
        return 0;

    int remaining = std::lower_bound(first, end, position) - first;
    const QTextDocument *document = quick->textDocument();
    const int lastPosition = document->characterCount() - 1;
    if (preformatted)
        return qMin(remaining, lastPosition);

    for (QTextBlock block = document->begin(); block.isValid(); block = block.next()) {
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            if (fragment.charFormat().anchorHref().startsWith(QLatin1String("preview-image:")))
                continue;
            const QString text = fragment.text();
            for (int i = 0; i < text.size(); ++i) {
                if (countsForPreview(text.at(i)) && remaining-- == 0)
                    return fragment.position() + i;
            }
        }
    }
    return lastPosition;
}

QVariantMap MarkdownParser::previewOverlayRects(QObject *quickDocument) const
{
    QVariantMap rects;
    const auto quick = qobject_cast<QQuickTextDocument *>(quickDocument);
    if (!quick)
        return rects;
    QTextDocument *document = quick->textDocument();
    for (QTextBlock block = document->begin(); block.isValid(); block = block.next()) {
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            const QTextCharFormat format = fragment.charFormat();
            if (!format.isImageFormat() || format.anchorHref().isEmpty())
                continue;
            const QTextImageFormat image = format.toImageFormat();
            const QRectF blockRect = document->documentLayout()->blockBoundingRect(block);
            const QTextLayout *layout = block.layout();
            if (!layout)
                continue;
            const int position = fragment.position() - block.position();
            const QTextLine line = layout->lineForTextPosition(position);
            if (!line.isValid())
                continue;
            // The next cursor can belong to a different bidi run. Find which side of
            // the image's leading edge contains the inline object itself.
            const qreal leading = line.cursorToX(position);
            const qreal leftMidpoint = leading - image.width() / 2;
            const bool imageOnLeft = leftMidpoint >= line.naturalTextRect().left()
                    && line.xToCursor(leftMidpoint, QTextLine::CursorOnCharacter) == position;
            const qreal left = imageOnLeft ? leading - image.width() : leading;
            const qreal x = blockRect.left() + left;
            const qreal lineTop = blockRect.top() + line.y();
            const QString anchor = format.anchorHref();
            // Task artwork is centered on the line. Attachment artwork fills its placeholder.
            const QRectF rect = anchor.startsWith(QLatin1String("task:"))
                    ? QRectF(x, lineTop, image.width(), line.height())
                    : QRectF(x, lineTop + line.ascent() - image.height(), image.width(), image.height());
            rects.insert(anchor, rect);
        }
    }
    return rects;
}

void MarkdownParser::setSource(const QString &source)
{
    if (source == m_source)
        return;

    m_source = source;
    reparse();
    emit sourceChanged();
}

void MarkdownParser::reparse()
{
    ++m_revision;
    if (!m_parsing)
        rebuild();
}

void MarkdownParser::rebuild()
{
    const QString source = m_source;
    const auto parse = [source]() {
        ParseResult output;
        Node root;
        const int result = parseMarkdown(source, root, 0, &output.previewOffsets, &output.codeOffsets);
        if (result == 0)
            output.regions = sourceRegions(source, root);
        else
            output.error = QStringLiteral("Markdown parsing failed (%1)").arg(result);
        return output;
    };

    if (!m_asynchronous) {
        applyResult(source, parse());
        emit parseFinished();
        return;
    }

    const unsigned int revision = m_revision;
    auto *watcher = new QFutureWatcher<ParseResult>(this);
    connect(watcher, &QFutureWatcher<ParseResult>::finished, this, [this, watcher, source, revision]() {
        if (revision == m_revision)
            applyResult(source, watcher->result());
        watcher->deleteLater();

        if (revision != m_revision) {
            rebuild();
            return;
        }

        m_parsing = false;
        emit parsingChanged();
        emit parseFinished();
    });

    if (!m_parsing) {
        m_parsing = true;
        emit parsingChanged();
    }
    watcher->setFuture(QtConcurrent::run(parse));
}

void MarkdownParser::applyResult(const QString &source, const ParseResult &result)
{
    const QString previousSource = m_parsedSource;
    m_parsedSource = source;
    m_previewOffsets = result.previewOffsets;
    m_codeOffsets = result.codeOffsets;
    const QString previousError = m_errorString;
    m_errorString = result.error;
    const QVector<RegionData> &data = result.regions;

    const QList<MarkdownRegion *> old = m_root->m_regions;
    QList<MarkdownRegion *> updated;
    QVector<MarkdownRegion *> rangeChanges;
    QVector<MarkdownRegion *> childChanges;

    // Keep identical regions at both ends, and reuse a single changed region
    // when the surrounding regions establish its identity.
    const auto sameSource = [&](int oldIndex, int newIndex) {
        const MarkdownRegion *region = old.at(oldIndex);
        const RegionData &next = data.at(newIndex);
        return region->m_length == next.length
            && previousSource.mid(region->m_start, region->m_length)
                == source.mid(next.start, next.length);
    };
    int prefix = 0;
    while (prefix < old.size() && prefix < data.size() && sameSource(prefix, prefix))
        ++prefix;
    int suffix = 0;
    while (suffix < old.size() - prefix && suffix < data.size() - prefix
           && sameSource(old.size() - 1 - suffix, data.size() - 1 - suffix))
        ++suffix;
    const bool reuseMiddle = old.size() - prefix - suffix == 1
                          && data.size() - prefix - suffix == 1;

    for (int i = 0; i < data.size(); ++i) {
        const RegionData &next = data.at(i);
        MarkdownRegion *region = nullptr;
        if (i < prefix || reuseMiddle)
            region = old.at(i);
        else if (i >= data.size() - suffix)
            region = old.at(old.size() - (data.size() - i));

        if (!region) {
            region = new MarkdownRegion(m_nextId++, m_root);
            region->m_start = next.start;
            region->m_length = next.length;
            region->m_children = next.children;
        } else {
            if (region->m_start != next.start || region->m_length != next.length) {
                region->m_start = next.start;
                region->m_length = next.length;
                rangeChanges.append(region);
            }
            bool equal = region->m_children.size() == next.children.size();
            for (int j = 0; equal && j < next.children.size(); ++j)
                equal = sameNode(region->m_children.at(j), next.children.at(j));
            if (!equal) {
                region->m_children = next.children;
                childChanges.append(region);
            }
        }
        updated.append(region);
    }

    m_root->m_regions = updated;
    for (MarkdownRegion *region : rangeChanges)
        emit region->sourceRangeChanged();
    for (MarkdownRegion *region : childChanges)
        emit region->childrenChanged();
    if (old != updated) {
        emit m_root->childrenChanged();
        const QSet<MarkdownRegion *> retained = QSet<MarkdownRegion *>::fromList(updated);
        for (MarkdownRegion *region : old) {
            if (!retained.contains(region))
                region->deleteLater();
        }
    }
    if (previousError != m_errorString)
        emit errorChanged();
}
