"""Explicit, offline snapshot preparation. No network, daemon, or Notes mutation."""
import argparse
import base64
import xml.etree.ElementTree as ET
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tempfile

MANIFEST = Path(__file__).with_name("manifest.json")
SHA = re.compile(r"[0-9a-f]{40}")
REPO = re.compile(r"kudokudo1/Meta-Apollo-Logos(?:-Syntagma|-How-I-Think)?")
LIMIT = 2 * 1024 * 1024

def blob_id(raw):
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()

def entries(manifest):
    if manifest.get("schema") != 1 or manifest.get("kind") != "read-only-source-snapshot":
        raise ValueError("Unsupported manifest")
    seen = set()
    for collection in manifest["collections"]:
        repo = collection["repository"]
        revision = collection["revision"]
        if not REPO.fullmatch(repo) or not SHA.fullmatch(revision):
            raise ValueError("Invalid source identity")
        for record in collection["files"]:
            name = record["path"]
            path = PurePosixPath(name)
            kind = record["kind"]
            if (path.is_absolute() or not path.parts or ".." in path.parts
                    or path.as_posix() != name or not re.fullmatch(r"[A-Za-z0-9_./-]+", name)
                    or kind not in ("document", "asset")
                    or path.suffix != (".md" if kind == "document" else ".svg")
                    or not SHA.fullmatch(record["blob"])):
                raise ValueError("Invalid manifest entry")
            key = repo.split("/")[1] + "/" + name
            if key in seen:
                raise ValueError("Duplicate manifest entry")
            seen.add(key)
            yield key, revision, record

def git_blob(checkout, revision, name):
    # Read Git objects, never working-tree files or remote URLs.
    env = dict(os.environ, GIT_NO_LAZY_FETCH="1", GIT_TERMINAL_PROMPT="0",
               GIT_NO_REPLACE_OBJECTS="1")
    args = ["git", "-C", str(checkout)]
    spec = revision + ":" + name
    size = int(subprocess.check_output(args + ["cat-file", "-s", spec], env=env, timeout=15))
    if not 0 <= size <= LIMIT:
        raise ValueError("Source size exceeds bound")
    raw = subprocess.check_output(args + ["cat-file", "blob", spec], env=env, timeout=15)
    if len(raw) != size:
        raise ValueError("Source size mismatch")
    return raw

def build(manifest, source_root, destination):
    records = list(entries(manifest))
    destination = Path(destination).absolute()
    if destination.exists() or destination.is_symlink():
        raise FileExistsError("Destination already exists; choose a new snapshot directory")
    # Parent must already exist. Stage beside destination; never replace an existing snapshot.
    stage = Path(tempfile.mkdtemp(prefix=".knowledge-stage-", dir=destination.parent))
    try:
        for key, revision, record in records:
            repo, name = key.split("/", 1)
            raw = git_blob(Path(source_root) / repo, revision, name)
            if blob_id(raw) != record["blob"]:
                raise ValueError("Source hash mismatch: " + key)
            raw.decode("utf-8", errors="strict")
            target = stage / key
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
        (stage / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        # Atomic directory rename on Linux, with no-replace semantics.
        # An existing destination is never removed or overwritten.
        import ctypes
        libc = ctypes.CDLL(None, use_errno=True)
        rename = libc.renameat2
        rename.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_uint]
        rename.restype = ctypes.c_int
        if rename(-100, os.fsencode(stage), -100, os.fsencode(destination), 1) != 0:
            raise OSError(ctypes.get_errno(), "Snapshot publication refused")
    finally:
        if stage.exists():
            shutil.rmtree(stage)
    return len(records)

def read_pinned(manifest, snapshot, key, kind):
    record = next((r for k, _, r in entries(manifest) if k == key and r["kind"] == kind), None)
    if record is None:
        raise ValueError("Unknown source")
    root = Path(snapshot).resolve(strict=True)
    target = root / key
    if target.resolve(strict=True) != target:
        raise ValueError("Redirected document path")
    with target.open("rb") as handle:
        raw = handle.read(LIMIT + 1)
    if len(raw) > LIMIT or blob_id(raw) != record["blob"]:
        raise ValueError("Snapshot integrity mismatch")
    return raw

def read_document(manifest, snapshot, key):
    return read_pinned(manifest, snapshot, key, "document").decode("utf-8", errors="strict")

SVG_NS = "{http://www.w3.org/2000/svg}"
SVG_LIMIT = 65536
SVG_TAGS = {"svg", "defs", "filter", "feGaussianBlur", "feMerge", "feMergeNode",
            "path", "circle", "title", "rect", "g", "text"}
SVG_ATTRS = {"width", "height", "viewBox", "id", "x", "y", "stdDeviation", "result", "in",
             "d", "fill", "stroke", "stroke-width", "stroke-linecap", "filter", "cx", "cy",
             "r", "rx", "transform", "text-anchor", "font-family", "font-size", "font-weight",
             "letter-spacing", "opacity", "stroke-dasharray"}

def validate_svg(raw):
    """Narrow static SVG profile for the pinned artwork, not a general sanitizer."""
    if not 1 <= len(raw) <= SVG_LIMIT:
        raise ValueError("SVG size exceeds bound")
    text = raw.decode("utf-8", errors="strict")
    # No declarations, entities, processing instructions, comments or CSS.
    if "<!" in text or "<?" in text:
        raise ValueError("SVG declarations refused")
    root = ET.fromstring(text)
    if root.tag != SVG_NS + "svg":
        raise ValueError("Invalid SVG root")
    dims = [root.get(k, "") for k in ("width", "height")]
    if any(not re.fullmatch(r"[1-9][0-9]{0,3}", n) for n in dims):
        raise ValueError("SVG dimensions refused")
    width, height = map(int, dims)
    if width > 2048 or height > 2048 or root.get("viewBox") != f"0 0 {width} {height}":
        raise ValueError("SVG geometry refused")
    nodes = list(root.iter())
    if len(nodes) > 512:
        raise ValueError("SVG complexity refused")
    ids = set()
    filters = set()
    for node in nodes:
        if not node.tag.startswith(SVG_NS) or node.tag[len(SVG_NS):] not in SVG_TAGS:
            raise ValueError("Unsupported SVG element")
        if node is not root and node.tag == SVG_NS + "svg":
            raise ValueError("Nested SVG refused")
        for name, value in node.attrib.items():
            if name not in SVG_ATTRS or len(value) > 8192:
                raise ValueError("Unsupported SVG attribute")
            if name == "filter":
                if not re.fullmatch(r"url\(#[A-Za-z][A-Za-z0-9_-]{0,63}\)", value):
                    raise ValueError("External SVG filter refused")
                filters.add(value[5:-1])
            elif name in ("fill", "stroke"):
                if not re.fullmatch(r"none|#[0-9A-Fa-f]{6}", value):
                    raise ValueError("Unsupported SVG paint")
            elif re.search(r"url\s*\(|[:;\\]", value, re.IGNORECASE):
                raise ValueError("Unsupported SVG attribute value")
            if node.tag == SVG_NS + "filter" and name in ("x", "y", "width", "height"):
                if not re.fullmatch(r"-?[0-9]{1,4}%", value) or abs(int(value[:-1])) > 1200:
                    raise ValueError("SVG filter region refused")
            if name == "stdDeviation" and value != "2":
                raise ValueError("SVG blur refused")
            if name == "filter" and node.tag not in (SVG_NS + "path", SVG_NS + "circle"):
                raise ValueError("Unsupported SVG filter target")
            if name == "id":
                if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{0,63}", value) or value in ids:
                    raise ValueError("Invalid SVG identity")
                ids.add(value)
    if not filters <= {n.get("id") for n in nodes if n.tag == SVG_NS + "filter"}:
        raise ValueError("Unresolved SVG filter")
    return width, height

def asset_catalog(manifest, scope):
    if scope not in ("rules", "soul"):
        raise ValueError("Invalid asset scope")
    return [{"id": k, "revision": v, **r} for k, v, r in entries(manifest)
            if r["kind"] == "asset" and r["classification"] == "presentation"
            and k.startswith("Meta-Apollo-Logos-Syntagma/") == (scope == "rules")]

def read_asset(manifest, snapshot, scope, key, revision, blob):
    record = next((r for r in asset_catalog(manifest, scope)
                   if r["id"] == key and r["revision"] == revision and r["blob"] == blob), None)
    if record is None:
        raise ValueError("Unknown or stale asset")
    raw = read_pinned(manifest, snapshot, key, "asset")
    width, height = validate_svg(raw)
    return {"kind": "knowledge-svg-v1", "id": key, "revision": revision, "blob": blob,
            "bytes": len(raw), "width": width, "height": height,
            "base64": base64.b64encode(raw).decode("ascii")}

def _search_verified(manifest, snapshot, identities, query):
    """Shared literal matching engine; identities already validated by owner."""
    results, truncated = [], False
    needle = query.casefold()
    for key, revision, blob in identities:
        body = read_document(manifest, snapshot, key)
        for line, value in enumerate(body.split("\n"), 1):
            folded = value.casefold()
            if needle not in folded:
                continue
            if len(results) >= 100:
                truncated = True
                continue
            # A bounded excerpt from the matching line, never an entire document.
            # Unicode casefold can expand characters; line identity, not match offset,
            # is the navigation witness.
            pos = next((m.start() for m in re.finditer(re.escape(query), value, re.IGNORECASE)), 0)
            start = max(0, pos - 40)
            excerpt = value[start:start + 160].strip()
            results.append({"id": key, "revision": revision, "line": line,
                            "excerpt": ("…" if start else "") + excerpt
                            + ("…" if start + 160 < len(value) else "")})
    return results, truncated

def search_documents(manifest, snapshot, scope, query):
    """Explicit literal line search; verify every scoped document before returning results."""
    if scope not in ("rules", "soul") or not isinstance(query, str):
        raise ValueError("Invalid search scope or query")
    query = query.strip()
    if not 1 <= len(query) <= 120 or any(ord(c) < 32 or ord(c) == 127 for c in query):
        raise ValueError("Invalid search query")
    records = [(k, v, r) for k, v, r in entries(manifest)
               if r["kind"] == "document"
               and (r["classification"] == "shared-rules-source") == (scope == "rules")]
    if len(records) > 64:
        raise ValueError("Search collection exceeds bound")
    results, truncated = _search_verified(manifest, snapshot,
        [(key, revision, record["blob"]) for key, revision, record in records], query)
    return {"kind": "knowledge-search-v1", "scope": scope, "query": query,
            "results": results, "truncated": truncated, "verifiedDocuments": len(records)}


def acquire_search(manifest, snapshot, selection, query):
    """Internal owner-reviewed search. Excerpts require separate release consent."""
    selected = reviewed_documents(manifest, selection)
    if type(query) is not str or any(ord(c) < 32 or ord(c) == 127 for c in query):
        raise ValueError("Invalid search query")
    try:
        units = len(query.encode("utf-16-le", errors="strict")) // 2
    except UnicodeError as exc:
        raise ValueError("Invalid search query") from exc
    if not 1 <= units <= 120 or not query.strip():
        raise ValueError("Invalid search query")
    results, truncated = _search_verified(manifest, snapshot, selected, query.strip())
    blobs = {key: blob for key, _, blob in selected}
    for row in results:
        row["blob"] = blobs[row["id"]]
    return {"kind": "knowledge-owner-search-v1", "results": results,
            "truncated": truncated, "verifiedDocuments": len(selected)}


def reviewed_documents(manifest, selection):
    """Trusted owner input only: exact nonempty set of (id, revision, blob).
    No caller authentication, consent, or external release is performed here.
    """
    if type(selection) not in (tuple, list) or not 1 <= len(selection) <= 64:
        raise ValueError("Invalid reviewed selection")
    available = {(k, v, r["blob"]): r for k, v, r in entries(manifest)
                 if r["kind"] == "document"}
    seen = set()
    result = []
    for identity in selection:
        if type(identity) not in (tuple, list) or len(identity) != 3 or any(type(x) is not str for x in identity):
            raise ValueError("Invalid reviewed identity")
        key = tuple(identity)
        if key in seen or key not in available:
            raise ValueError("Unknown, duplicate or stale reviewed identity")
        seen.add(key)
        result.append(key)
    return tuple(result)

def acquire_document(manifest, snapshot, selection, document, fields):
    """Internal detached owner projection; no CLI or external dispatch."""
    selected = reviewed_documents(manifest, selection)
    matches = [identity for identity in selected if identity[0] == document]
    allowed = ("id", "revision", "blob", "body")
    if type(fields) not in (tuple, list) or not fields or any(type(f) is not str or f not in allowed for f in fields) or len(set(fields)) != len(fields):
        raise ValueError("Invalid document field scope")
    if len(matches) != 1:
        raise ValueError("Document outside reviewed selection")
    key, revision, blob = matches[0]
    body = read_document(manifest, snapshot, key)
    projection = {"id": key, "revision": revision, "blob": blob, "body": body}
    return {field: projection[field] for field in allowed if field in fields}

def acquire_catalog(manifest, snapshot, selection):
    """Only reviewed identities, verified on disk before enumeration."""
    selected = reviewed_documents(manifest, selection)
    rows = []
    for key, revision, blob in selected:
        read_document(manifest, snapshot, key)
        rows.append({"id": key, "revision": revision, "blob": blob})
    return rows

def read_exact(manifest, snapshot, scope, key, revision, blob):
    if scope not in ("rules", "soul"):
        raise ValueError("Invalid read scope")
    identity = (key, revision, blob)
    records = [(k, v, r["blob"]) for k, v, r in entries(manifest)
               if r["kind"] == "document"
               and (r["classification"] == "shared-rules-source") == (scope == "rules")]
    if identity not in records:
        raise ValueError("Unknown, stale or out-of-scope document")
    return acquire_document(manifest, snapshot, [identity], key, ["body"])["body"]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="operation", required=True)
    build_cmd = sub.add_parser("build")
    build_cmd.add_argument("--source-root", required=True, type=Path)
    build_cmd.add_argument("--destination", required=True, type=Path)
    sub.add_parser("list")
    read = sub.add_parser("read")
    read.add_argument("--snapshot", required=True, type=Path)
    read.add_argument("document")
    exact = sub.add_parser("read-exact")
    exact.add_argument("--snapshot", required=True, type=Path)
    exact.add_argument("--scope", required=True, choices=("rules", "soul"))
    exact.add_argument("id")
    exact.add_argument("revision")
    exact.add_argument("blob")
    search = sub.add_parser("search")
    search.add_argument("--snapshot", required=True, type=Path)
    search.add_argument("--scope", required=True, choices=("rules", "soul"))
    search.add_argument("--query", required=True)
    assets = sub.add_parser("assets")
    assets.add_argument("--scope", required=True, choices=("rules", "soul"))
    asset = sub.add_parser("asset")
    asset.add_argument("--snapshot", required=True, type=Path)
    asset.add_argument("--scope", required=True, choices=("rules", "soul"))
    asset.add_argument("id")
    asset.add_argument("revision")
    asset.add_argument("blob")
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    if args.operation == "build":
        print(json.dumps({"files": build(manifest, args.source_root, args.destination)}))
    elif args.operation == "list":
        print(json.dumps([{"id": k, "revision": v, **r} for k, v, r in entries(manifest) if r["kind"] == "document"], ensure_ascii=False))
    elif args.operation == "read-exact":
        import sys
        sys.stdout.buffer.write(read_exact(manifest, args.snapshot, args.scope, args.id, args.revision, args.blob).encode("utf-8"))
    elif args.operation == "assets":
        print(json.dumps(asset_catalog(manifest, args.scope)))
    elif args.operation == "asset":
        print(json.dumps(read_asset(manifest, args.snapshot, args.scope, args.id, args.revision, args.blob)))
    elif args.operation == "search":
        print(json.dumps(search_documents(manifest, args.snapshot, args.scope, args.query), ensure_ascii=False))
    else:
        import sys
        sys.stdout.buffer.write(read_document(manifest, args.snapshot, args.document).encode("utf-8"))

if __name__ == "__main__":
    main()
