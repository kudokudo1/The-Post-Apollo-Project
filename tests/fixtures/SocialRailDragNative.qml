import QtQuick
import QtTest
import Quickshell
import qs.services.social
import qs.components as Components
import "widgets/messanger" as Social
ShellRoot{
 id:h;property int step:0;property int ticks:0;property bool ticking:false;property bool capturing:false;property bool failed:false;property int launches:0;property string before:""
 TestEvent{id:pointer}
 Window{id:w;visible:true;width:1120;height:730;color:"#14101f"
   Social.AppSelector{id:selector;x:0;y:0;width:110;height:700;settingsWorkspaceParent:w.contentItem
      onAppActivated:index=>h.launches++}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(w.contentItem,n)}
 function check(ok,label){if(!ok){failed=true;console.error("SOCIAL_RAIL_DRAG_FAIL",step,label);Qt.exit(1)}return ok}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function startDrag(source,target,frac=.5){
    const a=get(source),b=get(target),v=get("socialRailViewport");if(!a||!b||!v)return false;
    const p=a.mapToItem(v,a.width/2,a.height/2),q=b.mapToItem(v,b.width/2,b.height*frac);
    if(p.y<0||q.y<0||p.y>v.height||q.y>v.height)return false;
    pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);
    pointer.mouseMove(v,p.x,p.y+(q.y>p.y?8:-8),20,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseMove(v,q.x,q.y,20,Qt.LeftButton,Qt.NoModifier);
    return true;
 }
 function drop(target,frac=.5){const b=get(target),v=get("socialRailViewport"),q=b.mapToItem(v,b.width/2,b.height*frac);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0)}
 function capture(item,name,next){h.capturing=true;item.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual capture "+name))return;h.capturing=false;h.step=next})}
 function fs(){return SocialIdentityStore.snapshot.familyOptions.map(f=>f.id).join(",")}
 function apps(id){return SocialIdentityStore.snapshot.appChoices.filter(a=>a.familyId===id).sort((a,b)=>a.orderIndex-b.orderIndex).map(a=>a.id).join(",")}
 function ready(){return SocialIdentityStore.snapshot.writable}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
    if(h.failed||h.ticking||h.capturing)return;h.ticking=true;try{
    if(++h.ticks>180){h.check(false,"timeout");return}
    if(h.step===0){w.requestActivate();if(!w.active||!h.ready())return;if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){h.step=30;return}if(h.check(SocialIdentityStore.createIdentity("Fixture layout","empty",""),"fictional layout"))h.step++;return}
    if(!h.ready())return;
    if(h.step===1){if(h.check(SocialIdentityStore.createFamily("One"),"first folder"))h.step++;return}
    if(h.step===2){if(h.check(SocialIdentityStore.createFamily("Two"),"second folder"))h.step++;return}
    if(h.step===3){if(h.check(SocialIdentityStore.moveAppToFamily("discord","family-1"),"discord"))h.step++;return}
    if(h.step===4){if(h.check(SocialIdentityStore.moveAppToFamily("telegram","family-1"),"telegram"))h.step++;return}
    if(h.step===5){if(h.check(SocialIdentityStore.moveAppToFamily("x","family-2"),"x"))h.step++;return}
    if(h.step===6){const face=get("socialRailFolderFace_family-2");if(!face)return;if(!h.check(face.accentColor===Components.Colors.orange&&face.foregroundColor===Components.Colors.orange&&face.activeBorderColor===Components.Colors.orange&&face.contentGlowColor===Components.Colors.orange,"expanded orange text/rim/hash"))return;h.capture(face,"social-folder-open",60);return;}
    if(h.step===60){if(!h.check(h.fs()==="family-1,family-2"&&h.startDrag("socialRailFolder_family-2","socialRailFolder_family-1",.2),"actual folder drag start"))return;h.step=7;return}
    if(h.step===7){if(!h.check(selector.railDrag?.id==="family-2"&&selector.railDrop?.family==="family-1"&&!selector.railDrop.after&&get("socialRailDropIndicator").visible,"real folder insertion preview "+JSON.stringify([selector.railDrag,selector.railDrop])))return;const face=get("socialRailFolderFace_family-2");if(!h.check(face.heldHoverPaint&&face.hovered&&!face.pressed&&face.fillColor===face.hoverFillColor&&face.foregroundColor===face.hoverForegroundColor,"source folder retains canonical held hover paint away from pointer"))return;h.capture(face,"social-held-folder",71);return}
    if(h.step===71){h.capture(get("socialRailViewport"),"social-held-folder-rail",72);return}
    if(h.step===72){h.drop("socialRailFolder_family-1",.2);h.step=8;return}
    if(h.step===8){if(!h.check(h.fs()==="family-2,family-1"&&h.apps("family-1")==="discord,telegram"&&!selector.railDrag&&launches===0,"folder moved atomically, app membership unchanged "+JSON.stringify({folders:h.fs(),apps:h.apps("family-1"),drag:selector.railDrag,drop:selector.railDrop,launches:launches,error:SocialIdentityStore.familyActionError})))return;if(!h.check(h.click(get("socialRailFolder_family-2")),"ordinary folder click collapses existing group"))return;pointer.mouseMove(w.contentItem,500,500,0,Qt.NoButton,Qt.NoModifier);h.step=80;return}
    if(h.step===80){const face=get("socialRailFolderFace_family-2");if(!h.check(!face.expanded&&face.foregroundColor===Components.Colors.blue&&face.activeBorderColor===Components.Colors.blue&&face.contentGlowColor===Components.Colors.blue,"collapsed blue text/rim/hash"))return;h.capture(face,"social-folder-closed",81);return;}
    if(h.step===81){if(!h.check(!SocialIdentityStore.snapshot.familyOptions.find(f=>f.id==="family-2").expanded&&h.startDrag("socialRailApp_discord","socialRailFolder_family-2"),"actual app drag into collapsed folder"))return;h.step=9;return}
    if(h.step===9){if(!h.check(selector.railDrop?.into&&selector.railDrop.family==="family-2","actual drop into header preview"))return;const face=get("socialRailAppFace_discord"),label=get("socialRailAppLabel_discord");if(!h.check(face.heldHoverPaint&&face.isHovered&&!face.isPressed&&String(face.color)==="#f2be4e"&&String(label.color)==="#ed981a"&&label.text==="DISCORD","actual held app face/icon/label, no pressed action"))return;h.capture(face,"social-held-app",91);return}
    if(h.step===91){h.capture(get("socialRailViewport"),"social-held-app-rail",92);return}
    if(h.step===92){h.drop("socialRailFolder_family-2");h.step=10;return}
    if(h.step===10){if(!h.check(h.apps("family-2")==="x,discord"&&h.apps("family-1")==="telegram"&&launches===0&&!SocialIdentityStore.snapshot.familyOptions.find(f=>f.id==="family-2").expanded,"cross-folder placement preserves collapsed state, no launch"))return;if(!h.check(h.click(get("socialRailFolder_family-2")),"actual folder click reopens"))return;h.step=101;return}
    if(h.step===101){if(!h.check(h.startDrag("socialRailApp_discord","socialRailApp_x",.2),"actual app reorder drag"))return;h.step=11;return}
    if(h.step===11){if(!h.check(selector.railDrop?.anchor==="x"&&!selector.railDrop.after,"actual before app marker"))return;h.drop("socialRailApp_x",.2);h.step++;return}
    if(h.step===12){if(!h.check(h.apps("family-2")==="discord,x"&&launches===0,"saved entry order"))return;h.before=SocialIdentityStore.snapshot.layoutSignature;const v=get("socialRailViewport");if(!h.check(h.startDrag("socialRailApp_discord","socialRailApp_telegram",.2),"cancel drag start"))return;pointer.mouseMove(v,v.width+25,40,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,v.width+25,40,Qt.LeftButton,Qt.NoModifier,0);h.step++;return}
    if(h.step===13){if(!h.check(!selector.railDrag&&SocialIdentityStore.snapshot.layoutSignature===h.before&&launches===0&&!get("socialRailAppFace_discord").heldHoverPaint&&String(get("socialRailAppFace_discord").color)!=="#f2be4e","outside release cancels and restores ordinary source paint"))return;h.capture(get("socialRailAppFace_discord"),"social-canceled-app",131);return}
    if(h.step===131){if(!h.check(h.click(get("socialRailApp_x"))&&launches===1,"ordinary click still dispatches only actual stable service"))return;if(!h.check(h.click(get("socialSettingsFooter")),"actual Settings button"))return;h.step=14;return}
    if(h.step===14){const btn=get("socialManualFamilyUp_family-1");if(!h.check(selector.settingsOpen&&btn&&h.click(btn),"actual manual folder arrow"))return;h.step++;return}
    if(h.step===15){if(!h.check(h.fs()==="family-1,family-2"&&get("socialRailFolder_family-1").y<get("socialRailFolder_family-2").y,"manual arrow immediately updates same rail"))return;if(!h.check(h.click(get("socialManualFamilySelect_family-2")),"select destination in Settings"))return;h.step++;return}
    if(h.step===16){const btn=get("socialManualAppDown_discord");if(!h.check(btn&&btn.visible&&h.click(btn),"actual manual app arrow"))return;h.step++;return}
    if(h.step===17){if(!h.check(h.apps("family-2")==="x,discord"&&get("socialRailApp_x").y<get("socialRailApp_discord").y,"manual app arrow updates rail immediately"))return;console.info("SOCIAL_RAIL_DRAG_PASS write");Qt.quit();return}
    if(h.step===30){if(!h.check(h.fs()==="family-1,family-2"&&h.apps("family-1")==="telegram"&&h.apps("family-2")==="x,discord"&&SocialIdentityStore.snapshot.activeId==="identity-2","cold exact owner layout"))return;console.info("SOCIAL_RAIL_DRAG_PASS read");Qt.quit()}
    }finally{h.ticking=false}
 }}
}
