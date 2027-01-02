import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.social
import qs.services.connections
import "widgets/messanger" as Social
ShellRoot {
    id:h
    TestEvent { id:pointer }
    property int stage:0
    property int ticks:0
    property bool ticking:false
    property bool corruptReady:false
    readonly property var owners:[SocialOrganizationDirectoryStore,SocialLocalPortfoliosStore,
        SocialLocalOrganizationStructureStore,SocialLocalUnitLocationLinksStore,
        SocialLocalBranchLocationLinksStore,SocialLocalFunctionalReportingStore,SocialOrganizationLinksStore]
    function check(ok,msg) { if(!ok) throw Error(msg); }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]) { const got=find(child,name);if(got)return got; }
        return null;
    }
    Window {
        width:520;height:400;visible:true
        Social.IdentityCenterLocalRefreshAll {
            id:all
            width:parent.width
            directoryStore:SocialOrganizationDirectoryStore
            portfolioStore:SocialLocalPortfoliosStore
            structureStore:SocialLocalOrganizationStructureStore
            functionLocationStore:SocialLocalUnitLocationLinksStore
            branchLocationStore:SocialLocalBranchLocationLinksStore
            reportingStore:SocialLocalFunctionalReportingStore
            socialLinksStore:SocialOrganizationLinksStore
        }
    }
    Process {
        id:corrupt
        command:["/usr/bin/python3","-B","-c",
            "import os,pathlib; p=pathlib.Path(os.environ['XDG_DATA_HOME'])/'post-apollo/social';p.mkdir(parents=True,mode=0o700,exist_ok=True);f=p/'local-organizations-v1.json';f.write_text('synthetic-invalid');f.chmod(0o600)"]
        onExited:code=> { if(code===0)h.corruptReady=true;else Qt.exit(1); }
    }
    Timer {
        interval:100;repeat:true;running:true
        onTriggered: {
            if(h.ticking)return;h.ticking=true;
            try {
                if(++h.ticks>160)throw Error("timeout stage "+h.stage+" identity="+SocialIdentityStore.storageState+" account="+SocialAccountDetailsStore.state);
                const btn=h.find(all,"orgRefreshAllButton");
                if(!btn)return;
                switch(h.stage) {
                case 0:
                    if(!all.canRefresh)return;
                    h.check(h.owners.every(o=>o.state==="ready"&&o.readbackLifecycle.phase==="idle"),"startup readers must not manufacture repeat success");
                    pointer.mouseClick(btn,btn.width/2,btn.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    h.check(btn.repeatLifecycle.phase==="running"&&all.acceptedRefreshCount===7,"actual aggregate pointer admitted seven readers");
                    h.check(!all.requestRefresh(),"duplicate aggregate read refused");
                    h.stage++;return;
                case 1:
                    if(all.refreshInProgress)return;
                    h.check(btn.repeatLifecycle.phase==="success"&&btn.repeatLifecycle.progress===1&&all.lastRefreshResult.indexOf("REFRESH COMPLETE")===0,"all exact owner receipts did not settle");
                    h.check(h.owners.every(o=>o.readbackLifecycle.phase==="success"&&o.readbackLifecycle.generation===1),"unexpected repeat or false owner success");
                    corrupt.running=true;h.stage++;return;
                case 2:
                    if(!h.corruptReady)return;
                    pointer.mouseClick(btn,btn.width/2,btn.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    h.stage++;return;
                case 3:
                    if(all.refreshInProgress)return;
                    h.check(btn.repeatLifecycle.phase==="failure"&&SocialOrganizationDirectoryStore.readbackLifecycle.phase==="failure","malformed local envelope falsely confirmed");
                    h.check(all.lastRefreshResult.indexOf("ERRORS")>=0 && h.owners.slice(1).every(o=>o.readbackLifecycle.phase==="success"),"failure not exact scoped");
                    if(SocialIdentityStore.storageState==="loading"||SocialAccountDetailsStore.state==="loading")return;
                    h.check(ConnectionsRegistry.refreshSocial() && ConnectionsRegistry.socialReadbackLifecycle.phase==="running","actual registry local-only dual read admission");
                    h.check(!ConnectionsRegistry.refreshSocial(),"duplicate registry read refused");
                    h.stage++;return;
                case 4:
                    if(ConnectionsRegistry.socialReadbackLifecycle.busy)return;
                    h.check(ConnectionsRegistry.socialReadbackLifecycle.phase==="success"&&ConnectionsRegistry.socialReadbackLifecycle.progress===1,
                        "identity / account read receipts not both settled "+SocialIdentityStore.storageState+" "+SocialAccountDetailsStore.state);
                    // Owner roster replacement cancels the old aggregate, not the actual existing readers.
                    pointer.mouseClick(btn,btn.width/2,btn.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    all.directoryStore=null;
                    h.stage++;return;
                case 5:
                    if(all.refreshInProgress)return;
                    h.check(btn.repeatLifecycle.phase==="cancelled"&&all.lastRefreshResult.indexOf("CANCELLED")>=0,"stale aggregate result accepted");
                    console.info("SOCIAL_LOCAL_READBACK_NATIVE_PASS");Qt.exit(0);return;
                }
            } catch(e){console.error("SOCIAL_LOCAL_READBACK_NATIVE_FAIL",e);Qt.exit(1);}
            finally {h.ticking=false;}
        }
    }
}
