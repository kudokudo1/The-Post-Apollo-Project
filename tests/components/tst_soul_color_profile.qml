import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:1120;height:790
    Image{id:proofReference;x:0;y:0;z:200;source:"soul-proof-fixture.png";smooth:false;width:585;height:520;visible:false}
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layoutDraft}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layoutDraft;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    Component{id:navigatorComponent;W.SoulPaneFiveNavigator{width:160;height:110;z:200}}
    TestCase{
        name:"ViewProof";when:windowShown
        function test_view(){
            verify(doc.resizeSelectedDimensions(140,90))
            verify(doc.beginStroke(25,25,"#00ff00",30,100,"pencil"))
            verify(doc.appendStroke(110,25));verify(doc.commitStroke())
            wait(350)
            const before=JSON.stringify(doc.exportSnapshot(doc.selectedId))
            const view=findChild(work,"soulWorkspaceViewport")
            verify(view!==null);
            if(!view.colorProof.supported){verify(!view.colorProof.active);return;}
            const actual=findChild(view,"soulSceneArtworkComposite_"+doc.selectedId)
            const pt=actual.mapToItem(root,65*actual.zoom-actual.offsetX,25*actual.zoom-actual.offsetY)
            const px=Math.round(pt.x),py=Math.round(pt.y)
            const original=grabImage(root)
            verify(original.green(px,py)>245&&original.red(px,py)<10,"original "+[original.red(px,py),original.green(px,py),original.blue(px,py)])
            view.colorProof.result={lut:Qt.resolvedUrl("soul-proof-fixture.png"),boardId:doc.selectedId,name:"Synthetic SWOP"}
            view.colorProof.enabledPreview=true
            tryCompare(view.colorProof,"active",true)
            tryCompare(view.paletteProof,"ready",true)
            wait(250)
            const scene=findChild(view,"soulSceneColorProofSurface_"+doc.selectedId)
            verify(scene.layer.enabled)
            const navigator=navigatorComponent.createObject(root,{viewport:view});verify(!!navigator)
            wait(130)
            const nav=findChild(navigator,"soulNavigatorProfileSurface");verify(!!nav&&nav.layer.enabled)

            const rendered=grabImage(root)
            const pixel=[rendered.red(px,py),rendered.green(px,py),rendered.blue(px,py)]
            // Exact expected node read independently from the generated LUT.
            // QML texture pixel is sampled through a second ordinary Image
            // rather than restating a fixed distro-dependent RGB triplet.
            proofReference.visible=true;wait(70);const target=grabImage(proofReference);proofReference.visible=false;wait(70)
            const expected=[target.red(0,64),target.green(0,64),target.blue(0,64)]
            verify(pixel.every((v,i)=>Math.abs(v-expected[i])<=3),"actual viewport proof "+JSON.stringify(pixel)+" expected "+JSON.stringify(expected))
            verify(pixel[1]<245)
            compare(JSON.stringify(doc.exportSnapshot(doc.selectedId)),before)
            view.colorProof.toggle()
            wait(120);verify(!scene.layer.enabled);verify(!view.paletteProof.ready);verify(!nav.layer.enabled);navigator.destroy()
            compare(JSON.stringify(doc.exportSnapshot(doc.selectedId)),before)
            work.viewOpen=true;wait(150)
            const panel=findChild(work,"soulViewPanel")
            verify(!!panel)
            verify(!!findChild(panel,"soulView_colorProfilePreview"))
            const settings=findChild(panel,"soulView_colorProfileSettings")
            verify(!!settings);settings.forceActiveFocus();wait(120)
            mouseClick(settings,settings.width/2,settings.height/2);tryCompare(panel,"colorProfileSettings",true)
            const choice=findChild(panel,"soulView_chooseProofIcc")
            verify(!!choice)
            const toggle=findChild(panel,"soulView_colorProfilePreview")
            toggle.forceActiveFocus();wait(120)
            mouseClick(toggle,toggle.width/2,toggle.height/2);tryCompare(view.colorProof,"active",true)
            compare(JSON.stringify(doc.exportSnapshot(doc.selectedId)),before)

        }
    }
}
