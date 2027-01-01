import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.components as Components
ShellRoot{
    id:h
    readonly property string longFolderName:"ABCDEFGHIJKLMNOPQRSTUVWXabcdefghijkl";property int stage:0;property int ticks:0;property int reads:0;property real memoryY:0;property real settingsY:0;property bool cold:Quickshell.env("PA_RAIL_COLD")==="1"
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture;function submit(r,done){if(r.action!=="read-type"){h.fail("unexpected network action");return;}h.reads++;const rows=Array.from({length:35},(_,i)=>({id:"fixture-"+i,name:"Saved fixture "+i,nativeType:"802-3-ethernet",modeId:"ethernet",profileType:"ethernet",timestamp:1760000000-i,active:false,editable:false}));done({ok:true,type:r.type,devices:[],savedProfiles:rows,trashExcludedCount:0,unavailableTimeCount:0});}}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true;railSettingsPath:Quickshell.env("PA_MANIFEST_OUT")+"/network-rail.json"}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_FOLDER_RAIL_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    function fits(btn){const l=btn?.documentLabelItem;if(!btn||!l)return false;const p=l.mapToItem(btn,0,0);return btn.width>=20&&p.x>=2&&p.x+l.width<=btn.width-2&&l.contentWidth<=l.width+1;}
    function y(i){return i.mapToItem(window.contentItem,0,0).y}
    function reveal(i){const sc=get("networkRailSettingsView");if(!sc||!i)return false;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));return true;}
    function centered(scroll,bar){const r=scroll.mapToItem(bar.parent,scroll.width,0).x;return bar.visible&&Math.abs((bar.x-r)-(bar.parent.width-bar.x-bar.width))<.6&&bar.x>=r}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.fail("timeout");return;}
        const prefs=window.railPreferences,v=get("networkModeRailView"),bar=get("networkModeRailScrollbar"),memory=get("networkMode_last-used"),settings=get("networkMode_settings");
        if(!prefs.writable||!v||!memory||!settings)return;
        if(h.cold){if(!h.check(prefs.state==="ready"&&prefs.document.folders.some(f=>f.name===h.longFolderName&&f.modeIds.includes("wireguard"))&&!prefs.document.folders.find(f=>f.id==="hardware").expanded,"cold exact persisted renamed/reordered layout"))return;console.info("NETWORK_FOLDER_RAIL_COLD_PASS");Qt.quit();return;}
        if(h.stage===0){const hw=get("networkFolder_hardware"),bt=get("networkMode_bluetooth");if(!hw||!bt)return;
            if(!h.check(memory.labelText==="Memory"&&settings.labelText==="Settings"&&hw.expanded&&get("networkFolder_virtual")?.expanded&&get("networkFolder_vpn")?.expanded&&h.centered(v,bar)&&h.y(memory)+memory.height<=h.y(v)&&h.y(settings)>=h.y(v)+v.height&&h.reads===0&&get("networkMode_hotspot")&&h.y(get("networkMode_wifi"))<h.y(get("networkMode_hotspot"))&&h.y(get("networkMode_hotspot"))<h.y(get("networkMode_ethernet")),"three open folders, centered left gutter and pinned controls"))return;
            if(!h.check(hw.foregroundColor===Components.Colors.orange&&hw.activeBorderColor===Components.Colors.orange&&hw.contentGlowColor===Components.Colors.orange&&hw.networkHash&&hw.contentGlowBehindInk,"actual expanded orange text/rim/hash"))return;
            const importButton=get("networkImportSavedVpn"),importCaption=get("networkImportSavedVpnLabel"),importHash=get("networkImportSavedVpnHash");if(!h.check(importButton&&importCaption?.color===Components.Colors.blue&&importHash?.ink===Components.Colors.blue&&importHash.glyph===importCaption,"exact blue import caption and safe mask"))return;
            h.stage=100;hw.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-folder-open.png");h.stage=101;});return;}
        if(h.stage===101){const hw=get("networkFolder_hardware");h.memoryY=h.y(memory);h.settingsY=h.y(settings);if(!h.check(h.click(hw),"actual hardware collapse pointer"))return;h.stage=1;return;}
        if(h.stage===1){if(prefs.state==="saving")return;const hw=get("networkFolder_hardware");if(!hw||hw.expanded||get("networkMode_bluetooth")||get("networkMode_wifi"))return;if(!h.check(!hw.expanded&&!get("networkMode_bluetooth")&&!get("networkMode_wifi")&&window.selectedMode==="wifi"&&h.reads===0,"explicit collapse hides only folder entries "+JSON.stringify([window.selectedMode,h.reads])))return;
            pointer.mouseMove(memory,memory.width/2,memory.height/2,0,Qt.NoButton,Qt.NoModifier);h.stage=102;return;}
        if(h.stage===102){const hw=get("networkFolder_hardware");if(!h.check(hw.foregroundColor===Components.Colors.blue&&hw.activeBorderColor===Components.Colors.blue&&hw.contentGlowColor===Components.Colors.blue&&hw.contentGlowBehindInk,"actual collapsed blue text/rim/hash"))return;hw.grabToImage(img=>img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-folder-closed.png"));
            pointer.mouseWheel(hw,hw.width/2,hw.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.stage=2;return;}
        if(h.stage===2){if(!h.check(v.contentY>0&&h.y(memory)===h.memoryY&&h.y(settings)===h.settingsY&&h.click(memory),"wheel scroll leaves both pinned rails invariant"))return;h.stage=3;return;}
        if(h.stage===3){const rv=get("networkExtraTypeInventory"),rb=get("networkExtraScrollbar");if(!rv||!rb||!h.centered(rv,rb))return;if(!h.check(window.selectedMode==="last-used"&&h.reads===1&&h.centered(rv,rb)&&h.click(settings),"Memory exact recency dispatch and centered right gutter, Settings reachable"))return;h.stage=4;return;}
        if(h.stage===4){const pane=get("networkRailSettings"),field=get("networkSettingsFolderName");if(!pane||!field)return;const name=get("networkSettingsFolder_hardware"),up=get("networkSettingsFolderUp_hardware"),down=get("networkSettingsFolderDown_hardware");if(!name||!up||!down)return;const row=name.parent;if(!h.check([name,up,down].every(btn=>btn.x>=0&&btn.x+btn.width<=row.width+.5)&&(!row.stacked||Math.abs(name.width-row.width)<.5&&up.y>=name.height&&down.y>=name.height),"all actual folder actions remain within row and compact label preserves hit area"))return;if(!h.check(window.settingsMode&&!get("networkExtraTypeInventory")&&h.reads===1,"internal settings panel only, no native network read"))return;reveal(field);h.stage=5;return;}
        if(h.stage===5){const field=get("networkSettingsFolderName");if(!h.check(click(field)&&field.activeFocus,"actual folder name input"))return;field.clear();field.insert(0,h.longFolderName);reveal(get("networkSettingsAddFolder"));h.stage=6;return;}
        if(h.stage===6){if(!h.check(click(get("networkSettingsAddFolder")),"actual Add folder pointer"))return;h.stage=7;return;}
        if(h.stage===7){if(prefs.state==="saving")return;const f=prefs.document.folders.find(f=>f.name===h.longFolderName);if(!h.check(!!f&&f.modeIds.length===0,"actual disk acknowledged new folder"))return;const b=get("networkSettingsFolder_folder-1");if(!b)return;reveal(b);h.stage=71;return;}
        if(h.stage===71){const b=get("networkSettingsFolder_folder-1");if(!h.check(h.fits(b)&&b.labelFontSize<b.preferredLabelFontSize&&b.labelText.startsWith(h.longFolderName)&&click(b)&&get("networkRailSettings").selectedFolder==="folder-1","long compact folder label stays inside its face and pointer selects "+JSON.stringify([b?.width,b?.documentLabelItem?.width,b?.documentLabelItem?.contentWidth])) )return;reveal(get("networkSettingsFolder_virtual"));h.stage=8;return;}
        if(h.stage===8){if(!h.check(click(get("networkSettingsFolder_virtual")),"choose Virtual folder"))return;h.stage=81;return;}
        if(h.stage===81){const b=get("networkSettingsMode_wireguard");if(!b)return;reveal(b);h.stage=9;return;}
        if(h.stage===9){if(!h.check(click(get("networkSettingsMode_wireguard"))&&get("networkRailSettings").selectedMode==="wireguard","choose exact WireGuard entry"))return;reveal(get("networkSettingsFolderDestination"));h.stage=10;return;}
        if(h.stage===10){if(!h.check(click(get("networkSettingsFolderDestination")),"real destination combo"))return;h.stage=11;return;}
        if(h.stage===11){const c=get("networkSettingsFolderDestination");const index=c.model.findIndex(f=>f.name===h.longFolderName);const o=find(c.popup?.contentItem,c.objectName+"Option_"+index)??get(c.objectName+"Option_"+index);if(!o)return;if(!h.check(click(o),"actual Lab destination pointer"))return;reveal(get("networkSettingsMoveMode"));h.stage=12;return;}
        if(h.stage===12){const pane=get("networkRailSettings"),btn=get("networkSettingsMoveMode");if(!h.check(pane.selectedMode==="wireguard"&&pane.destination==="folder-1"&&btn.interactive&&click(btn),"move exact entry "+JSON.stringify([pane.selectedMode,pane.destination,btn.interactive,btn.mapToItem(window.contentItem,0,0)])))return;h.stage=13;return;}
        if(h.stage===13){if(prefs.state==="saving")return;const custom=prefs.document.folders.find(f=>f.name===h.longFolderName);if(!h.check(custom.modeIds.includes("wireguard")&&!prefs.document.folders.find(f=>f.id==="virtual").modeIds.includes("wireguard")&&h.reads===1,"exact logical move persisted no network action "+JSON.stringify([custom.modeIds,prefs.notice,h.reads])))return;
            const b=get("networkMode_wireguard");if(!b)return;b.forceActiveFocus();h.stage=14;return;}
        if(h.stage===14){if(!h.check(click(get("networkMode_wireguard")),"actual moved row pointer dispatch"))return;h.stage=15;return;}
        if(h.stage===15){if(!h.check(window.selectedMode==="wireguard"&&h.reads===2&&h.y(memory)===h.memoryY&&h.y(settings)===h.settingsY,"same stable type after move, controls pinned"))return;if(window.screen.height>=900&&window.requestChassisLevel("expanded")){h.stage=16;return;}console.info("NETWORK_FOLDER_RAIL_PASS");Qt.quit();}
        if(h.stage===16){if(!h.check(h.centered(v,bar)&&Math.abs(h.y(memory)-h.y(v)+memory.height+4)<.6&&Math.abs(h.y(settings)-h.y(v)-v.height-4)<.6,"expanded actual pinned controls and centered gutter"))return;if(!h.check(click(settings),"open Settings at expanded width"))return;h.stage=17;return;}
        if(h.stage===17){const b=get("networkSettingsFolder_folder-1");if(!b)return;reveal(b);h.stage=18;return;}
        if(h.stage===18){const b=get("networkSettingsFolder_folder-1");if(!h.check(h.fits(b)&&b.labelFontSize===b.preferredLabelFontSize&&click(b)&&get("networkRailSettings").selectedFolder==="folder-1","expanded label restores normal font, same actual action"))return;console.info("NETWORK_FOLDER_RAIL_PASS");Qt.quit();}
    }}
}
