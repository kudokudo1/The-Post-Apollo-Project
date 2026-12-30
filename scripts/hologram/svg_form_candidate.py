"""Strict one-file SVG subset into editable data-only Canvas Form contours.

No SVG runtime, DTD, entity declaration, URL, stylesheet, script, foreign
content or unsupported fallback. Explicit file chooser owns selection.
"""
import hashlib
import json
import math
import os
from pathlib import Path
import re
import stat
from contextlib import ExitStack
import xml.etree.ElementTree as ET

import vector_contour_contract as vector
import profile_store_candidate as owner

MAX_BYTES = 64 * 1024
MAX_ELEMENTS = 40
MAX_DEPTH = 8
MAX_PARTS = 6
SVG = "{http://www.w3.org/2000/svg}"
NUM = r"[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?"
TOKEN = re.compile(NUM + r"|[MmLlHhVvQqCcZz]")
COLORS = {"black": "#000000", "white": "#FFFFFF", "red": "#FF0000",
          "green": "#008000", "blue": "#0000FF", "yellow": "#FFFF00",
          "cyan": "#00FFFF", "magenta": "#FF00FF", "lime": "#00FF00",
          "orange": "#FFA500", "purple": "#800080", "gray": "#808080",
          "grey": "#808080", "navy": "#000080", "teal": "#008080",
          "silver": "#C0C0C0", "maroon": "#800000", "olive": "#808000",
          "aqua": "#00FFFF", "fuchsia": "#FF00FF"}
BASE_ATTR = {"id", "fill", "fill-rule", "fill-opacity", "opacity", "transform"}
SHAPE_ATTR = {"path": {"d"}, "rect": {"x", "y", "width", "height", "rx", "ry"},
              "circle": {"cx", "cy", "r"}, "ellipse": {"cx", "cy", "rx", "ry"},
              "polygon": {"points"}}
IDENTITY = (1.0, 1.0, 0.0, 0.0)


def need(condition, reason):
    owner.require(condition, reason)


def number(text, default=None):
    if text is None:
        need(default is not None, "MISSING_SVG_NUMBER")
        return default
    need(type(text) is str and len(text) <= 48 and re.fullmatch(NUM, text.strip()), "INVALID_SVG_NUMBER")
    value = float(text)
    need(math.isfinite(value) and abs(value) <= 1_000_000, "SVG_NUMBER_BOUNDS")
    return value


def tokens(text, pattern):
    need(type(text) is str and 0 < len(text) <= MAX_BYTES, "INVALID_SVG_PATH")
    out, end = [], 0
    for match in pattern.finditer(text):
        need(re.fullmatch(r"[\s,]*", text[end:match.start()]), "UNSUPPORTED_SVG_SYNTAX")
        out.append(match.group())
        end = match.end()
        need(len(out) <= 1800, "SVG_TOKEN_LIMIT")
    need(out and re.fullmatch(r"[\s,]*", text[end:]), "UNSUPPORTED_SVG_SYNTAX")
    return out


def numbers(text):
    return [number(t) for t in tokens(text, re.compile(NUM))]


def multiply(a, b):
    return (a[0] * b[0], a[1] * b[1], a[0] * b[2] + a[2], a[1] * b[3] + a[3])


def transform(text):
    result = IDENTITY
    if text is None:
        return result
    end = 0
    for m in re.finditer(r"([A-Za-z]+)\s*\(([^()]*)\)", text):
        need(re.fullmatch(r"[\s,]*", text[end:m.start()]), "UNSUPPORTED_SVG_TRANSFORM")
        kind, args = m.group(1), numbers(m.group(2))
        if kind == "translate" and len(args) in (1, 2):
            t = (1.0, 1.0, args[0], args[1] if len(args) == 2 else 0.0)
        elif kind == "scale" and len(args) in (1, 2):
            t = (args[0], args[-1], 0.0, 0.0)
        elif kind == "matrix" and len(args) == 6 and args[1] == 0 and args[2] == 0:
            t = (args[0], args[3], args[4], args[5])
        else:
            raise owner.Rejected("UNSUPPORTED_SVG_TRANSFORM")
        need(t[0] > 0 and t[1] > 0, "UNSUPPORTED_SVG_TRANSFORM")
        result = multiply(result, t)
        need(all(math.isfinite(n) and abs(n) <= 1_000_000 for n in result), "SVG_TRANSFORM_BOUNDS")
        end = m.end()
    need(end and re.fullmatch(r"[\s,]*", text[end:]), "UNSUPPORTED_SVG_TRANSFORM")
    return result


def paint(attrs, inherited, group=False):
    out = dict(inherited)
    if "fill" in attrs:
        value = attrs["fill"].strip().lower()
        if re.fullmatch(r"#[0-9a-f]{3}", value):
            value = "#" + "".join(c * 2 for c in value[1:])
        value = COLORS.get(value, value)
        need(re.fullmatch(r"#[0-9a-fA-F]{6}", value), "UNSUPPORTED_SVG_FILL")
        out["color"] = value.upper()
    if "fill-rule" in attrs:
        need(attrs["fill-rule"] in ("evenodd", "nonzero"), "UNSUPPORTED_SVG_FILL_RULE")
        out["fillRule"] = attrs["fill-rule"]
    if "fill-opacity" in attrs:
        out["fillOpacity"] = number(attrs["fill-opacity"])
    opacity = number(attrs.get("opacity"), 1)
    need(0 < opacity <= 1 and 0 < out["fillOpacity"] <= 1, "UNSUPPORTED_SVG_OPACITY")
    need(not group or opacity == 1, "UNSUPPORTED_SVG_GROUP_OPACITY")
    out["opacity"] = round(opacity * out["fillOpacity"] * 1000)
    need(out["opacity"] >= 1, "UNSUPPORTED_SVG_OPACITY")
    return out


def parse_path(text):
    src = tokens(text, TOKEN)
    output = []
    i = 0
    command = None
    x = y = sx = sy = 0.0
    opened = False
    draws = 0
    arity = {"M": 2, "L": 2, "H": 1, "V": 1, "Q": 4, "C": 6}
    while i < len(src):
        if src[i].isalpha():
            command = src[i]
            i += 1
            if command.upper() == "Z":
                need(opened and draws, "OPEN_OR_EMPTY_SVG_CONTOUR")
                output.append(("Z",))
                x, y = sx, sy
                opened = False
                command = None
                continue
        need(command is not None and command.upper() in arity, "UNSUPPORTED_SVG_PATH_COMMAND")
        op = command.upper()
        count = arity[op]
        need(i + count <= len(src) and not any(t.isalpha() for t in src[i:i+count]), "INVALID_SVG_PATH")
        args = [number(t) for t in src[i:i+count]]
        i += count
        rel = command.islower()
        if op == "M":
            need(not opened, "OPEN_OR_EMPTY_SVG_CONTOUR")
            x, y = args[0] + (x if rel else 0), args[1] + (y if rel else 0)
            sx, sy = x, y
            opened, draws = True, 0
            output.append(("M", x, y))
            command = "l" if rel else "L"
        else:
            need(opened, "INVALID_SVG_PATH")
            if op == "H":
                x = args[0] + (x if rel else 0)
                output.append(("L", x, y))
            elif op == "V":
                y = args[0] + (y if rel else 0)
                output.append(("L", x, y))
            else:
                points = tuple(a + ((x if j % 2 == 0 else y) if rel else 0)
                               for j, a in enumerate(args))
                x, y = points[-2:]
                output.append((op, *points))
            draws += 1
        need(len(output) < vector.MAX_COMMANDS, "SVG_COMMAND_LIMIT")
    need(output and not opened, "OPEN_OR_EMPTY_SVG_CONTOUR")
    return output, None


def primitive(tag, a):
    get = lambda k, d=None: number(a.get(k), d)
    if tag == "path":
        return parse_path(a.get("d"))
    if tag == "polygon":
        p = numbers(a.get("points"))
        need(len(p) >= 6 and len(p) % 2 == 0 and len(p) // 2 + 1 <= vector.MAX_COMMANDS, "INVALID_SVG_POLYGON")
        return [("M" if j == 0 else "L", p[j], p[j+1]) for j in range(0,len(p),2)] + [("Z",)], None
    if tag == "rect":
        x,y,w,h = get("x",0),get("y",0),get("width"),get("height")
        need(w>0 and h>0, "INVALID_SVG_RECT")
        rx=get("rx",get("ry",0));ry=get("ry",rx)
        need(rx>=0 and ry>=0, "INVALID_SVG_RECT")
        rx,ry=min(rx,w/2),min(ry,h/2)
        if rx==0 or ry==0:
            return [("M",x,y),("L",x+w,y),("L",x+w,y+h),("L",x,y+h),("Z",)], (x,y,x+w,y+h)
        return [("M",x+rx,y),("L",x+w-rx,y),("A",rx,ry,0,1,x+w,y+ry),
                ("L",x+w,y+h-ry),("A",rx,ry,0,1,x+w-rx,y+h),("L",x+rx,y+h),
                ("A",rx,ry,0,1,x,y+h-ry),("L",x,y+ry),("A",rx,ry,0,1,x+rx,y),("Z",)],(x,y,x+w,y+h)
    cx,cy=get("cx",0),get("cy",0)
    rx=get("r") if tag=="circle" else get("rx")
    ry=rx if tag=="circle" else get("ry")
    need(rx>0 and ry>0,"INVALID_SVG_ELLIPSE")
    return [("M",cx-rx,cy),("A",rx,ry,0,1,cx+rx,cy),
            ("A",rx,ry,0,1,cx-rx,cy),("Z",)],(cx-rx,cy-ry,cx+rx,cy+ry)


def map_command(row,t):
    op,*v=row
    x=lambda n:n*t[0]+t[2]
    y=lambda n:n*t[1]+t[3]
    if op=="Z":return row
    if op=="A":return (op,v[0]*t[0],v[1]*t[1],v[2],v[3],x(v[4]),y(v[5]))
    return (op,*(x(n) if j%2==0 else y(n) for j,n in enumerate(v)))


def read_svg(path):
    """Explicit local chosen path only; pin one regular inode, never follow links."""
    need(type(path) is str and 0 < len(path) <= 4096 and path.startswith("/")
         and not path.startswith("//") and path == os.path.normpath(path)
         and path != "/" and "\x00" not in path, "INVALID_LOCAL_SVG_PATH")
    try:
        with ExitStack() as stack:
            fd=os.open("/",os.O_DIRECTORY|os.O_RDONLY);stack.callback(os.close,fd)
            parts=Path(path).parts[1:]
            for part in parts[:-1]:
                fd=os.open(part,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=fd)
                stack.callback(os.close,fd)
            pinned=os.open(parts[-1],os.O_PATH|os.O_NOFOLLOW,dir_fd=fd);stack.callback(os.close,pinned)
            before=os.fstat(pinned)
            need(stat.S_ISREG(before.st_mode) and before.st_nlink==1 and 0<before.st_size<=MAX_BYTES,"UNSAFE_SVG_FILE")
            read_fd=os.open(f"/proc/self/fd/{pinned}",os.O_RDONLY|os.O_NONBLOCK)
            stream=stack.enter_context(os.fdopen(read_fd,"rb"))
            stamp=lambda s:(s.st_dev,s.st_ino,s.st_size,s.st_mtime_ns,s.st_ctime_ns,s.st_nlink)
            need(stamp(os.fstat(stream.fileno()))==stamp(before),"SVG_FILE_CHANGED")
            raw=stream.read(MAX_BYTES+1)
            need(len(raw)==before.st_size and stamp(os.fstat(stream.fileno()))==stamp(before),"SVG_FILE_CHANGED")
            return raw
    except OSError:
        raise owner.Rejected("SVG_FILE_UNAVAILABLE") from None


def make_shape(index,commands,bbox,style,digest,view):
    vx,vy,vw,vh=view
    # Common page transform; carry a padded per-part editable rectangle
    # around smaller native geometry without changing relative composition.
    scale=min(638/vw,418/vh)
    t=(scale,scale,-(vx+vw/2)*scale,-(vy+vh/2)*scale)
    x0,y0,x1,y1=bbox
    need(x1>x0 and y1>y0 and x0>=vx-1e-7 and y0>=vy-1e-7
         and x1<=vx+vw+1e-7 and y1<=vy+vh+1e-7,"SVG_CONTOUR_OUTSIDE_VIEWBOX")
    a,b,c,d=x0*scale+t[2],y0*scale+t[3],x1*scale+t[2],y1*scale+t[3]
    cx,cy=round((a+c)/2),round((b+d)/2)
    w=max(80,math.ceil(2*max(cx-a,c-cx)));h=max(60,math.ceil(2*max(cy-b,d-cy)))
    need(w<=640 and h<=420,"SVG_FORM_DIMENSION_LIMIT")
    local=(scale*vector.GRID/w,scale*vector.GRID/h,
           (t[2]-cx+w/2)*vector.GRID/w,(t[3]-cy+h/2)*vector.GRID/h)
    out=[]
    for row in commands:
        mapped=map_command(row,local)
        # Rounded numerical grid only; never clamp beyond a tiny epsilon.
        out.append([mapped[0],*(round(n) for n in mapped[1:])])
    v={"version":1,"commands":out,"fillRule":style["fillRule"],"color":style["color"],
       "opacity":style["opacity"],"sourceSha256":digest,"sourcePart":index+1}
    need(vector.validate(v),"SVG_VECTOR_BOUNDS")
    return {"id":"base" if index==0 else f"shape-{index}","logicalWidth":w,"logicalHeight":h,
            "centerX":cx,"centerY":cy,"cornerRadius":0,"chamferCut":0,"lastRadius":24,"lastChamfer":24,
            "ellipse":False,"polygonSides":0,"lastPolygonSides":6,"starPoints":0,"lastStarPoints":4,
            "starInner":453,"starCurved":True,"appliedTexture":None,"textureEnabled":False,
            "positiveLayers":[],"selectedPositiveId":"base","negativeHoles":[],"selectedNegativeId":"",
            "format":None,"vectorContour":v}


def candidate(raw):
    need(type(raw) is bytes and 0<len(raw)<=MAX_BYTES,"SVG_FILE_SIZE")
    try:
        text=raw.decode("utf-8-sig")
    except UnicodeError:
        raise owner.Rejected("SVG_ENCODING") from None
    # Reject declarations/processing instructions before invoking XML parser.
    text_no_decl=re.sub(r"^\s*<\?xml\s+[^?]*\?>","",text,count=1)
    need(not re.search(r"<!\s*(?:DOCTYPE|ENTITY)|<\?",text_no_decl,re.I),"UNSAFE_SVG_XML")
    try:
        root=ET.fromstring(text)
    except ET.ParseError:
        raise owner.Rejected("INVALID_SVG_XML") from None
    need(root.tag==SVG+"svg","INVALID_SVG_ROOT")
    need(set(root.attrib)<=BASE_ATTR|{"viewBox","width","height","version"},"UNSUPPORTED_SVG_ATTRIBUTE")
    def dimension(value):
        return number(value.strip().removesuffix("px")) if value is not None else None
    width,height=dimension(root.get("width")),dimension(root.get("height"))
    need((width is None or width>0) and (height is None or height>0),"INVALID_SVG_VIEWPORT")
    if "viewBox" in root.attrib:
        view=numbers(root.attrib["viewBox"])
        need(len(view)==4 and view[2]>0 and view[3]>0,"INVALID_SVG_VIEWBOX")
    else:
        need(width is not None and height is not None,"MISSING_SVG_VIEWBOX")
        view=[0,0,width,height]
        need(view[2]>0 and view[3]>0,"INVALID_SVG_VIEWBOX")
    digest=hashlib.sha256(raw).hexdigest()
    parts=[];count=0;total=0
    def visit(node,t,style,depth):
        nonlocal count,total
        count+=1
        need(count<=MAX_ELEMENTS and depth<=MAX_DEPTH,"SVG_STRUCTURE_LIMIT")
        need((node.text is None or not node.text.strip()) and (node.tail is None or not node.tail.strip()),"UNSUPPORTED_SVG_TEXT")
        tag=node.tag.removeprefix(SVG) if node.tag.startswith(SVG) else ""
        group=tag in ("svg","g")
        allowed=BASE_ATTR|({"viewBox","width","height","version"} if tag=="svg" else set() if group else SHAPE_ATTR.get(tag,set()))
        need(tag in SHAPE_ATTR or tag=="g" or tag=="svg" and depth==0,"UNSUPPORTED_SVG_ELEMENT")
        need(set(node.attrib)<=allowed,"UNSUPPORTED_SVG_ATTRIBUTE")
        t=multiply(t,transform(node.get("transform")));style=paint(node.attrib,style,group)
        if group:
            for child in node:visit(child,t,style,depth+1)
            return
        need(not len(node),"UNSUPPORTED_SVG_CHILD")
        commands,bbox=primitive(tag,node.attrib)
        commands=[map_command(r,t) for r in commands]
        if bbox is None:
            pts=[(r[i],r[i+1]) for r in commands if r[0]!="Z" for i in range(1,len(r),2)]
            bbox=(min(x for x,y in pts),min(y for x,y in pts),max(x for x,y in pts),max(y for x,y in pts))
        else:
            bbox=(bbox[0]*t[0]+t[2],bbox[1]*t[1]+t[3],bbox[2]*t[0]+t[2],bbox[3]*t[1]+t[3])
        total+=len(commands)
        need(len(parts)<MAX_PARTS and total<=vector.MAX_TOTAL_COMMANDS,"SVG_FORM_COMPLEXITY_LIMIT")
        parts.append(make_shape(len(parts),commands,bbox,style,digest,view))
    visit(root,IDENTITY,{"color":"#000000","fillRule":"nonzero","fillOpacity":1,"opacity":1000},0)
    need(bool(parts),"SVG_NO_EDITABLE_PARTS")
    doc={"kind":"hologram-canvas-form","version":1,"id":"canvas-draft","revision":0,
         "assembly":{"shapes":parts,"selectedShapeId":"base","nextShape":len(parts),
                     "nextPositiveLayer":1,"nextNegativeHole":1,"ingredients":[]}}
    owner.form_contract.normalize(doc,owner,False)
    return {"version":1,"sourceSha256":digest,"assembly":doc["assembly"]}
