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

# Preserve module identity, including StoreError and the shared fault seam.
sys.modules[__name__]=_implementation
