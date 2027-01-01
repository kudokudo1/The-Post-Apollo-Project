import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:1120;height:790
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layoutDraft}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layoutDraft;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    Component{id:newDialog;W.SoulCanvasNewDialog{width:650;height:640}}
    TestCase{
        name:"WorkingRGB";when:windowShown
        function test_numeric_assignment(){
            verify(doc.resizeSelectedDimensions(140,90))
            verify(doc.beginStroke(25,25,"#50a078",30,100,"pencil"));verify(doc.appendStroke(110,25));verify(doc.commitStroke())
            wait(200)
            const view=findChild(work,"soulWorkspaceViewport")
            if(!view.workingProfile.rendererAvailable)return
            const marks=JSON.stringify(doc.exportSnapshot(doc.selectedId).layers)
            const actual=findChild(view,"soulSceneArtworkComposite_"+doc.selectedId)
            const pt=actual.mapToItem(root,65*actual.zoom-actual.offsetX,25*actual.zoom-actual.offsetY)
            const px=Math.round(pt.x),py=Math.round(pt.y),before=grabImage(root)
            compare(before.red(px,py),80);compare(before.green(px,py),160);compare(before.blue(px,py),120)
            const profile={version:1,digest:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",name:"Independent RGB fixture",space:"RGB"}
            view.workingProfile.deactivateWindow()
            verify(doc.setWorkingProfile(doc.selectedId,null,profile,"file:///fixture.icc"))
            view.workingProfile.result={digest:profile.digest,lut:Qt.resolvedUrl("soul-working-fixture.png")}
            tryCompare(view.workingProfile,"ready",true)
            view.workingProfile.activateWindow()
            tryCompare(view.workingProfile,"active",true);wait(200)
            const scene=findChild(view,"soulSceneColorProofSurface_"+doc.selectedId)
            verify(scene.layer.enabled);verify(!view.colorProof.active)
            const after=grabImage(root)
            verify(Math.abs(after.red(px,py)-80)>20,"working profile must actually change source display")
            compare(JSON.stringify(doc.exportSnapshot(doc.selectedId).layers),marks)
            verify(view.workingProfile.assignSRGB());wait(200)
            verify(!scene.layer.enabled)
            const restored=grabImage(root);compare(restored.red(px,py),80);compare(restored.green(px,py),160);compare(restored.blue(px,py),120)
            compare(JSON.stringify(doc.exportSnapshot(doc.selectedId).layers),marks)
            // The actual New Canvas dialog independently holds a staged RGB
            // source selection; creation atomically assigns it to the new
            // page and leaves the previous canvas untouched.
            const dialog=newDialog.createObject(root,{doc:doc,canvas:view});verify(!!dialog);wait(100)
            verify(!!findChild(dialog,"soulNewChooseWorkingRgb"))
            const old=doc.selectedId;dialog.workingDraft={profile:profile,source:"file:///fixture.icc"}
            view.workingProfile.deactivateWindow()
            verify(dialog.submit())
            verify(doc.selectedId!==old)
            compare(doc.selectedBoard.workingProfile.digest,profile.digest)
            verify(!doc.board(old).workingProfile)
            dialog.destroy()
        }
    }
}
