"""Read-only, CI-only R3l.1 projection of the exact candidate revision."""
import json
import os
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from test_task_shared_projection_r3l1 import project,store

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true"
    assert os.environ.get("POST_APOLLO_R3K_DISPOSABLE_CI")=="1"
    assert len(sys.argv)==2
    file=Path(sys.argv[1])
    assert file.is_absolute() and file.parent.name.startswith("tasks-r3k-")
    assert file.parent.resolve()==file.parent
    assert (file.parent/"R3K_TEST_ONLY").read_bytes()==b"R3K_SYNTHETIC_ONLY\n"
    result=store.read(file)
    view=project(result)
    assert view["snapshot"]["writable"] is False
    print(json.dumps({k:view[k] for k in ("revision","digest","snapshot")},ensure_ascii=True),flush=True)

if __name__=="__main__":main()
