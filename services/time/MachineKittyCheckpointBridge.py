"""Opaque intentional Time Machine checkpoint binding to Pretty Kitty.

Never opens a terminal session artifact, enumerates terminals or gets text.
The installed owner retains all private session contents and authentication.
"""
import os
from pathlib import Path
import stat
import subprocess
import uuid

OWNER = "post-apollo-pretty-kitty-checkpoint"


def private(node, kind):
    st = node.lstat()
    return st.st_uid == os.geteuid() and not st.st_mode & 0o077 and kind(st.st_mode)


def invoke(action, checkpoint_id, *, runner=subprocess.run, private_check=private):
    def receipt(status):
        return {"checkpoint_id": checkpoint_id, "status": status}

    try:
        if str(uuid.UUID(checkpoint_id)) != checkpoint_id or action not in ("save", "select"):
            return receipt("failed")
        if action == "save":
            runtime = os.environ.get("XDG_RUNTIME_DIR", "")
            if not runtime.startswith("/") or runtime == "/":
                return receipt("not_managed")
            root = Path(runtime)
            selected = root / OWNER
            try:
                selected.lstat()
            except FileNotFoundError:
                return receipt("not_managed")
            if not (private_check(root, stat.S_ISDIR)
                    and private_check(selected, stat.S_ISDIR)
                    and private_check(selected / "kitty.sock", stat.S_ISSOCK)):
                return receipt("failed")
        helper = Path.home() / ".local/bin/pretty-kitty-checkpoint"
        try:
            h = helper.lstat()
        except FileNotFoundError:
            return receipt("not_managed" if action == "select" else "failed")
        if (not stat.S_ISREG(h.st_mode) or h.st_uid != os.geteuid()
                or h.st_mode & 0o022 or not h.st_mode & stat.S_IXUSR):
            return receipt("failed")
        result = runner([str(helper), action, "--mark", checkpoint_id], check=False,
                        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                        timeout=16, shell=False)
        expected = ("KITTY CHECKPOINT MARKED" if action == "save"
                    else "KITTY MARK SELECTED") + " // " + checkpoint_id
        if result.returncode == 0 and result.stdout in (expected.encode(), (expected + "\n").encode()):
            return receipt("saved" if action == "save" else "selected_next_launch")
        if action == "select" and result.returncode == 10:
            return receipt("not_available")
        return receipt("failed")
    except (OSError, ValueError, TypeError, AttributeError, subprocess.SubprocessError):
        return receipt("failed")


def mark_checkpoint(checkpoint_id):
    return invoke("save", checkpoint_id)


def select_checkpoint(checkpoint_id):
    return invoke("select", checkpoint_id)


def attach_mark(request, result, *, adapter=mark_checkpoint):
    """Only explicit full SAVE/MARK after canonical readback; custom scope stays untouched."""
    if (request.get("review") is None and request.get("selection") is None
            and result.get("status") == "saved"
            and result.get("verification", {}).get("status") == "readback_verified"):
        return dict(result, kitty_checkpoint=adapter(result["checkpoint"]["id"]))
    return result
