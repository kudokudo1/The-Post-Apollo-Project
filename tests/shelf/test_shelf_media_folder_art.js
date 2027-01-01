const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const source=fs.readFileSync("widgets/CredenzaExplorerLayout.qml","utf8");
const predicate=source.match(/property bool mediaFolderCassette:\s*([\s\S]+?)\n\s*LocalFileMediaArtwork/)[1];
const folder={kind:"d",isDir:true,isParent:false};
function matches(mediaContext,modelData,galleryMode=false) {
    return vm.runInNewContext(predicate,{root:{mediaContext,galleryMode},modelData});
}
assert.equal(matches(true,folder),true);
assert.equal(matches(false,folder),false);
assert.equal(matches(true,{...folder,isParent:true}),false);
assert.equal(matches(true,{...folder,kind:"l"}),false);
assert.equal(matches(true,{kind:"f",isDir:false}),false);
assert.equal(matches(false,folder,true),true);
assert.equal(matches(false,{...folder,isParent:true},true),true);
assert.equal(matches(false,{...folder,kind:"l"},true),false);
assert.match(source,/active:entryButton\.mediaFolderCassette\s+sourceComponent:MediaCassetteIcon\s*\{\s*cassettePalette:"apollo"\s+detailed:root\.galleryMode\s+printedName:root\.galleryMode \? modelData\.name : ""\s+Accessible\.ignored:true/);
assert.match(source,/visible: !root\.galleryMode && !entryButton\.mediaFolderCassette\s+&& \(root\.filesView \|\| modelData\.isDir \|\| root\.galleryMode\)/);
assert.match(fs.readFileSync("components/MediaCassetteIcon.qml","utf8"),/assets\/icons\/mp3-.*paletteName.*-mini\.svg/);
assert.match(fs.readFileSync("assets/icons/mp3-apollo-mini.svg","utf8"),/viewBox="0 0 32 32"/);
console.log("SHELF_MEDIA_FOLDER_ART_PASS");
