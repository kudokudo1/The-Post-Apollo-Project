.pragma library

// Slash-only continuation of Clock's white-ink rule. This formatter accepts
// plain presentation text, never markup and never a backing data field.
function slashInk(value) {
    return String(value ?? "").replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
        .replace(/\/+/g,function(run) { return '<font color="#ffffff">' + run + '</font>'; })
        .replace(/\n/g,"<br>");
}

// Data text inherits the section ink; only punctuation and units are white.
function dataInk(value, separatorInk) {
    const interactiveInk = /^#[0-9a-f]{6}$/i.test(separatorInk || "") ? separatorInk : "";
    const raw = String(value ?? "");
    const syntax = /\/+|•|%|[.,](?=\d)|°[CF]\b|\b(?:[KMGTPE]i?B|B|[kKMGT]?Hz|W|RPM|MT\/s)\b(?:\/s\b)?/g;
    let result = "", offset = 0, token;
    const escaped = text => text.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/\n/g,"<br>");
    while ((token = syntax.exec(raw)) !== null) {
        if (/^[A-Za-z]/.test(token[0]) && !/\d[ \t]*$/.test(raw.slice(0, token.index))) continue;
        if (token[0] === "•" && !interactiveInk) continue;
        const ink = interactiveInk && (/^\/+$/.test(token[0]) || token[0] === "•")
            ? interactiveInk : "#ffffff";
        result += escaped(raw.slice(offset, token.index)) + '<font color="' + ink + '">' + escaped(token[0]) + '</font>';
        offset = syntax.lastIndex;
    }
    return result + escaped(raw.slice(offset));
}

var pages = {
    CPU: ["CPU","The processor runs the instructions that make apps and the operating system work.",
        "Busy is sampled host CPU time; the load figures show how much work is running or waiting. The process list is a CPU snapshot, not a per-core trace.",
        "REBOOT is a whole-PC action with confirmation. Reviewed TERM targets only the named process."],
    MEMORY: ["MEMORY","RAM keeps the working data for apps and the OS close to the processor.",
        "Used is total RAM minus what Linux says is available. Available includes memory Linux can reclaim. Process RSS counts resident pages and may count shared pages more than once.",
        "Reviewed TERM ends only the named process. This readout does not cap a process's RAM."],
    GPU: ["GPU","The graphics processor renders the desktop and games and can run compute work.",
        "Busy and VRAM come from the graphics driver when available. Process entries depend on DRM fdinfo support; no entries does not mean no GPU use.",
        "Reviewed TERM is a process action, not a VRAM limit or a GPU switch."],
    STORAGE: ["STORAGE","A drive stores files and programs even when the computer is off.",
        "Filesystem used space is not drive activity. Device read/write rates come from Linux disk statistics. Contributor I/O is system-wide and does not identify the exact disk used by a process.",
        "Reviewed TERM ends the selected process. This box does not eject or format a drive."],
    NETWORK: ["NETWORK","A network interface sends and receives data for this computer.",
        "Arrows show receive/send rates for this interface from Linux byte counters. The link state does not prove Internet access. This view does not measure individual app traffic.",
        "Disconnect and reconnect are offered only when supported. They change the selected interface and may interrupt your connection."],
    SWAP: ["SWAP","Linux uses swap to move some memory pages out of RAM. It can be compressed RAM, disk-backed space, or both.",
        "Used and total come from Linux memory counters. The process list shows reported VmSwap; it is not the same thing as RAM or device throughput.",
        "Reviewed TERM applies to the selected process. This readout doesn't resize swap."],
    PSU: ["POWER SUPPLY","The power supply converts wall AC into DC used by the computer's components.",
        "Measured AC is wall input; measured DC is power delivered by the supply. Estimated AC uses compatible component readings and your meter anchors. A GPU-only basis is not total PC power.",
        "Calibration records wall meter readings; the nameplate is manual. Neither is a PSU power control."]
};

function page(category) {
    var key = String(category || "").toUpperCase();
    return Object.prototype.hasOwnProperty.call(pages,key) ? pages[key]
        : ["SYSTEM","This is a System component selected by the host.",
           "Readings are shown only when Linux or the device reports them.",
           "Only controls offered for the selected component are available."];
}
