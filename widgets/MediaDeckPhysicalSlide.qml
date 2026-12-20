import QtQuick

// One pulse for case, exposed hardware and cord endpoints. Do not bind the
// timing to pixel distance: different instruments have different travel.
QtObject {
    id: slide
    required property bool open
    required property bool animate
    property real progress: open ? 1 : 0
    readonly property bool ready: open && progress >= 1
    Behavior on progress {
        enabled: slide.animate
        NumberAnimation {
            duration: slide.open ? 140 : 190
            easing.type: slide.open ? Easing.OutCubic : Easing.InOutCubic
        }
    }
}
