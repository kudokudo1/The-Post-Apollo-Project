const test=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const read=p=>fs.readFileSync(path.join(__dirname,"..",p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("widgets/ApolloMixerSizePolicy.js").replace(/^\.pragma library\s*/,""),policy);
const knots=[{width:1000,height:700,right:20},{width:1200,height:850,right:20},{width:1500,height:1030,right:20},{width:1920,height:1063,right:0}];
const frame=(tick,list=knots)=>({...policy.frameAt(tick,list)});
test("all four named stops honor Weather's exact geometry and endpoint",()=>{
    [0,33,67,100].forEach((tick,i)=>assert.deepEqual(frame(tick),knots[i]));
    const next=frame(34);
    assert.ok(next.width>1200 && next.height>850);
    assert.ok(frame(99).height<=1063);
});
test("absolute edge distances drive both axes, detent then release",()=>{
    const start={tick:33,rightDistance:1180,topDistance:840};
    for(const [raw,expected] of [[34,33],[36,33],[37,37],[45,45],[20,20]]) {
        const next=frame(raw);
        assert.equal(policy.dragTick(start.rightDistance+next.width+next.right-1220,
            start.topDistance+next.height-850,start,knots,33),expected);
    }
});
test("small output duplicate stops still permit progress and reversal",()=>{
    const k=[{width:640,height:463,right:20},{width:640,height:463,right:20},
             {width:640,height:463,right:20},{width:660,height:463,right:0}];
    assert.equal(policy.nearestTick(640,463,k,34),34);
    assert.equal(policy.nearestTick(659,463,k,69),98);
    assert.equal(policy.nearestTick(640,463,k,98),67);
});
test("legacy dimensions migrate by proximity and tick stores are strict",()=>{
    assert.equal(policy.restoredTick('{"width":1200,"height":850}',knots),33);
    assert.equal(policy.restoredTick('{"version":2,"tick":45}',knots),45);
    for(const raw of ['{"version":2,"tick":101}','{"version":2,"tick":22.5}','{"width":0,"height":500}','{"width":1000,"height":700,"x":1}'])
        assert.equal(policy.restoredTick(raw,knots),null,raw);
});

test("fixed padded envelope clips at all physical output edges",()=>{
    assert.deepEqual({...policy.padding(knots[0],1920,1080,9)},{left:10,right:10,top:9,bottom:10});
    assert.deepEqual({...policy.padding(knots[3],1920,1080,9)},{left:0,right:0,top:9,bottom:8});
});
test("perimeter hit and outward signs work at all four edges and corners",()=>{
    for (const [x,y,xSign,ySign] of [[-9,99,1,0],[1008,99,-1,0],
            [500,-9,0,-1],[500,709,0,1],[-8,-8,1,-1],[1008,709,-1,1]]) {
        assert.deepEqual({...policy.perimeterAxes(x,y,1000,700)},{hit:true,x:xSign,y:ySign});
        const start={tick:33,rightDistance:1000,topDistance:650,xSign,ySign};
        assert.ok(policy.dragTick(1000+xSign*100,650+ySign*100,start,knots,33)>33);
    }
    assert.equal(policy.perimeterAxes(500,400,1000,700).hit,false);
});
test("only one size owner, focused grave enables a masked perimeter",()=>{
    const owner=read("widgets/ApolloMixerW.qml");
    assert.match(owner,/tesseractResizeProgress: mixer.sizeTick/);
    assert.match(owner,/onManagedResizeProgressRequested: tick => mixer.requestSizeTick\(tick\)/);
    assert.match(owner,/mask: Region \{/);
    assert.match(owner,/x: mixer.resizeKeyHeld \? 0 : mixer.resizePadding.left/);
    assert.match(owner,/acceptedButtons: Qt.LeftButton/);
    assert.match(owner,/modifiers !== Qt.NoModifier/);
    assert.match(owner,/Qt.Key_QuoteLeft/);
    assert.doesNotMatch(owner,/Qt.RightButton|Qt.MetaModifier|customSize|ResizeGrip|text: "↙"/);
});

test("active drag targets survive layer-shell size and padding updates",()=>{
    const owner=read("widgets/ApolloMixerW.qml");
    // The gear drawer has its own Repeater before the actual resize strips.
    // Scope this witness to the live fixed perimeter delegate, not gear rows.
    const perimeter=owner.indexOf('objectName: "apolloMixerResizePerimeter"');
    assert.ok(perimeter>0);
    const repeat=owner.lastIndexOf("Repeater {",perimeter);
    assert.ok(repeat>0);
    const strips=owner.slice(repeat);
    assert.match(strips,/model: 4\s+delegate: MouseArea/);
    assert.match(strips,/required property int index/);
    assert.match(strips,/width: horizontal \? mixer.resizeHitWidth/);
    assert.doesNotMatch(strips,/model: \[|required property var modelData/);
});

test("bottom cap uses a mapped same-output reference, otherwise the shared fallback",()=>{
    const reference={panelTopMargin:2,height:1045,frameInset:8};
    assert.equal(policy.visibleBottom(1080,9,reference),1039);
    assert.equal(policy.visibleBottom(1080,9,null),1067);
    assert.equal(policy.visibleBottom(1080,9,{...reference,height:0}),1067);
    assert.equal(policy.visibleBottom(1080,9,{...reference,height:9000}),1080);
    const owner=read("widgets/ApolloMixerW.qml");
    assert.match(owner,/screen.name === notificationsReference.screen.name/);
    assert.match(owner,/matchingNotificationsOutput \? notificationsReference : null/);
    assert.match(owner,/chassisTopInset, chassisBottomGap, right/);
    const shell=read("shell.qml"), dock=read("modules/Volumebar.qml");
    assert.match(shell,/mixerNotificationsReference: notificationsHubWindow/);
    assert.match(dock,/item.notificationsReference = Qt.binding/);
    assert.doesNotMatch(shell,/mixerWindow.chassisLevel === "fullscreen"/);
});

test("vertical drag reaches FULL even with a capped, rounded final plateau",()=>{
    const capped=[...knots.slice(0,3),{width:1920,height:1034,right:0}];
    const start={tick:67,rightDistance:1000,topDistance:400,xSign:0,ySign:1};
    assert.equal(policy.dragTick(1000,450,start,capped,67),100);
    assert.equal(policy.dragTick(1000,400,start,capped,67),67);
});

test("perimeter accepts deeper inside starts without capturing the center",()=>{
    for (const [x,y,xSign,ySign] of [[16,400,1,0],[984,400,-1,0],[500,16,0,-1],[500,684,0,1]]) {
        assert.deepEqual({...policy.perimeterAxes(x,y,1000,700)},{hit:true,x:xSign,y:ySign});
    }
    assert.equal(policy.perimeterAxes(19,400,1000,700).hit,false);
    const owner=read("widgets/ApolloMixerW.qml");
    assert.match(owner,/defaultOrigin:Qt.point\(mixer.viewportWidth-mixer.implicitWidth,0\)/);
    assert.match(owner,/top:mixer.sizeBeforeDrag\?\.anchor\?\.top\?\?placement.top/);
    assert.match(owner,/mixer.sizeBeforeDrag\?\.anchor\?\.right\?\?Math.max\(0,mixer.viewportWidth-mixer.implicitWidth-placement.left\)/);
    assert.match(owner,/right: \(mixer.sizeBeforeDrag \? mixer.sizeBeforeDrag.surfaceWidth : scope.width\) - point.x,\s*top: point.y/);
    assert.match(owner,/mixer.resizeKeyHeld \? Math.min\(mixer.width, mixer.resizeHitWidth\)/);
});

test("Sway drag samples stay in the press frame and release keeps the last motion",()=>{
    const owner=read("widgets/ApolloMixerW.qml");
    assert.match(owner,/surfaceWidth: scope.width/);
    assert.match(owner,/onReleased: mixer.finishResize\(\)/);
    assert.doesNotMatch(owner,/onReleased: event => \{[^}]*previewResize/s);
    const start={tick:0,rightDistance:1025,topDistance:150,xSign:1,ySign:0};
    const configuredWidths=[1030,1054,1073];
    const compositorPressWidth=configuredWidths[0];
    const compositorMotion=[-20,-45,-80];
    let prior=0;
    const measured=compositorMotion.map(x=>prior=policy.dragTick(compositorPressWidth-x,150,start,knots,prior));
    assert.deepEqual(measured,[4,8,14]);
});
