const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const source=fs.readFileSync('widgets/AppControlW.qml','utf8');
const get=source.slice(source.indexOf('    function apolloLaunchRoute('),source.indexOf('    function apolloStarSource('));
const bridge=fs.readFileSync('services/camera/ZoomIdentityPolicy.js','utf8').replace(/^\.pragma library\s*$/m,'');
const ZoomNavigationBridge={matchesDesktop:new Function(bridge+'\nreturn desktopId;')()};
const js=fs.readFileSync('widgets/AppControlNativeArtwork.js','utf8').replace(/^\.pragma library\s*$/m,'');
const artwork=new Function(js+'\nreturn {primaryRoute,artwork,displayName,installedArtwork,installedDisplayName,installedSearchAlias,launchDisplayName,isClockDesktop,isClockFlatpak};')();
function make(selectedModeIndex,appLaunchMode,settings=true,camera=true,credenza=true,discord=true){
    return new Function('NativeArtwork','ZoomNavigationBridge','selectedModeIndex','appLaunchMode','openSystemSettings','openCamera','openCredenza','openDiscord',`
        const appsModeIndex=0,appLaunchToolbox=1,appLaunchBottle=2;
        function favoriteSourceItem(e){return e?._favoriteRecord?e._sourceItem:null;}
        function appEntryIsFlatpak(e){return e?.flatpak===true;}
        ${get}
        return {apolloLaunchRoute,appSourceLabel,appPackagingSourceLabel};`)
        (artwork,ZoomNavigationBridge,selectedModeIndex,appLaunchMode,settings?()=>true:null,camera?()=>true:null,credenza?()=>true:null,discord?()=>true:null);
}
test('only actual exact Apollo routes, not packaging or title',()=>{
    const r=make(0,0);
    for(const id of ['org.gnome.settings','org.gnome.Settings.desktop'])assert.equal(r.apolloLaunchRoute({id}),'settings');
    assert.equal(r.apolloLaunchRoute({id:'org.gnome.snapshot'}),'camera');
    for(const id of ['zoom','us.zoom.Zoom.desktop','zoom-client'])assert.equal(r.apolloLaunchRoute({id}),'zoom');
    for(const id of ['post-apollo-shelf','post-apollo-shelf.desktop'])assert.equal(r.apolloLaunchRoute({id}),'credenza');
    assert.equal(r.apolloLaunchRoute({id:'post-apollo-shelf-extra',name:'Credenza'}),'');
    assert.equal(r.appSourceLabel({id:'post-apollo-shelf.desktop'}),'APOLLO');
    assert.equal(r.apolloLaunchRoute({id:'dev.vencord.Vesktop.desktop'}),'discord');
    assert.equal(r.apolloLaunchRoute({id:'vesktop'}),'discord');
    assert.equal(r.apolloLaunchRoute({id:'org.example.vesktop',name:'Vesktop'}),'');
    assert.equal(make(0,0,true,true,true,false).apolloLaunchRoute({id:'vesktop'}),'');
    assert.equal(make(0,1).apolloLaunchRoute({id:'vesktop'}),'');
    assert.equal(r.appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'APOLLO');
    assert.equal(r.appPackagingSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'FLATPAK');
    assert.equal(r.appSourceLabel({id:'org.example.camera',name:'Camera',flatpak:true}),'FLATPAK');
    assert.equal(r.appSourceLabel({id:'zoom-client-extra',name:'Zoom'}),'NORMAL');
    assert.equal(r.appSourceLabel({id:'zoom',_hiddenCommand:true}),'HIDDEN');
    assert.equal(r.apolloLaunchRoute({_favoriteRecord:true,_sourceItem:{id:'org.gnome.settings'}}),'settings');
    assert.equal(make(0,0,false,false,false).apolloLaunchRoute({id:'org.gnome.settings'}),'');
    assert.equal(make(0,0,false,false,false).apolloLaunchRoute({id:'org.gnome.snapshot'}),'');
    assert.equal(make(0,0,false,false,false).apolloLaunchRoute({id:'post-apollo-shelf'}),'');
    for(const mode of [1,2]) {
        assert.equal(make(0,mode).appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'FLATPAK');
        assert.equal(make(5,mode).appSourceLabel({id:'org.gnome.snapshot',flatpak:true}),'APOLLO');
        assert.equal(make(0,mode).appSourceLabel({id:'post-apollo-shelf'}),'NORMAL');
        assert.equal(make(5,mode).appSourceLabel({id:'post-apollo-shelf'}),'APOLLO');
    }
});
test('presentation and dispatch share route and canonical art, external retained',()=>{
    assert.match(source,/function appRouteIconSource\(entry, size\)[\s\S]*?apolloLaunchRoute\(entry\)/);
    assert.match(source,/const route = apolloLaunchRoute\(appEntry\)/);
    assert.match(source,/targetIsApollo:[\s\S]*?apolloLaunchRoute\(sourceResult\)/);
    assert.match(source,/ApolloStar\.svg\("star", String\(ink\)\)/);
    assert.doesNotMatch(source,/objectName: "appControlLaunchKey"/);
    assert.match(source,/if \(route === "settings"\)[\s\S]*?return;/);
    assert.match(source,/if \(route === "credenza"\) \{\s*if \(openCredenza\(\) === true\)\s*menuOpen = false;\s*return;/);
    assert.match(source,/safeSource: launchAction.targetIsApollo \? apolloLaunchCaption : launchActionText/);
    assert.match(source,/sourceLabel: appControlWindow.appSourceLabel\(modelData\)/);
    assert.match(source,/idleSourceColor: targetIsApollo \? Colors.orange\s*: targetIsFlatpak \? Colors.magenta : Colors.cyan/);
    const shell=fs.readFileSync('shell.qml','utf8');
    assert.match(shell,/function openCredenza\(\) \{[\s\S]*?shelfWindow.openOrdinaryFiles\(\);\s*return shelfWindow.menuOpen;/);
    assert.match(shell,/NativeAppPresentation.primaryRoute/);
    assert.match(shell,/NativeAppPresentation.launchDisplayName/);
});
test('native artwork and human names derive from exact owner, not input names',()=>{
    const a=artwork;
    assert.equal(a.artwork('camera',22),'../assets/icons/camera-glyph-compact.svg');
    assert.equal(a.artwork('camera',52),'../assets/icons/camera-glyph.svg');
    assert.equal(a.artwork('zoom',52),a.artwork('camera',52));
    assert.equal(a.artwork('settings',22),'../assets/icons/settings-board-compact.svg');
    assert.equal(a.artwork('settings',52),'../assets/icons/settings-board.svg');
    assert.equal(a.artwork('Camera',22),'');
    const camera={widgetId:'camera',displayName:'CAMERA',humanDisplayName:'Camera'};
    const cpu={widgetId:'cpu',displayName:'APOLLO CONSOLE',humanDisplayName:'Apollo Console'};
    const shelf={widgetId:'shelf',displayName:'CREDENZA',humanDisplayName:'Credenza'};
    const entries=[camera,cpu,shelf];
    assert.equal(a.displayName('zoom',entries),'Camera // Zoom');
    assert.equal(a.displayName('camera',entries),'Camera // Snapshot');
    assert.equal(a.displayName('settings',entries),'Apollo Console // Settings');
    assert.equal(a.displayName('credenza',entries),'Credenza');
    camera.displayName='Optics XR';camera.humanDisplayName='Optics XR';
    assert.equal(a.displayName('zoom',entries),'Optics XR // Zoom');
    assert.equal(a.displayName('camera',entries),'Optics XR // Snapshot');
    assert.equal(a.displayName('zoom',[camera,camera]),'');
    assert.equal(a.displayName('zoom',[]),'');
    assert.equal(a.displayName('',entries),'');
    assert.equal(a.installedArtwork('post-apollo-shelf.desktop'),'../assets/shelf/shelf-s47.svg');
    assert.equal(a.artwork('credenza',22),a.installedArtwork('post-apollo-shelf.desktop'));
    assert.equal(a.installedArtwork('org.gnome.Nautilus'),'');
    assert.equal(a.installedDisplayName('post-apollo-shelf.desktop',entries),'Credenza');
    assert.equal(a.installedSearchAlias('post-apollo-shelf.desktop'),'Post Apollo Shelf');
    assert.equal(a.launchDisplayName({id:'post-apollo-shelf.desktop'},'',entries,'Post Apollo Shelf'),'Credenza');
    for(const name of ['Post Apollo // Lunar Landing','Post Apollo // Space Race','Post Apollo CRT Terminal','Hi-Fi','GNOME Web'])
        assert.equal(a.launchDisplayName({id:'org.example.external'},'',entries,name),name);
    const r=make(0,0);
    for(const id of ['org.gnome.snapshot','us.zoom.Zoom','org.gnome.settings','post-apollo-shelf'])
        assert.ok(fs.existsSync('widgets/'+a.artwork(r.apolloLaunchRoute({id}),52)));
    assert.equal(a.artwork(r.apolloLaunchRoute({id:'org.example.camera',name:'Camera'}),52),'');
    assert.equal(a.artwork(make(0,1).apolloLaunchRoute({id:'org.gnome.snapshot'}),52),'');
    const catalog=fs.readFileSync('components/AppControlEarlyCatalog.js','utf8').replace(/^\.pragma library\s*$/m,'');
    const c=new Function(catalog+'\nreturn {build,filter,exactIndex};')();
    const records=[{id:'post-apollo-shelf.desktop',name:'Post Apollo Shelf'},{id:'org.gnome.settings',name:'GNOME Settings'},{id:'org.example.external',name:'Post Apollo CRT Terminal'}];
    const rows=c.build(records,[],entry=>({name:a.launchDisplayName(entry,r.apolloLaunchRoute(entry),entries,entry.name),searchAlias:a.installedSearchAlias(entry.id)}));
    assert.equal(c.filter(rows,'APPS','post apollo shelf')[0].name,'Credenza');
    assert.equal(c.filter(rows,'APPS','credenza')[0].id,'post-apollo-shelf.desktop');
    assert.equal(c.filter(rows,'APPS','apollo console // settings')[0].id,'org.gnome.settings');
    assert.equal(c.filter(rows,'APPS','gnome settings')[0].name,'Apollo Console // Settings');
    assert.equal(rows.find(r=>r.id==='org.example.external').name,'Post Apollo CRT Terminal');
});

test('Clocks exact external Flatpak identity, no TimeW routing',()=>{
 const entry={id:'org.gnome.clocks.desktop',command:['/usr/bin/flatpak','run','--branch=stable','--arch=x86_64','--command=gnome-clocks','org.gnome.clocks']};
 assert.equal(make(0,0).apolloLaunchRoute(entry),'');
 assert.equal(artwork.isClockFlatpak(entry),true);
 for(const bad of [{...entry,id:'org.example.clocks'},{...entry,command:['/usr/bin/gnome-clocks']},{...entry,_hiddenCommand:true},{...entry,command:['flatpak','run','org.example.clocks']}]) assert.equal(artwork.isClockFlatpak(bad),false);
 assert.match(source,/if \(NativeArtwork.isClockDesktop\(appEntry\)\) \{[\s\S]*?if \(NativeArtwork.isClockFlatpak\(appEntry\)\) \{\s*appEntry.execute\(\)/);
});
