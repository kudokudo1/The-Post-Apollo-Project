import QtQuick
import QtMultimedia

// The exact connected transport can borrow this one sink. No player and
// no independent network/capture/media authority lives inside the preview.
Rectangle {
    id: stage
    property alias output: picture
    property var currentDecoder: null
    function presentFrom(decoder, active) {
        if (active && (!currentDecoder || currentDecoder === decoder)) currentDecoder = decoder;
        else if (!active && decoder === currentDecoder) currentDecoder = null;
    }
    visible: !!currentDecoder
    color: "#110d13"
    border.width: 1
    border.color: "#8e7543"
    radius: 4
    clip: true
    VideoOutput {
        id: picture
        anchors.fill: parent
        anchors.margins: 2
        fillMode: VideoOutput.PreserveAspectFit
    }
}
