import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:760;height:760;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulArtboardViewport{id:view;x:0;y:0;width:390;height:550;doc:doc;drawingTools:layout}
    W.SoulPaneSixModeOne{id:pane;x:410;y:0;width:240;height:690;draft:layout;viewport:view}
    readonly property var choices:layout.pane6Choices
    function resizePane(w,h){pane.width=w;pane.height=h;}
    function findItem(item,name){if(item.objectName===name)return item;for(const c of item.children){const r=findItem(c,name);if(r)return r;}return null;}
    function choicePopupOption(n,v){const combo=findItem(pane,"soulPane6Choice_"+n);return combo?.popup.visible?findItem(combo.popup.contentItem,combo.objectName+"Option_"+v):null;}
}
