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


function hasColorRuns(value) {
    var colors = String(value).match(/<font\b[^>]*\bcolor\s*=\s*["']?#[0-9a-f]{6}(?=["'\s>])/gi) || [];
    return colors.some(function(color) { return !/#ffffff$/i.test(color); });
}

// Build a separate ink mask for the glow. Keep the visible glyphs untouched,
// including white punctuation, and preserve all non-color tag structure.
function glowInk(value, base, palette, punctuationHalo) {
    var solid = String(base).toLowerCase();
    var stack = [solid];
    var parts = [];
    var cuts = new RegExp("(" + punctuation.source + "|\\s+)", "g");
    var punctOnly = new RegExp("^(?:" + punctuation.source + ")$");

    function hue(input) {
        var color = String(input).toLowerCase();
        return palette[color] || color;
    }
    function glyph(text, isPunctuation) {
        if (text) parts.push({text: text, kind: isPunctuation ? "punctuation" : "ink",
                             tone: hue(stack[stack.length - 1])});
    }
    function entityPunctuation(text) {
        if (/^&(amp|lt|gt|quot|apos|minus|ndash|mdash|hellip);$/.test(text))
            return true;
        if (text.slice(0, 2) !== "&#")
            return false;
        var hex = text.charAt(2).toLowerCase() === "x";
        var code = parseInt(text.slice(hex ? 3 : 2, -1), hex ? 16 : 10);
        return code >= 0 && code <= 0x10ffff && punctOnly.test(String.fromCodePoint(code));
    }

    String(value).split(tokens).forEach(function(part, index) {
        if (!part) return;
        if (index % 2 === 0) {
            part.split(cuts).forEach(function(piece) {
                if (!piece) return;
                if (/^\s+$/.test(piece))
                    parts.push({text: piece, kind: /[\r\n]/.test(piece) ? "break" : "space"});
                else
                    glyph(piece, punctOnly.test(piece));
            });
        } else if (part.charAt(0) === "&") {
            if (part === "&nbsp;" || part === "&#160;" || /^&#xa0;$/i.test(part))
                parts.push({text: part, kind: "space"});
            else
                glyph(part, entityPunctuation(part));
        } else {
            if (/^<font\b/i.test(part)) {
                var color = /\bcolor\s*=\s*["']?(#[0-9a-f]{6})(?=["'\s>])/i.exec(part);
                stack.push(color ? color[1].toLowerCase() : stack[stack.length - 1]);
            } else if (/^<\/font\b/i.test(part) && stack.length > 1) {
                stack.pop();
            }
            parts.push({text: part, kind: /^<(?:br\b|\/p\b)/i.test(part) ? "break" : "tag"});
        }
    });

    // Track adjacent visible ink without counting non-rendering HTML tags.
    // When hues differ, use the closest visible neighbor (left on a tie).
    var tone = "", distance = 0, i;
    for (i = 0; i < parts.length; ++i) {
        var left = parts[i];
        if (left.kind === "ink") { tone = left.tone; distance = 0; }
        else if (left.kind === "break") { tone = ""; distance = 0; }
        else if (left.kind === "punctuation") { left.left = tone; left.distance = distance++; }
        else if (left.kind === "space") distance++;
    }
    tone = ""; distance = 0;
    for (i = parts.length - 1; i >= 0; --i) {
        var right = parts[i];
        if (right.kind === "ink") { tone = right.tone; distance = 0; }
        else if (right.kind === "break") { tone = ""; distance = 0; }
        else if (right.kind === "punctuation") {
            right.tone = punctuationHalo || (tone && (!right.left || distance < right.distance) ? tone
                         : right.left || hue(solid));
            distance++;
        } else if (right.kind === "space") distance++;
    }

    var colors = [];
    var markup = parts.map(function(part) {
        if (part.kind !== "punctuation" && part.kind !== "ink") return part.text;
        if (colors.indexOf(part.tone) === -1) colors.push(part.tone);
        return '<font color="' + part.tone + '">' + part.text + '</font>';
    }).join("");
    return { markup: markup, solid: colors[0] || hue(solid), mixed: colors.length > 1 };
}
