"""Compile approved V34 SVG for Qt SVG: subtract occluders and slots to real paths."""
import sys,re,xml.etree.ElementTree as ET
from PySide6.QtGui import QPainterPath,QPainterPathStroker,QTransform
from PySide6.QtCore import Qt,QRectF
NS='http://www.w3.org/2000/svg'; ET.register_namespace('',NS)
def tag(n): return '{'+NS+'}'+n
def path(s):
    tokens=re.findall(r'[MLQCHVZ]|[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?',s)
    p=QPainterPath(); i=0
    while i<len(tokens):
        c=tokens[i]; i+=1
        def n():
            nonlocal i
            a=float(tokens[i]); i+=1; return a
        if c=='M':p.moveTo(n(),n())
        elif c=='L':p.lineTo(n(),n())
        elif c=='Q':p.quadTo(n(),n(),n(),n())
        elif c=='C':p.cubicTo(n(),n(),n(),n(),n(),n())
        elif c=='H':p.lineTo(n(),p.currentPosition().y())
        elif c=='V':p.lineTo(p.currentPosition().x(),n())
        elif c=='Z':p.closeSubpath()
        else:raise ValueError(c)
    return p
def pathdata(p):
    out=[];i=0
    while i<p.elementCount():
        e=p.elementAt(i)
        if e.isMoveTo():out.append(f'M {e.x:.5f} {e.y:.5f}')
        elif e.isLineTo():out.append(f'L {e.x:.5f} {e.y:.5f}')
        elif e.type==QPainterPath.ElementType.CurveToElement:
            e2=p.elementAt(i+1);e3=p.elementAt(i+2)
            out.append(f'C {e.x:.5f} {e.y:.5f} {e2.x:.5f} {e2.y:.5f} {e3.x:.5f} {e3.y:.5f}');i+=2
        else:raise ValueError(e.type)
        i+=1
    return ' '.join(out)
r=ET.parse(sys.argv[1]).getroot()
defs=r.find(tag('defs'));g=r.find(tag('g'))
slots=defs.find('.//'+tag('path')).get('d').split(' Z ',1)[1]
cut=path(slots);cut.setFillRule(Qt.OddEvenFill)
r.remove(defs);g.attrib.pop('clip-path')
# Dark fills are negative-space occluders: remove their area from earlier ink,
# rather than painting a dark pigment on the button background.
scale=QTransform.fromScale(24,24);unscale=QTransform.fromScale(1/24,1/24)
def sub(a,b):return unscale.map(scale.map(a).subtracted(scale.map(b)))
def union(a,b):return unscale.map(scale.map(a).united(scale.map(b)))
count=0
for el in list(g)[::-1]:
    if el.tag==tag('path'): p=path(el.get('d'))
    elif el.tag==tag('circle'):
        p=QPainterPath();cx,cy,ra=map(float,[el.get('cx'),el.get('cy'),el.get('r')]);p.addEllipse(QRectF(cx-ra,cy-ra,2*ra,2*ra))
    else:raise ValueError(el.tag)
    p.setFillRule(Qt.OddEvenFill if el.get('fill-rule')=='evenodd' else Qt.WindingFill)
    fill=el.get('fill','none');stroke=el.get('stroke','none')
    dark=fill.upper()=='#151522'
    painted=[]
    if fill!='none' and not dark:painted.append((p,fill,el.get('fill-opacity','1')))
    if stroke!='none':
        stroker=QPainterPathStroker();stroker.setWidth(float(el.get('stroke-width','1')))
        stroker.setCapStyle(Qt.RoundCap);stroker.setJoinStyle(Qt.RoundJoin)
        painted.append((stroker.createStroke(p),stroke,el.get('stroke-opacity','1')))
    if dark or any(shape.intersects(cut) for shape,_,_ in painted):
        idx=list(g).index(el);g.remove(el)
        for shape,color,opacity in painted:
            clipped=sub(shape,cut) if shape.intersects(cut) else shape
            if clipped.isEmpty():continue
            node=ET.Element(tag('path'),{'d':pathdata(clipped),'fill':color,'stroke':'none','fill-rule':'evenodd' if clipped.fillRule()==Qt.OddEvenFill else 'nonzero'})
            if opacity!='1':node.set('fill-opacity',opacity)
            g.insert(idx,node);idx+=1
        count+=1
    if dark:cut=union(cut,p)
r.set("viewBox","18 -15 77 128");r.set("width","77");r.set("height","128")
ET.ElementTree(r).write(sys.argv[2],encoding='utf-8',xml_declaration=True)
print('converted',count,'intersecting or negative-space painted paths')
