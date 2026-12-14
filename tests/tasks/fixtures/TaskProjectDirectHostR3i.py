"""Compatibility import; single implementation in task_records."""
from pathlib import Path
import sys
_PROJECTS=Path(__file__).resolve().parents[3]/"services/projects"
if str(_PROJECTS) not in sys.path:
    sys.path.insert(0,str(_PROJECTS))
from task_records import TaskProjectDirectHostR3i as _implementation

def __getattr__(name):
    return getattr(_implementation,name)

if __name__ in sys.modules:
    sys.modules[__name__]=_implementation
