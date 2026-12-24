.pragma library

function resolve(player, apps, themeIcon) {
    const id=String(player?.desktopEntry || "").replace(/\.desktop$/, "");
    if (!id) return "";
    const entry=apps.find(app => String(app.id || "").replace(/\.desktop$/, "")===id);
    const icon=String(entry?.icon || "");
    if (!icon) return "";
    // A path comes solely from the matched installed DesktopEntry metadata.
    // Do not load remote or program-supplied arbitrary URLs.
    if ((icon.startsWith("/") && !icon.startsWith("//")) || icon.startsWith("file:///")) return icon;
    if (!/^[A-Za-z0-9_.+-]+$/.test(icon)) return "";
    return themeIcon(icon) || "";
}
