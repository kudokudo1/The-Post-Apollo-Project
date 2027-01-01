"""Decode a selection-only local file URI from Credenza, never open a file."""
from urllib.parse import urlsplit, unquote_to_bytes

def local_path(uri):
    if not isinstance(uri,str) or len(uri)>4096 or not uri.startswith("file:///"):
        raise ValueError("LOCAL FILE URI REQUIRED")
    if any(ord(c)<32 or ord(c)==127 for c in uri) or "?" in uri or "#" in uri:
        raise ValueError("INVALID LOCAL URI")
    parts=urlsplit(uri)
    if parts.scheme!="file" or parts.netloc or parts.query or parts.fragment or not parts.path.startswith("/"):
        raise ValueError("INVALID LOCAL URI")
    if parts.path=="/":return "/"
    out=[]
    for segment in parts.path[1:].split("/"):
        if not segment:raise ValueError("INVALID LOCAL URI")
        # Reject malformed escapes before decoding each segment; an encoded
        # separator is never a pathname component.
        import re
        if re.search(r"%(?![0-9a-fA-F]{2})",segment):raise ValueError("INVALID LOCAL URI")
        name=unquote_to_bytes(segment).decode("utf-8","strict")
        if name in (".","..") or "/" in name or any(ord(c)<32 or ord(c)==127 for c in name):
            raise ValueError("INVALID LOCAL URI")
        out.append(name)
    result="/"+"/".join(out)
    if len(result.encode("utf-8"))>4096:raise ValueError("LOCAL PATH TOO LONG")
    return result

def selected_path_from_stdin(stream=None):
    """One bounded private selection frame, never echo path or contents."""
    import json,sys
    stream=sys.stdin.buffer if stream is None else stream
    raw=stream.readline(16385)
    if not raw.endswith(b"\n") or len(raw)>16384:
        raise ValueError("INVALID SELECTION FRAME")
    value=json.loads(raw)
    if not isinstance(value,dict) or set(value)!={"uri"}:
        raise ValueError("INVALID SELECTION FRAME")
    return local_path(value["uri"])
