import QtQuick
import "CreationStationAnimationRecipe.js" as Recipe

QtObject {
    id:draft
    objectName:"creationStationAnimationDraft"
    property var recipe:Recipe.initial()
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>({recipe:draft.recipe,name:draft.displayName})
        restore:value=>draft.restoreAuthoring(value)
        fingerprint:value=>Recipe.fingerprint(value)
    }
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function beginHistoryGesture(){return editHistory.begin();}
    function endHistoryGesture(){return editHistory.end();}
    function undoEdit(){return editHistory.traverse(false);}
    function redoEdit(){return editHistory.traverse(true);}
    function rename(value){
        if(typeof value!=="string"||value.length>96)return false;
        if(editHistory.gesture===null)beginHistoryGesture();
        displayName=value;return true;
    }
    function restoreAuthoring(value){
        if(!value||!Recipe.valid(value.recipe)||typeof value.name!=="string")return false;
        pause();recipe=Recipe.clone(value.recipe);displayName=value.name;
        if(!keys.some(k=>k.time===selectedTime))selectedTime=keys[0].time;
        playhead=selectedTime;notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";return true;
    }
    property var sourceRef:null
    property string sourceName:"New Animation"
    property string displayName:sourceName
    property string catalogTarget:"studio"
    readonly property string domain:"authoring-animation"
    property var factoryOrigin:null
    property string baseline:Recipe.fingerprint(Recipe.initial())
    readonly property bool dirty:Recipe.fingerprint(recipe)!==baseline||displayName!==sourceName
    readonly property var currentDocument:Recipe.valid(recipe)?(factoryOrigin?{kind:"hologram-animation",version:2,id:"animation-draft",revision:0,recipe:Recipe.clone(recipe),origin:Recipe.clone(factoryOrigin)}:{kind:"hologram-animation",version:1,id:"animation-draft",revision:0,recipe:Recipe.clone(recipe)}):null
    readonly property var trackIds:Recipe.tracks
    readonly property var easingIds:Recipe.easings
    readonly property int maxKeys:Recipe.maxKeys
    property string selectedTrack:"opacity"
    property int selectedTime:0
    property real playhead:0
    readonly property var keys:recipe.tracks[selectedTrack]
    readonly property var selectedKey:keys.find(k=>k.time===selectedTime)||null
    readonly property var limits:Recipe.bounds[selectedTrack]
    readonly property var sample:Recipe.sample(recipe,playhead)
    readonly property bool playing:transport.running
    readonly property bool canAdd:keys.length<maxKeys&&Math.round(playhead)>0&&Math.round(playhead)<1000
        &&!keys.some(k=>k.time===Math.round(playhead))
    readonly property bool canRemove:!!selectedKey&&selectedTime>0&&selectedTime<1000
    readonly property int elapsedMs:Math.round(playhead*recipe.durationMs/1000)
    property string notice:"LOCAL DRAFT // NO EVENT ASSIGNMENT"
    property NumberAnimation transport:NumberAnimation {
        target:draft;property:"playhead";easing.type:Easing.Linear
    }
    function pause(){transport.stop();}
    function play(){
        if(playing)return false;
        if(playhead>=1000)playhead=0;
        transport.from=playhead;transport.to=1000;
        transport.duration=Math.max(1,Math.round(recipe.durationMs*(1000-playhead)/1000));
        transport.start();return true;
    }
    function toggle(){if(playing){pause();return true;}return play();}
    function scrub(t){
        if(!Number.isFinite(t))return false;
        pause();playhead=Math.max(0,Math.min(1000,t));return true;
    }
    function selectTrack(id){
        if(!trackIds.includes(id))return false;
        selectedTrack=id;return selectKey(keys[0].time);
    }
    function selectKey(t){
        if(!keys.some(k=>k.time===t))return false;
        selectedTime=t;return scrub(t);
    }
    function commit(next){
        if(!next){notice="EDIT REFUSED // BOUNDS OR KEY COLLISION";return false;}
        endHistoryGesture();const before=editHistory.snap();pause();recipe=next;notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";editHistory.record(before);return true;
    }
    function setDuration(ms){return commit(Recipe.duration(recipe,ms));}
    function addKey(){
        const t=Math.round(playhead);
        if(!commit(Recipe.change(recipe,selectedTrack,"add",t)))return false;
        return selectKey(t);
    }
    function removeKey(){
        if(!commit(Recipe.change(recipe,selectedTrack,"remove",selectedTime)))return false;
        return selectKey(keys.reduce((best,k)=>Math.abs(k.time-selectedTime)<Math.abs(best.time-selectedTime)?k:best,keys[0]).time);
    }
    function setKeyTime(t){
        if(!commit(Recipe.change(recipe,selectedTrack,"time",selectedTime,t)))return false;
        return selectKey(t);
    }
    function setKeyValue(v){return commit(Recipe.change(recipe,selectedTrack,"value",selectedTime,v));}
    function setEasing(e){return commit(Recipe.change(recipe,selectedTrack,"easing",selectedTime,e));}
    function loadCompositionMotion(motion,discard=false){
        if((dirty&&!discard)||playing||!Recipe.valid(motion?.recipe)||(motion.origin!==null&&!Recipe.originValid(motion.origin))){
            notice="UNSAVED OR INVALID COMPOSITION MOTION";return false;
        }
        pause();recipe=Recipe.clone(motion.recipe);factoryOrigin=motion.origin?Recipe.clone(motion.origin):null;
        sourceRef=null;sourceName="Composition Motion";displayName=sourceName;catalogTarget="studio";
        selectedTrack="opacity";selectedTime=0;playhead=0;baseline=Recipe.fingerprint(recipe);
        notice="EDITABLE COMPOSITION MOTION";editHistory.clearAll();return true;
    }
    function loadStarter(id){
        if(dirty||playing){notice="UNSAVED ANIMATION // STARTER LOAD REFUSED";return false;}
        const next=Recipe.starter(id),info=Recipe.beginnerPresets.find(p=>p.id===id);
        if(!next||!info)return false;
        pause();factoryOrigin=null;recipe=next;selectedTrack="opacity";selectedTime=0;playhead=0;
        sourceRef=null;sourceName=info.title+" copy";displayName=sourceName;catalogTarget="starter:"+id;
        baseline=Recipe.fingerprint(recipe);notice="EDITABLE STARTER // "+info.title;editHistory.clearAll();return true;
    }
    function combineStarter(id,mode){
        const next=Recipe.combineStarter(recipe,id,mode);
        if(!next){notice=mode==="overlay"?"OVERLAY REFUSED // TRACK COLLISION":"APPEND REFUSED // DURATION / KEY LIMIT";return false;}
        if(!commit(next))return false;
        selectedTime=keys[0].time;playhead=selectedTime;
        notice=mode==="overlay"?"ADDED NON-COLLIDING TRACKS // SHARED DURATION":"APPENDED STAGE // "+recipe.durationMs+" ms";
        return true;
    }
    function copyFactory(id,event){if(dirty||playing){notice="UNSAVED DRAFT // COPY REFUSED";return false;}const f=Recipe.factory(id,event);if(!f)return false;
        pause();sourceRef=null;sourceName="New Animation";displayName=Recipe.sourceInfo(id,event).title+" "+event+" copy";factoryOrigin=f.origin;recipe=f.recipe;selectedTrack="opacity";selectedTime=0;playhead=0;catalogTarget="studio";notice="DERIVED // "+id+" "+event;editHistory.clearAll();return true;}
    function newDraft(){pause();factoryOrigin=null;recipe=Recipe.initial();selectedTrack="opacity";selectedTime=0;playhead=0;sourceRef=null;sourceName="New Animation";displayName=sourceName;catalogTarget="studio";baseline=Recipe.fingerprint(recipe);notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";editHistory.clearAll();return true;}
    function loadAsset(entry,action){
        if(dirty&&action!=="discard-load"){notice="UNSAVED ANIMATION // LOAD REFUSED";return false;}
        if(!Recipe.admitted(entry)){notice="INVALID ANIMATION RECEIPT";return false;}
        pause();factoryOrigin=entry.document.origin?Recipe.clone(entry.document.origin):null;recipe=Recipe.clone(entry.document.recipe);sourceRef=Recipe.clone(entry.ref);sourceName=entry.name;displayName=sourceName;
        baseline=Recipe.fingerprint(recipe);catalogTarget="animation-asset:"+entry.ref.id;selectedTrack="opacity";selectedTime=0;playhead=0;notice="LOADED // R"+entry.ref.revision;editHistory.clearAll();return true;
    }
    function snapshotToken(){return Recipe.fingerprint({document:currentDocument,source:sourceRef,name:displayName,target:catalogTarget});}
    function acceptArchived(result,submitted){
        if(!result?.published||!result.document||submitted?.domain!==domain||result.published.domain!==domain)return false;
        if(Recipe.fingerprint(currentDocument)!==Recipe.fingerprint(submitted.draft)
            ||Recipe.fingerprint(sourceRef)!==Recipe.fingerprint(submitted.sourceRef)||displayName!==submitted.displayName){
            notice="SAVED EARLIER DRAFT // REFRESH";return false;
        }
        const entry={name:result.displayName,ref:result.published,document:result.document};
        if(!Recipe.admitted(entry)||Recipe.fingerprint(Object.assign({},result.document,{id:"animation-draft",revision:0}))!==Recipe.fingerprint(currentDocument))return false;
        sourceRef=Recipe.clone(result.published);sourceName=result.displayName;displayName=sourceName;
        baseline=Recipe.fingerprint(recipe);catalogTarget="animation-asset:"+sourceRef.id;
        notice="SAVED // R"+sourceRef.revision;editHistory.clearAll();return true;
    }

}

