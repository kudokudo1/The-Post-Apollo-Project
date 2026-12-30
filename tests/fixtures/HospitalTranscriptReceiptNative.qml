import QtQuick
import Quickshell
import "services/hospital" as Hospital
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property bool sawStale:false
 Hospital.HospitalRoomConversationAdapter{id:adapter;selectedConversationId:"synthetic-a"}
 function check(ok,msg){if(!ok){console.error("HOSPITAL_TRANSCRIPT_RECEIPT_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}return ok}
 Timer{interval:100;repeat:true;running:true;onTriggered:{
  if(++h.ticks>180){check(false,"timeout phase "+h.phase);return}
  if(adapter.selectedConversationId==="synthetic-b"&&adapter.messages[0]?.body==="synthetic-a"){
    h.sawStale=true;
    if(!check(!adapter.transcriptRowsCurrent,"stale prior-room model cannot receive export receipt"))return;
  }
  switch(h.phase){
  case 0:
   if(!check(adapter.refreshMessages()&&!adapter.transcriptRowsCurrent,"initial read must not earn receipt early"))return;
   h.phase++;return;
  case 1:
   if(!adapter.messageReadRoomId)return;
   adapter.selectedConversationId="synthetic-b";
   adapter.refreshMessages();
   if(!check(!adapter.transcriptRowsCurrent,"switched while old read in flight"))return;
   h.phase++;return;
  case 2:
   if(!adapter.transcriptRowsCurrent)return;
   if(!check(h.sawStale&&adapter.messageReceiptRoomId==="synthetic-b"&&adapter.messages[0]?.body==="synthetic-b","only matching completed B earns receipt"))return;
   adapter.selectedConversationId="synthetic-a";adapter.refreshMessages();
   h.phase++;return;
  case 3:
   if(!adapter.messageReadRoomId)return;
   adapter.selectedConversationId="synthetic-b";adapter.selectedConversationId="synthetic-a";
   h.phase++;return;
  case 4:
   if(adapter.messageReadRoomId!=="")return;
   if(!check(!adapter.transcriptRowsCurrent,"same-room ABA old request cannot earn receipt"))return;
   adapter.refreshMessages();h.phase++;return;
  case 5:
   if(!adapter.transcriptRowsCurrent)return;
   if(!check(adapter.messageReceiptRoomId==="synthetic-a"&&adapter.messages[0]?.body==="synthetic-a","fresh exact A matched"))return;
   adapter.messages=[{direction:"incoming",body:"injected unreceipted model"}];
   if(!check(!adapter.transcriptRowsCurrent,"external model replacement invalidates receipt"))return;
   adapter.selectedConversationId="synthetic-failure";adapter.refreshMessages();h.phase++;return;
  case 6:
   if(adapter.messageReadRoomId!=="")return;
   if(!check(!adapter.transcriptRowsCurrent&&!!adapter.messagesError,"nonzero failed read refused"))return;
   adapter.selectedConversationId="synthetic-malformed";adapter.refreshMessages();h.phase++;return;
  case 7:
   if(adapter.messageReadRoomId!=="")return;
   if(!check(!adapter.transcriptRowsCurrent&&!!adapter.messagesError,"malformed read refused"))return;
   console.info("HOSPITAL_TRANSCRIPT_RECEIPT_PASS stale_room=1 aba=1 exact=2 replacement=1 failed=1 malformed=1");Qt.quit();return;
  }
 }}
}
