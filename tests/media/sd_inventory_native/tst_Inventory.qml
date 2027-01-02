import QtQuick
import QtTest
import "../../../widgets" as Device
TestCase {
    name: "ExactSDInventory"
    Device.ApolloSongSaveCardInventory { id: cards }
    Device.ApolloSongSaveCardInventory { id: durableCards }
    QtObject { id: screen; property string name:"DP-1"; property int width: 1024; property int height: 768 }
    QtObject { id: otherScreen; property string name:"DP-2"; property int width:1024; property int height:768 }
    function test_durablePoseRequiresExactManifest() {
        const id="save-card:volume:"+"a".repeat(32);
        const row={id,type:"save-card-volume",output:screen.name,ends:[{x:300,y:200,angle:15}]};
        verify(!durableCards.restoreVolumePose(row,screen),"no manifest cannot reissue a volume");
        const owner=({});
        const slot={volumeReceiptId:id,storageKey:"hi-fi:px5:storage",storageLabel:"PX-5",
            storageOwner:owner,allowedOperations:["read"],visible:false,screen};
        durableCards.slots=[slot];
        verify(!durableCards.restoreVolumePose(row,screen),"legacy-style reader does not reissue a writable volume");
        durableCards.slots=[Object.assign({},slot,{allowedOperations:["read","write"]})];
        verify(!durableCards.restoreVolumePose(row,otherScreen),"wrong output cannot relocate a saved card");
        verify(!durableCards.restoreVolumePose(Object.assign({},row,{id:"save-card:volume:"+"b".repeat(32)}),screen),"foreign volume is inert");
        verify(durableCards.restoreVolumePose(row,screen));
        const unit=durableCards.activeCards[0];
        compare(unit.receiptId,id);
        compare(durableCards.poseFor(unit).angle,15);
        compare(durableCards.poseFor(unit).x,300);
        compare(durableCards.association(unit).label,"PX-5");
        compare(durableCards.slotFor(unit),null,"closed aperture cannot mount");
        verify(!durableCards.restoreVolumePose(row,screen),"duplicate saved row cannot create another card");
        compare(durableCards.activeCards.length,1);
    }
    function test_realInventory() {
        const owner=({});
        const slot={storageKey:"hi-fi:px5:storage",storageLabel:"PX-5",storageOwner:owner,
            allowedOperations:["read"],visible:true,screen};
        cards.slots=[slot];
        verify(cards.summon(screen,{x:30,y:40}));
        verify(cards.summon(screen,{x:30,y:40}));
        const first=cards.activeCards[0], blank=cards.activeCards[1];
        verify(first!==blank && first.receiptId!==blank.receiptId);
        verify(cards.poseFor(first).x!==cards.poseFor(blank).x || cards.poseFor(first).y!==cards.poseFor(blank).y,
            "new card must not hide under old card");
        compare(cards.association(first),null);
        compare(cards.association(blank),null);
        compare(cards.slotFor(first),slot);
        compare(cards.slotFor(blank),slot);
        verify(!cards.associate({receiptId:first.receiptId,screen},slot),"copy cannot claim owner");
        verify(!cards.associate(first,Object.assign({},slot)),"copied slot not exact");
        verify(cards.associate(first,slot));
        compare(cards.association(first).label,"PX-5");
        compare(cards.slotFor(blank),null);
        verify(!cards.associate(blank,slot),"one database cannot be duplicated");
        cards.slots=[];
        compare(cards.association(first).storageKey,slot.storageKey);
        compare(cards.slotFor(first),null);
        verify(cards.returnCard(first));
        verify(cards.exact(first) && !cards.active(first));
        verify(cards.active(blank));
        verify(!cards.park(first,{x:10,y:10},45));
        cards.slots=[slot];
        verify(cards.summon(screen,{x:250,y:40}));
        verify(cards.activeCards.includes(first),"same returned physical unit");
        compare(cards.slotFor(first),slot);
        compare(cards.association(first).label,"PX-5");
        compare(cards.association(blank),null);
        verify(cards.summon(otherScreen,{x:250,y:60}));
        const foreign=cards.activeCards[2];
        verify(!cards.associate(foreign,slot),"wrong output forbidden");
        compare(cards.slotFor(foreign),null);
        const writeOnly=Object.assign({},slot,{allowedOperations:["write"]});
        cards.slots=[writeOnly];
        compare(cards.slotFor(first),null);
    }
}
