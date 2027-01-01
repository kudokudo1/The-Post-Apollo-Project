// Educational metadata, never a decoder, carrier receipt or device admission.
// A file suffix is a clue; only the existing typed receiver verifies codecs.
const formats = Object.freeze([
    {id:"aac", title:"AAC", badge:"AAC", extensions:["aac"], type:"Compressed audio codec (lossy)",
        tier:"PX-7 CONDITIONAL CAPTURE / VERIFIED PLAYBACK", home:"DataPlay cartridge",
        note:"Small files for listening and portable collections. PX-7 verifies local AAC for playback and can record AAC-LC in M4A from an exact seated blank with a permitted input and available encoder (256 kbps target, 48 kHz stereo)."},
    {id:"m4a", title:"M4A CONTAINER", badge:"M4A", extensions:["m4a"], type:"Audio container; codec unknown by name",
        tier:"CODEC CHECK REQUIRED", home:"DataPlay only after verified AAC",
        note:"May contain AAC or ALAC. AAC saves space; ALAC preserves audio losslessly. A file name alone cannot tell which. PX-7 records AAC-LC only onto DataPlay; its separate provisional ALAC stock records ALAC in M4A. A generic M4A filename does not grant either route."},
    {id:"alac", title:"ALAC", badge:"ALAC", extensions:["alac"], type:"Lossless audio codec (often M4A)",
        tier:"PX-7 PROVISIONAL STOCK / CONDITIONAL CAPTURE", home:"Provisional lossless audio disc",
        note:"Apple Lossless preserves digital samples. PX-7 records 16-bit/48 kHz stereo ALAC only onto its exact provisional stock and replays that exact recorded receipt. DataPlay rejects ALAC; arbitrary Credenza/PX-9 ALAC admission is not qualified."},
    {id:"aiff", title:"AIFF / AIF", badge:"AIFF", extensions:["aiff","aif","aifc"], type:"Audio container; commonly uncompressed PCM",
        tier:"PX-7 PROVISIONAL STOCK / CONDITIONAL CAPTURE", home:"Provisional studio audio disc",
        note:"PX-7 records 16-bit/48 kHz stereo big-endian PCM AIFF onto its exact provisional stock and replays that receipt. Other AIFF-C variants and arbitrary Credenza/PX-9 admission are unqualified."},
    {id:"wma", title:"WMA", badge:"WMA", extensions:["wma"], type:"Windows Media Audio codec family",
        tier:"PX-7 PROVISIONAL WMA2 STOCK / CONDITIONAL CAPTURE", home:"Provisional legacy audio disc",
        note:"PX-7 records WMAv2 in ASF at 192 kbps and 48 kHz stereo onto its exact provisional stock and replays that receipt. Other WMA variants and arbitrary Credenza/PX-9 admission remain unqualified."},
    {id:"dsd", title:"DSD / DSF / DFF", badge:"DSD", extensions:["dsf","dff","dsd"], type:"One-bit high-rate audio encoding",
        tier:"NOT WIRED / NO NATIVE DSD CLAIM", home:"Proposed SACD-style audio carrier",
        note:"Used for some high-resolution audio collections. DSF and DFF are file containers. Native DSD output and PCM conversion are different capabilities; neither is qualified here."},
    {id:"midi", title:"MIDI / MID", badge:"MIDI", extensions:["mid","midi","kar"], type:"Musical note, controller and timing events",
        tier:"NOT WIRED / NOT RECORDED SOUND", home:"Proposed score or data cartridge / PX-1 and PX-2",
        note:"Stores performance instructions, not sampled sound. It needs a synthesizer or instrument to render audio. The existing key preview is not MIDI file playback or capture."},
    {id:"playlist", title:"M3U / M3U8", badge:"M3U", extensions:["m3u","m3u8"], type:"Ordered media references",
        tier:"NO LOCAL PLAYLIST IMPORT", home:"Proposed cassette or reference collection",
        note:"Portable listening order referencing files or URLs, rather than containing the tracks. UTF-8 M3U8 may also be a streaming manifest. Import must preserve exact authorized references."},
    {id:"pls", title:"PLS", badge:"PLS", extensions:["pls"], type:"Indexed media reference list",
        tier:"NO LOCAL PLAYLIST IMPORT", home:"Proposed cassette or reference collection",
        note:"Often carries stream or audio file locations and titles. Radio code recognizes playlist URL suffixes, not a local cassette import. It is not recorded audio."},
    {id:"mus", title:"MUS", badge:"MUS", extensions:["mus"], type:"Ambiguous notation or game-music format",
        tier:"INSPECTION CANDIDATE / NOT WIRED", home:"Proposed score or game-data carrier",
        note:"Different products use MUS for different data, including notation and game music events. Identify the actual format before choosing a reader."},
    {id:"xml", title:"XML / MUSICXML", badge:"XML", extensions:["xml","musicxml","mxl"], type:"Structured document; generic XML is not necessarily music",
        tier:"SCORE IMPORT CANDIDATE / NOT WIRED", home:"Proposed score document / sequencer",
        note:"MusicXML represents musical notation and performance information; generic XML can describe anything. Verify the document or archive type before importing. Not recorded sound."},
    {id:"pdf", title:"PDF", badge:"PDF", extensions:["pdf"], type:"Page-oriented document",
        tier:"DOCUMENT / NO SCORE IMPORT", home:"Credenza document; proposed sheet-music reader",
        note:"Can contain printed notation, but PDF itself does not store playable note events. Viewing a document is different from extracting a score."},
    {id:"ape", title:"APE", badge:"APE", extensions:["ape"], type:"Monkey's Audio lossless codec",
        tier:"LIBRARY CANDIDATE / NO TYPED DISC PATH", home:"Proposed lossless audio carrier",
        note:"Compresses audio without changing its samples. Indexed by the Library catalog, but this reference does not qualify playback or recording."},
    {id:"3ga", title:"3GA", badge:"3GA", extensions:["3ga"], type:"Mobile 3GPP audio container",
        tier:"INSPECTION CANDIDATE / NOT WIRED", home:"Proposed mobile recording file carrier",
        note:"Often used for older phone recordings; may contain AMR or AAC. The actual stream must be identified. No typed playback or capture path is qualified."},
    {id:"vqf", title:"VQF", badge:"VQF", extensions:["vqf"], type:"Legacy TwinVQ compressed audio (lossy)",
        tier:"COMPATIBILITY CANDIDATE / NOT WIRED", home:"Proposed legacy audio file carrier",
        note:"Useful mainly for preserving or reading older collections. Decoder and encoder availability are separate; no typed Hi-Fi path is qualified."},
    {id:"asf", title:"ASF", badge:"ASF", extensions:["asf"], type:"Microsoft multimedia container",
        tier:"INSPECTION CANDIDATE / NOT WIRED", home:"Proposed audio/video file carrier",
        note:"Can carry WMA audio, WMV video or other streams. ASF is not inherently WMA; identify the stream and protection status first."},
    {id:"ac3", title:"AC3", badge:"AC3", extensions:["ac3"], type:"Dolby Digital multichannel lossy audio",
        tier:"COMPATIBILITY CANDIDATE / NOT WIRED", home:"Proposed PX-9 / Apollo Mixer multichannel audio",
        note:"Useful for surround and video soundtracks. Decoding to PCM and preserving multichannel routing are separate capabilities. No typed path is qualified."},
    {id:"ra", title:"RA", badge:"RA", extensions:["ra"], type:"Legacy RealAudio audio family",
        tier:"COMPATIBILITY CANDIDATE / NOT WIRED", home:"Proposed legacy audio file carrier",
        note:"Used by older streaming and audio collections. RealAudio is separate from Dolby Digital AC3; actual codec must be identified before playback."}
].map(row=>Object.freeze(Object.assign({},row,{extensions:Object.freeze(row.extensions)}))));

function referenceFor(name) {
    const suffix = String(name || "").toLowerCase().match(/\.([a-z0-9]+)$/)?.[1] || "";
    return formats.find(row=>row.extensions.includes(suffix)) || null;
}
function summary(row) {
    return row ? row.type+"\n"+row.home+"\n"+row.note : "";
}
