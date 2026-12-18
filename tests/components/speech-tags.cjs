const {convert,plainSpeech}=require("../../services/speech/SpeechTags.js");
let count=0;
function eq(actual,expected,name){
 if(actual!==expected)throw Error(name+": expected "+JSON.stringify(expected)+" got "+JSON.stringify(actual));
 count++;console.log("PASS "+name);
}
eq(plainSpeech("That's great [laugh] really."),"That's great, really.","laugh becomes a comma");
eq(plainSpeech("Well [sigh] okay."),"Well... okay.","sigh becomes an ellipsis");
eq(plainSpeech("[sigh] I don't know."),"I don't know.","leading tag adds no pause");
eq(plainSpeech("Okay. [laugh] Sure."),"Okay. Sure.","tag after punctuation adds no pause");
eq(plainSpeech("Fine [laugh]."),"Fine.","tag before punctuation adds no pause");
eq(plainSpeech("I know [laugh]"),"I know","trailing tag disappears");
eq(plainSpeech("<whisper>it's a secret</whisper> okay"),"it's a secret okay","angle open and close tags");
eq(plainSpeech("So [Laugh] [sigh] yes"),"So... yes","adjacent tags collapse to the longest pause");
eq(plainSpeech("Maybe [clears throat] later"),"Maybe, later","multi-word tag name");
eq(plainSpeech("Odd [mystery] tag"),"Odd tag","unknown tag is dropped, not spoken");
eq(plainSpeech("See [1] and a < b > c"),"See [1] and a < b > c","non-tags are kept");
eq(plainSpeech("Line one [laugh]\n[sigh] line two"),"Line one\nline two","tags at line boundaries");
eq(convert("Ha [laugh] and [sigh] so",{style:"bracket",supported:["laugh"]}),"Ha [laugh] and... so","bracket engine keeps supported tags");
eq(convert("Ha [laugh] there",{style:"angle",supported:["laugh"]}),"Ha <laugh> there","angle engine converts bracket tags");
eq(convert("<whisper>hi</whisper>",{style:"angle",supported:["whisper"]}),"<whisper>hi","closing tag of supported tag is dropped");
let threw=false;try{convert("x",{style:"nope"});}catch(_){threw=true;}
eq(threw,true,"unknown style refused");
console.log(count+" speech tag checks passed");
