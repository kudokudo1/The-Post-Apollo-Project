import QtQuick
import QtTest
import Quickshell
import "components"
import "widgets"
ShellRoot {
    id: h
    TestCase { id: pointer; when:false }
    property int phase:0; property int ticks:0
    property bool work:true
    MediaDeckTypedCordRegistry {
        id: bank
        rows:[{key:"tx",kind:"hdmi",role:"out",visible:true,seat:Qt.point(200,550),angle:180},
            {key:"rx",kind:"hdmi",role:"in",visible:true,seat:Qt.point(600,550),angle:180}]
    }
    MediaDeckHdmiLead {
        id:a; cordId:"adapter-hdmi-a"; sourceScreen:Quickshell.screens[0]; hardwareScale:.8; registry:bank
        initialA:Qt.point(200,220); initialB:Qt.point(600,220); retainedLeadLength:440; firstLooseAngle:0; secondLooseAngle:180
    }
    MediaDeckHdmiLead {
        id:b; cordId:"adapter-hdmi-b"; sourceScreen:Quickshell.screens[0]; hardwareScale:.8; registry:bank
        initialA:Qt.point(200,420); initialB:Qt.point(600,420); retainedLeadLength:440; firstLooseAngle:0; secondLooseAngle:180
    }
    MediaDeckApolloSongAnalog {
        id:c; cordId:"adapter-analog"; sourceScreen:Quickshell.screens[0]; hardwareScale:.8
        layoutHasInlineMode:true; inlineSwitchEnabled:true
        initialA:Qt.point(200,650); initialB:Qt.point(600,650); retainedLeadLength:440; firstLooseAngle:0; secondLooseAngle:180
    }
    MediaDeckVisualPatchRegistry {
        id: analogBank
        rows:[{id:"test-out",role:"out",visible:true,painted:true,point:Qt.point(100,100),angle:0},
            {id:"test-in",role:"in",visible:true,painted:true,point:Qt.point(800,100),angle:180},
            {id:"test-control",role:"control",visible:true,painted:true,point:Qt.point(800,150),angle:180}]
    }
    MediaDeckApolloSongAnalog {
        id:d; registry:analogBank; cordId:"adapter-bare"; sourceScreen:Quickshell.screens[0]; hardwareScale:.8
        initialA:Qt.point(100,100); initialB:Qt.point(800,100); retainedLeadLength:720; firstLooseAngle:0; secondLooseAngle:180
    }
    ApolloSongLooseModeAdapter { id: loose; workOnOutput: output=>h.work }
    function find(parent,name) {
        if(!parent)return null;
        if(parent.objectName===name)return parent;
        for(const child of parent.children??[]) { const hit=find(child,name);if(hit)return hit; }
        return null;
    }
    function bar(cord) {return find(cord.contentItem,cord.switchName);}
    function dir(cord) {return find(cord.contentItem,cord.cordId+"PatchCordDirection");}
    function clickDir(cord,button,x=.5) { const g=find(dir(cord),"mediaDeckInlineModeGrip"); pointer.mouseClick(g,g.width*x,g.height/2,button,Qt.NoModifier,20); }
    function grip(cord) {return find(bar(cord),"mediaDeckInlineModeGrip");}
    function click(cord,button,x=.5) {const g=grip(cord);pointer.mouseClick(g,g.width*x,g.height/2,button,Qt.NoModifier,20);}
    function require(ok,msg) {if(!ok) throw Error(msg);}
    Timer {
        id:t;repeat:true;running:true;interval:250
        onTriggered: try {
            if(++h.ticks>80)throw Error('timeout');
            if(h.phase<=10 && (((h.phase<4 || h.phase>5) && !h.bar(a)?.visible) || !h.bar(b)?.visible || !h.bar(c)?.visible))return;
            const own=ApolloSongInlineAdapterCustody;
            switch(h.phase) {
            case 0:
                h.require(a.inlineMode==='in' && b.inlineMode==='in' && c.inlineMode==='stereo','initial modes');
                h.click(a,Qt.LeftButton,.75);break;
            case 1:
                if(a.inlineMode!=='out')return;
                h.click(a,Qt.MiddleButton);break;
            case 2:
                if(!own.held)return;
                h.require(own.held.part.id==='adapter-hdmi-a:inline-adapter' && own.held.mode==='out' && !a.inlineAdapterInstalled
                    && a.inlineMode==='in' && loose.visible && h.find(h.bar(a),'mediaDeckInlineEmptyAdapterBerth').visible,'physical detach and safe neutral default');
                h.require(!own.canSeat(c),'incompatible analog socket');
                h.click(c,Qt.LeftButton);break;
            case 3:
                h.require(own.held?.part.id==='adapter-hdmi-a:inline-adapter' && c.inlineMode==='stereo','incompatible click has no mode action');
                h.work=false; a.inlineSwitchEnabled=false; break;
            case 4:
                h.require(loose.visible && own.held && !loose.workMode && loose.layerTier==='bottom','loose component remains at desktop level when no work view');
                // Begin on the desktop, then open work. This exact grab
                // cannot promote or acquire a work connection.
                const closedGrip=h.find(loose.contentItem,"apolloSongLooseInlineAdapterGrip");
                pointer.mousePress(closedGrip,closedGrip.width/2,closedGrip.height/2,Qt.LeftButton,Qt.NoModifier,20);
                h.work=true;
                h.require(loose.layerTier==='bottom' && !loose.portable.allowsWorkDrop,'closed-start grab cannot promote');
                const blockedTarget=h.bar(b).mount;
                let blocked=loose.contentItem.mapToItem(closedGrip,blockedTarget.x,blockedTarget.y);
                pointer.mouseMove(closedGrip,blocked.x,blocked.y,30);
                blocked=loose.contentItem.mapToItem(closedGrip,blockedTarget.x,blockedTarget.y);
                pointer.mouseRelease(closedGrip,blocked.x,blocked.y,Qt.LeftButton,Qt.NoModifier,20);
                h.require(!!own.held,'closed-start drag cannot attach');
                const g=h.find(loose.contentItem,"apolloSongLooseInlineAdapterGrip");
                const target=h.bar(b).mount;
                pointer.mousePress(g,g.width/2,g.height/2,Qt.LeftButton,Qt.NoModifier,20);
                const at=loose.contentItem.mapToItem(g,target.x,target.y);
                pointer.mouseMove(g,at.x,at.y,30);
                const end=loose.contentItem.mapToItem(g,target.x,target.y);
                pointer.mouseRelease(g,end.x,end.y,Qt.LeftButton,Qt.NoModifier,20);break;
            case 5:
                if(own.held)return;
                a.inlineSwitchEnabled=true;
                h.require(b.inlineAdapterReceipt.id==='adapter-hdmi-a:inline-adapter' && b.inlineMode==='out'
                    && a.inlineAdapterReceipt.id==='adapter-hdmi-b:inline-adapter' && a.inlineMode==='in','compatible transfer carries direction');
                bank.commit('tx','hdmi',a.firstId);a.endpointA.socketKey='tx';
                bank.commit('rx','hdmi',a.secondId);a.endpointB.socketKey='rx';break;
            case 6:
                if(!a.endpointA.hasClaim || !a.endpointB.hasClaim)return;
                h.require(!own.canLift(a) && !h.bar(a).canPick,'fitted route refuses removal');
                h.click(a,Qt.MiddleButton);break;
            case 7:
                h.require(!own.held && a.endpointA.hasClaim && a.endpointB.hasClaim && a.inlineMode==='in','no route unseat on refused removal');
                h.click(c,Qt.LeftButton);break;
            case 8:
                if(c.inlineMode!=='mono')return;
                h.click(c,Qt.MiddleButton);break;
            case 9:
                if(!own.held)return;
                h.require(own.held.part.kind==='analog-mode' && own.held.mode==='mono' && c.effectiveChannelMode==='stereo','detached mono does not leak into cord');
                h.click(c,Qt.LeftButton);break;
            case 10:
                if(own.held)return;
                h.require(c.effectiveChannelMode==='mono' && c.inlineAdapterReceipt.id==='adapter-analog:inline-adapter','reattach same analog adapter restores real channel setting');
                h.require(!h.bar(d).visible && !h.dir(d).visible && !d.directionReceipt && !d.inlineAdapterReceipt,'actual bare cord has no switches');
                h.require(own.issue('native-dir','analog-direction','out',{output:c.sourceScreen.name,x:300,y:550},c.directionAdapterSlot),'explicit fixture inventory admits one part');break;
            case 11:
                if(!h.dir(c)?.canPick)return;
                h.require(!own.canSeat(c) && !own.canSeat(a),'direction part refuses channel/HDMI berth');
                h.clickDir(c,Qt.LeftButton);break;
            case 12:
                if(own.held)return;
                h.require(c.directionReceipt?.id==='native-dir' && c.directionMode==='out' && c.effectiveChannelMode==='mono','both clips independently installed');
                h.require(h.dir(c).visible && h.bar(c).visible && (h.dir(c).box.x>=h.bar(c).box.x+h.bar(c).box.width+1 || h.bar(c).box.x>=h.dir(c).box.x+h.dir(c).box.width+1 || h.dir(c).box.y>=h.bar(c).box.y+h.bar(c).box.height+1 || h.bar(c).box.y>=h.dir(c).box.y+h.dir(c).box.height+1),'distinct nonoverlap clip barrels');
                h.clickDir(c,Qt.LeftButton,.1);break;
            case 13:
                if(c.directionMode!=='in')return;
                h.require(c.effectiveChannelMode==='mono','direction toggle preserves channel');h.clickDir(c,Qt.MiddleButton);break;
            case 14:
                if(!own.held || !h.dir(d)?.canPick)return;
                h.require(!c.directionReceipt && c.effectiveChannelMode==='mono' && own.held.part.id==='native-dir','lift independently');h.clickDir(d,Qt.LeftButton);break;
            case 15:
                if(own.held)return;
                h.require(d.directionReceipt?.id==='native-dir' && d.directionMode==='in' && !h.bar(d).visible && !h.dir(c).visible,'direction transferred exactly, no empty phantom barrel');
                h.click(c,Qt.MiddleButton);break;
            case 16:
                if(!own.held || !h.bar(d)?.canPick)return;
                h.require(!c.inlineAdapterReceipt && c.effectiveChannelMode==='stereo','channel lift restores neutral');h.click(d,Qt.LeftButton);break;
            case 17:
                if(own.held)return;
                h.require(!h.bar(c).visible && !h.dir(c).visible && d.effectiveChannelMode==='mono' && d.directionMode==='in' && d.directionReceipt?.id==='native-dir','two clips transfer independently to previously bare cord');
                h.require(d.accepted(d.firstId,'test-out') && !d.accepted(d.firstId,'test-in')
                    && d.accepted(d.secondId,'test-in') && !d.accepted(d.secondId,'test-control'),'actual direction admits only matching fixed roles');
                h.require(analogBank.attach(d.firstId,'test-out','cable') && analogBank.attach(d.secondId,'test-in','cable'),'synthetic exact reservations');
                d.endpointA.socketKey='test-out';d.endpointB.socketKey='test-in';break;
            case 18:
                if(!d.endpointA.hasClaim || !d.endpointB.hasClaim)return;
                h.require(!own.canLift(d.directionAdapterSlot) && !d.directionAdapterSlot.canReturnInlineAdapter && !d.directionModeAllowed('out'), 'both seated direction and clip removal locked');
                h.clickDir(d,Qt.LeftButton,.75);
                h.require(h.dir(d).directionRejected && d.endpointA.rejectedSignal && d.endpointB.rejectedSignal
                    && d.directionMode==='in','actual denied direction click lights both exact seats');
                h.clickDir(d,Qt.LeftButton,.25);
                h.require(!h.dir(d).directionRejected && !d.endpointA.rejectedSignal && !d.endpointB.rejectedSignal,
                    'compatible current setting clears visual refusal');
                d.requestDirectionMode('out');h.require(d.directionMode==='in' && analogBank.reservations[d.firstId]==='test-out' && analogBank.reservations[d.secondId]==='test-in','no silent direction or seat changes');
                console.info('APOLLOSONG_INLINE_ADAPTERS_NATIVE_PASS');t.stop();Qt.exit(0);return;
            }
            h.phase++;
        } catch(e) {console.error('APOLLOSONG_INLINE_ADAPTERS_NATIVE_FAIL',h.phase,String(e));t.stop();Qt.exit(1);}
    }
}
