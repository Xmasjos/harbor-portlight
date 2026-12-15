//#include "markdownparser.h"

//#include <md4c.h>

//#include <QByteArray>
//#include <QFile>
//#include <QFutureWatcher>
//#include <QLoggingCategory>
//#include <QStringList>
//#include <QUrl>
//#include <QVector>
//#include <QtConcurrent/QtConcurrentRun>

//Q_LOGGING_CATEGORY(lcMarkdown, "portlight.markdown")

//namespace {

//struct ListState
//{
//    bool ordered = false;
//    unsigned nextIndex = 1;
//};

//struct ListItemState
//{
//    bool ordered = false;
//    unsigned index = 1;
//    bool isTask = false;
//    bool checked = false;
//    bool emittedMarker = false;
//};

//struct TableCell
//{
//    QString plain;
//    QString rich;
//};

//struct TableRow
//{
//    bool isHeader = false;
//    QVector<TableCell> cells;
//};

//struct TableState
//{
//    bool active = false;
//    bool inHeader = false;
//    bool inCell = false;
//    TableRow currentRow;
//    TableCell currentCell;
//    QVector<TableRow> rows;

//    void reset()
//    {
//        active = false;
//        inHeader = false;
//        inCell = false;
//        currentRow = TableRow();
//        currentCell = TableCell();
//        rows.clear();
//    }
//};

//struct MarkdownParseResult
//{
//    bool success = false;
//    QString error;
//    QVariantList chunks;
//};

//QString attributeToString(const MD_ATTRIBUTE &attr)
//{
//    if (!attr.text || attr.size == 0) {
//        return QString();
//    }
//    return QString::fromUtf8(attr.text, static_cast<int>(attr.size));
//}

//QString decodeEntity(const QString &entity)
//{
//    if (entity.startsWith(QLatin1String("&#x"), Qt::CaseInsensitive)
//            && entity.endsWith(QLatin1Char(';'))) {
//        bool ok = false;
//        const uint codePoint = entity.mid(3, entity.size() - 4).toUInt(&ok, 16);
//        if (ok && codePoint <= 0x10FFFF) {
//            return codePoint == 0 ? QString(QChar(0xFFFD)) : QString::fromUcs4(&codePoint, 1);
//        }
//    } else if (entity.startsWith(QLatin1String("&#")) && entity.endsWith(QLatin1Char(';'))) {
//        bool ok = false;
//        const uint codePoint = entity.mid(2, entity.size() - 3).toUInt(&ok, 10);
//        if (ok && codePoint <= 0x10FFFF) {
//            return codePoint == 0 ? QString(QChar(0xFFFD)) : QString::fromUcs4(&codePoint, 1);
//        }
//    }

//    if (entity == QLatin1String("&amp;")) return QStringLiteral("&");
//    if (entity == QLatin1String("&lt;")) return QStringLiteral("<");
//    if (entity == QLatin1String("&gt;")) return QStringLiteral(">");
//    if (entity == QLatin1String("&quot;")) return QStringLiteral("\"");
//    if (entity == QLatin1String("&apos;") || entity == QLatin1String("&#39;")) {
//        return QStringLiteral("'");
//    }
//    if (entity == QLatin1String("&nbsp;")) return QString(QChar(0x00A0));
//    if (entity == QLatin1String("&ndash;")) return QString(QChar(0x2013));
//    if (entity == QLatin1String("&mdash;")) return QString(QChar(0x2014));
//    if (entity == QLatin1String("&hellip;")) return QString(QChar(0x2026));
//    return entity;
//}

//struct ParseContext
//{
//    QVariantList chunks;
//    QVariantMap currentChunk;
//    QString activePlainText;
//    QString activeRichText;
//    bool hasActiveChunk = false;
//    bool activeChunkIsCode = false;

//    int quoteDepth = 0;
//    QStringList admonitionStack;
//    QVector<ListState> listStack;
//    QVector<ListItemState> listItemStack;
//    QString footnoteLabel;
//    bool footnotePrefixPending = false;
//    TableState table;
//    QVector<int> imageStartOffsets;

//    void beginChunk(const QString &type, bool isCode = false)
//    {
//        finalizeActiveChunk();

//        currentChunk.clear();
//        activePlainText.clear();
//        activeRichText.clear();
//        hasActiveChunk = true;
//        activeChunkIsCode = isCode;

//        currentChunk.insert(QStringLiteral("type"), type);
//        if (quoteDepth > 0) {
//            currentChunk.insert(QStringLiteral("quoteDepth"), quoteDepth);
//        }
//        if (!admonitionStack.isEmpty()) {
//            currentChunk.insert(QStringLiteral("admonition"), admonitionStack.last());
//        }
//        if (!listStack.isEmpty()) {
//            currentChunk.insert(QStringLiteral("listLevel"), listStack.size());
//        }
//        if (!listItemStack.isEmpty()) {
//            ListItemState &item = listItemStack.last();
//            if (!item.emittedMarker) {
//                item.emittedMarker = true;
//                currentChunk.insert(QStringLiteral("ordered"), item.ordered);
//                if (item.ordered) {
//                    currentChunk.insert(QStringLiteral("index"), static_cast<int>(item.index));
//                }
//                currentChunk.insert(QStringLiteral("task"), item.isTask);
//                if (item.isTask) {
//                    currentChunk.insert(QStringLiteral("checked"), item.checked);
//                }
//            }
//        }
//        if (!footnoteLabel.isEmpty()) {
//            currentChunk.insert(QStringLiteral("footnoteLabel"), footnoteLabel);
//            if (footnotePrefixPending) {
//                footnotePrefixPending = false;
//                const QString prefix = QStringLiteral("[^%1]: ").arg(footnoteLabel);
//                activePlainText.append(prefix);
//                activeRichText.append(QStringLiteral("<sup>[%1]</sup> ")
//                                              .arg(footnoteLabel.toHtmlEscaped()));
//            }
//        }
//    }

//    void ensureActiveChunkForInline()
//    {
//        if (table.inCell || hasActiveChunk) {
//            return;
//        }
//        if (!listItemStack.isEmpty()) {
//            const QString type = listItemStack.last().emittedMarker
//                    ? QStringLiteral("paragraph")
//                    : QStringLiteral("listItem");
//            beginChunk(type);
//        } else {
//            beginChunk(QStringLiteral("paragraph"));
//        }
//    }

//    void appendPlain(const QString &text)
//    {
//        if (table.inCell) {
//            table.currentCell.plain.append(text);
//            return;
//        }
//        ensureActiveChunkForInline();
//        activePlainText.append(text);
//    }

//    void appendRich(const QString &html)
//    {
//        if (table.inCell) {
//            table.currentCell.rich.append(html);
//            return;
//        }
//        ensureActiveChunkForInline();
//        activeRichText.append(html);
//    }

//    int currentPlainLength() const
//    {
//        return table.inCell ? table.currentCell.plain.size() : activePlainText.size();
//    }

//    void finalizeActiveChunk()
//    {
//        if (!hasActiveChunk) {
//            return;
//        }
//        if (activeChunkIsCode) {
//            if (activePlainText.endsWith(QLatin1Char('\n'))) {
//                activePlainText.chop(1);
//            }
//            if (activeRichText.endsWith(QLatin1Char('\n'))) {
//                activeRichText.chop(1);
//            }
//        }
//        currentChunk.insert(QStringLiteral("text"), activePlainText);
//        currentChunk.insert(QStringLiteral("richText"), activeRichText);
//        chunks.append(currentChunk);

//        currentChunk.clear();
//        activePlainText.clear();
//        activeRichText.clear();
//        hasActiveChunk = false;
//        activeChunkIsCode = false;
//    }

//    void finalizeTable()
//    {
//        if (!table.active) {
//            return;
//        }

//        QStringList plainLines;
//        QStringList richLines;
//        QVariantList rowList;
//        QVariantList richRowList;
//        for (const TableRow &row : table.rows) {
//            QStringList plainCells;
//            QStringList richCells;
//            QVariantList cellVariants;
//            QVariantList richCellVariants;
//            for (const TableCell &cell : row.cells) {
//                plainCells.append(cell.plain);
//                richCells.append(cell.rich);
//                cellVariants.append(cell.plain);
//                richCellVariants.append(cell.rich);
//            }
//            plainLines.append(plainCells.join(QStringLiteral(" | ")));
//            const QString richLine = richCells.join(QStringLiteral(" | "));
//            richLines.append(row.isHeader
//                             ? QStringLiteral("<b>%1</b>").arg(richLine)
//                             : richLine);
//            rowList.append(QVariant(cellVariants));
//            richRowList.append(QVariant(richCellVariants));
//        }

//        QVariantMap chunk;
//        chunk.insert(QStringLiteral("type"), QStringLiteral("table"));
//        chunk.insert(QStringLiteral("text"), plainLines.join(QLatin1Char('\n')));
//        chunk.insert(QStringLiteral("richText"), richLines.join(QStringLiteral("<br/>")));
//        chunk.insert(QStringLiteral("rows"), rowList);
//        chunk.insert(QStringLiteral("richRows"), richRowList);
//        if (quoteDepth > 0) {
//            chunk.insert(QStringLiteral("quoteDepth"), quoteDepth);
//        }
//        if (!listStack.isEmpty()) {
//            chunk.insert(QStringLiteral("listLevel"), listStack.size());
//        }
//        chunks.append(chunk);
//        table.reset();
//    }
//};

//int enterBlock(MD_BLOCKTYPE type, void *detail, void *userdata)
//{
//    ParseContext *context = static_cast<ParseContext *>(userdata);
//    switch (type) {
//    case MD_BLOCK_DOC:
//    case MD_BLOCK_FOOTNOTE_DEF_SECTION:
//    case MD_BLOCK_BLANK:
//        return 0;

//    case MD_BLOCK_QUOTE:
//        context->finalizeActiveChunk();
//        ++context->quoteDepth;
//        return 0;

//    case MD_BLOCK_ADMONITION: {
//        context->finalizeActiveChunk();
//        QString admonitionType = QStringLiteral("note");
//        if (detail) {
//            const auto *admonition = static_cast<const MD_BLOCK_ADMONITION_DETAIL *>(detail);
//            const QString parsedType = attributeToString(admonition->type).trimmed();
//            if (!parsedType.isEmpty()) {
//                admonitionType = parsedType;
//            }
//        }
//        context->admonitionStack.append(admonitionType);
//        return 0;
//    }

//    case MD_BLOCK_UL:
//        context->finalizeActiveChunk();
//        context->listStack.append(ListState{false, 1});
//        return 0;

//    case MD_BLOCK_OL: {
//        context->finalizeActiveChunk();
//        unsigned start = 1;
//        if (detail) {
//            start = static_cast<const MD_BLOCK_OL_DETAIL *>(detail)->start;
//        }
//        context->listStack.append(ListState{true, start});
//        return 0;
//    }

//    case MD_BLOCK_LI: {
//        context->finalizeActiveChunk();
//        ListItemState item;
//        if (!context->listStack.isEmpty()) {
//            ListState &list = context->listStack.last();
//            item.ordered = list.ordered;
//            item.index = list.nextIndex++;
//        }
//        if (detail) {
//            const auto *li = static_cast<const MD_BLOCK_LI_DETAIL *>(detail);
//            item.isTask = (li->is_task != 0);
//            item.checked = item.isTask && (li->task_mark == 'x' || li->task_mark == 'X');
//        }
//        context->listItemStack.append(item);
//        return 0;
//    }

//    case MD_BLOCK_FOOTNOTE_DEF: {
//        context->finalizeActiveChunk();
//        if (detail) {
//            const auto *fn = static_cast<const MD_BLOCK_FOOTNOTE_DEF_DETAIL *>(detail);
//            context->footnoteLabel = attributeToString(fn->label);
//            if (context->footnoteLabel.isEmpty()) {
//                context->footnoteLabel = QString::number(fn->id);
//            }
//        } else {
//            context->footnoteLabel = QStringLiteral("?");
//        }
//        context->footnotePrefixPending = true;
//        return 0;
//    }

//    case MD_BLOCK_HR:
//        context->beginChunk(QStringLiteral("thematicBreak"));
//        context->finalizeActiveChunk();
//        return 0;

//    case MD_BLOCK_H: {
//        context->beginChunk(QStringLiteral("heading"));
//        unsigned level = 1;
//        if (detail) {
//            level = static_cast<const MD_BLOCK_H_DETAIL *>(detail)->level;
//        }
//        context->currentChunk.insert(QStringLiteral("level"), static_cast<int>(level));
//        return 0;
//    }

//    case MD_BLOCK_CODE: {
//        context->beginChunk(QStringLiteral("codeBlock"), true);
//        if (detail) {
//            const auto *code = static_cast<const MD_BLOCK_CODE_DETAIL *>(detail);
//            context->currentChunk.insert(QStringLiteral("language"),
//                                         attributeToString(code->lang));
//        }
//        return 0;
//    }

//    case MD_BLOCK_HTML:
//        context->beginChunk(QStringLiteral("htmlBlock"), true);
//        return 0;

//    case MD_BLOCK_P: {
//        const bool isFirstListItemBlock = !context->listItemStack.isEmpty()
//                && !context->listItemStack.last().emittedMarker;
//        context->beginChunk(isFirstListItemBlock
//                            ? QStringLiteral("listItem")
//                            : QStringLiteral("paragraph"));
//        return 0;
//    }

//    case MD_BLOCK_TABLE:
//        context->finalizeActiveChunk();
//        context->table.reset();
//        context->table.active = true;
//        return 0;

//    case MD_BLOCK_THEAD:
//        context->table.inHeader = true;
//        return 0;

//    case MD_BLOCK_TBODY:
//        context->table.inHeader = false;
//        return 0;

//    case MD_BLOCK_TR:
//        context->table.currentRow = TableRow();
//        context->table.currentRow.isHeader = context->table.inHeader;
//        return 0;

//    case MD_BLOCK_TH:
//    case MD_BLOCK_TD:
//        context->table.inCell = true;
//        context->table.currentCell = TableCell();
//        return 0;
//    }

//    return 0;
//}

//int leaveBlock(MD_BLOCKTYPE type, void *detail, void *userdata)
//{
//    Q_UNUSED(detail)
//    ParseContext *context = static_cast<ParseContext *>(userdata);

//    switch (type) {
//    case MD_BLOCK_DOC:
//    case MD_BLOCK_FOOTNOTE_DEF_SECTION:
//    case MD_BLOCK_BLANK:
//    case MD_BLOCK_HR:
//        return 0;

//    case MD_BLOCK_QUOTE:
//        context->finalizeActiveChunk();
//        if (context->quoteDepth > 0) {
//            --context->quoteDepth;
//        }
//        return 0;

//    case MD_BLOCK_ADMONITION:
//        context->finalizeActiveChunk();
//        if (!context->admonitionStack.isEmpty()) {
//            context->admonitionStack.removeLast();
//        }
//        return 0;

//    case MD_BLOCK_UL:
//    case MD_BLOCK_OL:
//        context->finalizeActiveChunk();
//        if (!context->listStack.isEmpty()) {
//            context->listStack.removeLast();
//        }
//        return 0;

//    case MD_BLOCK_LI:
//        context->finalizeActiveChunk();
//        if (!context->listItemStack.isEmpty()) {
//            context->listItemStack.removeLast();
//        }
//        return 0;

//    case MD_BLOCK_FOOTNOTE_DEF:
//        context->finalizeActiveChunk();
//        context->footnoteLabel.clear();
//        context->footnotePrefixPending = false;
//        return 0;

//    case MD_BLOCK_H:
//    case MD_BLOCK_CODE:
//    case MD_BLOCK_HTML:
//    case MD_BLOCK_P:
//        context->finalizeActiveChunk();
//        return 0;

//    case MD_BLOCK_TABLE:
//        context->finalizeTable();
//        return 0;

//    case MD_BLOCK_THEAD:
//    case MD_BLOCK_TBODY:
//        context->table.inHeader = false;
//        return 0;

//    case MD_BLOCK_TR:
//        context->table.rows.append(context->table.currentRow);
//        context->table.currentRow = TableRow();
//        return 0;

//    case MD_BLOCK_TH:
//    case MD_BLOCK_TD:
//        context->table.currentRow.cells.append(context->table.currentCell);
//        context->table.currentCell = TableCell();
//        context->table.inCell = false;
//        return 0;
//    }

//    return 0;
//}

//int enterSpan(MD_SPANTYPE type, void *detail, void *userdata)
//{
//    ParseContext *context = static_cast<ParseContext *>(userdata);
//    switch (type) {
//    case MD_SPAN_EM:
//        context->appendRich(QStringLiteral("<i>"));
//        return 0;
//    case MD_SPAN_STRONG:
//        context->appendRich(QStringLiteral("<b>"));
//        return 0;
//    case MD_SPAN_U:
//    case MD_SPAN_INS:
//        context->appendRich(QStringLiteral("<u>"));
//        return 0;
//    case MD_SPAN_DEL:
//        context->appendRich(QStringLiteral("<s>"));
//        return 0;
//    case MD_SPAN_CODE:
//    case MD_SPAN_LATEXMATH:
//    case MD_SPAN_LATEXMATH_DISPLAY:
//        context->appendRich(QStringLiteral("<code>"));
//        return 0;
//    case MD_SPAN_SUPERSCRIPT:
//        context->appendRich(QStringLiteral("<sup>"));
//        return 0;
//    case MD_SPAN_SUBSCRIPT:
//        context->appendRich(QStringLiteral("<sub>"));
//        return 0;
//    case MD_SPAN_MARK:
//        context->appendRich(QStringLiteral("<b>"));
//        return 0;
//    case MD_SPAN_A: {
//        QString href;
//        if (detail) {
//            href = attributeToString(static_cast<const MD_SPAN_A_DETAIL *>(detail)->href);
//        }
//        context->appendRich(QStringLiteral("<a href=\"%1\">").arg(href.toHtmlEscaped()));
//        return 0;
//    }
//    case MD_SPAN_WIKILINK: {
//        QString target;
//        if (detail) {
//            target = attributeToString(static_cast<const MD_SPAN_WIKILINK_DETAIL *>(detail)->target);
//        }
//        const QString encodedTarget = QString::fromUtf8(QUrl::toPercentEncoding(target));
//        context->appendRich(QStringLiteral("<a href=\"wikilink:%1\">").arg(encodedTarget));
//        return 0;
//    }
//    case MD_SPAN_IMG:
//        context->ensureActiveChunkForInline();
//        context->imageStartOffsets.append(context->currentPlainLength());
//        return 0;
//    case MD_SPAN_FOOTNOTE_REF: {
//        QString label;
//        if (detail) {
//            const auto *fn = static_cast<const MD_SPAN_FOOTNOTE_REF_DETAIL *>(detail);
//            label = attributeToString(fn->label);
//            if (label.isEmpty()) {
//                label = QString::number(fn->id);
//            }
//        }
//        if (!label.isEmpty()) {
//            context->appendPlain(QStringLiteral("[^%1]").arg(label));
//            context->appendRich(QStringLiteral("<sup>[%1]</sup>").arg(label.toHtmlEscaped()));
//        }
//        return 0;
//    }
//    case MD_SPAN_SPOILER:
//        return 0;
//    }

//    return 0;
//}

//int leaveSpan(MD_SPANTYPE type, void *detail, void *userdata)
//{
//    ParseContext *context = static_cast<ParseContext *>(userdata);
//    switch (type) {
//    case MD_SPAN_EM:
//        context->appendRich(QStringLiteral("</i>"));
//        return 0;
//    case MD_SPAN_STRONG:
//        context->appendRich(QStringLiteral("</b>"));
//        return 0;
//    case MD_SPAN_U:
//    case MD_SPAN_INS:
//        context->appendRich(QStringLiteral("</u>"));
//        return 0;
//    case MD_SPAN_DEL:
//        context->appendRich(QStringLiteral("</s>"));
//        return 0;
//    case MD_SPAN_CODE:
//    case MD_SPAN_LATEXMATH:
//    case MD_SPAN_LATEXMATH_DISPLAY:
//        context->appendRich(QStringLiteral("</code>"));
//        return 0;
//    case MD_SPAN_SUPERSCRIPT:
//        context->appendRich(QStringLiteral("</sup>"));
//        return 0;
//    case MD_SPAN_SUBSCRIPT:
//        context->appendRich(QStringLiteral("</sub>"));
//        return 0;
//    case MD_SPAN_MARK:
//        context->appendRich(QStringLiteral("</b>"));
//        return 0;
//    case MD_SPAN_A:
//    case MD_SPAN_WIKILINK:
//        context->appendRich(QStringLiteral("</a>"));
//        return 0;
//    case MD_SPAN_IMG: {
//        int startOffset = context->currentPlainLength();
//        if (!context->imageStartOffsets.isEmpty()) {
//            startOffset = context->imageStartOffsets.takeLast();
//        }
//        if (context->currentPlainLength() == startOffset && detail) {
//            const QString src = attributeToString(static_cast<const MD_SPAN_IMG_DETAIL *>(detail)->src);
//            if (!src.isEmpty()) {
//                const QString placeholder = QStringLiteral("[%1]").arg(src);
//                context->appendPlain(placeholder);
//                context->appendRich(placeholder.toHtmlEscaped());
//            }
//        }
//        return 0;
//    }
//    case MD_SPAN_FOOTNOTE_REF:
//    case MD_SPAN_SPOILER:
//        return 0;
//    }

//    return 0;
//}

//int handleText(MD_TEXTTYPE type, const MD_CHAR *text, MD_SIZE size, void *userdata)
//{
//    ParseContext *context = static_cast<ParseContext *>(userdata);

//    switch (type) {
//    case MD_TEXT_NULLCHAR: {
//        const QString replacement(QChar(0xFFFD));
//        context->appendPlain(replacement);
//        context->appendRich(replacement);
//        return 0;
//    }
//    case MD_TEXT_BR:
//        context->appendPlain(QStringLiteral("\n"));
//        context->appendRich(QStringLiteral("<br/>"));
//        return 0;
//    case MD_TEXT_SOFTBR:
//        context->appendPlain(QStringLiteral("\n"));
//        context->appendRich(QStringLiteral(" "));
//        return 0;
//    case MD_TEXT_ENTITY: {
//        if (!text || size == 0) {
//            return 0;
//        }
//        const QString raw = QString::fromUtf8(text, static_cast<int>(size));
//        context->appendPlain(decodeEntity(raw));
//        context->appendRich(raw);
//        return 0;
//    }
//    case MD_TEXT_NORMAL:
//    case MD_TEXT_CODE:
//    case MD_TEXT_HTML:
//    case MD_TEXT_LATEXMATH: {
//        if (!text || size == 0) {
//            return 0;
//        }
//        const QString value = QString::fromUtf8(text, static_cast<int>(size));
//        context->appendPlain(value);
//        context->appendRich(value.toHtmlEscaped());
//        return 0;
//    }
//    }

//    return 0;
//}

//void debugLog(const char *msg, void *userdata)
//{
//    Q_UNUSED(userdata)
//    qCWarning(lcMarkdown) << "MD4C:" << msg;
//}

//MarkdownParseResult parseUtf8(const QByteArray &utf8)
//{
//    int offset = 0;
//    if (utf8.size() >= 3
//            && static_cast<unsigned char>(utf8[0]) == 0xEF
//            && static_cast<unsigned char>(utf8[1]) == 0xBB
//            && static_cast<unsigned char>(utf8[2]) == 0xBF) {
//        offset = 3;
//    }

//    ParseContext context;
//    MD_PARSER parser = {};
//    parser.abi_version = 0;
//    parser.flags = MD_DIALECT_GITHUB
//                 | MD_FLAG_WIKILINKS
//                 | MD_FLAG_HIGHLIGHT
//                 | MD_FLAG_LATEXMATHSPANS;
//    parser.enter_block = enterBlock;
//    parser.leave_block = leaveBlock;
//    parser.enter_span = enterSpan;
//    parser.leave_span = leaveSpan;
//    parser.text = handleText;
//    parser.debug_log = debugLog;
//    parser.syntax = nullptr;

//    const int rc = md_parse(utf8.constData() + offset,
//                            static_cast<MD_SIZE>(utf8.size() - offset),
//                            &parser,
//                            &context);
//    context.finalizeActiveChunk();
//    context.finalizeTable();

//    MarkdownParseResult result;
//    result.success = (rc == 0);
//    if (!result.success) {
//        result.error = QStringLiteral("Markdown parsing failed");
//        return result;
//    }
//    result.chunks = context.chunks;
//    return result;
//}

//MarkdownParseResult parseFileOnWorker(const QString &path)
//{
//    MarkdownParseResult result;
//    QFile file(path);
//    if (!file.open(QIODevice::ReadOnly)) {
//        result.error = file.errorString();
//        return result;
//    }

//    const QByteArray contents = file.readAll();
//    if (file.error() != QFile::NoError) {
//        result.error = file.errorString();
//        return result;
//    }

//    return parseUtf8(contents);
//}

//} // namespace

//MarkdownParser::MarkdownParser(QObject *parent)
//    : QObject(parent),
//      m_parsing(false),
//      m_requestId(0)
//{
//}

//MarkdownParser::~MarkdownParser() = default;

//QVariantList MarkdownParser::chunks() const
//{
//    return m_chunks;
//}

//int MarkdownParser::chunkCount() const
//{
//    return m_chunks.size();
//}

//bool MarkdownParser::parsing() const
//{
//    return m_parsing;
//}

//void MarkdownParser::setParsing(bool parsing)
//{
//    if (m_parsing == parsing) {
//        return;
//    }
//    m_parsing = parsing;
//    emit parsingChanged();
//}

//bool MarkdownParser::parse(const QString &markdown)
//{
//    ++m_requestId;
//    setParsing(false);

//    const MarkdownParseResult result = parseUtf8(markdown.toUtf8());
//    if (!result.success) {
//        emit parseReady(false, result.error);
//        return false;
//    }

//    m_chunks = result.chunks;
//    emit chunksChanged();
//    emit parseReady(true, QString());
//    return true;
//}

//bool MarkdownParser::parseFile(const QString &path)
//{
//    if (path.isEmpty()) {
//        emit parseReady(false, QStringLiteral("File path is empty"));
//        return false;
//    }

//    const int requestId = ++m_requestId;
//    setParsing(true);
//    m_chunks.clear();
//    emit chunksChanged();

//    auto *watcher = new QFutureWatcher<MarkdownParseResult>(this);
//    connect(watcher, &QFutureWatcher<MarkdownParseResult>::finished, this,
//            [this, watcher, requestId]() {
//        const MarkdownParseResult result = watcher->result();
//        watcher->deleteLater();
//        if (requestId != m_requestId) {
//            return;
//        }
//        setParsing(false);
//        if (result.success) {
//            m_chunks = result.chunks;
//            emit chunksChanged();
//        }
//        emit parseReady(result.success, result.error);
//    });
//    watcher->setFuture(QtConcurrent::run([path]() {
//        return parseFileOnWorker(path);
//    }));
//    return true;
//}

//QVariantMap MarkdownParser::chunkAt(int index) const
//{
//    if (index < 0 || index >= m_chunks.size()) {
//        return QVariantMap();
//    }
//    return m_chunks.at(index).toMap();
//}

