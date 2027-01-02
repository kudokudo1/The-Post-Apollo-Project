import QtQuick
import QtQuick.Shapes

// Exact V11 approved SVG geometry. Model-space clip and cuff translation
// are kept separate so the star remains genuinely transparent when tinted.
Item {
    id: root
    property color ink: Colors.white
    Item {
        width: 76; height: 76
        anchors.centerIn: parent
        scale: Math.min(root.width,root.height)/76
        Item {
            x: 0; y: 6; width: 53; height: 64; clip: true
            Shape {
                width: 76; height: 64
                ShapePath {
                    strokeColor: root.ink
                    strokeWidth: 2.8
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    fillColor: "transparent"
                    PathSvg { path: "M27 23Q23 15 24 9Q25 3 30 3Q34 3 34 7Q34 13 38 17Q42 20 43 24Q44 28 48 28H58V51H47Q38 57 25 57H20" }
                    PathSvg { path: "M27 23Q22 20 15 20Q8 20 8 25.5Q8 31 15 31H23Q29 31 29 26Q29 24 27 23Z M15 31H12Q6 31 6 36Q6 41 12 41H23Q29 41 29 36Q29 31 23 31 M14 41Q9 41 9 45.5Q9 50 15 50H23Q28 50 28 45.5Q28 41 23 41 M18 50Q14 50 14 53.5Q14 57 20 57H24Q28 57 28 53.5Q28 50 23 50 M29 31Q31 37 37 40" }
                }
            }
        }
        Shape {
            x: -5; y: 9; width: 76; height: 64
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: root.ink
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: "M58 22L71.8 17.8Q74.4 17 74.4 19.6V50.2Q74.4 52.8 71.8 51.9L58 51Z M65.8 24.5Q66.35714285714286 28.957142857142856 71.0 29.7Q66.35714285714286 30.442857142857143 65.8 34.9Q65.24285714285713 30.442857142857143 60.599999999999994 29.7Q65.24285714285713 28.957142857142856 65.8 24.5Z" }
            }
        }
    }
}
