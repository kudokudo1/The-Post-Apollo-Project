.pragma library
.import "NotificationAttachmentPreview.js" as Preview

// Explicit provider metadata only. The generic browser image, title/body and
// origin are never proof of a video URL, creator identity or artwork role.
function youtubeHost(value){return ["youtube.com","www.youtube.com","m.youtube.com","youtu.be"].includes(String(value||"").toLowerCase());}
function videoUrl(value){
    if(typeof value!=="string"||value.length>180)return "";
    const a=/^https:\/\/(?:www\.|m\.)?youtube\.com\/watch\?v=([A-Za-z0-9_-]{11})$/.exec(value);
    const b=/^https:\/\/youtu\.be\/([A-Za-z0-9_-]{11})$/.exec(value);
    const s=/^https:\/\/(?:www\.|m\.)?youtube\.com\/shorts\/([A-Za-z0-9_-]{11})$/.exec(value);
    return a||b?"https://www.youtube.com/watch?v="+(a||b)[1]:s?"https://www.youtube.com/shorts/"+s[1]:"";
}
function plain(value,max){return typeof value==="string"&&value.length<=max&&!/[\u0000-\u001f\u007f]/.test(value)?value.trim():"";}
function parse(value,host){
    if(!youtubeHost(host)||typeof value!=="string"||!value.length||value.length>68000)return null;
    let p;try{p=JSON.parse(value);}catch(_){return null;}
    if(!p||Array.isArray(p)||typeof p!=="object"||p.version!==1||Object.keys(p).some(k=>!["version","videoUrl","channelId","creator","videoTitle","eventType","creatorAvatarPng","videoThumbnailPng"].includes(k)))return null;
    const url=videoUrl(p.videoUrl);if(p.videoUrl!==undefined&&!url)return null;
    const channel=typeof p.channelId==="string"&&/^UC[A-Za-z0-9_-]{22}$/.test(p.channelId)?p.channelId:"";
    if(p.channelId!==undefined&&!channel)return null;
    const creator=channel?plain(p.creator,120):"",title=plain(p.videoTitle,240);
    const event=["upload","live","went-live"].includes(p.eventType)?p.eventType:"";
    const avatar=channel&&creator?Preview.png(p.creatorAvatarPng):"",thumb=url?Preview.png(p.videoThumbnailPng):"";
    if(p.creatorAvatarPng!==undefined&&!avatar||p.videoThumbnailPng!==undefined&&!thumb)return null;
    if(!url&&!creator)return null;
    const n={version:1};if(url)n.videoUrl=url;if(channel)n.channelId=channel;if(creator)n.creator=creator;if(title)n.videoTitle=title;if(event)n.eventType=event;if(avatar)n.creatorAvatarPng=avatar;if(thumb)n.videoThumbnailPng=thumb;
    return n;
}
function normalize(value,host){const p=parse(value,host);return p?JSON.stringify(p):"";}
function metadataOnly(value,host){const p=parse(value,host);if(!p)return "";delete p.creatorAvatarPng;delete p.videoThumbnailPng;return JSON.stringify(p);}
function titleFor(value,host,nativeTitle){const p=parse(value,host);if(!p?.creator)return String(nativeTitle||"");const suffix=p.videoTitle||({upload:"Uploaded",live:"Is Live","went-live":"Went Live"})[p.eventType]||"";return suffix?p.creator+" // "+suffix:String(nativeTitle||"");}
