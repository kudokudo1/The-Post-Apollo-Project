"""Actual carrier artwork native Qt print witness, no filesystem provider."""
from pathlib import Path
import os
import shutil
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView,QQuickItem
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
TYPES=["LocalFileMediaArtwork","MediaFormatIcon","MediaFormatGalleryPrint","MediaDiscCoverPrint","MediaDiscUndersideLip","MediaDiscNameLines"]
NAMES=["Alpha.mp3","Signal.flac","Take.wav","Track.ogg","Cinema.mp4","Video.mkv","Sound.aac","Voice.opus"]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="credenza-print-") as tmp:
    p=Path(tmp);d=p/"components";d.mkdir()
    for n in TYPES:shutil.copyfile(ROOT/"components"/(n+".qml"),d/(n+".qml"))
    shutil.copyfile(ROOT/"components/MediaFormatArtwork.js",d/"MediaFormatArtwork.js")
    (p/"assets/media").mkdir(parents=True)
    for artwork in ("mp3-apollo-disc","flac-apollo-disc","wav-apollo-disc","ogg-apollo-disc","mp4-apollo-disc","bluray-apollo-disc","aac-apollo-dataplay-orange","opus-apollo-record"):
        shutil.copyfile(ROOT/"assets/media"/(artwork+".svg"),p/"assets/media"/(artwork+".svg"))
    import json
    source='''import QtQuick
import "components"
Item {
    id:root;width:680;height:340
    property bool printed:true
    property var names:%s
    Repeater {
        model:root.names
        LocalFileMediaArtwork {
            required property int index
            required property var modelData
            objectName:"carrier_"+index
            x:(index%%4)*170;y:Math.floor(index/4)*170;width:160;height:160
            detailed:true
            galleryPrintEnabled:root.printed
            fileRecord:({name:modelData,_fileRecord:true,kind:"f",isDir:false,isParent:false,permissions:"-rw-------",sizeBytes:1234567})
        }
    }
}'''%json.dumps(NAMES)
    (p/"Test.qml").write_text(source)
    v=QQuickView();v.setSource(QUrl.fromLocalFile(str(p/"Test.qml")));assert v.status()==QQuickView.Ready,[e.toString() for e in v.errors()]
    v.show();QTest.qWait(250);root=v.rootObject()
    def child_by_name(item,name):
        if item.objectName()==name:return item
        for child in item.childItems():
            found=child_by_name(child,name)
            if found:return found
    carriers=[]
    for i,name in enumerate(NAMES):
        a=child_by_name(root,"carrier_"+str(i))
        assert a and a.property("galleryPrintReady"),name
        title=child_by_name(a,"mediaGalleryFilenameInk");meta=child_by_name(a,"mediaGalleryMetadataInk")
        assert title and meta and title.property("text")==name,(name,title)
        assert meta.property("text")==name.split(".")[-1].upper()+" / 1.2 MB"
        # The Gold CD-R's owner retains the full semantic filename; the
        # actual visible ink is its existing center rule, not the full face.
        if i==0:
            title=child_by_name(a,"discNameRule_0")
            assert title.property("text")==name
            assert not child_by_name(a,"discNameRule_1").isVisible()
            assert not child_by_name(a,"discNameRule_2").isVisible()
        for ink in [title,meta]:
            # The physical artwork is retained beneath bare ink. No rectangle
            # or independent caption plate may obscure the original substrate.
            if ink.objectName()=="discNameRule_0":
                assert all(c.objectName().startswith("discNameRule_") or not c.isVisible()
                    or c.metaObject().className().startswith("QQuickRepeater") for c in ink.parentItem().childItems())
            else:assert len(ink.parentItem().childItems())==1
            assert ink.isVisible() and ink.width()>10 and ink.height()>3,(name,ink.width(),ink.height())
            scene=ink.mapToItem(a,ink.boundingRect())
            assert 0<=scene.x() and 0<=scene.y() and scene.right()<=a.width()+.01 and scene.bottom()<=a.height()+.01,(name,scene)
        carriers.append((a,title.mapToItem(None,title.boundingRect()).toAlignedRect()))
    printed=v.grabWindow();assert not printed.isNull()
    if os.environ.get("PA_GALLERY_CAPTURE"):assert printed.save(os.environ["PA_GALLERY_CAPTURE"])
    root.setProperty("printed",False);QTest.qWait(150);ordinary=v.grabWindow();assert not ordinary.isNull()
    for a,rect in carriers:
        assert not a.property("galleryPrintReady")
        changed=sum(printed.pixel(x,y)!=ordinary.pixel(x,y) for x in range(rect.left(),rect.right()+1) for y in range(rect.top(),rect.bottom()+1))
        assert changed>8,("no rendered title pixels",a.objectName(),changed)
    print("MEDIA_GALLERY_PRINT_NATIVE_PASS // eight actual SVGs, exact titles/extensions/size, native pixels within face, ordinary mode unchanged")
    v.close()
