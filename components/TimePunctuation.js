.pragma library

// Presentation only: never feed markup back into the value, input, or label.
var punctuation = /[!-\/:-@\[-\x60{-~\u00d7\u00f7\u2010-\u2014\u2018-\u201f\u2022\u2026\u2212]+/g;
var tokens = /(<(?:!--[\s\S]*?--|\/?[A-Za-z][^>]*?)>|&(?:#[0-9]+|#x[0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);)/g;
var white = '<font color="#ffffff">';

function escapePart(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function plain(value) {
    return String(value ?? "").replace(punctuation, function(run) {
        return white + escapePart(run) + "</font>";
    });
}

function styled(value) {
    var parts = String(value ?? "").split(tokens);
    return parts.map(function(part, index) {
        if (index % 2 === 0)
            return plain(part);
        // Preserve trusted tags and spaces. Escaped punctuation is still ink.
        if (/^&(amp|lt|gt|quot|apos|minus|ndash|mdash|hellip);$/.test(part))
            return white + part + "</font>";
        if (part.slice(0, 2) === "&#") {
            var code = part.charAt(2).toLowerCase() === "x"
                ? parseInt(part.slice(3, -1), 16) : parseInt(part.slice(2, -1), 10);
            if (code >= 0 && code <= 0x10ffff
                && plain(String.fromCodePoint(code)) !== String.fromCodePoint(code))
                return white + part + "</font>";
        }
        return part;
    }).join("");
}
