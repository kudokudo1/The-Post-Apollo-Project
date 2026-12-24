.pragma library

// Read-only explanation graph. Local rows describe actual popup roles;
// broader rows summarize the existing visual-language and Colors contracts.
// No inference from hue alone, no authored personal commentary invented.
function row(token, role, detail) {
    return { token: token, role: role, detail: detail };
}
function readerRows() {
    return [
        row("cyan", "CONTEXT", "The heading identifies the immediate subject being explained."),
        row("white", "EXPLANATION", "Readable prose and neutral information; punctuation is not a separate semantic state."),
        row("yellow", "BOUNDARY / OPEN FILL", "The popup border marks this surface; a selected Prism uses yellow fill."),
        row("magenta", "OPEN PRISM", "Selected Prism artwork and its glow indicate the help surface is open."),
        row("black", "BACKGROUND", "The dark face separates information from its surroundings.")
    ];
}
function paletteRows() {
    return [
        row("orange", "CPU", "CPU telemetry uses orange; other orange roles depend on their context."),
        row("magenta", "MEMORY / OPEN STATE", "Memory is magenta; selected module foreground can also be magenta. Magenta ink glows magenta."),
        row("rose", "MAGENTA FAMILY", "Rose (#C94375) is a warmer, deeper magenta-family companion. No distinct operational role has been assigned."),
        row("blue", "STORAGE / RSS", "Storage and resident-memory resource metrics use blue."),
        row("cyan", "NETWORK / SIGNALS", "Network, signals and thread resource metrics use cyan."),
        row("yellow", "SWAP / INTERACTION", "Swap is yellow; selection fill can be yellow independently of semantic ink."),
        row("omnitrix", "HARDWARE / AUDIO", "GPU, fans and the brighter hardware and audio green family."),
        row("green", "AUTOMATION / YES", "Sub-Omnitrix supports automation; affirmative controls may pair it with Omnitrix glow."),
        row("purple", "IDENTITY", "The resource palette assigns purple to PID and identity."),
        row("white", "TIME / NEUTRAL", "Time, uptime and age use white in the resource palette; structural text can also be white."),
        row("red", "CONTEXTUAL RISK", "Red can represent danger, errors, destructive actions, extreme telemetry or brand identity. It is not always an error."),
        row("black", "DARK FACE", "A dark surface is a background, not a warning or availability state.")
    ];
}
function relationshipRows() {
    return [
        row("magenta", "FOREGROUND AND GLOW", "Magenta foreground always glows magenta. Border and fill remain independent."),
        row("yellow", "FILL", "Selection fill does not erase the meaning of the foreground."),
        row("orange", "PERIMETER", "An orange border stays orange even when neighboring ink is magenta."),
        row("green", "SEMANTIC ROLE", "A specialized control can preserve its green identity through selection."),
        row("white", "READABILITY", "Text importance and availability are separate axes.")
    ];
}
function initial(context, explanation, managed, supplied) {
    const rows = Array.isArray(supplied) ? supplied.slice() : [];
    if (managed) rows.push(
        row("magenta", "MANAGEMENT TITLE", "The Tesseract title and size selection identify management controls."),
        row("cyan", "HEADER DIVIDER", "Separates management header from the content below."),
        row("yellow", "MENU BOUNDARY", "The outline identifies the current information surface.")
    );
    return { key: "context", title: String(context || "CURRENT INFORMATION"),
        text: explanation || "NO CONTEXT-SPECIFIC DEFINITIONS YET",
        rows: rows, note: "Only registered context explanations and known shared roles are shown. Unmapped widget colors are not guessed." };
}
function next(previous) {
    switch (previous.key) {
    case "context":
        return { key: "reader", title: "PRISM // THIS EXPLANATION",
            text: "This layer explains the visual language of the preceding explanation: " + previous.title,
            rows: readerRows(), note: "These are the roles of this reader, not universal meanings of the colors." };
    case "reader":
        return { key: "palette", title: "POST APOLLO // COLOR VOCABULARY",
            text: "The same color can serve multiple roles in different surfaces. These are examples from the resource palette and approved visual-language recipes.",
            rows: paletteRows(), note: "Source: components/Colors.qml and MODEL/components/visual-language-recipes.md." };
    case "palette":
        return { key: "relationships", title: "POST APOLLO // COLOR RELATIONSHIPS",
            text: "A color is part of a relationship between the foreground, glow, fill, border, interaction and subject. Do not assign a meaning from hue alone.",
            rows: relationshipRows(), note: "Source: MODEL/components/visual-language-recipes.md; Syntagma icon grammar." };
    case "relationships":
        return { key: "limits", title: "PRISM // CONTEXT AND PROVENANCE",
            text: "The preceding relationships are documented design rules. The same rules can have contextual exceptions. Creator commentary and general color theory are separate sources; do not present a missing explanation as an authored decision.",
            rows: readerRows(), note: "The global Projector / PRISM and SOUL sections hold the wider references and creator commentary." };
    default:
        // Further layers still explain the immediate reader truthfully. The
        // operator can add authored topics without changing stack geometry.
        return { key: "limits", title: "PRISM // EXPLANATION OF THIS LAYER",
            text: "The preceding layer is " + previous.title + ". Its heading, prose, border and open-state colors use the same reader roles listed here. No further distinct authored definition is registered for this branch.",
            rows: readerRows(), note: "Continue inspecting this reader or return to the previous explanation." };
    }
}
// User-facing help for a registered Prism subject. Do not offer invented
// meanings for unregistered colors or loop by asking Soul about this guide.
function soulGuide(page) {
    if (!page) return null;
    const text = {
        context: "Prism explains the color cues documented for this surface. Use the explanation and any listed color roles to read this panel; it does not change playback or settings.",
        reader: "This page explains Prism's own interface. Read its color roles as a key for the explanation screen, not as rules for every widget.",
        palette: "This is the shared color vocabulary. A swatch is an example, not a universal meaning; use the description and the surface's context together.",
        relationships: "This page shows how glow, fill, borders and labels can signal different things on the same control. Read them together instead of assigning one meaning to a hue.",
        limits: "This page marks the boundary of the documented explanation. Absent definitions aren't proof of a color's purpose. Back returns to the exact Prism page."
    }[page.key];
    return text ? { key:"soul-guide", title:page.title, text:text, rows:[], note:page.note || "" } : null;
}
// Geometry in the single overflow viewport's coordinate space. Each child
// receives the immediate parent's bounds, not the original widget's width.
function childGeometry(span, left, center, level) {
    const available = Math.max(0, span);
    const compact = Math.min(available, Math.max(280, available * 0.8));
    const expanded = Math.min(available, Math.max(compact, available * 0.92));
    const width = level === 2 ? available : level === 1 ? expanded : compact;
    return { x: left + Math.max(0, Math.min(available - width, center - width / 2)), width: width };
}
function childHeight(viewport, level) {
    const available = Math.max(160, viewport);
    return level === 2 ? available : Math.max(160, available * (level === 1 ? 0.78 : 0.55));
}
