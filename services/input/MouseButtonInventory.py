#!/usr/bin/env python3
"""Read-only, capability-checked physical mouse endpoint/Sway join."""
import json
import re
import sys
from pathlib import Path
from collections import Counter
sys.path.insert(0,str(Path(__file__).resolve().parent))
from HardwareInventory import inventory,bitmap_codes
from SwayScrollControl import run_sway
ID=re.compile(r"[A-Za-z0-9_.:+-]{1,160}\Z")
# Deliberately exclude Escape, standard primary/middle clicks, modifiers,
# power/sleep and system-control keys. No arbitrary text/macros.
KEYS=set(range(2,14))|set(range(16,28))|set(range(30,42))|set(range(44,54))|set(range(59,69))|set(range(71,84))|{87,88}|set(range(183,195))
BUTTONS={275:"BTN_SIDE",276:"BTN_EXTRA",277:"BTN_FORWARD",278:"BTN_BACK",279:"BTN_TASK"}
def join(hw,inputs):
    if hw.get("status")!="ok" or not isinstance(inputs,list) or len(inputs)>512:
        raise ValueError("unverified inventory")
    groups=[g for g in hw.get("groups",[]) if g.get("transport")=="usb" and "pointer-capable" in g.get("categories",[])]
    def key(g):return json.dumps([g["vendor"],g["product"],g["name"]],separators=(",",":"),ensure_ascii=True)
    group_counts=Counter(key(g) for g in groups)
    counts=Counter(d.get("identifier") for d in inputs if isinstance(d,dict))
    result=[]
    for g in groups:
        k=key(g);rows=[]
        for d in inputs:
            if not isinstance(d,dict) or d.get("type") not in ("pointer","keyboard"):continue
            ident=d.get("identifier","");name=d.get("name","")
            if not isinstance(ident,str) or not ID.fullmatch(ident) or not isinstance(name,str):continue
            try:vendor,product,_=ident.split(":",2);same=(int(vendor)==int(g["vendor"],16) and int(product)==int(g["product"],16))
            except (ValueError,TypeError):continue
            if not same:continue
            endpoints=[e for e in g["endpoints"] if e.get("name")==name]
            if not endpoints:continue
            kind=d["type"];codes=[]
            if counts[ident]==1 and group_counts[k]==1 and len(endpoints)==1:
                e=endpoints[0];caps=set(e.get("capabilities",[]))
                if kind=="keyboard" and caps&{"keyboard","key"} or kind=="pointer" and caps&{"mouse","touchpad","trackball","pointingstick"}:
                    known=bitmap_codes(e["kernel_capabilities"]["key"])
                    codes=sorted(known & (KEYS if kind=="keyboard" else BUTTONS.keys()))
            receipt=d.get("post_apollo_mouse_learn");inc=receipt.get("incarnation") if isinstance(receipt,dict) else 0
            if type(inc) is not int or not 0<inc<2**53 or not codes:inc=0
            rows.append({"identifier":ident,"name":name[:100],"kind":kind,"codes":codes,"unique":counts[ident]==1 and group_counts[k]==1 and len(endpoints)==1,"incarnation":inc})
        result.append({"key":k,"name":g["name"][:100],"endpoints":rows,"unique":group_counts[k]==1})
    return result
if __name__=="__main__":
    try:
        groups=join(inventory(),json.loads(run_sway(["-t","get_inputs","-r"])))
        output={"version":1,"status":"ready","groups":groups}
    except Exception:output={"version":1,"status":"unavailable","groups":[]}
    print(json.dumps(output,separators=(",",":"),ensure_ascii=True))
