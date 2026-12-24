const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=f=>fs.readFileSync(path.join(root,f),"utf8");
const deckCode=read("widgets/MediaDeckW.qml");
const launch=deckCode.slice(deckCode.indexOf("        function parkFrontExact("),
    deckCode.indexOf("\n    }",deckCode.indexOf("        function parkFrontExact(")));
const takeMenu=deckCode.slice(deckCode.indexOf("                function ejectFront("),
    deckCode.indexOf("                function selectFront("));
const miniSource=read("components/Px7MiniDisc.js").replace(/^\.pragma library/m,"");
vm.runInContext(miniSource+launch+takeMenu+`
const mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,diameter:80});
const data=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,diameter:120});
const voice=Object.freeze({kind:"voice-o-graph",identity:"stock:voice-o-graph",ref:"",number:0,diameter:152.4});
const outOfStack=[], ejectedTakeDisc={parkFrontExact}, moduleFace={};
const deck={px7TopSeat:null, px7TopEmpty:false, px7SeatedDiscs:[], px7TopFits:r=>[mini,data,voice].includes(r),
            recorderDiscMouth:()=>exit,isPx7LowerDiscMouth:r=>r!==voice};
let canBrowse=true, slide=1, frontEntry=mini.identity, visibleTopReceipt=mini;
let exit={x:350,y:450}, notice="", windows=[], fits=true;
const limit=16;
const parked=[];
function planDiscPile(surface,pile,point,size){return fits ? {center:point} : null;}
function bindPile(surface,pile,point){outOfStack.push(surface.disc);}
function matches(disc,kind,ref,identity){return disc.identity===identity;}
const px7LooseDiscSurface={createObject(){return {
    launchRecorderReceipt(receipt) {this.disc=receipt;parked.push(receipt);return true;},
    destroy() {}
};}};
assert(!ejectFront(mini.identity,Object.freeze({...mini})));
assert(ejectFront(mini.identity,mini) && parked[0]===mini && windows[0].disc===mini);
assert(!ejectFront(mini.identity,mini) && parked.length===1);
frontEntry=data.identity; visibleTopReceipt=data;
assert(!ejectFront(mini.identity,mini));
fits=false; assert(!ejectFront(data.identity,data) && parked.length===1);
fits=true; assert(ejectFront(data.identity,data) && parked[1]===data);
frontEntry=voice.identity; visibleTopReceipt=voice;
deck.px7SeatedDiscs=[voice]; assert(!ejectFront(voice.identity,voice) && parked.length===2);
deck.px7SeatedDiscs=[]; assert(ejectFront(voice.identity,voice) && parked[2]===voice);
const card=blank(2);
assert(isBlank(card) && !isDataPlay(card) && !card.uri && card.name==="Blank MiniDisc");
`,vm.createContext({assert}));
assert.match(deckCode,/\[miniStock,dataStock,voiceStock\]/);
assert.match(deckCode,/RIGHT-CLICK TO EJECT/);
const card=read("widgets/MediaDeckPx7MiniDisc.qml");
assert.match(card,/const token=Disc\.blank\(pixelsPerMm\)/);
assert.match(card,/button===Qt\.LeftButton && !reader\.hasCart\) reader\.issueBlank/);
assert.match(card,/ATRAC1 ENCODER UNAVAILABLE/);
console.log("PX7_FACTORY_BLANK pass");
