import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:430;height:860
    W.SoulArtboardDraft{id:doc}
    QtObject{
        id:owner
        property bool busy:false
        property bool canCancel:false
        property string notice:""
        property var requested:null
        function start(f,b,v,a,t,q,e){requested={format:f,background:b,profile:q,embed:e};return true}
    }
    W.SoulCanvasExportDialog{id:dialog;anchors.fill:parent;exporter:owner;doc:doc;canvas:root}
    TestCase{
        name:"OutputICC";when:windowShown
        function click(name){const o=findChild(dialog,name);verify(!!o,name);mouseClick(o,o.width/2,o.height/2);wait(60);return o}
        function test_saved_target(){
            verify(!findChild(dialog,"soulExportConvertOutputProfile").enabled)
            const q={digest:"a".repeat(64),name:"Synthetic CMYK",space:"CMYK",intent:"absolute",version:1}
            verify(doc.setProofProfile(doc.selectedId,null,q,"file:///synthetic.icc"))
            tryCompare(dialog,"savedOutputAvailable",true)
            click("soulExportConvertOutputProfile")
            tryCompare(dialog,"format","tiff")
            verify(dialog.cmykOutput&&dialog.embedIcc)
            verify(!findChild(dialog,"soulExportFormat_png").interactive)
            verify(!findChild(dialog,"soulExportTrueAlpha").interactive)
            verify(!findChild(dialog,"soulExportWithTransparency").interactive)
            click("soulExportWithBackground")
            compare(owner.requested.format,"tiff")
            compare(owner.requested.background,"paper")
            compare(JSON.stringify(owner.requested.profile),JSON.stringify(q))
            compare(owner.requested.embed,true)
            click("soulExportEmbedIcc")
            click("soulExportFormat_jpeg")
            click("soulExportWithBackground")
            compare(owner.requested.format,"jpeg")
            compare(owner.requested.embed,false)
            click("soulExportConvertOutputProfile")
            click("soulExportFormat_png")
            click("soulExportTrueAlpha")
            compare(owner.requested.profile,null)
            compare(owner.requested.background,"alpha")
            compare(JSON.stringify(doc.selectedBoard.proofProfile),JSON.stringify(q))
        }
    }
}
