const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const src=fs.readFileSync("widgets/CredenzaExplorerLayout.qml","utf8");
const action=fs.readFileSync("components/ActionButton.qml","utf8");
const moved=[];
const folder={kind:"d",isDir:true,path:"/fixtures/Music",id:"row"}, other={...folder,path:"/fixtures/Other"};
const file={kind:"f",path:"/fixtures/tone.wav"};
const c=vm.createContext({rows:[folder,other,file],scanning:false,currentPath:"/fixtures",
    selectedPath:"",selectedDirectory:null,folderClick:null,filesView:true,fileFeedback:"",measurementScope:"verified fixture",
    Sizes:{key:row=>row?.path},fileRowSize:()=>"≥ 5 KiB",
    folderMeter:{active:false,queue:[],results:{[folder.path]:{state:"partial"}}},
    go:(path,step)=>(moved.push([path,step]),true)});
Object.defineProperty(c,"selectedEntry",{get:()=>c.rows.find(r=>r.path===c.selectedPath &&
    (c.selectedDirectory ? r===c.selectedDirectory : !r.isDir))||null});
Object.defineProperty(c,"canOpenFolder",{get:()=>!c.scanning && c.selectedEntry?.kind==="d"});
function get(source,name) {
    const a=source.indexOf("function "+name+"(");
    assert.notEqual(a,-1);
    let j=source.indexOf("{",a),depth=0;
    do{const ch=source[j++];if(ch==="{")depth++;if(ch==="}")depth--;}while(depth);
    return source.slice(a,j);
}
for(const name of ["listedRow","selectRow","openFolder","folderDetailText"]) vm.runInContext(get(src,name),c);
const modelDataCopy={...folder};
assert.equal(c.selectRow(modelDataCopy,true),false);
assert.equal(c.listedRow(0,modelDataCopy.path,modelDataCopy.kind),folder);
assert.equal(c.listedRow(1,modelDataCopy.path,modelDataCopy.kind),null);
assert.equal(c.selectRow(c.listedRow(0,modelDataCopy.path,modelDataCopy.kind),true),true);
assert.match(src,/onRightClicked: root.selectRow\(currentRow\(\)\)/);
assert.match(src,/onLeftClicked: root.selectRow\(currentRow\(\),true\)/);
assert.match(src,/onLeftDoubleClicked: root.openFolder\(currentRow\(\),true\)/);
assert.equal(c.selectedEntry,folder);
assert.deepEqual(moved,[]);
assert.equal(c.openFolder(other,true,15),false);
c.folderClick=null; // a real drag/flick/wheel invalidates the gesture
assert.equal(c.openFolder(folder,true),false);
c.selectRow(folder,true);
assert.equal(c.openFolder(folder,true,15),true);
assert.equal(c.openFolder(folder,true,15),false);
assert.deepEqual(moved,[[folder.path,0]]);
assert.equal(c.selectRow(other),true); // right-click still selects but does not arm double
assert.equal(c.openFolder(other,true,15),false);
assert.equal(c.openFolder(),true); // explicit Open Folder button
c.selectRow(folder,true,8);
c.rows=[{...folder},other,file]; // listing refreshed/replaced at the same path
assert.equal(c.openFolder(folder,true,8),false);
assert.equal(c.openFolder(),false);
assert.equal(c.selectRow(file,true,8),true);
assert.equal(c.openFolder(),false);
assert.equal(c.selectedEntry,file);
assert.equal(c.folderDetailText(folder),"≥ 5 KiB");
c.folderMeter={active:true,job:{item:folder},queue:[]};
assert.equal(c.folderDetailText(folder),"…");
c.filesView=false;
assert.equal(c.folderDetailText(folder),"…"); // Media now shares the same active measurement owner.
c.folderMeter={active:false,queue:[],results:{[folder.path]:{state:"partial"}}};
assert.equal(c.folderDetailText(folder),"≥ 5 KiB");
c.measurementScope="";
assert.equal(c.folderDetailText(folder),"FOLDER TOTAL UNAVAILABLE");
assert.match(action,/property bool leftDoubleClickEnabled: false/);
assert.match(action,/onDoubleClicked:[\s\S]+?mouseEvent\.accepted = false;[\s\S]+?actionButton\.leftDoubleClicked\(mouseEvent\)/);
assert.match(src,/onWheel: event => \{ root\.folderClick=null; listingRail\.handleWheel\(event\); \}/);
console.log("SHELF_FOLDER_SELECTION_PASS");

assert.match(src,/visible:root.compactLayout\s+Layout.preferredHeight:/);
assert.match(src,/onDragStarted: root.folderClick=null/);
assert.match(src,/onFlickStarted: root.folderClick=null/);
