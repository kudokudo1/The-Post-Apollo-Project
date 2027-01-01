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
    assert.match(source,/function appRouteIconSource\(entry, size\)[\s\S]*?apolloLaunchRoute\(entry\)/);
    assert.match(source,/const route = apolloLaunchRoute\(appEntry\)/);
    assert.match(source,/targetIsApollo:[\s\S]*?apolloLaunchRoute\(sourceResult\)/);
    assert.match(source,/ApolloStar\.svg\("star", String\(ink\)\)/);
    assert.match(source,/if \(route === "settings"\)[\s\S]*?return;/);
    assert.match(source,/safeSource: launchAction.targetIsApollo \? apolloLaunchCaption : launchActionText/);
});

test('native artwork derives from exact admitted route, not input names',()=>{
    const js=fs.readFileSync('widgets/AppControlNativeArtwork.js','utf8').replace(/^\.pragma library\s*$/m,'');
    const a=new Function(js+'\nreturn {artwork,displayName,installedArtwork};')();
    assert.equal(a.artwork('camera',22),'../assets/icons/camera-glyph-compact.svg');
    assert.equal(a.artwork('camera',52),'../assets/icons/camera-glyph.svg');
    assert.equal(a.artwork('zoom',52),a.artwork('camera',52));
    assert.equal(a.artwork('settings',22),'../assets/icons/settings-board-compact.svg');
    assert.equal(a.artwork('settings',52),'../assets/icons/settings-board.svg');
    assert.equal(a.artwork('Camera',22),'');
    const camera={widgetId:'camera',displayName:'CAMERA'};
    const cpu={widgetId:'cpu',displayName:'APOLLO CONSOLE'};
    const entries=[camera,cpu];
    assert.equal(a.displayName('zoom',entries),'CAMERA // ZOOM');
    assert.equal(a.displayName('camera',entries),'CAMERA // SNAPSHOT');
    assert.equal(a.displayName('settings',entries),'APOLLO CONSOLE // SETTINGS');
    camera.displayName='OPTICS';
    assert.equal(a.displayName('zoom',entries),'OPTICS // ZOOM');
    assert.equal(a.displayName('camera',entries),'OPTICS // SNAPSHOT');
    assert.equal(a.displayName('zoom',[camera,camera]),'');
    assert.equal(a.displayName('zoom',[]),'');
    assert.equal(a.displayName('',entries),'');
    assert.equal(a.installedArtwork('post-apollo-shelf.desktop'),'../assets/shelf/shelf-s47.svg');
    assert.equal(a.installedArtwork('org.gnome.Nautilus'),'');
    const r=make(0,0);
    for(const id of ['org.gnome.snapshot','us.zoom.Zoom','org.gnome.settings'])
        assert.ok(fs.existsSync('widgets/'+a.artwork(r.apolloLaunchRoute({id}),52)));
    assert.equal(a.artwork(r.apolloLaunchRoute({id:'org.example.camera',name:'Camera'}),52),'');
    assert.equal(a.artwork(make(0,1).apolloLaunchRoute({id:'org.gnome.snapshot'}),52),'');
});
