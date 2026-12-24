// Illustration metadata only, never a transport medium or saved-take receipt.
const samples=Object.freeze([
    {id:"wav",title:"WAV TAKE",art:"wav-apollo-disc.svg",tier:"CAPTURE",note:"Default mic or verified Hi-Fi capture; M records a WAV memo."},
    {id:"opus",title:"VOICE-O-GRAPH / OPUS",art:"voice-o-graph-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Open Discs and deliberately seat the six-inch blank. Needs physical clearance and Opus support."},
    {id:"ogg",title:"OGG / VORBIS CD-R",art:"px7-ogg-example-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Seat the exact blank Ogg disc. Records Vorbis in Ogg at the captured PCM rate when the local encoder is available."},
    {id:"atrac",title:"MINIDISC / ATRAC1",art:"atrac1-apollo-minidisc.svg",tier:"CONDITIONAL CAPTURE",note:"Seat a verified blank in the lower port. Needs the ATRAC1 encoder."},
    {id:"aac",title:"DATAPLAY / AAC",art:"aac-apollo-dataplay-cyan.svg",tier:"PLAYBACK ONLY",note:"A verified recorded cartridge can play. AAC capture is not available."},
    {id:"blank-dataplay",title:"BLANK DATAPLAY",art:"dataplay-blank.svg",tier:"PHYSICAL STOCK / NO AUDIO",note:"One empty cartridge. Set it out, then slide it into the lower cartridge slot. No playback or recording."},
    {id:"data",title:"DATA CD-R",art:"data-cdr-blank.svg",tier:"BLANK STOCK / NO BURN",note:"See the actual blank in Discs when it is available. PX-7 does not burn to it."},
    {id:"mini-cdr",title:"MINI CD-R",art:"mini-cdr-blank.svg",tier:"BLANK STOCK / NO BURN",note:"See the actual blank in Discs. It is not the ATRAC MiniDisc cartridge."},
    {id:"folder",title:"FOLDER CASSETTE",art:"mp3-apollo-cassette-front.svg",tier:"REFERENCE RACK",note:"The lower port and Tapes hold exact folders and saved-take references, not direct recording."}
].map(Object.freeze));
