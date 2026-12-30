.pragma library
function validColor(c){return !!c&&Object.keys(c).length===2&&/^#[0-9a-fA-F]{6}$/.test(c.hex)&&Number.isInteger(c.alpha)&&c.alpha>=0&&c.alpha<=255;}
function validText(value){if(typeof value!=="string"||value.length>512||/[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u2028\u2029]/.test(value))return false;for(let i=0;i<value.length;i++){const c=value.charCodeAt(i);if(c>=0xd800&&c<=0xdbff){const next=value.charCodeAt(++i);if(!(next>=0xdc00&&next<=0xdfff))return false;}else if(c>=0xdc00&&c<=0xdfff)return false;}return true;}
function validRecipe(v){
    return !!v&&["text","bubble"].includes(v.tool)&&validText(v.text)&&v.text.trim().length>0&&
      Number.isInteger(v.size)&&v.size>=8&&v.size<=200&&Number.isInteger(v.width)&&v.width>=24&&v.width<=2048&&Number.isInteger(v.height)&&v.height>=24&&v.height<=2048&&["left","center","right"].includes(v.align)&&validColor(v.ink)&&
      (v.tool==="bubble"?validColor(v.fill)&&(v.ink.alpha>0||v.fill.alpha>0):v.fill===null&&v.ink.alpha>0)&&Number.isInteger(v.opacity)&&v.opacity>=1&&v.opacity<=100;
}
function hit(mark,x,y){return mark?.kind==="text"&&x>=mark.x&&y>=mark.y&&x<=mark.x+mark.width&&y<=mark.y+mark.height;}
function wrap(ctx,text,maxWidth,maxLines){
    const rows=[];
    for(const paragraph of text.split("\n")){
        let line="";
        for(const word of paragraph.split(/( +)/).filter(v=>v.length)){
            if(ctx.measureText(line+word).width<=maxWidth){line+=word;continue;}
            if(line){rows.push(line.replace(/ +$/,''));line="";if(rows.length>=maxLines)return rows;}
            for(const c of Array.from(word.replace(/^ +/,''))){
                if(line&&ctx.measureText(line+c).width>maxWidth){rows.push(line);line="";if(rows.length>=maxLines)return rows;}
                line+=c;
            }
        }
        rows.push(line.replace(/ +$/,''));if(rows.length>=maxLines)return rows;
    }
    return rows;
}
