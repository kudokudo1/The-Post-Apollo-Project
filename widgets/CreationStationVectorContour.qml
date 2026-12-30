import QtQuick
import QtQuick.Shapes
import "CreationStationVectorContourRecipe.js" as Recipe

// Native scalable vector geometry from validated numeric data only. The
// original SVG/XML is never loaded. Hollow compound paths stay transparent.
Item {
    id:vector
    required property var recipe
    readonly property bool admitted:Recipe.valid(recipe)
    opacity:admitted?recipe.opacity/1000:0
    Shape {
        width:1000;height:1000
        visible:vector.admitted
        transform:Scale {
            origin.x:0;origin.y:0
            xScale:vector.width/1000;yScale:vector.height/1000
        }
        ShapePath {
            fillColor:vector.admitted?vector.recipe.color:"transparent"
            strokeWidth:-1
            fillRule:vector.admitted&&vector.recipe.fillRule==="evenodd"?ShapePath.OddEvenFill:ShapePath.WindingFill
            PathSvg {path:Recipe.path(vector.recipe)}
        }
    }
}
