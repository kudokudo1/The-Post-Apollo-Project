.pragma library

function canonical(path) {
    return typeof path === "string" && path.startsWith("/")
        && !/[\x00-\x1f]/.test(path)
        && path.slice(1).split("/").every(part=>!!part && part!=="." && part!=="..");
}

function inside(path, base) {
    return canonical(path) && canonical(base)
        && (path === base || path.startsWith(base + "/"));
}

function allowed(path, home, cassetteRoot) {
    return canonical(home) && (path === home || inside(path, home+"/Music")
        || inside(path, home+"/Videos") || inside(path, cassetteRoot));
}

function parent(path) {
    const split=path.lastIndexOf("/");
    return split > 0 ? path.slice(0,split) : "/";
}

function rootOf(path, home, cassetteRoot) {
    for (const root of [home+"/Music",home+"/Videos",cassetteRoot])
        if (inside(path,root)) return root;
    return "";
}

function visibleDirectory(row, current, home, cassetteRoot) {
    if (!row || row.kind!=="d" || !row.isDir || row.isParent || parent(row.path)!==current
            || !allowed(row.path,home,cassetteRoot)) return false;
    if (current===home) return row.path===home+"/Music" || row.path===home+"/Videos";
    return !!rootOf(current,home,cassetteRoot);
}

function up(path, home, cassetteRoot) {
    const root=rootOf(path,home,cassetteRoot);
    return !!root && path!==root ? parent(path) : home;
}

function typedDvdFolder(path, home) {
    return canonical(home) && (path===home || inside(path,home+"/Music") || inside(path,home+"/Videos"));
}
