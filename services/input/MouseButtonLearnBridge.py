#!/usr/bin/env python3
"""One explicit private SwayPX learn receipt. No raw stream or actuation."""
import json,os,re,socket,struct,sys
HEADER=struct.Struct("=6sII");MAGIC=b"i3-ipc";INPUTS=100;LEARN=103;EVENT=(1<<31)|23
MAX_FRAME=2*1024*1024
def send(sock,kind,payload=None):
    raw=b"" if payload is None else json.dumps(payload,separators=(",",":")).encode()
    if len(raw)>1024:raise ValueError("bounds")
    sock.sendall(HEADER.pack(MAGIC,len(raw),kind)+raw)
def exact(sock,size):
    data=bytearray()
    while len(data)<size:
        part=sock.recv(size-len(data))
        if not part:raise EOFError()
        data.extend(part)
    return data
def read(sock):
    magic,length,kind=HEADER.unpack(exact(sock,HEADER.size))
    if magic!=MAGIC or not 0<length<=MAX_FRAME:raise ValueError("frame")
    return kind,json.loads(exact(sock,length))
def allowed(kind,code):
    return type(code) is int and (275<=code<=279 if kind=="pointer" else kind=="keyboard" and (
        2<=code<=13 or 16<=code<=27 or 30<=code<=41 or 44<=code<=53 or 59<=code<=68 or 71<=code<=83 or code in (87,88) or 183<=code<=194))
def capture(sock,identifier,expected,kind):
    if not re.fullmatch(r"[A-Za-z0-9_.:+-]{1,160}",identifier) or not 0<expected<2**53 or kind not in ("pointer","keyboard"):raise ValueError("request")
    send(sock,INPUTS);typ,rows=read(sock)
    if typ!=INPUTS or not isinstance(rows,list) or len(rows)>512:raise ValueError("inventory")
    matches=[x for x in rows if isinstance(x,dict) and x.get("identifier")==identifier]
    if len(matches)!=1 or matches[0].get("type")!=kind or matches[0].get("post_apollo_mouse_learn")!={"incarnation":expected}:return {"status":"refused"}
    send(sock,LEARN,{"op":"learn","device":identifier,"incarnation":expected})
    typ,reply=read(sock)
    if typ!=LEARN or reply!={"success":True,"incarnation":expected}:return {"status":"refused"}
    sock.settimeout(12)
    typ,receipt=read(sock)
    if typ!=EVENT or not isinstance(receipt,dict) or receipt.get("version")!=1 or receipt.get("incarnation")!=expected:raise ValueError("receipt")
    event=receipt.get("event")
    if event in ("expired","revoked") and set(receipt)=={"version","event","incarnation"}:return {"status":event}
    if event=="learned" and set(receipt)=={"version","event","incarnation","kind","code"} and receipt.get("kind")==kind and allowed(kind,receipt.get("code")):
        return {"status":"learned","incarnation":expected,"kind":kind,"code":receipt["code"]}
    raise ValueError("invalid receipt")
if __name__=="__main__":
    try:
        if len(sys.argv)!=4:raise ValueError("arguments")
        with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as sock:
            sock.settimeout(2);sock.connect(os.environ["SWAYSOCK"])
            result=capture(sock,sys.argv[1],int(sys.argv[2]),sys.argv[3])
    except (ValueError,OSError,KeyError,EOFError,TypeError,OverflowError):result={"status":"unavailable"}
    print(json.dumps(result,separators=(",",":")))
