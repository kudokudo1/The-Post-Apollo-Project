.pragma library

// Presentation-only; exact clock strings remain source/copy values.
// A genuine AM/PM time gets white numeric ink and a mode-specific halo.
// Never reinterpret relative, unknown or arbitrary text as a timestamp.
function periodMarkup(value,use24Hour,white,cyan,orange,mask) {
    var tone=use24Hour?orange:cyan;
    var match=/^(\d{1,2}(?::\d{2})?(?::\d{2})?)(\s+)(AM|PM)$/.exec(String(value));
    if (!match) return null;
    return "<font color='"+(mask?tone:white)+"'>"+match[1]+"</font>"+match[2]+"<font color='"+tone+"'>"+match[3]+"</font>";
}

function pad2(value){return value<10?"0"+value:String(value);}
function eventLabel(createdAt,updatedAt,use24Hour,includeYear=true){
    var first=Number(createdAt||0),last=Number(updatedAt||0),instant=Math.max(first,last);
    if(!Number.isFinite(instant)||instant<=0)return "TIME UNKNOWN";
    var d=new Date(instant);if(!Number.isFinite(d.getTime()))return "TIME UNKNOWN";
    var hour=d.getHours(),date=pad2(d.getMonth()+1)+"/"+pad2(d.getDate());
    if(includeYear)date+="/"+pad2(d.getFullYear()%100);
    return date+(includeYear?"  ":" ")+(use24Hour?pad2(hour):String(hour%12||12))+":"+pad2(d.getMinutes())+" "+(hour<12?"AM":"PM");
}
function escape(value){return String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");}
function timestampMarkup(value,use24Hour,white,cyan,orange,mask){
    // Only callers supplying actual formatted timestamp labels use this.
    // Preserve the date, annotation, timezone and unknown text verbatim.
    var source=String(value),expression=/\b\d{1,2}:\d{2}(?::\d{2})?\s+(?:AM|PM)\b/g;
    var result="",at=0,m;
    while((m=expression.exec(source))!==null){
        result+=escape(source.slice(at,m.index))+periodMarkup(m[0],use24Hour,white,cyan,orange,mask);at=expression.lastIndex;
    }
    return result+escape(source.slice(at));
}
