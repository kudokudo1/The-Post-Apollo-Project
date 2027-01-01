import QtQuick
import QtTest
import "../../components" as C
Item {
    id: root
    width: 400; height: 180
    C.SelectorSlider {
        id: slider
        x: 20; y: 50; width: 360; height: 30
        selectorProfile: "step"
        horizontalLayout: true
        minimumValue: 0; maximumValue: 100; currentValue: 33
        facetedJoystickGrip: true
        enabledSlider: true
    }
    Component { id: customGrip; Rectangle { color: "cyan" } }
    TestCase {
        name:"SelectorFacetedFinish";when:windowShown
        function test_dynamicFinish() {
            const thumb=findChild(slider,"selectorHorizontalThumb")
            const facets=findChild(slider,"selectorHorizontalGripFacets")
            verify(thumb && facets)
            verify(facets.visible && thumb.gradient)
            slider.facetedJoystickGrip=false;wait(40)
            compare(thumb.gradient,null)
            compare(facets.visible,false)
            slider.facetedJoystickGrip=true;wait(40)
            verify(facets.visible && thumb.gradient)
            slider.slimHorizontalMetalTrack=true;wait(40)
            compare(thumb.gradient,null);compare(facets.visible,false)
            slider.slimHorizontalMetalTrack=false;wait(40)
            verify(facets.visible && thumb.gradient)
            slider.horizontalHandleArtwork=customGrip;wait(40)
            compare(thumb.gradient,null);compare(facets.visible,false)
            slider.horizontalHandleArtwork=null;wait(40)
            verify(facets.visible && thumb.gradient)
            compare(slider.currentValue,33)
        }
    }
}
