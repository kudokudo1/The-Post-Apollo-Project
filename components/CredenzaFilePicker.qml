pragma Singleton
import QtQuick

// One shell-mounted, in-process selection owner. No IPC callback registration,
// external launch, file read, upload, or generic filesystem mutation authority.
QtObject {
    property var endpoint: null
    function owns(owner) { return !!endpoint && endpoint.ownsGeneralPicker(owner); }
    function request(owner,spec,accepted,canceled) {
        return !!endpoint && endpoint.beginGeneralPick(owner,spec,accepted,canceled);
    }
    function requestNew(owner,spec,accepted,canceled){return !!endpoint&&endpoint.beginGeneralNew(owner,spec,accepted,canceled);}
    function cancel(owner,notify=true) {
        return !!endpoint && endpoint.cancelGeneralPick(owner,notify);
    }
}
