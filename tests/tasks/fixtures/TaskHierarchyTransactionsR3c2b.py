"""Compatibility import for the existing disposable TaskHierarchyTransactionsR3c2b callers.

The record implementation has one source under services/projects/task_records.
Do not copy it back here or change its fixture path/permission boundary.
"""
from pathlib import Path
import sys

_PROJECTS=Path(__file__).resolve().parents[3]/"services/projects"
if str(_PROJECTS) not in sys.path:
    sys.path.insert(0,str(_PROJECTS))
from task_records import TaskHierarchyTransactionsR3c2b as _implementation

# A normal import returns the canonical module object. A legacy caller
# using module_from_spec/exec_module holds its own module reference;
# forward attribute reads there too, without registering a synthetic alias.
def __getattr__(name):
    return getattr(_implementation,name)

if __name__ in sys.modules:
    sys.modules[__name__]=_implementation
