import QtQuick
import Quickshell
import "widgets"
import "widgets/MediaDeckCordGeometry.js" as Cord

ShellRoot {
    id: h
    property int ticks: 0
    property int phase: 0
    MediaDeckApolloSongAnalog {
        id: cable
        cordId: "private-static-shoulder"
        sourceScreen: Quickshell.screens[0]
        hardwareScale: .8
        homePainted: true
        initialSocket: "fixture:px6-bottom"
        homeRow: ({id:initialSocket,home:firstId,angle:0,point:Qt.point(500,316),
            jointPoint:Qt.point(500,321.08),flushPaintedShoulder:true,visible:true})
        retainedLeadLength: 200
        secondLooseAngle: 45
        initialB: Qt.point(530 + Math.sin(Math.PI/4)*33.6,270-Math.cos(Math.PI/4)*33.6)
    }
    function fail(why) { timer.stop(); console.error("STATIC_SHOULDER_FAIL",why); Qt.exit(1); }
    function same(a,b) { return Math.hypot(a.x-b.x,a.y-b.y)<.001; }
    function peak(route) {
        const parts=Array.isArray(route)?route:[route];
        return Math.max(Cord.shoulderCurvature(parts[0],false),Cord.shoulderCurvature(parts[parts.length-1],true));
    }
    Timer {
        id: timer
        running:true; repeat:true; interval:160
        onTriggered: {
            if(++h.ticks>70) return h.fail("timeout");
            if(!cable.route||!cable.dockedPaintRoute||!cable.endpointA.hasClaim||!cable.endpointB.paintHead) return;
            if(cable.captured||cable.endpointB.hasClaim||cable.endpointA.pulled||cable.endpointB.pulled)
                return h.fail("fixture is not settled one-fixed");
            const original=cable.route, painted=cable.dockedPaintRoute;
            const a=cable.endpointA.livePaintHeadFrame, b=cable.endpointB.presentedHeadFrame;
            const p=h.peak(original), q=h.peak(painted);
            if(h.phase===2) {
                if(!h.same(b.junction,Qt.point(700,350))) return;
                if(Array.isArray(painted)|| !h.same(Cord.routeEndpoint(painted,false),a.junction)
                    || !h.same(Cord.routeEndpoint(painted,true),b.junction)
                    || Math.abs(painted.mid.y-a.junction.y)>2
                    || painted.c1.y<a.junction.y+10 || painted.c2.y>b.junction.y-10
                    || Math.abs(Cord.routeLength(painted)-Cord.returnLayLength(a.junction,b.junction,250))>.9
                    || cable.retainedLeadLength!==250)
                    return h.fail("opposing visible exits failed to relax into two broad bends");
                console.info("STATIC_SHOULDER_GEOMETRY",JSON.stringify(["opposed",a.junction,b.junction,painted,Cord.routeLength(painted)]));
                timer.stop(); console.info("STATIC_SHOULDER_PASS"); Qt.exit(0); return;
            }
            if(h.phase===1) {
                if(!h.same(b.junction,Qt.point(500,460))) return;
                if(Array.isArray(painted)|| Math.abs(p-q)>.001
                    || !h.same(Cord.routeEndpoint(painted,false),a.junction)
                    || !h.same(Cord.routeEndpoint(painted,true),b.junction))
                    return h.fail("ordinary settled lay changed");
                h.phase=2;
                cable.retainedLeadLength=250;
                cable.endpointB.looseHome=Qt.point(700,383.6);
                return;
            }
            console.info("STATIC_SHOULDER_GEOMETRY",JSON.stringify([a.junction,b.junction,p,q,Cord.routeLength(original),Cord.routeLength(painted)]));
            if(Array.isArray(original)||p<2) return h.fail("fixture does not reproduce concentrated bend");
            if(!Array.isArray(painted)||q>p*.45) return h.fail("settled cord still has a sharp reversed shoulder");
            if(!h.same(Cord.routeEndpoint(painted,false),a.junction)||!h.same(Cord.routeEndpoint(painted,true),b.junction)
                    || Math.abs(Cord.routeLength(painted)-Cord.routeLength(original))>.8 || cable.retainedLeadLength!==200)
                return h.fail("rounding changed an exact weld or owned stock");
            h.phase=1;
            cable.secondLooseAngle=180;
            cable.endpointB.looseHome=Qt.point(500,493.6);
        }
    }
}
