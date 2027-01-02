import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    TestEvent { id: pointer }
    ApolloSongLooseSaveCard {
        id: card
        unit: ({screen: Quickshell.screens[0], position: Qt.point(200,200)})
        onReturned: witness.returned=true
    }
    property bool returned: false
    property int phase: 0
    property int ticks: 0
    function require(ok, message) { if (!ok) throw Error(message); }
    Timer {
        interval: 200; running: true; repeat: true
        onTriggered: try {
            const grip=card.cardGrip;
            if (++witness.ticks>30) throw Error("native witness timeout");
            if (!card.visible || !grip || grip.x!==200 && witness.phase===0) return;
            if (witness.phase===0) {
                witness.require(card.assignedLabel==="","unassigned spawn must stay blank");
                witness.require(card.width>300 && card.height>300,"native surface not mounted");
                pointer.mousePress(grip,25,30,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(grip,55,55,15,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(grip,25,30,Qt.LeftButton,Qt.NoModifier,0);
                witness.phase=1;
            } else {
                const point=grip.mapToItem(card.contentItem,25,30);
                witness.require(Math.abs(point.x-255)<2 && Math.abs(point.y-255)<2,"actual picked point did not stay under pointer: "+point);
                witness.require(card.cardAngle===0,"drag rotated a rigid card");
                pointer.mouseWheel(grip,25,30,Qt.NoButton,Qt.NoModifier,0,120,0);
                witness.require(card.cardAngle===15,"manual rigid wheel step failed");
                const bounds=card.inputRows;
                witness.require(bounds.length>8 && !bounds.some(row=>row.width>90),"rotated input silhouette missing");
                const x0=Math.min(...bounds.map(row=>row.x)), y0=Math.min(...bounds.map(row=>row.y));
                witness.require(!bounds.some(row=>x0>=row.x && x0<row.x+row.width && y0>=row.y && y0<row.y+row.height),
                    "empty rotated bounding-box corner steals input");
                pointer.mouseClick(grip,25,30,Qt.RightButton,Qt.NoModifier,0);
                witness.require(witness.returned,"right-click did not return card");
                console.warn("SAVE_CARD_NATIVE_PASS",card.cardPosition);
                Qt.quit();
            }
        } catch(error) {
            console.error("SAVE_CARD_NATIVE_FAIL",error);
            Qt.exit(1);
        }
    }
}
