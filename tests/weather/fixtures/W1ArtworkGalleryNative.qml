import QtQuick
import QtQuick.Window
import Quickshell
import "W1GalleryInventory.js" as Inventory

// Disposable renderer only. No Weather service or production imports.
ShellRoot {
    id: root
    property int ticks: 0
    property int page: 0
    property bool capturing: false
    property bool finished: false
    readonly property var sizes: [24, 42, 64, 96, 156]
    function fail(reason) {
        if (finished) return;
        finished = true;
        console.error("W1_GALLERY_FAIL // " + reason);
        Qt.quit();
    }
    Window {
        id: gallery
        visible: true
        width: 1408
        height: 1600
        color: "#100b19"
        Grid {
            id: grid
            anchors.fill: parent
            columns: 8
            spacing: 0
            Repeater {
                id: cards
                model: Inventory.ids
                delegate: Item {
                    required property string modelData
                    width: 176
                    height: 200
                    property alias artwork: picture
                    Image {
                        id: picture
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 4
                        width: root.sizes[root.page]
                        height: root.sizes[root.page]
                        sourceSize: Qt.size(width, height)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: false
                        cache: false
                        source: Qt.resolvedUrl("assets/" + modelData + ".svg")
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 8
                        height: 32
                        text: modelData
                        color: "white"
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere
                    }
                }
            }
        }
    }
    Timer {
        interval: 150
        repeat: true
        running: !root.finished
        onTriggered: {
            if (++root.ticks > 200) return root.fail("TIMEOUT");
            if (root.capturing) return;
            if (cards.count !== 59) return root.fail("INVENTORY_COUNT");
            for (let i = 0; i < cards.count; ++i) {
                const card = cards.itemAt(i);
                if (!card) return;
                const img = card.artwork;
                if (img.status === Image.Error)
                    return root.fail(card.modelData + " IMAGE_ERROR");
                if (img.status !== Image.Ready) return;
                if (img.paintedWidth <= 0 || img.paintedHeight <= 0)
                    return root.fail(card.modelData + " EMPTY_GEOMETRY");
            }
            root.capturing = true;
            const size = root.sizes[root.page];
            const requested = gallery.contentItem.grabToImage(function(result) {
                if (!result || !result.saveToFile("/tmp/weather-w1-gallery-" + size + ".png"))
                    return root.fail("CAPTURE_" + size);
                console.log("W1_GALLERY_CAPTURE // " + size + " 59");
                if (root.page + 1 === root.sizes.length) {
                    root.finished = true;
                    console.log("W1_GALLERY_PASS // 295_IMAGE_LOADS_5_CAPTURES");
                    Qt.quit();
                } else {
                    root.page++;
                    root.capturing = false;
                }
            }, Qt.size(gallery.width, gallery.height));
            if (!requested) root.fail("GRAB_REQUEST_" + size);
        }
    }
}
