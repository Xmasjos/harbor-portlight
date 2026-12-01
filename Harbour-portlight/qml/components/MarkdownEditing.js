function apply(source, start, end, action) {
    var from = Math.min(start, end)
    var to = Math.max(start, end)
    var selected = source.substring(from, to)
    var open = ""
    var close = ""

    if (action === "bold") { open = "**"; close = "**" }
    else if (action === "italic") { open = "*"; close = "*" }
    else if (action === "strikethrough") { open = "~~"; close = "~~" }
    else if (action === "underline") { open = "<u>"; close = "</u>" }
    else if (action === "code") { open = "`"; close = "`" }
    else if (action === "link") { open = "["; close = "](url)" }
    else {
        var lineStart = source.lastIndexOf("\n", Math.max(0, from - 1)) + 1
        var lineEnd = source.indexOf("\n", to)
        if (lineEnd < 0) lineEnd = source.length
        var lines = source.substring(lineStart, lineEnd).split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i]
            if (action === "task") lines[i] = line.replace(/^\s*(?:[-+*]|\d+[.)])\s+(?:\[[ xX]\]\s*)?/, "")
                    .replace(/^/, "- [ ] ")
            else if (action === "bullet") lines[i] = line.replace(/^\s*(?:[-+*]|\d+[.)])\s+/, "").replace(/^/, "- ")
            else if (action === "numbered") lines[i] = line.replace(/^\s*(?:[-+*]|\d+[.)])\s+/, "").replace(/^/, (i + 1) + ". ")
            else if (action === "quote") lines[i] = line.replace(/^\s*> ?/, "").replace(/^/, "> ")
            else if (action === "heading") lines[i] = line.replace(/^\s*#+\s*/, "").replace(/^/, "## ")
        }
        var replacement = action === "codeblock"
                ? "```\n" + lines.join("\n") + "\n```" : lines.join("\n")
        return { text: source.substring(0, lineStart) + replacement + source.substring(lineEnd),
                 start: lineStart, end: lineStart + replacement.length }
    }

    var body = selected || (action === "link" ? "text" : "")
    var replacement = open + body + close
    var result = source.substring(0, from) + replacement + source.substring(to)
    var selectionStart = from + open.length
    var selectionEnd = selectionStart + body.length
    if (!selected && action !== "link") selectionEnd = selectionStart
    return { text: result, start: selectionStart, end: selectionEnd }
}
