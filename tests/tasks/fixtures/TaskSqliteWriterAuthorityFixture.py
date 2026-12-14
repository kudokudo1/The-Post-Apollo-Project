"""Compatibility alias for the single existing durable owner implementation."""
from pathlib import Path
import sys
_PROJECTS=Path(__file__).resolve().parents[3]/"services/projects"
if str(_PROJECTS) not in sys.path:sys.path.insert(0,str(_PROJECTS))
from task_records import owner_authority as _implementation
def __getattr__(name):return getattr(_implementation,name)
if __name__ in sys.modules:sys.modules[__name__]=_implementation
