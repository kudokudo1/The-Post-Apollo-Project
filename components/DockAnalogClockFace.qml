import QtQuick

// Official Post Apollo dock artwork. No clock is created here: callers pass
// the dock's live, adjusted hand angles and choose the existing dock palette.
Item {
    id: face
    required property var angles
    property bool open: false
    // Five co-registered layers use the original 100x100
    // viewBox. Only the three hands rotate; the star stays
    // above them. The existing single glow samples the group.
    Image {
        id: clockFace
        anchors.fill: parent
        source: face.open ? "../assets/time/clock-s14-face-open.svg"
                                 : "../assets/time/clock-s14-face.svg"
        sourceSize.width: 184
        sourceSize.height: 184
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    Image {
        id: clockHourHand
        anchors.fill: parent
        source: face.open ? "../assets/time/clock-s14-hour-open.svg"
                                 : "../assets/time/clock-s14-hour.svg"
        sourceSize.width: 184
        sourceSize.height: 184
        fillMode: Image.PreserveAspectFit
        smooth: true
        transform: Rotation {
            objectName: "hourHandRotation"
            origin.x: clockHourHand.width * 0.5
            origin.y: clockHourHand.height * 0.405
            angle: face.angles.hour
        }
    }
    Image {
        id: clockMinuteHand
        anchors.fill: parent
        source: face.open ? "../assets/time/clock-s14-minute-open.svg"
                                 : "../assets/time/clock-s14-minute.svg"
        sourceSize.width: 184
        sourceSize.height: 184
        fillMode: Image.PreserveAspectFit
        smooth: true
        transform: Rotation {
            objectName: "minuteHandRotation"
            origin.x: clockMinuteHand.width * 0.5
            origin.y: clockMinuteHand.height * 0.405
            angle: face.angles.minute
        }
    }
    Image {
        id: clockSecondHand
        anchors.fill: parent
        source: face.open ? "../assets/time/clock-s14-second-open.svg"
                                 : "../assets/time/clock-s14-second.svg"
        sourceSize.width: 184
        sourceSize.height: 184
        fillMode: Image.PreserveAspectFit
        smooth: true
        transform: Rotation {
            objectName: "secondHandRotation"
            origin.x: clockSecondHand.width * 0.5
            origin.y: clockSecondHand.height * 0.405
            angle: face.angles.second
        }
    }
    Image {
        id: clockHub
        anchors.fill: parent
        source: face.open ? "../assets/time/clock-s14-hub-open.svg"
                                 : "../assets/time/clock-s14-hub.svg"
        sourceSize.width: 184
        sourceSize.height: 184
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
