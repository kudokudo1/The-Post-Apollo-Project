import QtQuick
import "CreationStationWearPolicy.js" as Wear

QtObject {
    id:draft
    objectName:"creationStationWearDraft"
    property string selectedMaterial:"plastic"
    property var recipes:({plastic:Wear.recipe("plastic"),fur:Wear.recipe("fur")})
    property var exposures:({plastic:Wear.blank(),fur:Wear.blank()})
    readonly property var recipe:recipes[selectedMaterial]
    readonly property var exposure:exposures[selectedMaterial]
    property bool simulationActive:false
    property int simulationStep:0
    property int exposureSteps:12
    readonly property var displayExposure:simulationActive?Wear.simulated(recipe,simulationStep,exposureSteps):exposure
    readonly property real totalWear:Wear.total(displayExposure)
    readonly property int affectedCells:Wear.affected(displayExposure)
    readonly property real peakWear:Wear.peak(displayExposure)
    readonly property var wearMask:({grid:displayExposure,strength:recipe.strength/100})
    function selectMaterial(id){
        if(!Wear.validMaterial(id))return false;
        selectedMaterial=id;return true;
    }
    function setParameter(key,value){
        if(!Object.keys(Wear.bounds).includes(key)&&key!=="response")return false;
        const updated=Object.assign({},recipe,{[key]:value});
        if(!Wear.validRecipe(updated))return false;
        recipes=Object.assign({},recipes,{[selectedMaterial]:updated});
        return true;
    }
    function writeExposure(value){
        if(simulationActive)return false;
        if(!Wear.validGrid(value))return false;
        exposures=Object.assign({},exposures,{[selectedMaterial]:value});return true;
    }
    function press(x,y){return writeExposure(Wear.stroke(exposure,recipe,x,y,1));}
    function rub(x0,y0,x1,y1){return writeExposure(Wear.rub(exposure,recipe,x0,y0,x1,y1));}
    function sampleWear(){
        // Deliberate keyboard-accessible canonical specimen gesture.
        let grid=Wear.stroke(exposure,recipe,.5,.5,1);
        grid=Wear.rub(grid,recipe,.38,.45,.62,.55);
        return writeExposure(grid);
    }
    function recoverOnce(){return writeExposure(Wear.recover(exposure,recipe));}
    function resetWear(){return writeExposure(Wear.blank());}
    function setSimulation(active){simulationActive=active;return true;}
    function scrubSimulation(step){if(!Number.isInteger(step)||step<0||step>60)return false;simulationStep=step;return true;}
    function setExposureSteps(steps){if(!Number.isInteger(steps)||steps<0||steps>30)return false;exposureSteps=steps;return true;}
    function resetRecipe(){
        recipes=Object.assign({},recipes,{[selectedMaterial]:Wear.recipe(selectedMaterial)});
        return true;
    }
    function exposureAt(x,y){return Wear.sample(displayExposure,x,y);}
}
