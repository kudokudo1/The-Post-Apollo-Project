import QtQuick
import QtTest
import "../../widgets"

Rectangle {
    id: fixture
    width: 120; height: 90
    color: "#171717"
    property bool sourceSelected: false
    property string stillPath: ""
    property bool inputExposed: true
    QtObject { id: cableIdentity }
    MediaDeckTypedCordRegistry {
        id: bank
        rows: [
            {key:"camera:rca:video",kind:"rca:video",role:"out",visible:true,accepting:true,seat:Qt.point(20,40)},
            {key:"tray:rca:video",kind:"rca:video",role:"in",visible:fixture.inputExposed,accepting:true,seat:Qt.point(40,40)},
            {key:"optical:rca:video",kind:"rca:video",role:"in",visible:true,accepting:true,seat:Qt.point(60,40)},
            {key:"camera:rca:right",kind:"rca:right",role:"out",visible:true,accepting:true,seat:Qt.point(80,40)}
        ]
    }
    MediaDeckTrayCompositeStill {
        id: output
        anchors.fill: parent
        allowed: fixture.sourceSelected && bank.cameraTrayCompositeLinked
        selectedStill: fixture.stillPath
    }
    TestCase {
        name: "CameraTrayCompositeStill"
        when: windowShown
        function test_exactYellow() {
            fixture.stillPath=Qt.resolvedUrl("camera-composite-fixture.png").toString();
            const camera={socket:"camera:rca:video",head:"yellow:a"};
            const tray={socket:"tray:rca:video",head:"yellow:b"};
            const other={socket:"optical:rca:video",head:"yellow:b"};
            bank.reserveStock(camera.socket,camera.head,"rca:video");
            bank.reserveStock(other.socket,other.head,"rca:video");
            bank.publishCompositePair("yellow",cableIdentity,camera,other);
            fixture.sourceSelected=true;
            compare(bank.cameraTrayCompositeLinked,false);
            compare(output.showing,false);
            compare(bank.commit(tray.socket,"rca:video",tray.head),tray.socket);
            bank.publishCompositePair("yellow",cableIdentity,camera,tray);
            compare(bank.cameraTrayCompositeLinked,true);
            tryCompare(output,"showing",true);
            const frame=grabImage(output);
            var color = frame.pixel(60,45);
            verify(color.r>.8 && color.b<.2 && color.g<.2);
            bank.activeHead=tray.head;
            compare(output.showing,false);
            bank.activeHead="";
            tryCompare(output,"showing",true);
            fixture.sourceSelected=false;
            compare(output.showing,false);
            fixture.sourceSelected=true;
            tryCompare(output,"showing",true);
            bank.release(tray.head);
            compare(output.showing,false);
            const decoder=findChild(output,"mediaDeckTrayCameraRcaStill");
            compare(decoder.source.toString(),"");
        }
    }
}
