import QtQuick
import QtTest
import "../../../widgets" as Deck

Item {
    width: 140
    height: 130
    Rectangle {
        id: sample
        width: face.width; height: face.height; color: "#371321"
        Deck.MediaDeckActiveScreenGlass {
            id: face
            width: 62; height: 74
            borderStrength: 0 // measure physical fill, not optical spill
            topCut: 4; bottomCut: 0
        }
    }
    TestCase {
        name: "InnerGlass"
        when: windowShown
        function test_realFace_data() {
            return [
                {tag:"PX6 compact",w:24,h:44,bottom:0},
                {tag:"PX6 standard",w:62,h:74,bottom:0},
                {tag:"PX7 compact",w:32,h:25,bottom:4},
                {tag:"PX7 standard",w:61,h:25,bottom:4},
                {tag:"unchanged rectangular default",w:32,h:25,top:0,bottom:0}
            ];
        }
        function test_realFace(data) {
            face.width=data.w; face.height=data.h;
            face.topCut=data.top === undefined ? 4 : data.top;
            face.bottomCut=data.bottom;
            wait(120);
            const image = grabImage(sample);
            compare(image.pixel(0,0).toString() === sample.color.toString(),face.topCut>0);
            compare(image.pixel(data.w-1,0).toString() === sample.color.toString(),face.topCut>0);
            compare(image.pixel(0,data.h-1).toString() === sample.color.toString(),face.bottomCut>0);
            compare(image.pixel(data.w-1,data.h-1).toString() === sample.color.toString(),face.bottomCut>0);
            verify(image.pixel(Math.floor(data.w/2), Math.floor(data.h/2)).toString() !== sample.color.toString());
            verify(image.pixel(Math.floor(data.w/2),0).toString() !== sample.color.toString());
            verify(image.pixel(Math.floor(data.w/2),data.h-1).toString() !== sample.color.toString());
        }
    }
}
