import QtQuick
import QtTest
import Quickshell
import qs.services.camera
import "widgets"
import "components"
import "services/tesseract" as Spatial
ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property int settingsRequests:0
    property int cameraRequests:0
    property int zoomRequests:0
    property int credenzaRequests:0
    property bool acceptSettings:false
    property bool waiting:false
    Spatial.WidgetGeometryStore{id:store}
    Spatial.SpatialWidgetRegistry{id:nativeRegistry}
    // Exact same registration owner interface as actual shell mount.
    Spatial.SpatialWidgetRegistration{registry:nativeRegistry;owner:app;widgetId:"cpu";displayName:"APOLLO CONSOLE";canonicalHumanName:"Apollo Console"}
    Spatial.SpatialWidgetRegistration{id:cameraRegistration;registry:nativeRegistry;owner:app;widgetId:"camera";displayName:"CAMERA";canonicalHumanName:"Camera"}
    CredenzaW {id:credenza;screen:Quickshell.screens[0];geometryStore:store}
    Spatial.SpatialWidgetRegistration{registry:nativeRegistry;owner:credenza;widgetId:"shelf";displayName:"CREDENZA";canonicalHumanName:"Credenza"}
    AppControlW {
        id:app;screen:Quickshell.screens[0];geometryStore:store;nativeWidgetRegistry:nativeRegistry;systemTelemetry:null;fanControl:null;menuOpen:true
        openSystemSettings:()=>{h.settingsRequests++;return h.acceptSettings;}
        openCamera:()=>{h.cameraRequests++;return true;}
        openCredenza:()=>{
            h.credenzaRequests++;
            if(credenza.soulImagePick)return false;
            credenza.openOrdinaryFiles();
            return credenza.menuOpen;
        }
    }
    Connections {
        target:ZoomNavigationBridge
        function onActivationRequested(surface,source) {
            if(h.check(surface==="native"&&source==="launcher","exact native Zoom bridge"))h.zoomRequests++;
        }
    }
    TestEvent{id:pointer}
    function find(i,n,visibleOnly=true){if(!i)return null;if(i.objectName===n&&(!visibleOnly||i.visible))return i;for(const c of i.children??[]){const r=find(c,n,visibleOnly);if(r)return r;}return null}
    function get(n,visibleOnly=true){return find(app.contentItem,n,visibleOnly)}
    function check(ok,why){if(!ok){console.error("APOLLO_ROUTE_ARTWORK_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function search(name){const box=get("appControlSearchInput");if(!box)return false;box.text=name;return true;}
    function selected(id){const e=app.selectedResult();if(e&&String(e.id||"").toLowerCase().replace(/\.desktop$/,"")===id)return true;if(app.resultCount()>0)app.selectedResultIndex=0;return false;}
    function badgeSemantic(row,name,ink,glow){
        const hash=find(row,"appControlAppSourceHash",false),titleLayer=get("appControlResultTitleLayer");
        return !!hash&&!!titleLayer&&row.parent===titleLayer.parent
            &&row.text===name&&Qt.colorEqual(row.sourceInk,ink)&&Qt.colorEqual(row.sourceGlowColor,glow)
            &&Qt.colorEqual(hash.ink,glow)&&hash.glyph===row
            &&Qt.colorEqual(row.color,row.unavailable?Colors.white:ink);
    }
    function idleActionSemantic(action,ink){
        return Qt.colorEqual(action.idleSourceColor,ink)&&Qt.colorEqual(action.idleBorderColor,ink)
            &&Qt.colorEqual(action.idleSoftGlowColor,ink);
    }
    function launchCaption(){return h.get("appControlLaunchPlainCaption");}
    function launchStar(){return h.get("appControlApolloLaunchStar");}
    function exactKeyState(action, art){
        const expected=action.available&&action.pressed?"held":action.available&&action.selected?"selected":action.available&&(action.hovered||action.cursorPrimaryNotActivated)?"hover":"";
        return art.inkState===expected&&String(art.source).endsWith("/assets/icons/open-key-horizontal"+(expected?"-"+expected:"")+".svg");
    }
    function verify(route){
        const row=get("appControlAppSourceLabel"),detail=get("appControlDetailAppIcon"),icon=get("appControlSelectorAppIcon"),action=get("appControlLaunchAction"),caption=get("appControlApolloCaption"),star=get("appControlApolloLaunchStar"),suffix=get("appControlApolloLaunchText");
        if(!row||!detail||!icon||!action||!caption||!star||!suffix||detail.status!==Image.Ready||icon.status!==Image.Ready||star.status!==Image.Ready)return false;
        const detailWanted=app.appRouteIconSource(app.selectedResult(),52);
        const rowWanted=app.appRouteIconSource(app.selectedResult(),22);
        const expected=route==="settings"?"settings-board":route==="credenza"?"shelf-s47":"camera-glyph";
        const humanName=route==="settings"?"Apollo Console // Settings":route==="camera"?"Camera // Snapshot":route==="zoom"?"Camera // Zoom":"Credenza";
        const display=get("appControlDetailAppName");if(!display)return false;
        if(String(detail.source)!==detailWanted||String(icon.source)!==rowWanted||display.text!==humanName)return false;
        return check(!h.find(action,"openKeyArtwork",false)&&app.apolloLaunchRoute(app.selectedResult())===route&&badgeSemantic(row,"APOLLO",Colors.orange,Colors.magenta)&&action.targetIsApollo&&idleActionSemantic(action,Colors.orange)&&suffix.text.includes("APOLLO")
            &&suffix.text.includes("๋࣭⭑")&&caption.children.some(c=>c.text==="⌯")
            &&String(detail.source)===detailWanted&&String(icon.source)===rowWanted
            &&detailWanted.includes(expected)&&rowWanted.includes(expected+(route==="credenza"?"":"-compact"))
            &&app.resultDisplayName(app.selectedResult(),app.appsModeIndex)===humanName&&display.text===humanName
            &&String(star.source)===app.apolloStarSource(get("appControlLaunchPlainCaption",false).color)
            &&!get("appControlLaunchPlainCaption"),"route-specific shared artwork, caption and unchanged surrounding decoration");
    }
    function capture(i,name,next){waiting=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture"))return;waiting=false;step=next;});}
    Timer{interval:230;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>160){h.check(false,"timeout");return;}
        if(step===0){if(h.search("PA Apollo Settings"))step++;return;}
        if(step===1){if(!h.selected("org.gnome.settings")||!h.verify("settings"))return;h.capture(h.get("appControlDetailAppIcon"),"settings-detail-board",2);return;}
        if(step===2){h.capture(h.get("appControlSelectorAppIcon"),"settings-selector-board",3);return;}
        if(step===3){app.appLaunchMode=app.appLaunchToolbox;step++;return;}
        if(step===4){
            const row=h.get("appControlAppSourceLabel"),action=h.get("appControlLaunchAction"),plain=h.launchCaption();
            if(!row||!action||!plain)return;
            if(!h.check(!app.apolloLaunchRoute(app.selectedResult())&&!action.targetIsApollo&&badgeSemantic(row,"NORMAL",Colors.cyan,Colors.cyan)&&idleActionSemantic(action,Colors.cyan)&&plain.text.includes("LAUNCH"),"explicit alternate execution keeps original presentation"))return;
            app.appLaunchMode=app.appLaunchNormal;step++;return;
        }
        if(step===5){if(!h.verify("settings"))return;const action=h.get("appControlLaunchAction");if(action.hovered||action.pressed||action.selected||action.cursorPrimaryNotActivated){app.detailFocused=false;pointer.mouseMove(h.get("appControlSearchInput"),4,4,20,Qt.NoButton,Qt.NoModifier);return;}h.capture(h.launchStar(),"apollo-launch-star",6);return;}
        if(step===6){if(!h.check(h.click(h.get("appControlLaunchAction"))&&h.settingsRequests===1&&app.menuOpen,"refused owner never falls through"))return;h.acceptSettings=true;step++;return;}
        if(step===7){if(!h.check(h.click(h.get("appControlLaunchAction"))&&h.settingsRequests===2&&!app.menuOpen,"actual Settings redirect"))return;app.menuOpen=true;step++;return;}
        if(step===8){if(h.search("PA Apollo Camera"))step++;return;}
        if(step===9){if(!h.selected("org.gnome.snapshot")||!h.verify("camera"))return;h.capture(h.get("appControlDetailAppIcon"),"camera-detail",90);return;}
        if(step===90){h.capture(h.get("appControlSelectorAppIcon"),"camera-selector",91);return;}
        if(step===91){if(!h.check(h.click(h.get("appControlLaunchAction"))&&h.cameraRequests===1&&!app.menuOpen,"actual Camera redirect"))return;app.menuOpen=true;step=10;return;}
        if(step===10){if(h.search("CAMERA // ZOOM"))step++;return;}
        if(step===11){if(!h.selected("us.zoom.zoom")||!h.verify("zoom"))return;
            const exactZoom = app.selectedResult();
            cameraRegistration.displayName="OPTICS"; cameraRegistration.canonicalHumanName="OPTICS";
            // The query can remove the renamed row; retain its actual identity for the assertion.
            if(!h.check(app.appRouteDisplayName(exactZoom,"") === "OPTICS // Zoom","live exact owner rename changes alias"))return;
            cameraRegistration.displayName="CAMERA"; cameraRegistration.canonicalHumanName="Camera";step=111;return;}
        if(step===111){
            if(!h.selected("us.zoom.zoom"))return;
            if(!h.check(h.click(h.get("appControlLaunchAction"))&&h.zoomRequests===1&&!app.menuOpen,"actual Zoom bridge"))return;app.menuOpen=true;step=12;return;}
        if(step===12){if(h.search("PA External Camera"))step++;return;}
        if(step===13){
            if(!h.selected("org.example.externalcamera"))return;
            const row=h.get("appControlAppSourceLabel"),detail=h.get("appControlDetailAppIcon"),action=h.get("appControlLaunchAction"),plain=h.launchCaption();
            if(!row||!detail||!action||!plain||detail.status!==Image.Ready)return;
            if(!h.check(!app.apolloLaunchRoute(app.selectedResult())&&badgeSemantic(row,"FLATPAK",Colors.magenta,Colors.magenta)&&action.targetIsFlatpak&&!action.targetIsApollo&&idleActionSemantic(action,Colors.magenta)&&plain.text.includes("✉︎")&&plain.text.includes("FLATPAK")&&!h.find(action,"openKeyArtwork",false),"unrelated Flatpak uses shared key and retains own app icon"))return;
            h.capture(detail,"ordinary-detail-icon",14);return;
        }
        if(step===14){
            const action=h.get("appControlLaunchAction"),plain=h.launchCaption();
            if(!action||!plain)return;
            if(!h.check(h.click(h.get("appControlAppSourceLabel")),"ordinary row pointer selection"))return;
            // Source-owned idle color is magenta; ordinary hover still turns
            // the face yellow and ink orange.
            pointer.mouseMove(action,action.width/2,action.height/2,20,Qt.NoButton,Qt.NoModifier);
            if(!h.check(action.hovered&&Qt.colorEqual(action.fillColor,Colors.yellow)&&Qt.colorEqual(plain.color,Colors.orange),"actual Flatpak hover state"))return;
            pointer.mousePress(action,action.width/2,action.height/2,Qt.LeftButton,Qt.NoModifier,0);step++;return;
        }
        if(step===15){
            const action=h.get("appControlLaunchAction"),plain=h.launchCaption(),searchBox=h.get("appControlSearchInput");
            if(!action||!plain||!searchBox)return;
            if(!h.check(action.pressed&&Qt.colorEqual(action.fillColor,Colors.magenta)&&Qt.colorEqual(plain.color,Colors.black),"actual Flatpak press state"))return;
            // Release outside, no launch of external fixture desktop.
            pointer.mouseMove(searchBox,searchBox.width/2,searchBox.height/2,20,Qt.LeftButton,Qt.NoModifier);
            pointer.mouseRelease(searchBox,searchBox.width/2,searchBox.height/2,Qt.LeftButton,Qt.NoModifier,0);
            if(h.search("Post Apollo Shelf"))step++;return;
        }
        if(step===16){
            if(!h.selected("post-apollo-shelf")||!h.verify("credenza"))return;
            if(h.search("Credenza"))step++;return;
        }
        if(step===17){
            if(!h.selected("post-apollo-shelf")||!h.verify("credenza"))return;
            const action=h.get("appControlLaunchAction"),suffix=h.get("appControlApolloLaunchText");
            if(!h.check(h.click(h.get("appControlAppSourceLabel")),"Credenza exact row pointer selection"))return;
            pointer.mouseMove(action,action.width/2,action.height/2,20,Qt.NoButton,Qt.NoModifier);
            if(!h.check(action.hovered&&Qt.colorEqual(action.fillColor,Colors.yellow)&&Qt.colorEqual(suffix.color,Colors.orange),"actual Apollo hover state"))return;
            pointer.mousePress(action,action.width/2,action.height/2,Qt.LeftButton,Qt.NoModifier,0);step++;return;
        }
        if(step===18){
            const action=h.get("appControlLaunchAction"),suffix=h.get("appControlApolloLaunchText");
            if(!h.check(action.pressed&&h.credenzaRequests===0&&Qt.colorEqual(action.fillColor,Colors.magenta)&&Qt.colorEqual(suffix.color,Colors.black),"Apollo held, no owner call yet"))return;
            pointer.mouseRelease(action,action.width/2,action.height/2,Qt.LeftButton,Qt.NoModifier,0);step++;return;
        }
        if(step===19){
            if(!h.check(h.credenzaRequests===1&&credenza.menuOpen&&!app.menuOpen,"actual Credenza native owner opens once, App Control closes"))return;
            credenza.close(); app.menuOpen=true;step=190;return;
        }
        if(step===190){if(h.search("PA Clock"))step=191;return;}
        if(step===191){
            if(!h.selected("org.gnome.clocks"))return;
            const action=h.get("appControlLaunchAction"),caption=h.launchCaption();
            if(!action||!caption)return;
            if(!h.check(action.available&&action.targetIsFlatpak&&!action.targetIsApollo&&caption.text.includes("✉︎")&&caption.text.includes("FLATPAK")&&!h.find(action,"openKeyArtwork",false),"exact Clocks external Flatpak admitted"))return;
            if(!h.check(h.click(action)&&!app.menuOpen&&h.settingsRequests===2&&h.cameraRequests===1&&h.zoomRequests===1&&h.credenzaRequests===1,"Clocks executes its external desktop once not internal owner"))return;
            app.menuOpen=true;step=20;return;
        }
        if(step===20){
            const system=h.get("appControlSystemModeButton"),art=h.find(system,"apolloConsoleArtwork");
            if(!art||!art.artworkReady)return;
            if(!h.check(h.click(system)&&app.selectedModeIndex===app.systemModeIndex&&art.artworkState==="open"
                &&String(art.source).endsWith("/assets/icons/apollo-console-open.svg"),"real SYSTEM mode selects canonical open artwork"))return;
            app.switchMode(app.favoritesModeIndex,false);step=21;return;
        }
        if(step===21){
            const filter=h.get("appControlFavoritesSystemFilter"),art=h.find(filter,"apolloConsoleArtwork");
            if(!art||!art.artworkReady)return;
            if(!h.check(h.click(filter)&&app.favoritesFilterMode===app.systemModeIndex&&art.artworkState==="open"
                &&String(art.source).endsWith("/assets/icons/apollo-console-open.svg"),"real Favorites SYSTEM filter is view-only and uses shared artwork"))return;
            app.switchMode(app.filesModeIndex,false);step=22;return;
        }
        if(step===22){
            if(app.fileScanLoading||app.fileCurrentDir!==Quickshell.env("HOME"))return;
            if(!h.search("pa-canonical-key-fixture"))return;
            step=23;return;
        }
        if(step===23){
            const entry=app.selectedResult();
            if(!entry||entry.name!=="pa-canonical-key-fixture"){if(app.resultCount()>1)app.selectedResultIndex=1;return;}
            const open=h.get("appControlFileAction_0"),terminal=h.get("appControlFileAction_3");
            const openArt=h.find(open,"openKeyArtwork"),termArt=h.find(terminal,"openKeyArtwork");
            if(!open||!terminal||!openArt||!termArt||openArt.status!==Image.Ready||termArt.status!==Image.Ready)return;
            if(!h.check(exactKeyState(open,openArt)&&exactKeyState(terminal,termArt)&&h.find(open,"openActionRenderedCaption").text==="ENTER DIRECTORY"&&h.find(terminal,"openActionRenderedCaption").text==="OPEN TERMINAL HERE","actual file actions receive canonical key and retained labels"))return;
            h.capture(openArt,"appcontrol-open-key",230);return;
        }
        if(step===230){
            const open=h.get("appControlFileAction_0"),openArt=h.find(open,"openKeyArtwork");
            if(!open||!openArt)return;
            pointer.mouseMove(open,open.width/2,open.height/2,20,Qt.NoButton,Qt.NoModifier);
            if(!h.check(exactKeyState(open,openArt)&&openArt.inkState.length>0,"actual file key hover/selection"))return;
            pointer.mousePress(open,open.width/2,open.height/2,Qt.LeftButton,Qt.NoModifier,0);
            if(!h.check(open.pressed&&openArt.inkState==="held"&&exactKeyState(open,openArt),"actual file key held"))return;
            pointer.mouseRelease(open,open.width/2,open.height/2,Qt.LeftButton,Qt.NoModifier,0);
            step=24;return;
        }
        if(step===24){
            if(app.fileCurrentDir!==Quickshell.env("HOME")+"/pa-canonical-key-fixture")return;
            console.info("APOLLO_ROUTE_ARTWORK_PASS exact Settings Camera Zoom Credenza Clocks SYSTEM and real directory Open key state");Qt.quit();
        }
    }}
}
