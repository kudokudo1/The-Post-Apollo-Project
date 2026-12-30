.pragma library
.import "SoulHalftonePolicy.js" as Tone
// Alpha is the only stored pigment channel. RGB tuple fields are canonical zero.
function active(type){return type==="coverage8"||type==="coverage1"||type==="halftone";}
function byte(hex){if(!/^#[0-9a-fA-F]{6}$/.test(hex))return -1;return Math.round(.2126*parseInt(hex.slice(1,3),16)+.7152*parseInt(hex.slice(3,5),16)+.0722*parseInt(hex.slice(5,7),16));}
function validTint(t){return typeof t==="string"&&/^#[0-9a-fA-F]{6}$/.test(t);}
function validLayer(layer){if(!active(layer?.storageType))return !("coverageTint" in layer)&&!("halftoneRecipe" in layer);if(layer.storageType==="halftone"?!Tone.normalize(layer.halftoneRecipe):"halftoneRecipe" in layer)return false;return validTint(layer.coverageTint)&&Array.isArray(layer.content)&&layer.content.every(m=>["raster-patch","raster-cut","raster-keep"].includes(m.kind)&&(m.kind!=="raster-patch"||m.runs.every(r=>r[3]===0&&r[4]===0&&r[5]===0&&(layer.storageType!=="coverage1"||r[6]===255))));}
function normalizePixels(rgba,type){if(!active(type))return rgba;const out=new Uint8ClampedArray(rgba.length);for(let i=3;i<rgba.length;i+=4)out[i]=type==="coverage1"?(rgba[i]>=128?255:0):rgba[i];return out;}
// Black deposits coverage, white removes it, gray deposits the inverse of luminance.
// Explicit transparent ink and Eraser always remove coverage according to opacity.
function transient(mark,tint){if(!mark||!validTint(tint))return mark;
 if(mark.kind==="stroke"){const n=byte(mark.color);if(n<0)return mark;const erase=mark.erase||mark.tool==="eraser"||n===255;return Object.assign({},mark,{color:tint,erase:erase,opacity:mark.opacity*(erase?1:(255-n)/255)});}
 if(mark.kind==="region-fill"&&mark.paint.kind==="solid"){const n=byte(mark.paint.color);if(n<0)return mark;return Object.assign({},mark,{paint:{kind:n===255?"erase":"solid",color:tint,opacity:mark.paint.opacity*(n===255?1:(255-n)/255)}});}
 return mark;
}
