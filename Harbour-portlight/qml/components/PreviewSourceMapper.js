.pragma library

function build(sourceText) {
    var source = typeof sourceText === "string" ? sourceText : "";
    var visible = "";
    var boundaries = [];
    var unsupportedRanges = [];
    var headingRanges = [];
    var sourceOffset = 0;
    var visibleOffset = 0;

    boundaries.push(sourceOffset);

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
        var visibleSourceOffset = sourceOffset + (headingMatch ? headingMatch[0].length : 0);
        var lineText = source.substring(visibleSourceOffset, lineEnd);
        var lineVisibleStart = visibleOffset;

        if (headingMatch) {
            boundaries[visibleOffset] = visibleSourceOffset;
            headingRanges.push({
                visibleStart: lineVisibleStart,
                visibleEnd: lineVisibleStart + lineText.length,
                level: headingMatch[0].match(/^#+/)[0].length
            });
        }

        for (var i = 0; i < lineText.length; i++) {
            visible += lineText.charAt(i);
            visibleOffset++;
            boundaries[visibleOffset] = visibleSourceOffset + i + 1;
        }

        var patterns = [
            /\*\*[^*]+\*\*/g,
            /\[\[[^\]]+\]\]/g
        ];
        for (var p = 0; p < patterns.length; p++) {
            var pattern = patterns[p];
            var match;
            while ((match = pattern.exec(lineText)) !== null) {
                unsupportedRanges.push({
                    visibleStart: lineVisibleStart + match.index,
                    visibleEnd: lineVisibleStart + match.index + match[0].length
                });
            }
        }

        if (breakLength > 0) {
            visible += "\n";
            visibleOffset++;
            sourceOffset = lineEnd + breakLength;
            boundaries[visibleOffset] = sourceOffset;
        } else {
            sourceOffset = lineEnd;
        }
    }

    if (!source.length) {
        visible = "";
        boundaries = [0];
    }

    return {
        source: source,
        visible: visible,
        boundaries: boundaries,
        unsupportedRanges: unsupportedRanges,
        headingRanges: headingRanges
    };
}

function visibleToSource(model, visibleOffset) {
    var offset = Math.max(0, Math.min(visibleOffset, model.visible.length));
    if (offset >= model.boundaries.length)
        return model.source.length;
    return model.boundaries[offset];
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

function applyVisibleChange(model, newVisibleText) {
    var newVisible = newVisibleText.replace(/\r\n/g, "\n")
                                  .replace(/\r/g, "\n");
    var diff = diffRange(model.visible, newVisible);
    var sourceStart = visibleToSource(model, diff.oldStart);
    var sourceEnd = visibleToSource(model, diff.oldEnd);
    var insertedSource = diff.newText.replace(/\n/g, "\r\n");
    var updatedSource = model.source.substring(0, sourceStart)
                      + insertedSource
                      + model.source.substring(sourceEnd);
    var boundaries = [];

    for (var prefix = 0; prefix <= diff.oldStart; prefix++)
        boundaries[prefix] = model.boundaries[prefix];

    var sourceOffset = sourceStart;
    for (var inserted = 0; inserted < diff.newText.length; inserted++) {
        sourceOffset += diff.newText.charAt(inserted) === "\n" ? 2 : 1;
        boundaries[diff.oldStart + inserted + 1] = sourceOffset;
    }

    var sourceDelta = insertedSource.length - (sourceEnd - sourceStart);
    var visibleDelta = diff.newText.length - (diff.oldEnd - diff.oldStart);
    for (var suffix = diff.oldStart + diff.newText.length;
         suffix <= newVisible.length; suffix++) {
        var oldOffset = suffix - visibleDelta;
        boundaries[suffix] = model.boundaries[oldOffset] + sourceDelta;
    }

    return {
        source: updatedSource,
        model: {
            source: updatedSource,
            visible: newVisible,
            boundaries: boundaries,
            unsupportedRanges: [],
            headingRanges: []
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

function renderHtml(model) {
    var ranges = model.unsupportedRanges.slice();
    var headings = model.headingRanges.slice();
    ranges.sort(function(a, b) { return a.visibleStart - b.visibleStart; });
    var htmlLines = [];
    var visibleStart = 0;
    var remaining = model.visible.split("\n");

    for (var lineIndex = 0; lineIndex < remaining.length; lineIndex++) {
        var line = remaining[lineIndex];
        var lineEnd = visibleStart + line.length;
        var lineHtml = "";
        var cursor = visibleStart;

        for (var i = 0; i < ranges.length; i++) {
            var range = ranges[i];
            if (range.visibleEnd <= visibleStart || range.visibleStart >= lineEnd)
                continue;
            var start = Math.max(range.visibleStart, visibleStart);
            var end = Math.min(range.visibleEnd, lineEnd);
            if (start > cursor)
                lineHtml += escapeHtml(model.visible.substring(cursor, start));
            lineHtml += "<u>"
                     + escapeHtml(model.visible.substring(start, end))
                     + "</u>";
            cursor = end;
        }
        if (cursor < lineEnd)
            lineHtml += escapeHtml(model.visible.substring(cursor, lineEnd));

        var heading = null;
        for (var h = 0; h < headings.length; h++) {
            if (headings[h].visibleStart === visibleStart
                    && headings[h].visibleEnd <= lineEnd) {
                heading = headings[h];
                break;
            }
        }
        if (heading)
            lineHtml = "<b><font size=\"+" + (7 - heading.level) + "\">"
                     + lineHtml + "</font></b>";
        htmlLines.push(lineHtml);
        visibleStart = lineEnd + 1;
    }

    return htmlLines.join("<br>");
}
