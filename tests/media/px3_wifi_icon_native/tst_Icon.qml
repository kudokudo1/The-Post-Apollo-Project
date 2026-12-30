import QtQuick
import QtTest
import "../../../components" as Components
Item {
    width:100;height:40
    Components.NetworkSatelliteIcon { id: icon; width:59;height:19; glyphSize:12;slotSize:17 }
    TestCase {
        name:"SharedSatelliteGlyphs";when:windowShown
        function test_messageMediumGlyph() {
            icon.stateName="medium";icon.coreGlyph="✦";icon.glyphSize=9;icon.coreGlyphSize=18;icon.markSpacing=1;icon.slotSize=26;
            compare(icon.marks.join(""),"(˓✦˒)");compare(icon.satelliteInk,Components.Colors.cyan);verify(icon.implicitWidth<=36);
            icon.coreGlyph="🛰";icon.glyphSize=12;icon.coreGlyphSize=Qt.binding(()=>icon.glyphSize);icon.markSpacing=0;icon.slotSize=17;
        }
        function test_states() {
            for(const row of [["offline",1],["pending",1],["weak",1],["low",3],["medium",5],["strong",7]]) {
                icon.stateName=row[0];compare(icon.marks.length,row[1]);verify(icon.implicitWidth<=59);
            }
            icon.stateName="offline";compare(icon.satelliteInk,Components.Colors.white);
            icon.stateName="pending";compare(icon.satelliteInk,Components.Colors.yellow);verify(icon.waiting);
            wait(260);verify(icon.waitPulse<1);
            icon.stateName="strong";compare(icon.satelliteInk,Components.Colors.cyan);verify(!icon.waiting);compare(icon.waitPulse,1);
            icon.stateName="off";verify(findChild(icon,"networkOfflineStar").visible);
        }
    }
}
