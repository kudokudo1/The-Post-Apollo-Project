.pragma library
// Protect Alpha is a recolor, never a new coverage operation. Source-atop
// supplies RGB; the exact previous raster alpha byte is authoritative.
function permitted(layer){return !!layer&&!["vector","coverage8","coverage1","halftone"].includes(layer.storageType)&&(layer.storageType==="raster"||(layer.content?.length>0&&layer.content.every(m=>["raster-patch","raster-cut","raster-keep"].includes(m.kind))));}
function validLayer(layer){return !("protectAlpha" in layer)||(typeof layer.protectAlpha==="boolean"&&(!layer.protectAlpha||permitted(layer)));}
function paintOp(mark,op){return mark?.protectAlpha===true&&op==="source-over"?"source-atop":op;}
function exactAlpha(before,after){
 if(!before||!after||before.length!==after.length||before.length%4!==0)return null;
 const out=new Uint8ClampedArray(before.length);
 for(let i=0;i<before.length;i+=4){let a=before[i+3];if(!a)continue;const src=after[i+3]?after:before;out[i]=src[i];out[i+1]=src[i+1];out[i+2]=src[i+2];out[i+3]=a;}
 return out;
}
