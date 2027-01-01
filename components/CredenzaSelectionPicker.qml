import QtQuick

// First-party selection-only dialog adapter. The mounting caller retains
// its draft/version/source admission and every subsequent read or write.
Item {
    id: picker
    property string title: "SELECT LOCAL FILE"
    property string mode: "file"
    property var extensions: []
    property string startDirectory: ""
    readonly property bool pickerVisible: CredenzaFilePicker.owns(picker)
    signal selected(var urls)
    signal canceled()
    function open() {
        if(pickerVisible)return false;
        const admitted=visible&&CredenzaFilePicker.request(picker,
            {mode:mode,title:title,extensions:Array.from(extensions),startDirectory:startDirectory},
            urls=>picker.selected(urls),()=>picker.canceled());
        if(!admitted)canceled();
        return admitted;
    }
    function close() {return pickerVisible&&CredenzaFilePicker.cancel(picker);}
    onVisibleChanged: if(!visible&&pickerVisible)close()
    Component.onDestruction: if(pickerVisible)CredenzaFilePicker.cancel(picker,false)
}
