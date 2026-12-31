const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const source=fs.readFileSync('widgets/AppControlW.qml','utf8');
const get=source.slice(source.indexOf('    function apolloLaunchRoute('),source.indexOf('    function apolloStarSource('));
const bridge=fs.readFileSync('services/camera/ZoomIdentityPolicy.js','utf8').replace(/^\.pragma library\s*$/m,'');
const ZoomNavigationBridge={matchesDesktop:new Function(bridge+'\nreturn desktopId;')()};
function make(selectedModeIndex,appLaunchMode,settings=true,camera=true){
    return new Function('ZoomNavigationBridge','selectedModeIndex','appLaunchMode','openSystemSettings','openCamera',`
        const appsModeIndex=0,appLaunchToolbox=1,appLaunchBottle=2;
        function favoriteSourceItem(e){return e?._favoriteRecord?e._sourceItem:null;}
        function appEntryIsFlatpak(e){return e?.flatpak===true;}
        ${get}
        return {apolloLaunchRoute,appSourceLabel,appPackagingSourceLabel};`)
        (ZoomNavigationBridge,selectedModeIndex,appLaunchMode,settings?()=>true:null,camera?()=>true:null);
}
test('only actual exact Apollo routes, not packaging or title',()=>{
    const r=make(0,0);
    for(const id of ['org.gnome.settings','org.gnome.Settings.desktop'])assert.equal(r.apolloLaunchRoute({id}),'settings');
    assert.equal(r.apolloLaunchRoute({id:'org.gnome.snapshot'}),'camera');
    for(const id of ['zoom','us.zoom.Zoom.desktop','zoom-client'])assert.equal(r.apolloLaunchRoute({id}),'zoom');
    assert.equal(r.appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'APOLLO');
    assert.equal(r.appPackagingSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'FLATPAK');
    assert.equal(r.appSourceLabel({id:'org.example.camera',name:'Camera',flatpak:true}),'FLATPAK');
    assert.equal(r.appSourceLabel({id:'zoom-client-extra',name:'Zoom'}),'NORMAL');
    assert.equal(r.appSourceLabel({id:'zoom',_hiddenCommand:true}),'HIDDEN');
    assert.equal(r.apolloLaunchRoute({_favoriteRecord:true,_sourceItem:{id:'org.gnome.settings'}}),'settings');
    assert.equal(make(0,0,false,false).apolloLaunchRoute({id:'org.gnome.settings'}),'');
    assert.equal(make(0,0,false,false).apolloLaunchRoute({id:'org.gnome.snapshot'}),'');
    for(const mode of [1,2]) {
        assert.equal(make(0,mode).appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'FLATPAK');
        assert.equal(make(5,mode).appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'APOLLO');
    }
});
test('presentation and dispatch share route and canonical art, external retained',()=>{
    assert.match(source,/function appRouteIconSource\(entry\)[\s\S]*?apolloLaunchRoute\(entry\)/);
    assert.match(source,/const route = apolloLaunchRoute\(appEntry\)/);
    assert.match(source,/targetIsApollo:[\s\S]*?apolloLaunchRoute\(sourceResult\)/);
    assert.match(source,/ApolloStar\.svg\("star", String\(ink\)\)/);
    assert.match(source,/if \(route === "settings"\)[\s\S]*?return;/);
    assert.match(source,/safeSource: launchAction.targetIsApollo \? apolloLaunchCaption : launchActionText/);
});
