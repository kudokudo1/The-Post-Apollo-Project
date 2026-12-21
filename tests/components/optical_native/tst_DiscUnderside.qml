import QtQuick
import QtTest
import "../../../components"
import "../../../widgets"

TestCase {
    name: "OpticalDiscUnderside"
    visible: true
    when: windowShown
    width: 450; height: 460
    Item { id: scene; anchors.fill: parent }
    Component { id: artTemplate; MediaFormatIcon {} }
    Component {
        id: spindleTemplate
        MediaDeckOpticalSpindle {
            discKind: "dvd"
            discArtwork: Component { MediaFormatIcon { detailed: true; format: "mp4" } }
        }
    }
    function test_portable_data() {
        return [
            {tag:"mp3-cd",format:"mp3",size:121}, {tag:"flac-cd",format:"flac",size:121},
            {tag:"ogg-cd",format:"ogg",size:121}, {tag:"wav-mini-cd",format:"wav",size:81},
            {tag:"mp4-dvd",format:"mp4",size:180}, {tag:"bluray",format:"bluray",size:121}
        ];
    }
    function test_portable(row) {
        const art = createTemporaryObject(artTemplate,scene,{x:20,y:20,width:row.size,height:row.size,
            format:row.format,detailed:true});
        tryCompare(art,"status",Image.Ready);
        const lip = findChild(art,"mediaFormatDiscUndersideLip");
        tryCompare(lip,"status",Loader.Ready);
        compare(lip.width,art.paintedWidth);
        compare(lip.height,art.paintedHeight);
        const x=Math.round(art.x+art.width/2), centerY=Math.round(art.y+art.height/2);
        const lowerY=Math.floor(art.y+art.height/2+lip.item.radius+lip.item.depth*.6);
        waitForRendering(art);
        const before=grabImage(scene);
        art.undersideLipEnabled=false;
        tryCompare(lip,"status",Loader.Null);
        waitForRendering(art);
        const after=grabImage(scene);
        let changed=0, minY=999;
        for (let i=x-12;i<=x+12;i++) for(let j=centerY+5;j<=art.y+art.height+4;j++)
            if(before.pixel(i,j)!==after.pixel(i,j)) { changed++; minY=Math.min(minY,j); }
        verify(changed>0 && minY>=art.y+art.height*.88,"lower edge differs only near underside: "+changed+" at "+minY+" sample "+before.pixel(x,lowerY)+" / "+after.pixel(x,lowerY)+" image "+before.width+"x"+before.height);
        compare(before.pixel(x,centerY),after.pixel(x,centerY),"center hole changed");
        compare(art.paintedWidth,row.size);
    }
    function test_non_disc_data() { return [
        {tag:"mini-filesystem-icon",format:"mp3",detailed:false},
        {tag:"minidisc-cartridge",format:"aac",detailed:true},
        {tag:"vinyl",format:"opus",detailed:true}
    ]; }
    function test_non_disc(row) {
        const art=createTemporaryObject(artTemplate,scene,{width:121,height:121,format:row.format,detailed:row.detailed});
        tryCompare(art,"status",Image.Ready);
        compare(findChild(art,"mediaFormatDiscUndersideLip").status,Loader.Null);
    }
    function test_seated_data() { return [{tag:"compact",width:164,height:184},{tag:"wide",width:230,height:254}]; }
    function test_seated(row) {
        const bay=createTemporaryObject(spindleTemplate,scene,{width:row.width,height:row.height});
        const rotor=findChild(bay,"mediaDeckOpticalRotor");
        const plane=findChild(bay,"mediaDeckOpticalArtworkPlane");
        const lip=findChild(bay,"mediaDeckOpticalUndersideLip");
        tryCompare(plane,"status",Loader.Ready);
        tryCompare(plane.item,"status",Image.Ready);
        tryCompare(lip,"status",Loader.Ready);
        compare(plane.parent,rotor);
        compare(lip.parent,bay);
        compare(lip.x,plane.x); compare(lip.y,plane.y); compare(lip.width,plane.width);
        compare(findChild(plane.item,"mediaFormatDiscUndersideLip").status,Loader.Null);
        const before=lip.mapToItem(scene,lip.width/2,lip.height);
        bay.spindleAngle=115;
        compare(lip.mapToItem(scene,lip.width/2,lip.height),before);
    }
}
