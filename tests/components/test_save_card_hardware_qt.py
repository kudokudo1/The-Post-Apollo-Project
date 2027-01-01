"""Native physical housing witness. No storage grant or mounted device."""
import os
from pathlib import Path
import tempfile
import shutil
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    base=Path(t); (base/"components").mkdir(); (base/"assets/icons").mkdir(parents=True)
    for name in ("SaveCardHardware.qml","GohuText.qml"):
        shutil.copy(ROOT/"components"/name,base/"components"/name)
    shutil.copy(ROOT/"assets/icons/save-card.svg",base/"assets/icons/save-card.svg")
    # Native control render removes ONLY the marked pin/shadow stack,
    # retaining the exact production housing and inset/bevel drawing.
    source=(base/"components/SaveCardHardware.qml").read_text()
    a=source.index("// BEGIN CONTACT POCKET STACK")
    b=source.index("// END CONTACT POCKET STACK",a)
    (base/"components/BlankCard.qml").write_text(source[:a]+source[b:])
    qml=base/"components/native.qml"
    qml.write_text("""import QtQuick
Rectangle {
  width:980;height:250;color:"#111019"
  SaveCardHardware { objectName:"card";x:10;y:10;width:180;height:228;assignedLabel:"STORAGE" }
  SaveCardHardware { objectName:"rear";x:250;y:10;width:180;height:228;rearFace:true }
  Rectangle{x:440;y:10;width:180;height:228;color:"black";SaveCardHardware{width:180;height:228;rearFace:true}}
  Rectangle{x:620;y:10;width:180;height:228;color:"white";SaveCardHardware{width:180;height:228;rearFace:true}}
  BlankCard{x:800;y:10;width:180;height:228;rearFace:true}
  SaveCardHardware { objectName:"small";x:190;y:10;width:60;height:76;assignedLabel:"SD" }
}""")
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(qml)))
    assert view.status()==QQuickView.Ready,view.errors()
    view.show();QTest.qWait(200);image=view.grabWindow()
    root=view.rootObject()
    # Face SVG and assigned label remain loaded with canonical dimensions.
    from PySide6.QtCore import QObject
    card=root.findChild(QObject,"card")
    assert card.property("faceWidth")==168 and card.property("faceHeight")==216
    assert card.findChild(QObject,"saveCardOriginalArtwork").property("source").toString().endswith("save-card.svg")
    assert card.findChild(QObject,"saveCardAssignedLabel").property("text")=="STORAGE"
    assert root.findChild(QObject,"small").property("width")==60
    # Sample blank plastic, not white printed strokes or banner. Upper
    # right light must exceed opposing lower-left on the same front.
    def light(x,y):
        return sum(sum(image.pixelColor(xx,yy).getRgb()[:3])
                   for xx in range(x-2,x+3) for yy in range(y-2,y+3))/75
    assert light(150,55)>light(44,125)+12,(light(150,55),light(44,125))
    # Contacts are gold on the actual rear chamfer edge only. No gold
    # through the opaque front, on its opposite lower edge, or on rear bottom.
    def gold(x0,y0,x1,y1):
        count=0
        for y in range(y0,y1):
            for x in range(x0,x1):
                r,g,b,_=image.pixelColor(x,y).getRgb()
                count+=r>g>b and r>74 and 8<r-g<62 and 12<g-b<65
        return count
    assert gold(28,219,168,238)==0
    assert gold(270,18,416,78)>300
    assert gold(270,200,416,238)==0
    # Nine separate reference-shaped pads, eight in a short common row
    # near the top. The first occupies the lower chamfer pocket only.
    def rearPixel(x,y): return image.pixelColor(round(250+(x-4)*3),round(10+(y-2)*3))
    def isGold(c):
        r,g,b,_=c.getRgb()
        return r>g>b and r>74 and 8<r-g<62 and 12<g-b<65
    assert isGold(rearPixel(11.8,17.8)) and not isGold(rearPixel(11.8,7.2))
    for x in (17,22.5,28,33.5,39,44.5,50,54):
        assert isGold(rearPixel(x,9.0)) and isGold(rearPixel(x,15.2))
        assert not isGold(rearPixel(x,19.0))
    for x in (19.8,25.3,30.8,36.3,41.8,47.3,52.3):
        assert not isGold(rearPixel(x,10.5)),x
    # All nine pads have an actual dark pocket margin on every side;
    # metal cannot touch or protrude through the channel edge.
    pockets=[
        (9.55,12.2,5.20,21.55),(14.72,7.00,5.28,17.16),
        (20.18,6.55,5.28,17.16),(25.64,5.85,5.28,17.16),
        (31.10,6.15,5.28,17.16),(36.56,6.08,5.28,17.16),
        (42.02,6.65,5.28,17.16),(47.48,6.20,4.90,17.16),
        (52.46,6.70,3.39,17.16)]
    for l,t,w,b in pockets:
        assert isGold(rearPixel(l+w/2,(t+b)/2))
        # Check entire perimeter samples at 1/3 design-pixel pitch,
        # not just the centre, on each pocket's dark border.
        for i in range(int((b-t)*3)):
            y=t+.10+i/3
            assert not isGold(rearPixel(l+.08,y)),(l,y)
            assert not isGold(rearPixel(l+w-.08,y)),(l+w,y)
        for i in range(int(w*3)):
            x=l+.10+i/3
            assert not isGold(rearPixel(x,t+.08)),(x,t)
            assert not isGold(rearPixel(x,b-.08)),(x,b)
    # The six broad contact faces remain nearly 4px; their lengths
    # now differ by intentional shortened top starts, never the bottom.
    for l,t,w,b in pockets[1:7]:
        assert isGold(rearPixel(l+.93,11.0))
        assert isGold(rearPixel(l+w-.93,11.0))
    starts=[];ends=[]
    for l,t,w,b in pockets:
        px=round(250+(l+w/2-4)*3)
        rows=[y for y in range(14,80) if isGold(image.pixelColor(px,y))]
        assert rows
        starts.append(min(rows));ends.append(max(rows))
    # Drop-down contact is intentionally excluded from shared baseline.
    assert len(set(ends[1:]))==1 and ends[0]>ends[1]+10,ends
    assert len(set(starts[1:]))>=3 and starts[0]>max(starts[1:]),starts
    assert starts[3]<min(starts[1:3]+starts[4:]),starts
    # Measured previous #6400 gold starts at this exact 3x native scale.
    # The special is excluded; every regular contact gains 1–3 pixels,
    # third regular (fourth physical) is two pixels higher than before.
    previous=[33,17,17,15,16,16,17,16,18]
    relative=[start-10 for start in starts]
    assert relative[0]==previous[0] and all(1<=old-new<=3 for old,new in zip(previous[1:],relative[1:])),(previous,relative)
    assert previous[3]-relative[3]==2,(previous,relative)
    for l,t,w,b in pockets[1:]:
        assert isGold(rearPixel(l+w/2,15.9))
        assert not isGold(rearPixel(l+w/2,17.1))
    # The molded bevel and top lip must be byte-for-byte the same RGB
    # with or without the complete shadow/pocket/metal/relief stack.
    bevel=[]
    for i in range(24):
        f=i/23
        bevel.append((8.2+(15.9-8.2)*f,12.9+(5.15-12.9)*f))
    bevel += [(x,5.15) for x in range(17,56)]
    bevel += [(56.15,6+y/3) for y in range(32)]
    bevel += [(x,17.7) for x in range(16,56)]
    for x,y in bevel:
        xx,yy=round((x-4)*3),round((y-2)*3)
        assert image.pixelColor(250+xx,10+yy).rgba()==image.pixelColor(800+xx,10+yy).rgba(),(x,y,image.pixelColor(250+xx,10+yy).name(),image.pixelColor(800+xx,10+yy).name())
    # Exact original #6389 3x alpha rows, derived from paired white/black
    # renders. The shadow may change RGB but not even one alpha sample.
    solid="00000040ffffffffffffffffffffffffffff"
    original=[solid]*9+[
        "00000020808080f2ffffffffffffffffffff",
        "00000000000000072cf6ffffffffffffffff",
        "000000000000000000a3ffffffffffffffff",
        "0000000000000000008cffffffffffffffff",
        "0000000000000000008cffffffffffffffff",
        "0000000000000000008cffffffffffffffff",
        "000000208080808080ffffffffffffffffff"]+[solid]*8
    actual=[]
    for y in range(61,85):
        alpha=[]
        for x in range(18):
            a=image.pixelColor(440+x,10+y).red()
            b=image.pixelColor(620+x,10+y).red()
            alpha.append(255-(b-a))
        actual.append(bytes(alpha).hex())
    assert actual==original,(actual,original)
    # Shadow is now inside solid plastic just above the opening.
    lip=rearPixel(6.65,24.15)
    assert lip.name()!="#111019" and lip.red()<35 and lip.blue()<45,lip.name()
    # Existing square remains distinct from plain rear plastic.
    assert rearPixel(12,48).name()!=rearPixel(13.6,48).name()
    # The far-right pocket must end before the notch beginning at y=18.55.
    # On the exposed span below the switch, the backing must show through
    # at actual notch-local x=57..59, y=30..33 (no fake wall or shadow).
    assert gold(402,60,416,80)==0
    for x in range(409,415):
        for y in range(94,103):
            assert image.pixelColor(x,y).name()=="#111019",(x,y,image.pixelColor(x,y).name())
    # The same diagonal inset has a solid continuous support lip at
    # multiple points; no antialiased background pinhole in this corner.
    for x,y in [(13.7,6.7),(12.5,7.8),(10.0,10.5),(56.8,35.7),(56.8,37.2)]:
        c=image.pixelColor(round(250+(x-4)*3),round(10+(y-2)*3))
        assert c.name()!="#111019" and c.red()>30 and c.blue()>38,(x,y,c.name())
    r,g,b,_=image.pixelColor(407,77).getRgb()
    assert r>g+30 and b>g+10,(r,g,b) # actual separate magenta switch
    assert image.pixelColor(10,10).name()=="#111019"
    print("PASS actual physical Save card: original face and label, 60x76 scale, rear-only chamfer contacts and upper-right light, transparent corner")
