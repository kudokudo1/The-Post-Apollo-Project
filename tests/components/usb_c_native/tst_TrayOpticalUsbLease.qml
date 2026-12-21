import QtQuick
import QtTest
import "../../../widgets"

TestCase {
    id: test
    name:"TrayOpticalUsbLease"
    readonly property string tray:"tray:usb-c-out"
    readonly property string trayBottom:"tray:usb-c-out-bottom"
    readonly property string optical:"optical:usb-c"
    readonly property string shelf:"shelf:usb-c"
    property bool trayVisible:true
    property int trayEpoch:3
    property bool bottomVisible:true
    property int bottomEpoch:7
    MediaDeckTypedCordRegistry {
        id: bank
        rows: [
            {key:test.tray, kind:"usb-c",visible:test.trayVisible,seat:Qt.point(130,50),dataRole:"tx",dataEpoch:test.trayEpoch},
            {key:test.trayBottom, kind:"usb-c",visible:test.bottomVisible,seat:Qt.point(160,470),angle:0,dataRole:"tx",dataEpoch:test.bottomEpoch},
            {key:test.optical,kind:"usb-c",visible:true,seat:Qt.point(290,60),dataRole:"rx",dataEpoch:4},
            {key:test.shelf,kind:"usb-c",visible:true,seat:Qt.point(460,60),dataRole:"tx",dataEpoch:19}
        ]
    }
    function init() {
        trayVisible=true; trayEpoch=3; bottomVisible=true; bottomEpoch=7;
        bank.dataCables={}; bank.claims={}; bank.activeHead=""; bank.dataSequence=0;
    }
    function test_alternate_bottom_outlet_requires_exclusive_optical_seat() {
        compare(bank.nearest(Qt.point(160,470),"usb-c","c").key,trayBottom);
        compare(bank.commit(trayBottom,"usb-c","c"),trayBottom);
        compare(bank.commit(optical,"usb-c","d"),optical);
        bank.publishDataPair("bottom-cord",this,trayBottom,optical,"c","d");
        compare(JSON.parse(bank.trayOpticalLink),["tray-to-optical","bottom-cord",1,7,4]);
        compare(bank.commit(tray,"usb-c","a"),tray);
        compare(bank.commit(optical,"usb-c","b"),"");
        bank.publishDataPair("top-cord",this,tray,optical,"a","b");
        compare(JSON.parse(bank.trayOpticalLink),["tray-to-optical","bottom-cord",1,7,4]);
        bottomVisible=false;
        compare(bank.trayOpticalLink,"");
        bottomEpoch++;
        bottomVisible=true;
        compare(JSON.parse(bank.trayOpticalLink),["tray-to-optical","bottom-cord",1,8,4]);
        compare(bank.shelfOpticalLink,"");
    }
    function test_committed_only_and_epoch() {
        compare(bank.nearest(Qt.point(130,50),"usb-c","a").key,tray);
        bank.publishDataPair("preview",this,tray,optical,"a","b");
        compare(bank.trayOpticalLink,"");
        compare(bank.commit(tray,"audio","a"),"");
        compare(bank.commit(tray,"usb-c","a"),tray);
        compare(bank.trayOpticalLink,"");
        compare(bank.commit(optical,"usb-c","b"),optical);
        const ticket=bank.trayOpticalLink;
        compare(JSON.parse(ticket),["tray-to-optical","preview",1,3,4]);
        compare(bank.shelfOpticalLink,"");
        bank.activeHead="b";
        compare(bank.trayOpticalLink,"");
        bank.activeHead="";
        compare(bank.trayOpticalLink,ticket);
        trayVisible=false;
        compare(bank.trayOpticalLink,"");
        trayEpoch++;
        trayVisible=true;
        verify(bank.trayOpticalLink!==ticket);
        bank.release("b");
        compare(bank.trayOpticalLink,"");
    }
    function test_one_optical_jack_and_shelf_wire_parity() {
        compare(bank.commit(shelf,"usb-c","s"),shelf);
        compare(bank.commit(optical,"usb-c","o"),optical);
        bank.publishDataPair("shelf-cord",this,optical,shelf,"o","s");
        compare(JSON.parse(bank.shelfOpticalLink),["shelf-cord",1,19,4]);
        compare(bank.commit(tray,"usb-c","a"),tray);
        compare(bank.commit(optical,"usb-c","b"),"");
        bank.publishDataPair("tray-cord",this,tray,optical,"a","b");
        compare(bank.trayOpticalLink,"");
        bank.release("o");
        compare(bank.shelfOpticalLink,"");
        compare(bank.commit(optical,"usb-c","b"),optical);
        bank.publishDataPair("tray-cord",this,optical,tray,"b","a");
        verify(bank.trayOpticalLink.length>0);
        compare(bank.shelfOpticalLink,"");
    }
}
