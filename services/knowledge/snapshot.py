"""Explicit, offline snapshot preparation. No network, daemon, or Notes mutation."""
import argparse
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

def read_document(manifest, snapshot, key):
    record = next((r for k, _, r in entries(manifest) if k == key and r["kind"] == "document"), None)
    if record is None:
        raise ValueError("Unknown document")
    root = Path(snapshot).resolve(strict=True)
    target = root / key
    if target.resolve(strict=True) != target:
        raise ValueError("Redirected document path")
    with target.open("rb") as handle:
        raw = handle.read(LIMIT + 1)
    if len(raw) > LIMIT or blob_id(raw) != record["blob"]:
        raise ValueError("Snapshot integrity mismatch")
    return raw.decode("utf-8", errors="strict")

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
    results, truncated = [], False
    needle = query.casefold()
    for key, revision, record in records:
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
    return {"kind": "knowledge-search-v1", "scope": scope, "query": query,
            "results": results, "truncated": truncated, "verifiedDocuments": len(records)}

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
    search = sub.add_parser("search")
    search.add_argument("--snapshot", required=True, type=Path)
    search.add_argument("--scope", required=True, choices=("rules", "soul"))
    search.add_argument("--query", required=True)
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    if args.operation == "build":
        print(json.dumps({"files": build(manifest, args.source_root, args.destination)}))
    elif args.operation == "list":
        print(json.dumps([{"id": k, "revision": v, **r} for k, v, r in entries(manifest) if r["kind"] == "document"], ensure_ascii=False))
    elif args.operation == "search":
        print(json.dumps(search_documents(manifest, args.snapshot, args.scope, args.query), ensure_ascii=False))
    else:
        import sys
        sys.stdout.buffer.write(read_document(manifest, args.snapshot, args.document).encode("utf-8"))

if __name__ == "__main__":
    main()
