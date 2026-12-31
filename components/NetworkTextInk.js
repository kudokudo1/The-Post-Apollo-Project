.pragma library

// UI notation only. Values explicitly supplied by the caller (SSID/profile
// identities, URLs/paths) keep their original face color and exact bytes.
// The native measure may generate one terminal ellipsis; that is UI ink even
// when it shortened a literal value.
function escape(value) {
    return String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
}
function protectedRanges(raw,literals,literalText) {
    if(literalText)return [{start:0,end:raw.length}];
    var ranges=[];
    for(var value of (literals||[])) {
        var s=String(value??"");if(!s)continue;
        var at=0;
        while((at=raw.indexOf(s,at))>=0){ranges.push({start:at,end:at+s.length});at+=s.length;}
    }
    var paths=/(?:[A-Za-z][A-Za-z0-9+.-]*:\/\/[^\s]+|(?:^|\s)\/(?![\/\s])[^\s]+)/g,m;
    while((m=paths.exec(raw))!==null){var start=m.index;if(/^\s/.test(m[0]))start++;ranges.push({start:start,end:m.index+m[0].length});}
    return ranges;
}
function runs(raw,display,literals,literalText,telemetry,base,percentage,white,cyan,mask,hyphenNotation=false,speedNotation=false,notationHalo=null) {
    var protectedList=protectedRanges(raw,literals,literalText),generated=display!==raw&&display.endsWith("…");
    var mark=mask?(notationHalo||cyan):white;
    var bg=mask?halo(base,white,cyan):base,percent=mask?halo(percentage,white,cyan):percentage;
    function protectedAt(i){return protectedList.some(r=>i>=r.start&&i<r.end);}
    var out=[],start=0;
    function add(value,ink){if(!value)return;if(out.length&&out[out.length-1].ink===ink)out[out.length-1].value+=value;else out.push({value:value,ink:ink});}
    // Last marker is measured generated elision rather than a user character.
    for(var i=0;i<display.length;){
        if(generated&&i===display.length-1){add("…",mark);i++;continue;}
        if(protectedAt(i)){add(display[i],bg);i++;continue;}
        var speed=speedNotation?/^(?:\d+|--)(?= Mb\/s(?:$|[^A-Za-z]))/.exec(raw.slice(i)):null;
        if(speed){var span=speed[0]+" Mb/s",count=0;while(count<span.length&&i+count<display.length&&display[i+count]===span[count]){add(span[count],count<speed[0].length?(mask?cyan:white):span[count]==="/"?mark:cyan);count++;}if(count){i+=count;continue;}}
        var number=telemetry?/^\d+(?:\.\d+)?(?=%)/.exec(display.slice(i)):null;
        if(number){for(var j=0;j<number[0].length;j++)add(number[0][j],number[0][j]==="."?mark:percent);i+=number[0].length;continue;}
        var ch=display[i];
        add(ch,(/[\/\.·•…%]/.test(ch)||(hyphenNotation&&ch==="-"))?mark:bg);i++;
    }
    return {mixed:out.some(r=>r.ink!==bg),markup:out.map(r=>'<font color="'+r.ink+'">'+escape(r.value)+'</font>').join("")};
}
function halo(ink,white,cyan){return String(ink).toLowerCase()===String(white).toLowerCase()||String(ink).toLowerCase()==="#ffffff"?cyan:ink;}
