.pragma library

function isEscaped(text, offset) {
    var slashes = 0;
    for (var i = offset - 1; i >= 0 && text.charAt(i) === "\\"; i--)
        slashes++;
    return slashes % 2 === 1;
}

function findInlineToken(line, start) {
    // shortcut: spans cannot nest or cross lines, upgrade for nested GFM parsing.
    var delimiters = [
        { marker: "**", format: "bold" },
        { marker: "~~", format: "strike" },
        { marker: "`", format: "code" },
        { marker: "*", format: "italic" },
        { marker: "_", format: "italic" }
    ];

    for (var i = 0; i < delimiters.length; i++) {
        var marker = delimiters[i].marker;
        if (line.substr(start, marker.length) !== marker || isEscaped(line, start))
            continue;
        if ((marker === "*" || marker === "_")
                && line.charAt(start + 1) === marker)
            continue;

        var close = line.indexOf(marker, start + marker.length);
        while (close >= 0) {
            if (close > start + marker.length
                    && !isEscaped(line, close)
                    && !/\s/.test(line.charAt(start + marker.length))
                    && !/\s/.test(line.charAt(close - 1))) {
                return {
                    open: start,
                    close: close,
                    marker: marker,
                    format: delimiters[i].format
                };
            }
            close = line.indexOf(marker, close + marker.length);
        }
    }
    return null;
}

function appendCharacter(model, character, sourceStart, sourceEnd) {
    var offset = model.visible.length;
    model.insertions[offset] = sourceStart;
    model.starts[offset] = sourceStart;
    model.visible += character;
    model.ends[offset] = sourceEnd;
    model.insertions[offset + 1] = sourceEnd;
}

function appendLine(model, line, sourceStart, headingMatch) {
    var lineSourceStart = sourceStart + (headingMatch ? headingMatch[0].length : 0);
    var visibleStart = model.visible.length;
    model.insertions[visibleStart] = lineSourceStart;
    if (headingMatch) {
        model.headingRanges.push({
            visibleStart: visibleStart,
            visibleEnd: visibleStart,
            level: headingMatch[0].match(/^#+/)[0].length
        });
    }

    for (var i = headingMatch ? headingMatch[0].length : 0; i < line.length;) {
        var token = findInlineToken(line, i);
        if (!token) {
            appendCharacter(model, line.charAt(i), sourceStart + i, sourceStart + i + 1);
            i++;
            continue;
        }

        var contentStart = token.open + token.marker.length;
        var contentEnd = token.close;
        var visibleFormatStart = model.visible.length;
        for (var j = contentStart; j < contentEnd; j++)
            appendCharacter(model, line.charAt(j), sourceStart + j, sourceStart + j + 1);
        model.insertions[visibleFormatStart] = sourceStart + token.open;
        model.formatRanges.push({
            visibleStart: visibleFormatStart,
            visibleEnd: model.visible.length,
            format: token.format
        });
        model.insertions[model.visible.length] = sourceStart + contentEnd;
        i = contentEnd + token.marker.length;
    }

    if (headingMatch)
        model.headingRanges[model.headingRanges.length - 1].visibleEnd = model.visible.length;

    var visibleLine = model.visible.substring(visibleStart);
    var unsupportedPattern = /\[\[[^\]]+\]\]/g;
    var match;
    while ((match = unsupportedPattern.exec(visibleLine)) !== null) {
        model.unsupportedRanges.push({
            visibleStart: visibleStart + match.index,
            visibleEnd: visibleStart + match.index + match[0].length
        });
    }
}

function build(sourceText) {
    var source = typeof sourceText === "string" ? sourceText : "";
    var model = {
        source: source,
        visible: "",
        starts: [],
        ends: [],
        insertions: [0],
        unsupportedRanges: [],
        headingRanges: [],
        formatRanges: []
    };
    var sourceOffset = 0;

    while (sourceOffset < source.length) {
        var crlfOffset = source.indexOf("\r\n", sourceOffset);
        var lfOffset = source.indexOf("\n", sourceOffset);
        var lineEnd;
        var breakLength;

        if (crlfOffset >= 0 && (lfOffset < 0 || crlfOffset <= lfOffset)) {
            lineEnd = crlfOffset;
            breakLength = 2;
        } else if (lfOffset >= 0) {
            lineEnd = lfOffset;
            breakLength = 1;
        } else {
            lineEnd = source.length;
            breakLength = 0;
        }

        var line = source.substring(sourceOffset, lineEnd);
        var headingMatch = /^#{1,6}[ \t]+/.exec(line);
        appendLine(model, line, sourceOffset, headingMatch);

        if (breakLength) {
            appendCharacter(model, "\n", lineEnd, lineEnd + breakLength);
            sourceOffset = lineEnd + breakLength;
        } else {
            sourceOffset = lineEnd;
        }
    }

    if (!source.length)
        model.insertions = [0];
    return model;
}

function visibleToSource(model, visibleOffset, affinity) {
    var offset = Math.max(0, Math.min(visibleOffset, model.visible.length));
    if (affinity === "end" && offset > 0)
        return model.ends[offset - 1];
    if (affinity === "start" && offset < model.visible.length)
        return model.starts[offset];
    return model.insertions[offset] === undefined
         ? model.source.length : model.insertions[offset];
}

function sourceToVisible(model, sourceOffset) {
    var offset = Math.max(0, Math.min(sourceOffset, model.source.length));
    for (var i = 0; i <= model.visible.length; i++) {
        if (model.insertions[i] !== undefined && offset <= model.insertions[i])
            return i;
        if (i < model.visible.length && offset < model.ends[i])
            return i;
    }
    return model.visible.length;
}

function lineRangeAt(text, offset) {
    var position = Math.max(0, Math.min(offset, text.length));
    var start = text.lastIndexOf("\n", position - 1) + 1;
    var end = text.indexOf("\n", position);
    if (end < 0)
        end = text.length;
    return { start: start, end: end };
}

function replaceLineRanges(existingRanges, lineRanges, oldStart, oldEnd, delta) {
    var ranges = [];
    for (var i = 0; i < existingRanges.length; i++) {
        var range = existingRanges[i];
        if (range.visibleStart < oldStart && range.visibleEnd <= oldStart) {
            ranges.push(range);
        } else if (range.visibleStart > oldEnd) {
            var shifted = {
                visibleStart: range.visibleStart + delta,
                visibleEnd: range.visibleEnd + delta
            };
            if (range.format !== undefined)
                shifted.format = range.format;
            if (range.level !== undefined)
                shifted.level = range.level;
            ranges.push(shifted);
        }
    }

    for (var lineIndex = 0; lineIndex < lineRanges.length; lineIndex++) {
        var lineRange = lineRanges[lineIndex];
        var updated = {
            visibleStart: oldStart + lineRange.visibleStart,
            visibleEnd: oldStart + lineRange.visibleEnd
        };
        if (lineRange.format !== undefined)
            updated.format = lineRange.format;
        if (lineRange.level !== undefined)
            updated.level = lineRange.level;
        ranges.push(updated);
    }
    ranges.sort(function(left, right) {
        return left.visibleStart - right.visibleStart;
    });
    return ranges;
}

function refreshLines(model, rangeStart, rangeEnd) {
    var firstLine = lineRangeAt(model.visible, rangeStart);
    var lastLine = lineRangeAt(model.visible, rangeEnd);
    var oldStart = firstLine.start;
    var oldEnd = lastLine.end;
    var sourceStartOffset = visibleToSource(model, oldStart);
    var sourceEndOffset = visibleToSource(model, oldEnd);
    var sourceStart = model.source.lastIndexOf("\n", sourceStartOffset - 1) + 1;
    var sourceEnd = model.source.indexOf("\n", sourceEndOffset);
    if (sourceEnd < 0)
        sourceEnd = model.source.length;
    if (sourceEnd > sourceStart && model.source.charAt(sourceEnd - 1) === "\r")
        sourceEnd--;

    var rangeModel = build(model.source.substring(sourceStart, sourceEnd));
    var visibleDelta = rangeModel.visible.length - (oldEnd - oldStart);
    var visible = model.visible.substring(0, oldStart) + rangeModel.visible
                + model.visible.substring(oldEnd);
    var starts = model.starts.slice(0, oldStart);
    var ends = model.ends.slice(0, oldStart);
    var insertions = model.insertions.slice(0, oldStart);

    for (var i = 0; i < rangeModel.visible.length; i++) {
        starts.push(sourceStart + rangeModel.starts[i]);
        ends.push(sourceStart + rangeModel.ends[i]);
    }
    for (var boundary = 0; boundary <= rangeModel.visible.length; boundary++)
        insertions[oldStart + boundary] = sourceStart + rangeModel.insertions[boundary];

    for (var suffix = oldEnd; suffix < model.visible.length; suffix++) {
        var newOffset = suffix + visibleDelta;
        starts[newOffset] = model.starts[suffix];
        ends[newOffset] = model.ends[suffix];
    }
    for (var suffixBoundary = oldEnd + 1;
         suffixBoundary <= model.visible.length; suffixBoundary++) {
        insertions[suffixBoundary + visibleDelta] = model.insertions[suffixBoundary];
    }

    return {
        oldStart: oldStart,
        oldEnd: oldEnd,
        newEnd: oldEnd + visibleDelta,
        model: {
            source: model.source,
            visible: visible,
            starts: starts,
            ends: ends,
            insertions: insertions,
            unsupportedRanges: replaceLineRanges(
                model.unsupportedRanges, rangeModel.unsupportedRanges,
                oldStart, oldEnd, visibleDelta),
            headingRanges: replaceLineRanges(
                model.headingRanges, rangeModel.headingRanges,
                oldStart, oldEnd, visibleDelta),
            formatRanges: replaceLineRanges(
                model.formatRanges, rangeModel.formatRanges,
                oldStart, oldEnd, visibleDelta)
        }
    };
}

function replaceEditorRange(editor, oldModel, update) {
    var hasSelection = editor.selectionStart !== editor.selectionEnd;
    var cursorSource = visibleToSource(oldModel, editor.cursorPosition);
    var selectionStartSource = hasSelection
                             ? visibleToSource(oldModel, editor.selectionStart, "start")
                             : cursorSource;
    var selectionEndSource = hasSelection
                           ? visibleToSource(oldModel, editor.selectionEnd, "end")
                           : cursorSource;
    var rangeHtml = renderHtmlRange(update.model, update.oldStart, update.newEnd);

    editor.remove(update.oldStart, update.oldEnd);
    editor.insert(update.oldStart, rangeHtml);

    var cursorPosition = sourceToVisible(update.model, cursorSource);
    var selectionStart = sourceToVisible(update.model, selectionStartSource);
    var selectionEnd = sourceToVisible(update.model, selectionEndSource);
    if (hasSelection)
        editor.select(selectionStart, selectionEnd);
    else
        editor.cursorPosition = cursorPosition;
}

function isPendingEditorUpdate(sourceText, pendingEditorSource) {
    return pendingEditorSource !== null
        && sourceText === pendingEditorSource;
}

function setEditorText(editor, richText) {
    var cursorPosition = editor.cursorPosition;
    var selectionStart = editor.selectionStart;
    var selectionEnd = editor.selectionEnd;
    editor.text = richText;

    if (selectionStart !== selectionEnd) {
        editor.select(Math.min(selectionStart, editor.length),
                      Math.min(selectionEnd, editor.length));
    } else {
        editor.cursorPosition = Math.min(cursorPosition, editor.length);
    }
}

function diffRange(oldText, newText) {
    var start = 0;
    var oldLength = oldText.length;
    var newLength = newText.length;

    while (start < oldLength && start < newLength
            && oldText.charAt(start) === newText.charAt(start)) {
        start++;
    }

    var oldEnd = oldLength;
    var newEnd = newLength;
    while (oldEnd > start && newEnd > start
            && oldText.charAt(oldEnd - 1) === newText.charAt(newEnd - 1)) {
        oldEnd--;
        newEnd--;
    }

    return {
        oldStart: start,
        oldEnd: oldEnd,
        newText: newText.substring(start, newEnd)
    };
}

function updateRanges(ranges, diff) {
    var updated = [];
    var visibleDelta = diff.newText.length - (diff.oldEnd - diff.oldStart);

    for (var i = 0; i < ranges.length; i++) {
        var range = ranges[i];
        var next = {
            visibleStart: range.visibleStart,
            visibleEnd: range.visibleEnd
        };
        if (range.format !== undefined)
            next.format = range.format;
        if (range.level !== undefined)
            next.level = range.level;

        if (range.visibleEnd <= diff.oldStart) {
            updated.push(next);
        } else if (range.visibleStart >= diff.oldEnd) {
            next.visibleStart += visibleDelta;
            next.visibleEnd += visibleDelta;
            updated.push(next);
        } else {
            next.visibleStart = Math.min(range.visibleStart, diff.oldStart);
            next.visibleEnd = Math.max(next.visibleStart,
                                       range.visibleEnd + visibleDelta);
            if (next.visibleEnd > next.visibleStart)
                updated.push(next);
        }
    }
    return updated;
}

function applyVisibleChange(model, newVisibleText) {
    var newVisible = newVisibleText.replace(/\r\n/g, "\n")
                                  .replace(/\r/g, "\n");
    var diff = diffRange(model.visible, newVisible);
    var sourceStart = diff.oldStart < diff.oldEnd
                    ? visibleToSource(model, diff.oldStart, "start")
                    : visibleToSource(model, diff.oldStart);
    var sourceEnd = diff.oldStart < diff.oldEnd
                  ? visibleToSource(model, diff.oldEnd, "end")
                  : sourceStart;
    var insertedSource = diff.newText.replace(/\n/g, "\r\n");
    var updatedSource = model.source.substring(0, sourceStart)
                      + insertedSource
                      + model.source.substring(sourceEnd);
    var sourceDelta = insertedSource.length - (sourceEnd - sourceStart);
    var visibleDelta = diff.newText.length - (diff.oldEnd - diff.oldStart);
    var starts = [];
    var ends = [];
    var insertions = [];
    var prefix;

    for (prefix = 0; prefix < diff.oldStart; prefix++) {
        starts[prefix] = model.starts[prefix];
        ends[prefix] = model.ends[prefix];
    }
    for (prefix = 0; prefix <= diff.oldStart; prefix++)
        insertions[prefix] = model.insertions[prefix];

    var sourceOffset = sourceStart;
    for (var inserted = 0; inserted < diff.newText.length; inserted++) {
        var visibleOffset = diff.oldStart + inserted;
        var character = diff.newText.charAt(inserted);
        var sourceLength = character === "\n" ? 2 : 1;
        starts[visibleOffset] = sourceOffset;
        ends[visibleOffset] = sourceOffset + sourceLength;
        insertions[visibleOffset] = sourceOffset;
        sourceOffset += sourceLength;
    }

    var insertedEnd = diff.oldStart + diff.newText.length;
    if (diff.oldEnd < model.visible.length)
        insertions[insertedEnd] = model.insertions[diff.oldEnd] + sourceDelta;
    else
        insertions[insertedEnd] = sourceStart + insertedSource.length;

    for (var suffix = insertedEnd; suffix < newVisible.length; suffix++) {
        var oldOffset = suffix - visibleDelta;
        starts[suffix] = model.starts[oldOffset] + sourceDelta;
        ends[suffix] = model.ends[oldOffset] + sourceDelta;
        if (suffix > insertedEnd)
            insertions[suffix] = model.insertions[oldOffset] + sourceDelta;
    }

    return {
        source: updatedSource,
        diff: diff,
        model: {
            source: updatedSource,
            visible: newVisible,
            starts: starts,
            ends: ends,
            insertions: insertions,
            unsupportedRanges: updateRanges(model.unsupportedRanges, diff),
            headingRanges: updateRanges(model.headingRanges, diff),
            formatRanges: updateRanges(model.formatRanges, diff)
        }
    };
}

function applyVisibleEdit(model, oldVisible, newVisible) {
    return applyVisibleChange(model, newVisible).source;
}

function escapeHtml(value) {
    return value.replace(/&/g, "&amp;")
                .replace(/</g, "&lt;")
                .replace(/>/g, "&gt;")
                .replace(/"/g, "&quot;");
}

function formatAt(model, offset, formatRanges, unsupportedRanges) {
    var format = "";
    var unsupported = false;
    var formats = formatRanges || model.formatRanges;
    var unsupportedItems = unsupportedRanges || model.unsupportedRanges;
    for (var i = 0; i < formats.length; i++) {
        var range = formats[i];
        if (offset >= range.visibleStart && offset < range.visibleEnd)
            format += range.format + " ";
    }
    for (var u = 0; u < unsupportedItems.length; u++) {
        var unsupportedRange = unsupportedItems[u];
        if (offset >= unsupportedRange.visibleStart
                && offset < unsupportedRange.visibleEnd) {
            unsupported = true;
            break;
        }
    }
    return format + (unsupported ? "unsupported" : "");
}

function wrapFormat(value, format) {
    if (format.indexOf("bold") >= 0)
        value = "<b>" + value + "</b>";
    if (format.indexOf("italic") >= 0)
        value = "<i>" + value + "</i>";
    if (format.indexOf("strike") >= 0)
        value = "<s>" + value + "</s>";
    if (format.indexOf("code") >= 0)
        value = "<tt>" + value + "</tt>";
    if (format.indexOf("unsupported") >= 0)
        value = "<u>" + value + "</u>";
    return value;
}

function renderHtmlLine(model, lineStart) {
    var lineEnd = model.visible.indexOf("\n", lineStart);
    if (lineEnd < 0)
        lineEnd = model.visible.length;

    var lineFormatRanges = [];
    var lineUnsupportedRanges = [];
    for (var i = 0; i < model.formatRanges.length; i++) {
        var formatRange = model.formatRanges[i];
        if (formatRange.visibleStart < lineEnd && formatRange.visibleEnd > lineStart)
            lineFormatRanges.push(formatRange);
    }
    for (var unsupportedIndex = 0;
         unsupportedIndex < model.unsupportedRanges.length; unsupportedIndex++) {
        var unsupportedRange = model.unsupportedRanges[unsupportedIndex];
        if (unsupportedRange.visibleStart < lineEnd
                && unsupportedRange.visibleEnd > lineStart) {
            lineUnsupportedRanges.push(unsupportedRange);
        }
    }

    var lineHtml = "";
    var runStart = lineStart;
    while (runStart < lineEnd) {
        var format = formatAt(model, runStart, lineFormatRanges,
                              lineUnsupportedRanges);
        var runEnd = runStart + 1;
        while (runEnd < lineEnd
                && formatAt(model, runEnd, lineFormatRanges,
                            lineUnsupportedRanges) === format) {
            runEnd++;
        }
        lineHtml += wrapFormat(escapeHtml(model.visible.substring(runStart, runEnd)),
                               format);
        runStart = runEnd;
    }

    for (var headingIndex = 0; headingIndex < model.headingRanges.length;
         headingIndex++) {
        var heading = model.headingRanges[headingIndex];
        if (heading.visibleStart === lineStart) {
            lineHtml = "<b><font size=\"+" + (7 - heading.level) + "\">"
                     + lineHtml + "</font></b>";
            break;
        }
    }
    return lineHtml;
}

function renderHtmlRange(model, start, end) {
    var htmlLines = [];
    var lineStart = start;

    while (true) {
        htmlLines.push(renderHtmlLine(model, lineStart));
        var lineEnd = model.visible.indexOf("\n", lineStart);
        if (lineEnd < 0 || lineEnd >= end)
            break;
        lineStart = lineEnd + 1;
    }

    return htmlLines.join("<br>");
}

function renderHtml(model) {
    return renderHtmlRange(model, 0, model.visible.length);
}
