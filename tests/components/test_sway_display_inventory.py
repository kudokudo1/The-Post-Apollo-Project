"""No real sockets or writes; exercise the fixed GET_OUTPUTS transport."""
import json
from pathlib import Path
from unittest.mock import patch

namespace = {"__name__": "inventory_test"}
source = Path(__file__).resolve().parents[2] / "services/display/SwayDisplayInventory.py"
exec(compile(source.read_text(), str(source), "exec"), namespace)
header = namespace["HEADER"]
sample = {"name": "DP-5", "active": True, "scale": 1.25,
          "rect": {"x": -100, "y": 50, "width": 1536, "height": 864},
          "current_mode": {"width": 1920, "height": 1080, "refresh": 60000},
          "modes": [{"width": 1920, "height": 1080, "refresh": 60000}]}

class Endpoint:
    def __init__(self, kind=3, payload=None):
        payload = json.dumps(payload if payload is not None else [sample]).encode()
        self.data = header.pack(b"i3-ipc", len(payload), kind) + payload
        self.sent = []
    def __enter__(self): return self
    def __exit__(self, *_): pass
    def settimeout(self, timeout): assert timeout > 0
    def connect(self, path): assert path == "fake"
    def sendall(self, message): self.sent.append(message)
    def recv(self, count):
        count = min(5, count)
        data, self.data = self.data[:count], self.data[count:]
        return data

def probe(endpoint):
    with patch.object(namespace["socket"], "socket", return_value=endpoint):
        try:
            return namespace["observe"]("fake")
        finally:
            assert endpoint.sent == [header.pack(b"i3-ipc", 0, 3)]

result = probe(Endpoint())
assert result == [{"name": "DP-5", "scale": 1.25,
                   "rect": sample["rect"], "currentMode": sample["current_mode"],
                   "modes": sample["modes"]}]
for bad in (Endpoint(kind=0), Endpoint(payload=[sample, sample]),
            Endpoint(payload=[dict(sample, name="DP-5; output * disable")]),
            Endpoint(payload=[dict(sample, modes=[{"width": True}])])):
    try:
        probe(bad)
    except ValueError:
        pass
    else:
        raise AssertionError("invalid inventory was accepted")
print("Sway display inventory: fragmented read, exact opcode, four refusals PASS")
