import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: test
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:Number(Quickshell.env("PA_STAR_WIDTH")); panelLeftMargin:450; panelTopMargin:100
        splitHifiPlayers:false; rightSidePanelOpen:true; sideMixerOpen:true; opticalOpen:true; receiverBayOpen:true; contextTrayManualOpen:true
        keyboardPreviewOpen:true; px2Open:true
        anchors.top:true; anchors.left:true
    }
    readonly property var names:["mediaDeckPx5TitleStar","mediaDeckPx10TitleStar","mediaDeckPx1TitleStar","mediaDeckPx2TitleStar","mediaDeckPx7TopStarPaint","mediaDeckPx3TitleStar","mediaDeckPx6TitleStar","mediaDeckPx9TitleStar"]
    function find(parent,name) { if(!parent)return null; if(parent.objectName===name)return parent;
        for(const child of parent.children??[]){const found=find(child,name);if(found)return found;} return null; }
    function need(ok,why) {if(!ok)throw Error(why);}
    function pixel(star) {
        const data=star.getContext("2d").getImageData(0,0,14,14).data;
        const alpha=(x,y)=>data[(y*14+x)*4+3];
        const light=(x,y)=>{const i=(y*14+x)*4;return (data[i]+data[i+1]+data[i+2])*data[i+3]/255;};
        need(alpha(0,0)===0 && alpha(13,13)===0 && alpha(7,7)>180,"engraved four-point alpha silhouette at "+star.objectName);
        need(light(7,12)>light(7,1),"lower lip should reflect more light than upper recess "+star.objectName+" "+light(7,12)+" "+light(7,1));
    }
    Timer { interval:300; running:true; repeat:true
        property int ticks:0
        onTriggered:try {
            need(++ticks<45,"timeout finding eight marks "+test.names.map(name=>!!test.find(deck.contentItem,name)));
            if(deck.sideMixerCanOpen && !deck.sideMixerOpen)deck.sideMixerOpen=true;
            if(deck.opticalCanOpen && !deck.opticalOpen)deck.opticalOpen=true;
            const stars=test.names.map(name=>test.find(deck.contentItem,name));
            if(stars.some(star=>!star?.visible || !star.available))return;
            if(ticks<5)return;
            const [px5,px10,px1,px2,px7,px3,px6,px9]=stars;
            for(const star of stars){need(star.width===14 && star.height===14,"brand size "+star.objectName);test.pixel(star);}
            need(px5.x>=px5.parent.implicitWidth+5 && px5.x+px5.width<=px5.parent.width,"PX5 adjacent after title without overlap");
            const receiver=test.find(deck.contentItem,"mediaDeckReceiverBayLabel");
            need(receiver && px10.x===receiver.x+receiver.width+6,"PX10 label gap");
            need(px1.parent.x<50 && px2.parent.x>800 && px1.y===px2.y && px1.y+px1.height<0,"PX1/PX2 mirror the vertical nameplate rail");
            const starGroup=px7.parent.parent, dot=test.find(deck.contentItem,"mediaDeckPx7LightTopDot");
            need(starGroup.objectName==="mediaDeckPx7DarkTopStar" && dot && starGroup.x+starGroup.width<dot.x,"PX7 existing logo and dot separation");
            need(!test.find(deck.contentItem,"mediaDeckPx7TopStarHash"),"no separate floating logo halo");
            const screen=test.find(deck.contentItem,"mediaDeckContextTrayScreen");
            need(px3.parent.objectName==="mediaDeckContextTrayChassis" && px3.x>=deck.contextTrayCornerCut && px3.y+px3.height<screen.y,"PX3 top-left plastic gap above glass");
            const mixer=test.find(deck.contentItem,"mediaDeckMixerEngraving");
            const optical=test.find(deck.contentItem,"mediaDeckOpticalEngraving");
            const readout=test.find(deck.contentItem,"mediaDeckOpticalCompactReadout");
            need(mixer && px6.parent===mixer.parent &&
                 Math.abs(px6.x+px6.width+6-(mixer.x+mixer.width-mixer.haloInset-mixer.implicitWidth))<1.1,
                 "PX6 adjacent inward of actual right-aligned glyphs");
            need(optical && px9.parent===optical.parent &&
                 Math.abs(px9.x-(optical.x+optical.haloInset+optical.implicitWidth+6))<1.1,
                 "PX9 adjacent after left-aligned glyphs");
            need(!readout.visible || readout.y>=px9.y+px9.height || readout.x>=px9.x+px9.width+4,
                 "PX9 compact status avoids engraved mark");
            console.warn("MEDIA_DECK_ENGRAVED_STARS_PASS",deck.panelWidth,px5.x,px10.x,px1.parent.x,px2.parent.x,starGroup.x,px3.x);Qt.quit();
        }catch(e){console.error("MEDIA_DECK_ENGRAVED_STARS_FAIL",String(e));Qt.exit(1);}
    }
}
