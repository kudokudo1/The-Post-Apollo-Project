import QtQuick
import QtTest
import "../../../widgets" as Deck
Item {
    width: 80; height: 50
    Deck.MediaDeckFxBadge { id: badge; width: 30; height: 15; warmBadge: true; markText: "II"; engaged: false }
    TestCase {
        name: "FxBadge"; when: windowShown
        function test_pressRelease() {
            wait(100)
            const idle=grabImage(badge)
            badge.engaged=true; wait(100)
            const held=grabImage(badge)
            verify(held.pixel(5,7).r < idle.pixel(5,7).r)
            verify(held.pixel(5,7).g < idle.pixel(5,7).g)
            // The Roman cut, unlike its surrounding rectangular face, lights up.
            verify(held.pixel(12,7).r > idle.pixel(12,7).r)
            badge.engaged=false; wait(100)
            compare(grabImage(badge).pixel(5,7).toString(),idle.pixel(5,7).toString())
            badge.warmBadge=false; badge.markText="I"; wait(100)
            const first=grabImage(badge); badge.engaged=true; wait(100)
            const firstHeld=grabImage(badge)
            verify(firstHeld.pixel(15,7).r > firstHeld.pixel(5,7).r)
            verify(firstHeld.pixel(2,7).toString() !== first.pixel(2,7).toString())
        }
    }
}
