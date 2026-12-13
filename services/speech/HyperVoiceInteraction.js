// FHV3.4a: pure interaction coordinator. Effects are requests, never admission.
// Host adapters must independently verify authority, session identity, original correlation,
// committed history, settlement, and successor admission. Never infer release from STOP,
// timeout, visible text, or child-only retirement. No I/O or persistent history.

function initialState(){return {phase:"IDLE",serial:0,session:null,tree:null,muted:false,rearm:false,intent:null,correlation:null};}

function step(state,event){
 const s=Object.assign({},state), effects=[];
 const result=()=>({state:s,effects});
 const valid=(v,max)=>typeof v==="string"&&v.length<=max&&v.trim().length>0&&!v.includes("\u0000");
 const issue=(phase,type,extra={})=>{
  if(s.serial>=Number.MAX_SAFE_INTEGER-1){s.phase="HELD";s.rearm=false;return;}
  s.serial++;s.phase=phase;s.correlation=null;
  effects.push(Object.assign({type:type,token:s.serial,session:s.session,tree:s.tree},extra));
 };
 const pause=()=>{s.phase="PAUSED";s.correlation=null;s.intent=null;};
 const listen=()=>{s.intent=null;if(s.rearm&&!s.muted)issue("LISTENING","LISTEN");else pause();};
 const close=()=>issue("CLOSING","CLOSE_SPEECH");
 const cancel=()=>effects.push({type:"CANCEL",token:s.serial,session:s.session,tree:s.tree,phase:s.phase,correlation:s.correlation});
 const afterCancel=()=>{if(s.intent==="MUTE")pause();else close();};
 if(!event||typeof event.type!=="string")return result();
 if(event.type==="START"){
  if(s.phase==="IDLE"&&event.authorized===true&&valid(event.session,256)&&valid(event.tree,256)){
   s.session=event.session;s.tree=event.tree;s.muted=false;s.rearm=true;listen();
  }return result();
 }
 // Closing a presentation is not a canonical Forest END or STOP.
 // Retire audio; an already submitted turn remains with its original owner.
 if(event.type==="DETACH"){
  if(s.phase==="IDLE"||s.phase==="HELD"||s.intent==="END"||s.intent==="DETACH"||s.intent==="DETACH_STOP")return result();
  const prior=s.intent;
  // Retain an explicit STOP already in progress, then retire after settlement.
  s.intent=prior==="STOP"?"DETACH_STOP":"DETACH";s.rearm=false;
  if(s.phase==="PAUSED")close();
  else if((s.phase==="LISTENING"||s.phase==="SPEAKING")&&!prior)cancel();
  // THINKING: await independently settled original result without canceling it.
  return result();
 }
 if(event.type==="STOP"||event.type==="END"){
  if(s.phase==="IDLE"||s.phase==="HELD")return result();
  const prior=s.intent;s.intent=event.type==="END"||prior==="END"?"END":"STOP";
  if(s.phase==="CLOSING")return result();
  if(s.phase==="PAUSED")close();else if(!prior||(prior==="DETACH"&&s.phase==="THINKING"))cancel();
  return result();
 }
 if(event.type==="MUTE"){
  if(s.phase==="IDLE"||s.phase==="HELD")return result();
  s.muted=true;if(s.phase==="LISTENING"&&!s.intent){s.intent="MUTE";cancel();}return result();
 }
 if(event.type==="UNMUTE"||event.type==="RESUME"){
  if(s.phase==="PAUSED"&&s.intent===null&&event.authorized===true&&s.rearm){
   if(event.type==="UNMUTE")s.muted=false;listen();
  }return result();
 }
 if(event.token!==s.serial||event.session!==s.session||event.tree!==s.tree||s.session===null)return result();
 if(event.type==="TURN_ACCEPTED"&&s.phase==="THINKING"&&s.correlation===null){
  if(event.correlation&&typeof event.correlation==="object"&&valid(event.correlation.token,256))s.correlation=event.correlation;
  return result();
 }
 // Local effect-boundary refusal: this LISTEN/SUBMIT/SPEAK was never
 // invoked. Retire audio without manufacturing provider settlement or
 // canceling a nonexistent original request. Not an external Forest event.
 if(event.type==="EFFECT_REFUSED"&&!s.intent&&s.correlation===null
     &&["LISTENING","THINKING","SPEAKING"].includes(s.phase)){
  s.intent="DETACH";s.rearm=false;close();return result();
 }
 // Local suppression of a speech effect that was never invoked. The
 // original turn was already settled; no playback receipt is fabricated.
 // This neither grants successor admission nor changes canonical history.
 if(event.type==="SPEECH_SKIPPED"&&s.phase==="SPEAKING"&&!s.intent&&s.correlation===null){
  listen();return result();
 }
 // Cancellation or a terminal label alone cannot release custody.
 if(event.settled!==true)return result();
 if(event.type==="INPUT_RESULT"&&s.phase==="LISTENING"){
  if(s.intent){afterCancel();return result();}
  if(event.outcome!=="COMPLETE"||!valid(event.text,4096)){pause();return result();}
  s.rearm=false;issue("THINKING","SUBMIT",{text:event.text});
 }else if(event.type==="TURN_RESULT"&&s.phase==="THINKING"){
  // Original accepted object identity is required, not a reconstructed token.
  if(s.correlation!==null&&event.correlation!==s.correlation)return result();
  if(s.correlation===null&&event.outcome!=="REFUSED"&&event.outcome!=="CANCELED")return result();
  s.rearm=!s.intent&&event.nextTurnAllowed===true&&s.correlation!==null&&event.outcome==="COMMITTED";
  if(s.intent){afterCancel();return result();}
  // The original mounting owner supplies the optional spoken-reply preference
  // on the independently verified settled result. It cannot grant rearm.
  if(event.outcome==="COMMITTED"&&valid(event.text,65536)){
   if(event.speakReply===false)listen();
   else issue("SPEAKING","SPEAK",{text:event.text});
  }
  else{s.rearm=false;pause();}
 }else if(event.type==="SPEECH_RESULT"&&s.phase==="SPEAKING"){
  if(s.intent){afterCancel();return result();}
  if(event.outcome==="COMPLETE")listen();else{s.rearm=false;pause();}
 }else if(event.type==="CLOSE_RESULT"&&s.phase==="CLOSING"&&event.outcome==="RELEASED"){
  const end=s.intent==="END"||s.intent==="DETACH"||s.intent==="DETACH_STOP";pause();
  if(end){s.phase="IDLE";s.session=null;s.tree=null;s.muted=false;s.rearm=false;}
 }
 return result();
}

if (typeof module !== "undefined" && module.exports) module.exports = {initialState, step};
