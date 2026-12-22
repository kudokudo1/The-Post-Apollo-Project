import QtQuick
import QtTest
import Quickshell
import "widgets"
Scope {
  FloatingWindow {
    visible: true
    implicitWidth: 206
    implicitHeight: 120
    Item {
      anchors.fill: parent
      MediaDeckEdgeRocker {
        id: right
        x: 90; y: 20; width: 16; height: 36
        bypassed: false
        artNamePrefix: "Right"
        hoverInk: "orange"; pressInk: "magenta"
        onBypassRequested: next => bypassed = next
      }
      MediaDeckEdgeRocker {
        id: left
        x: 20; y: 20; width: 16; height: 24
        bypassed: false
        leftMounted: true
        artNamePrefix: "Left"
        hoverInk: "orange"; pressInk: "magenta"
        containmentMask: Item { width: left.width - 3; height: left.height }
        onBypassRequested: next => bypassed = next
      }
      TestEvent { id: input }
      Timer {
        running: true; interval: 200; repeat: true
        property int phase: 0
        property real rightBeforeY: 0
        onTriggered: {
          function require(pass,msg) { if (!pass) throw Error(msg); }
          const rl = right.children[0].children[0], ll = left.children[0].children[0];
          const pr = rl.mapToItem(right, 0, 0), pl = ll.mapToItem(left, 0, 0);
          if (phase === 0) {
          require(pr.x === 1 && pl.x === left.width - 1, "opposite root hinge");
          require(rl.mapToItem(right, rl.width, 0).x > pr.x &&
                  ll.mapToItem(left, ll.width, 0).x < pl.x, "opposite free edge");
          input.mouseClick(left, 8, 10, Qt.RightButton, Qt.NoModifier, 0);
          require(!left.bypassed && !right.bypassed, "right click must not throw");
          input.mouseClick(left, 14.5, 10, Qt.LeftButton, Qt.NoModifier, 0);
          require(!left.bypassed, "left underlap click-through");
          input.mousePress(left, 8, 9, Qt.LeftButton, Qt.NoModifier, 0);
          require(left.pressed && !left.bypassed, "held press and no premature toggle");
          input.mouseRelease(left, 8, 9, Qt.LeftButton, Qt.NoModifier, 0);
          require(left.bypassed && !right.bypassed, "exclusive click");
          phase++; return;
          }
          if (phase === 1) {
          rightBeforeY = rl.mapToItem(right, rl.width, 0).y;
          const leftAfter = ll.mapToItem(left, ll.width, 0);
          require(leftAfter.y > ll.mapToItem(left, 0, 0).y, "left free end projected down");
          require(ll.mapToItem(left, 0, 0).x === pl.x, "left hinge stays fixed");
          input.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
          require(!left.bypassed, "space unbypasses focused Left");
          input.mousePress(right, 7, 9, Qt.LeftButton, Qt.NoModifier, 0);
          input.mouseMove(right, 7, 24, 12, Qt.LeftButton, Qt.NoModifier);
          input.mouseRelease(right, 7, 24, Qt.LeftButton, Qt.NoModifier, 0);
          require(right.bypassed && !left.bypassed, "exclusive directional down throw");
          phase++; return;
          }
          require(rl.mapToItem(right, rl.width, 0).y > rightBeforeY, "right edge dips from opposite hinge");
          require(rl.mapToItem(right, 0, 0).x === pr.x, "right hinge stays fixed");
          input.mousePress(right, 7, 24, Qt.LeftButton, Qt.NoModifier, 0);
          input.mouseMove(right, 7, 9, 12, Qt.LeftButton, Qt.NoModifier);
          input.mouseRelease(right, 7, 9, Qt.LeftButton, Qt.NoModifier, 0);
          require(!right.bypassed, "up throw");
          console.log("EDGE_ROCKER_NATIVE_QT_PASS"); Qt.quit();
        }
      }
    }
  }
}
