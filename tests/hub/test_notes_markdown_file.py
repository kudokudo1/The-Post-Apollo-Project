#!/usr/bin/env python3
"""Run actual one-shot helper in disposable directories."""
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/notes/markdown_file.py"


def call(action, path, body="", maximum=None):
    url = path.as_uri() if isinstance(path, Path) else path
    request=dict(action=action,url=url,body=body)
    if maximum is not None: request["maxUnits"]=maximum
    p = subprocess.run([sys.executable, "-I", "-B", str(HELPER)],
                       input=json.dumps(request)+"\n",
                       text=True,capture_output=True,timeout=5)
    result = json.loads(p.stdout)
    assert (p.returncode == 0) == result["ok"]
    assert not p.stderr
    return result


with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    note = root / "Plan #1 ü.md"
    body = "# Plan\n" + "- **保留** `code`\n"*1800
    assert call("export",note,body)["ok"]
    assert note.read_bytes() == body.encode()
    assert stat.S_IMODE(note.stat().st_mode) == 0o600
    loaded = call("import",note)
    assert loaded["body"] == body and loaded["title"] == note.stem
    assert not call("export",note,"replacement")["ok"]
    assert note.read_bytes() == body.encode()
    alias = root / "alias.md"
    alias.symlink_to(note)
    assert not call("import",alias)["ok"]
    assert not call("export",alias,"replacement")["ok"]
    missing = root / "missing.md"
    dangling = root / "dangling.md"
    dangling.symlink_to(missing)
    assert not call("export",dangling,"replacement")["ok"] and not missing.exists()
    fifo = root / "pipe.md"
    os.mkfifo(fifo)
    assert not call("import",fifo)["ok"]
    bad = root / "invalid.md"
    bad.write_bytes(b"\xff")
    assert not call("import",bad)["ok"]
    big = root / "big.md"
    big.write_text("x"*65537)
    assert not call("import",big)["ok"]
    assert not call("export",root/"too-big.md","😀"*32769)["ok"]
    assert not (root/"too-big.md").exists()
    crlf = root / "newlines.markdown"
    crlf.write_bytes(b"\xef\xbb\xbfA\r\nB\rC\n")
    assert call("import",crlf)["body"] == "A\nB\nC\n"
    assert not call("import","https://example.com/plan.md")["ok"]
    assert not call("export",root/"wrong.txt","data")["ok"]
    assert not call("export",root/"control.md","a\x00b")["ok"]
    large = "# Long document\n"+"🌲"*40000+"\n"+ "x"*300000
    target=root/"large.md"
    assert call("export",target,large,1048576)["ok"]
    assert target.read_bytes()==large.encode("utf-8")
    assert call("import",target,maximum=1048576)["body"]==large
    assert not call("import",target)["ok"]
    assert not call("export",root/"invalid-limit.md","body",1048577)["ok"]
    assert not call("export",root/"oversize.md","x"*1048577,1048576)["ok"]
    assert not call("export",target,"replacement",1048576)["ok"]
    assert target.read_bytes()==large.encode("utf-8")
    assert not list(root.glob(".post-apollo-note-*.tmp"))

editor = (ROOT/"widgets/hub/ApolloHubNotesMini.qml").read_text()
dialog = (ROOT/"widgets/hub/NoteMarkdownFileDialog.qml").read_text()
assert 'source: "NoteMarkdownFileDialog.qml"' in editor
assert 'feedback = "IMPORTED // UNSAVED DRAFT"' in editor
assert 'exportBody = action === "export" ? bodyInput.text : ""' in editor
assert "bodyInput.text = result.body" in editor
assert 'worker.write(transfer.frame)' in dialog
assert 'command:["/usr/bin/python3","-I","-B"' in dialog
assert "FileView {" not in dialog and "notesStore" not in dialog
print("Notes Markdown transfer: disposable roundtrip, refusal and source contracts PASS")
