.pragma library

function titleFromFilename(filename) {
    const name = filename.substring(filename.lastIndexOf("/") + 1)
    return name.replace(/\.[^.]+$/, "")
}

function twoDigits(value) {
    return ("0" + value).slice(-2)
}

function formatDateTime(date, format) {
    const month = date.getMonth() + 1
    const hour = date.getHours()
    const hour12 = hour % 12 || 12
    const values = {
        YYYY: ("000" + date.getFullYear()).slice(-4), YY: twoDigits(date.getFullYear() % 100),
        MM: twoDigits(month), M: month,
        DD: twoDigits(date.getDate()), D: date.getDate(),
        HH: twoDigits(hour), H: hour,
        hh: twoDigits(hour12), h: hour12,
        mm: twoDigits(date.getMinutes()), m: date.getMinutes(),
        ss: twoDigits(date.getSeconds()), s: date.getSeconds(),
        A: hour < 12 ? "AM" : "PM", a: hour < 12 ? "am" : "pm"
    }

    // Validate complete runs of letters so an unsupported token is never partially expanded.
    const parts = format.match(/\[[^\[\]]*\]|([A-Za-z])\1*|[^A-Za-z\[\]]+|[\[\]]/g)
    if (!parts || parts.some(function(part) {
        return part === "[" || part === "]"
                || (/^[A-Za-z]/.test(part) && !Object.prototype.hasOwnProperty.call(values, part))
    })) {
        return null
    }
    return parts.map(function(part) {
        if (part.charAt(0) === "[") return part.slice(1, -1)
        if (Object.prototype.hasOwnProperty.call(values, part)) return values[part]
        return part
    }).join("")
}

function expand(text, title, timestamp) {
    return text.replace(/\{\{\s*(title|date|time)(?::([^{}\r\n]*))?\s*\}\}/g,
        function(variable, name, format) {
            if (name === "title")
                return title === null || format !== undefined ? variable : title
            const defaultFormat = name === "date" ? "YYYY-MM-DD" : "HH:mm"
            const pattern = format === undefined ? defaultFormat : format.trim()
            const result = formatDateTime(timestamp, pattern)
            return result === null ? variable : result
        })
}

function initialTitle(templatePath, timestamp) {
    const title = expand(titleFromFilename(templatePath), null, timestamp).trim()
    return !title || /^[.]|[/\\\x00-\x1f\x7f]/.test(title) ? "" : title
}

function matchingPaths(paths, query) {
    const search = query.trim().toLowerCase()
    return Array.prototype.filter.call(paths, function(path) {
        return path.toLowerCase().indexOf(search) >= 0
    })
}
