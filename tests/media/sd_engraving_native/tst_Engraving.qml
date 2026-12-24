import QtQuick
import QtTest
import "../../../components" as Components
Item {
    width:100; height:110
    Components.SaveCardHardware { id: card; width:60; height:76 }
    TestCase {
        name: "SaveCardGohuEngraving"
        when: windowShown
        function test_sharedFontAndWhiteStrip() {
            const engraving=findChild(card,"saveCardAssignedLabel");
            verify(engraving);
            compare(engraving.font.family,"GohuFont 11 Nerd Font Mono");
            compare(engraving.visible,false);
            card.assignedLabel="PX-5";
            tryCompare(engraving,"text","PX-5");
            tryCompare(engraving,"visible",true);
            fuzzyCompare(engraving.x,7.85,.001);fuzzyCompare(engraving.y,47.4,.001);
            fuzzyCompare(engraving.width,42,.001);fuzzyCompare(engraving.height,6.6,.001);
            verify(engraving.contentWidth<=engraving.width);
            card.assignedLabel="";
            tryCompare(engraving,"visible",false);
        }
    }
}
