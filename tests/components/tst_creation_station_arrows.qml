import QtQuick
import QtTest
import "../../widgets"
import "../../components"

Item {
    id: root
    width: 1120; height: 900
    QtObject {
        id: history
        property bool canUndoEdit: true
        property bool canRedoEdit: true
        property int count: 0
        function undoEdit(){count--}
        function redoEdit(){count++}
    }
    CreationStationEditorHistoryButtons { id: rail; owner: history; x:10;y:10 }
    CreationStationPaletteDraft { id: paletteDraft }
    CreationStationPalettePane { id: palette; draft:paletteDraft; x:10;y:50;width:1000;height:420 }
    TestCase {
        name: "CreationStationCanonicalArrows"
        when: windowShown
        function arrow(owner,name,dir) {
            const b=findChild(owner,name)
            verify(b,name)
            compare(b.direction,dir)
            compare(b.label,dir==="left"?"⮜":"⮞")
            verify(b.washSafePerimeter&&b.perimeterGlowEnabled&&!b.wideGlowEnabled&&b.contentGlowBehindInk)
            compare(b.contentGlowRadius,3)
            return b
        }
        function click(button){mouseClick(button,button.width/2,button.height/2)}
        function test_shared_history() {
            const u=arrow(rail,"creationStationEditorUndo","left")
            const r=arrow(rail,"creationStationEditorRedo","right")
            compare(u.accentColor,Colors.red);compare(r.accentColor,Colors.green)
            click(u);compare(history.count,-1);click(r);compare(history.count,0)
            history.canUndoEdit=false;click(u);compare(history.count,0)
        }
        function test_palette_history() {
            const u=arrow(palette,"creationStationUndoSwatch","left")
            const r=arrow(palette,"creationStationRedoSwatch","right")
            const channelU=arrow(palette,"creationStationChannel_0_undo","left")
            const channelR=arrow(palette,"creationStationChannel_0_redo","right")
            const reset=findChild(palette,"creationStationChannel_0_reset")
            verify(reset);compare(reset.label,"⟳")
            const old=paletteDraft.selectedHex
            paletteDraft.editHsv(.51,.73,.85)
            const changed=paletteDraft.selectedHex
            verify(old!==changed);tryCompare(u,"enabled",true)
            click(u);compare(paletteDraft.selectedHex,old)
            click(r);compare(paletteDraft.selectedHex,changed)
            click(channelU);verify(paletteDraft.selectedHex!==changed)
            click(channelR);compare(paletteDraft.selectedHex,changed)
        }
    }
}
