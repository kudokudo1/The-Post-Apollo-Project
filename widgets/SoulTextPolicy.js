.pragma library
function validColor(c){return !!c&&Object.keys(c).length===2&&/^#[0-9a-fA-F]{6}$/.test(c.hex)&&Number.isInteger(c.alpha)&&c.alpha>=0&&c.alpha<=255;}
function validText(value){if(typeof value!=="string"||value.length>512||/[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u2028\u2029]/.test(value))return false;for(let i=0;i<value.length;i++){const c=value.charCodeAt(i);if(c>=0xd800&&c<=0xdbff){const next=value.charCodeAt(++i);if(!(next>=0xdc00&&next<=0xdfff))return false;}else if(c>=0xdc00&&c<=0xdfff)return false;}return true;}
function typographyDefaults(){return {version:1,family:"sans-serif",bold:false,italic:false,tracking:0,lineHeight:120,layout:"paragraph"};}
function validFamily(s){return typeof s==="string"&&s.length>=1&&s.length<=96&&!/["\\;\u0000-\u001f\u007f-\u009f]/.test(s);}
function trackable(text){return typeof text==="string"&&/^[\x20-\x7e\u00a0-\u00ff\n]*$/.test(text);}
function validTypography(t,text,tool){return !!t&&Object.keys(t).sort().join(",")==="bold,family,italic,layout,lineHeight,tracking,version"&&t.version===1&&validFamily(t.family)&&typeof t.bold==="boolean"&&typeof t.italic==="boolean"&&Number.isInteger(t.tracking)&&t.tracking>=-20&&t.tracking<=100&&(t.tracking===0||trackable(text))&&Number.isInteger(t.lineHeight)&&t.lineHeight>=70&&t.lineHeight<=300&&["paragraph","point"].includes(t.layout)&&(tool!=="bubble"||t.layout==="paragraph");}
function canvasFont(size,t){
    if(!t)return size+"px sans-serif";
    const name=["sans-serif","serif","monospace"].includes(t.family)?t.family:'"'+t.family+'"';
    return (t.italic?"italic ":"")+(t.bold?"bold ":"")+size+"px "+name;
}
function measuredWidth(ctx,text,tracking=0){return Math.max(0,ctx.measureText(text).width+Math.max(0,Array.from(text).length-1)*tracking);}
function paintLine(ctx,row,x,y,align,tracking){
    if(!tracking){ctx.textAlign=align;ctx.fillText(row,x,y);return;}
    const chars=Array.from(row),w=measuredWidth(ctx,row,tracking);
    const start=align==="center"?x-w/2:align==="right"?x-w:x;
    ctx.textAlign="left";let prefix="";
    for(let i=0;i<chars.length;i++){const c=chars[i],advance=ctx.measureText(prefix+c).width-ctx.measureText(c).width;ctx.fillText(c,start+advance+i*tracking,y);prefix+=c;}
}
function validRecipe(v){
    return !!v&&["text","bubble"].includes(v.tool)&&validText(v.text)&&v.text.trim().length>0&&
      Number.isInteger(v.size)&&v.size>=8&&v.size<=(v.typography?1000:200)&&Number.isInteger(v.width)&&v.width>=24&&v.width<=(v.typography?8192:2048)&&Number.isInteger(v.height)&&v.height>=24&&v.height<=(v.typography?8192:2048)&&["left","center","right"].includes(v.align)&&validColor(v.ink)&&
      (v.tool==="bubble"?validColor(v.fill)&&(v.ink.alpha>0||v.fill.alpha>0):v.fill===null&&v.ink.alpha>0)&&Number.isInteger(v.opacity)&&v.opacity>=1&&v.opacity<=100&&(!("typography" in v)||validTypography(v.typography,v.text,v.tool)&&v.typography.tracking>=-Math.floor(v.size/3));
}
function hit(mark,x,y){return mark?.kind==="text"&&x>=mark.x&&y>=mark.y&&x<=mark.x+mark.width&&y<=mark.y+mark.height;}
function wrap(ctx,text,maxWidth,maxLines,tracking=0){
    const rows=[];
    for(const paragraph of text.split("\n")){
        let line="";
        for(const word of paragraph.split(/( +)/).filter(v=>v.length)){
            if(measuredWidth(ctx,line+word,tracking)<=maxWidth){line+=word;continue;}
            if(line){rows.push(line.replace(/ +$/,''));line="";if(rows.length>=maxLines)return rows;}
            for(const c of Array.from(word.replace(/^ +/,''))){
                if(line&&measuredWidth(ctx,line+c,tracking)>maxWidth){rows.push(line);line="";if(rows.length>=maxLines)return rows;}
                line+=c;
            }
        }
        rows.push(line.replace(/ +$/,''));if(rows.length>=maxLines)return rows;
    }
    return rows;
}
