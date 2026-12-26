.pragma library

function resolve(player, apps, themeIcon) {
    const id=String(player?.desktopEntry || "").replace(/\.desktop$/, "");
    const desktopId = app => String(app.id || "").replace(/\.desktop$/, "");
    let entry = id ? apps.find(app => desktopId(app) === id) : null;
    // Chromium-family implementations may not expose DesktopEntry. Match
    // only their explicit MPRIS service namespace and known installed IDs;
    // never infer from window titles, track metadata or arbitrary URLs.
    if (!entry && !id) {
        const bus = String(player?.dbusName || "");
        const aliases = /^org\.mpris\.MediaPlayer2\.brave(?:\.instance[0-9]+)?$/.test(bus)
            ? ["brave-browser", "com.brave.Browser"]
            : /^org\.mpris\.MediaPlayer2\.chromium(?:\.instance[0-9]+)?$/.test(bus)
                ? ["chromium", "chromium-browser", "org.chromium.Chromium"] : [];
        entry = aliases.map(alias => apps.find(app => desktopId(app) === alias)).find(Boolean);
    }
    const icon=String(entry?.icon || "");
    if (!icon) return "";
    // A path comes solely from the matched installed DesktopEntry metadata.
    // Do not load remote or program-supplied arbitrary URLs.
    if ((icon.startsWith("/") && !icon.startsWith("//")) || icon.startsWith("file:///")) return icon;
    if (!/^[A-Za-z0-9_.+-]+$/.test(icon)) return "";
    return themeIcon(icon) || "";
}
