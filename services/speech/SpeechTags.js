// Engine-agnostic emotion-tag translator. Deterministic text rewriting only:
// no model, no I/O. Cherry may write [laugh], [sigh], <whisper>...; an engine
// either receives them in its own syntax or, if it has no tag support, as
// punctuation pauses. A tag is never handed to an engine as words to read.

// Tag: a letter-led name of at most 24 characters in [..] or <..>/</..>.
// "[1]" or "a < b" are not tags.
const TAG=/\[([A-Za-z][A-Za-z _-]{0,23})\]|<\/?([A-Za-z][A-Za-z _-]{0,23})\/?>/g;
const MARK="\uE000";

// Pause rendering for engines without tags. Unlisted tags are dropped silently.
const PAUSES={
 laugh:",",laughs:",",laughing:",",chuckle:",",chuckles:",",giggle:",",giggles:",",
 smile:",",cough:",",clears_throat:",",gasp:",",gasps:",",
 sigh:"...",sighs:"...",pause:"...",hesitate:"...",hmm:"...",breath:"...",breathes:"...",
 inhale:"...",exhale:"...",groan:"...",sniff:"...",yawn:"..."
};

// Engine tag syntaxes. Later engines declare which tag names they support.
const STYLES={
 plain:null,
 bracket:name=>"["+name+"]",   // e.g. Chatterbox
 angle:name=>"<"+name+">"      // e.g. Orpheus
};

function tagName(raw){return raw.trim().toLowerCase().replace(/[ -]+/g,"_");}

const ONE_MARK=MARK+"([^"+MARK+"]*)"+MARK;
const PUNCT=/[.,!?;:\u2026)]/;

function normalize(text){
 // A run of adjacent tags is one pause: the longest one wins.
 const merged=text.replace(new RegExp("(?:"+ONE_MARK+"[ \\t]*){2,}","g"),run=>{
  const pauses=run.split(MARK).filter((_,i)=>i%2===1);
  return MARK+(pauses.indexOf("...")>=0?"...":pauses.indexOf(",")>=0?",":"")+MARK;
 });
 const out=merged.replace(new RegExp("[ \\t]*"+ONE_MARK+"[ \\t]*","g"),(m,pause,offset,whole)=>{
  const before=whole.slice(0,offset), after=whole.slice(offset+m.length);
  const prev=before.slice(-1), next=after.charAt(0);
  // At a line/text boundary or beside punctuation, a pause adds nothing.
  if(!prev||prev==="\n"||!next||next==="\n"||PUNCT.test(next))return "";
  if(PUNCT.test(prev)||!pause)return " ";
  return pause+" ";
 });
 return out.replace(/[ \t]{2,}/g," ").replace(/[ \t]+\n/g,"\n").replace(/\n[ \t]+/g,"\n").trim();
}

// convert(text, {style, supported}) -> text for one engine.
// style "plain" (default): every tag becomes a pause or disappears.
// style "bracket"/"angle": tags in `supported` are rewritten into that
// syntax; the rest fall back to plain pauses.
function convert(text,options){
 const opts=options||{};
 const render=STYLES[opts.style||"plain"];
 if(render===undefined)throw Error("unknown tag style");
 const supported=Array.isArray(opts.supported)?opts.supported.map(tagName):[];
 const marked=String(text).replace(TAG,(m,a,b)=>{
  const name=tagName(a||b);
  if(render&&supported.indexOf(name)>=0&&m.charAt(1)!=="/")return render(name);
  if(render&&supported.indexOf(name)>=0)return "";
  return MARK+(PAUSES[name]||"")+MARK;
 });
 return normalize(marked);
}

function plainSpeech(text){return convert(text,{style:"plain"});}

if (typeof module !== "undefined" && module.exports) module.exports = {convert, plainSpeech};
