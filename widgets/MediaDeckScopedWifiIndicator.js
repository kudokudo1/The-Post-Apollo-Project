.pragma library
// Scoped antenna status, not the computer's radio switch. No claim of signal
// strength or connected waves before both owner grant and observed Wi-Fi link.
function state(intent,ready,connected,strength) {
    if(!intent)return "offline";
    if(!ready||!connected)return "pending";
    if(typeof strength!=="number"||!Number.isFinite(strength))return "weak";
    const signal=Math.round(Math.max(0,Math.min(1,strength))*100)/100;
    return signal<.25?"weak":signal<.50?"low":signal<.75?"medium":"strong";
}
