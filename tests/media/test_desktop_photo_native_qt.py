"""Actual Desktop owner/Bridge/scene Qt, real disposable backend and photo pointer.
Only Quickshell native window/process boundary is adapted to an ordinary Qt Window.
"""
import os,sys,tempfile,json,subprocess,hashlib
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PIL import Image
from PySide6.QtCore import QUrl,QPoint,QPointF,QObject,Slot,QTimer,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/media"))
from credenza_disc_source import inspect_file,photo_preview
from credenza_media_source import fingerprint
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    t=Path(tmp);photo=t/"Warm.png";Image.new("RGB",(2400,1600),"orange").save(photo)
    identity=fingerprint(photo.stat());original=hashlib.sha256(photo.read_bytes()).hexdigest()
    proof=inspect_file(str(photo),str(t),identity);proof["photo"]=photo_preview(proof)
    exact={"kind":"shelf-file","name":photo.name,"caption":photo.name,"extension":"png","fileSizeBytes":proof["bytes"],"shelfFile":proof,"identity":identity,"diameter":252,"artwork":""}
    data=t/"qs-data";data.mkdir();state=t/"state";state.mkdir()
    env={**os.environ,"HOME":str(t),"XDG_STATE_HOME":str(state),"POST_APOLLO_QS_DATA_DIR":str(data)}
    class Transport(QObject):
        def __init__(self):super().__init__();self.calls=[];self.replies=[]
        @Slot(str,QObject)
        def submit(self,raw,process):
            packet=json.loads(raw);self.calls.append(packet["action"])
            p=subprocess.run([sys.executable,"-B",str(ROOT/"scripts/media/desktop_media_bridge.py")],input=raw,text=True,capture_output=True,env=env,timeout=10)
            assert not p.stderr,p.stderr
            self.replies.append((packet["action"],p.returncode,json.loads(p.stdout).get("state")))
            QTimer.singleShot(0,lambda:process.finish(p.returncode,p.stdout))
        @Slot(str,QObject)
        def launch(self,argv,process):
            args=json.loads(argv);assert args[2]==str(ROOT/"scripts/media/credenza_disc_source.py")
            self.calls.append(args[3])
            p=subprocess.run([sys.executable,*args[1:]],text=True,capture_output=True,env=env,timeout=10)
            QTimer.singleShot(0,lambda:process.finish(p.returncode,p.stdout))
    transport=Transport()
    qs=t/"Quickshell";(qs/"Io").mkdir(parents=True);(qs/"Wayland").mkdir()
    (qs/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nPanelWindow 1.0 PanelWindow.qml\nRegion 1.0 Region.qml\nsingleton Quickshell 1.0 Quickshell.qml\nsingleton Intersection 1.0 Intersection.qml\n")
    (qs/"Scope.qml").write_text("import QtQuick\nItem{}\n")
    (qs/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{property var visualParent:null;property var screens:[];property string dataDir:"+json.dumps(str(data))+";function shellPath(p){return "+json.dumps(str(ROOT)+"/")+"+p}}")
    (qs/"PanelWindow.qml").write_text("import QtQuick\nItem{property var screen:null;property bool focusable:false;property color color:'transparent';property var mask;parent:Quickshell.visualParent;width:screen?.width??0;height:screen?.height??0}")
    (qs/"Region.qml").write_text("import QtQuick\nQtObject{property real x:0;property real y:0;property real width:0;property real height:0;property int intersection:0;property var regions:[]}")
    (qs/"Intersection.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{enum Mode{Combine}}")
    (qs/"Wayland"/"qmldir").write_text("module Quickshell.Wayland\n")
    io=qs/"Io";(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}")
    (io/"Process.qml").write_text("""import QtQuick
QtObject{id:p;property bool running:false;property bool clearEnvironment:false;property var environment;property var command;property var stdout;property bool stdinEnabled:false;property bool direct:false
signal started();signal exited(int code)
onRunningChanged:if(running&&!direct)Qt.callLater(()=>started())
function write(raw){fixtureTransport.submit(raw,p)}
function exec(argv){direct=true;command=argv;running=true;fixtureTransport.launch(JSON.stringify(argv),p)}
function finish(code,text){stdout.text=text;running=false;direct=false;exited(code)}
}""")
    widgets=t/"widgets";widgets.mkdir()
    for f in (ROOT/"widgets").iterdir():
        if f.is_file() or f.is_dir():(widgets/f.name).symlink_to(f,target_is_directory=f.is_dir())
    (t/"components").symlink_to(ROOT/"components",target_is_directory=True)
    (t/"assets").symlink_to(ROOT/"assets",target_is_directory=True)
    # Adapt only native layer-shell declarations, not scene/owner/body or input.
    scene=widgets/"MediaDeckDesktopMediaScene.qml";s=scene.read_text();scene.unlink()
    s=s.replace('anchors{top:true;bottom:true;left:true;right:true}','').replace('anchors { top:true; bottom:true; left:true; right:true }','').replace('exclusionMode:ExclusionMode.Ignore','').replace('exclusionMode: ExclusionMode.Ignore','')
    s='\n'.join(line for line in s.split('\n') if 'WlrLayershell.' not in line and line!="import Quickshell.Wayland")
    scene.write_text(s)
    deck=(ROOT/"widgets/MediaDeckW.qml").read_text()
    resume=deck[deck.index("        function prepareDesktopResume("):deck.index("        function freeForTopLift(")]
    qml='''import QtQuick
import QtQuick.Window
import Quickshell
import "widgets" as W
import "widgets/MediaDeckLooseDiscWheel.js" as DiscWheel
import "widgets/MediaDeckSourceReturnPolicy.js" as SourceReturn
import "components/PhysicalPhotoPrintPolicy.js" as Photo
Window {
 id:root;width:800;height:600;visible:true;color:"#16051f"
 property var display:({name:"PRIVATE",width:800,height:600})
 property bool workMode:true
 property var initialReceipt:'''+json.dumps(exact)+'''
 Component.onCompleted:Quickshell.visualParent=contentItem
 QtObject {
    id:loose
    property var disc:root.initialReceipt
    property var parkedOutput:root.display
    property rect parkedRect:Qt.rect(80,70,252,252)
    property bool workingMode:root.workMode
    property bool portableGrabActive:false
    property bool desktopSaveIdle:true
    property bool desktopSaveHeld:false
    property real looseFaceAngle:23
    function retireExact(exact){if(disc!==exact)return false;disc=null;return true}
 }
 Item {
    id: ejectedTakeDisc
    property var windows:[]
    property int limit:16
    readonly property var liveLoose:loose.disc?[loose.disc]:[]
    property var opticalTakePort:({media:null})
    QtObject{id:deck;property var px7SeatedDiscs:[];property var opticalPassiveDisc:null;property var opticalCartridgeDisc:null;function admitDesktopMediaPickup(output,pointer){return true}}
    Component {id:px7LooseDiscSurface;QtObject{
        function resumeDesktopTake(receipt,position,output){loose.disc=receipt;loose.parkedRect=Qt.rect(position.x,position.y,receipt.diameter,receipt.diameter);loose.looseFaceAngle=DiscWheel.angleOf(receipt);}
    }}
    function clearWindow(surface){windows=windows.filter(x=>x!==surface);surface.destroy();}
    '''+resume+'''
 }
 Loader{id:host;active:true;sourceComponent:Item{
    property alias desktopOwner:owner
    W.MediaDeckDesktopMediaBridge{id:bridge}
    W.MediaDeckDesktopMediaOwner{id:owner;store:bridge;displays:[root.display]
        looseSources:[loose];looseTakes:loose.disc?[loose.disc]:[]
        workOnOutput:output=>root.workMode
        prepareResume:(row,output,pointer,pose)=>ejectedTakeDisc.prepareDesktopResume(row,output,pointer,pose)
    }
 }}
 readonly property var owner:host.item?.desktopOwner
 function save(){return owner.request("photo",loose,loose.disc);}
 function cold(){host.active=false;Qt.callLater(()=>host.active=true);}
 function snapshot(){return JSON.stringify({rows:owner?.rows??[],notice:owner?.notice,started:owner?.startupDone??false,pending:!!owner?.pending,drop:!!owner?.drop,loose:loose.disc,pose:loose.parkedRect,angle:loose.looseFaceAngle,looking:!!owner?.sceneForOutput(display)?.lookRow});}
 function photoPos(){const row=owner.rows.find(v=>v.state==="ready"),token=owner.sceneForOutput(display).renderedToken(row);return Qt.point(token.x+token.width/2,token.y+token.height/2);}
}
'''
    engine=QQmlEngine();engine.addImportPath(str(t));engine.rootContext().setContextProperty("fixtureTransport",transport)
    c=QQmlComponent(engine);c.setData(qml.encode(),QUrl.fromLocalFile(str(t/"main.qml")))
    assert c.isReady(),c.errorString();w=c.create();assert w
    def state_now():return json.loads(w.snapshot())
    def wait(fn):
        for _ in range(200):
            QTest.qWait(50)
            if fn():return
        raise AssertionError((transport.calls,transport.replies,state_now().get("notice"),state_now().get("pending")))
    def ready():return state_now()["rows"] and state_now()["rows"][0].get("photo") is not None
    wait(lambda:state_now()["started"]);assert w.save()
    wait(lambda:ready() and not state_now()["loose"])
    row=state_now()["rows"][0];assert row["receipt"]["angle"]==23 and row["size"]==252 and row["pose"]["x"]==80
    disk=state/"post-apollo-media"/"desktop-media-v1.json";saved=disk.read_bytes();assert b"iVBOR" not in saved
    w.cold();wait(lambda:ready() and state_now()["started"])
    cold=state_now()["rows"][0];assert cold==row and disk.read_bytes()==saved and "photo-preview" in transport.calls
    pos=w.photoPos().toPoint()
    pixel=w.grabWindow().pixelColor(pos);assert pixel.red()>pixel.blue(),pixel.name()
    QTest.mouseClick(w,Qt.LeftButton,Qt.ShiftModifier,pos)
    wait(lambda:state_now()["looking"] and "photo-look" in transport.calls)
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,QPoint(15,15));wait(lambda:not state_now()["looking"])
    assert disk.read_bytes()==saved and state_now()["rows"][0]==row
    # Exact native saved desktop drag while work is closed moves only metadata.
    w.setProperty("workMode",False);QTest.qWait(160);pos=w.photoPos().toPoint()
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,pos);QTest.mouseMove(w,pos+QPoint(45,35),60);QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,pos+QPoint(45,35))
    wait(lambda:state_now()["rows"][0]["pose"]!=row["pose"] and not state_now()["drop"])
    moved=state_now()["rows"][0];assert moved["id"]==row["id"] and moved["receipt"]==row["receipt"]
    # Working drop uses actual MediaDeck resume plan and exact forget receipt.
    w.setProperty("workMode",True);QTest.qWait(160);pos=w.photoPos().toPoint()
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,pos);QTest.mouseMove(w,pos+QPoint(60,45),60);QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,pos+QPoint(60,45))
    wait(lambda:state_now()["loose"] and not state_now()["rows"])
    assert state_now()["loose"]==exact and state_now()["angle"]==23,({k:v for k,v in state_now()["loose"].items() if k!="shelfFile"},state_now()["angle"])
    w.setProperty("workMode",False);wait(lambda:ready() and not state_now()["loose"])
    assert state_now()["rows"][0]["receipt"]==row["receipt"]
    assert hashlib.sha256(photo.read_bytes()).hexdigest()==original
    print("DESKTOP_PHOTO_NATIVE_PASS same owner save, cold lazy thumb, Shift-look, pointer move, exact resume, auto park")
