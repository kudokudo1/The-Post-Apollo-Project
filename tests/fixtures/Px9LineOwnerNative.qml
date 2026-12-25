import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id:test
    MediaDeckOpticalLineControl {id:line;observing:true;peer:Quickshell.env("PA_PX9_PEER")}
    property int phase:0;property int ticks:0;property string oldTicket:""
    Timer {interval:100;repeat:true;running:true
        onTriggered:{
            if(++test.ticks>120){console.error("PX9_LINE_QML_TIMEOUT",test.phase,line.level);Qt.exit(1);return;}
            if(test.phase===0&&line.ticket){
                if(line.level!==27||line.setLevel("wrong",88)||!line.setLevel(line.ticket,33)){Qt.exit(1);return;}
                test.oldTicket=line.ticket;test.phase++;return;
            }
            if(test.phase===1&&line.level===33){
                line.observing=false;
                if(line.ticket||line.setLevel(test.oldTicket,97)){Qt.exit(1);return;}
                console.info("PX9_LINE_QML_PASS");Qt.quit();return;
            }
        }
    }
}
