import QtQuick
import "CreationStationAnimationRecipe.js" as Recipe

QtObject {
    id:draft
    objectName:"creationStationAnimationDraft"
    property var recipe:Recipe.initial()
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
        pause();recipe=next;notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";return true;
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
    function newDraft(){pause();recipe=Recipe.initial();selectedTrack="opacity";selectedTime=0;playhead=0;notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";return true;}
}
