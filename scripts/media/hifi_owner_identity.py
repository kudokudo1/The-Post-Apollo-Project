"""Linux process-birth check shared by the foreground Hi-Fi owner and CLI."""
import os
from pathlib import Path
import re
import socket
import struct


def birth_ticks(pid: int) -> int:
    fields = Path(f"/proc/{pid}/stat").read_text(encoding="utf-8").rpartition(")")[2].split()
    if len(fields) <= 19 or not fields[19].isdigit() or int(fields[19]) < 1:
        raise RuntimeError("No current process birth identity")
    return int(fields[19])


def verify_socket_peer(conn: socket.socket, token: str) -> None:
    parts = re.fullmatch(r"([1-9][0-9]{0,9}):([1-9][0-9]{0,19})", token)
    if parts is None:
        raise RuntimeError("Invalid dedicated Hi-Fi owner identity")
    pid, birth = map(int, parts.groups())
    actual_pid, uid, _ = struct.unpack("3i", conn.getsockopt(socket.SOL_SOCKET,
        socket.SO_PEERCRED, struct.calcsize("3i")))
    if pid <= 1 or actual_pid != pid or uid != os.getuid() or birth_ticks(pid) != birth:
        raise RuntimeError("Dedicated Hi-Fi owner identity changed")
