"""Bounded tablet input preview. No production transport registered.

A transport must prove *effective* mapping and incarnation/generation after
each operation, not merely accept a Sway command. Older GET_INPUTS does not
provide those receipts; it must fail closed. Same architectural boundary as
the display preview guardian, no generic shell execution.
"""
from dataclasses import dataclass
import math
import time
from typing import Protocol

@dataclass(frozen=True)
class Output:
    name: str
    generation: int
    rect: tuple[int, int, int, int]
    transform: str

@dataclass(frozen=True)
class Mapping:
    kind: str
    output: str = ""
    region: tuple[int, int, int, int] | None = None

@dataclass(frozen=True)
class Device:
    identifier: str
    incarnation: int
    generation: int
    mapping: Mapping
    matrix: tuple[float, ...] | None

@dataclass(frozen=True)
class Snapshot:
    session: str
    outputs: tuple[Output, ...]
    device: Device

@dataclass(frozen=True)
class Result:
    state: str
    deadline: float | None = None

class Transport(Protocol):
    def read(self, identifier: str, deadline: float) -> Snapshot: ...
    def apply(self, prior: Snapshot, mapping: Mapping,
              matrix: tuple[float,...] | None, deadline: float) -> Snapshot | None: ...

def valid_matrix(matrix):
    return isinstance(matrix, tuple) and len(matrix)==6 and all(
        type(v) in (int,float) and math.isfinite(v) and abs(v)<=4 for v in matrix
    ) and abs(matrix[0]*matrix[4]-matrix[1]*matrix[3])>.05

def valid_rect(rect):
    return isinstance(rect,tuple) and len(rect)==4 and all(type(v) is int and abs(v)<=1000000 for v in rect) and min(rect[2:])>0

def valid_mapping(mapping, outputs):
    if type(mapping) is not Mapping:return False
    if mapping.kind=="output":
        return mapping.region is None and sum(o.name==mapping.output for o in outputs)==1
    if mapping.kind=="region":
        if mapping.output or not valid_rect(mapping.region):return False
        # A region must fit in a single currently admitted output; no dead
        # desktop gaps or accidental multi-output pen map.
        x,y,w,h=mapping.region
        return any(x>=a and y>=b and x+w<=a+c and y+h<=b+d for a,b,c,d in (o.rect for o in outputs))
    return False # no exact rollback for an unidentified automatic default

def valid_snapshot(s):
    return type(s) is Snapshot and bool(s.session) and type(s.device) is Device and s.device.incarnation>0 and s.device.generation>0 and all(
        type(o) is Output and o.generation>0 and valid_rect(o.rect) and o.transform in ("normal","90","180","270","flipped","flipped-90","flipped-180","flipped-270")
        for o in s.outputs
    ) and len(set(o.name for o in s.outputs))==len(s.outputs) and valid_mapping(s.device.mapping,s.outputs) and (s.device.matrix is None or valid_matrix(s.device.matrix))

def same_matrix(a,b):
    if a is None or b is None:return a is b
    return len(a)==len(b)==6 and all(abs(x-y)<=1e-5 for x,y in zip(a,b))

class Guardian:
    def __init__(self, transport:Transport, clock=time.monotonic):
        self.transport=transport
        self.clock=clock
    def _deadline(self):return self.clock()+2
    def _readback(self,prior,after,mapping,matrix):
        return valid_snapshot(after) and prior.session==after.session and prior.outputs==after.outputs and prior.device.identifier==after.device.identifier and prior.device.incarnation==after.device.incarnation and after.device.generation>prior.device.generation and after.device.mapping==mapping and same_matrix(after.device.matrix,matrix)
    def run(self,draft,mapping,matrix,decisions,notify):
        if not valid_snapshot(draft) or not valid_mapping(mapping,draft.outputs) or (matrix is not None and not valid_matrix(matrix)):
            return Result("invalid-or-unverified-draft")
        if matrix is not None and draft.device.matrix is None:return Result("calibration-unsupported")
        if matrix is None:matrix=draft.device.matrix
        if mapping==draft.device.mapping and same_matrix(matrix,draft.device.matrix):return Result("unchanged")
        try:
            before=self.transport.read(draft.device.identifier,self._deadline())
        except (OSError,ValueError,TimeoutError):return Result("read-unavailable")
        if before!=draft:return Result("stale-draft")
        try:
            preview=self.transport.apply(before,mapping,matrix,self._deadline())
        except (OSError,ValueError,TimeoutError):return Result("apply-unverified")
        if preview is None:return Result("apply-refused")
        if not self._readback(before,preview,mapping,matrix):return Result("apply-unverified")
        deadline=self.clock()+15
        try:
            notify(Result("previewing",deadline)); choice=decisions.wait(deadline)
        except (OSError,ValueError,TimeoutError):choice="disconnected"
        try:
            now=self.transport.read(draft.device.identifier,self._deadline())
        except (OSError,ValueError,TimeoutError):return Result("rollback-unverified")
        if now!=preview:return Result("external-change")
        if choice=="keep" and self.clock()<deadline:return Result("kept")
        try:
            restored=self.transport.apply(preview,before.device.mapping,before.device.matrix,self._deadline())
        except (OSError,ValueError,TimeoutError):return Result("rollback-unverified")
        if not self._readback(preview,restored,before.device.mapping,before.device.matrix):return Result("rollback-unverified")
        return Result("reverted")
