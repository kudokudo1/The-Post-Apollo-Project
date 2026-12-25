// Illustration metadata only, never a transport medium or saved-take receipt.
const samples=Object.freeze([
    {id:"wav",title:"WAV TAKE",art:"wav-apollo-disc.svg",tier:"CAPTURE",note:"Default mic or verified Hi-Fi capture; M records a WAV memo."},
    {id:"opus",title:"VOICE-O-GRAPH / OPUS",art:"voice-o-graph-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Open Discs and deliberately seat the six-inch blank. Needs physical clearance and Opus support."},
    {id:"ogg",title:"OGG / VORBIS CD-R",art:"px7-ogg-example-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Seat the exact blank Ogg disc. Records Vorbis in Ogg at the captured PCM rate when the local encoder is available."},
    {id:"flac",title:"FLAC / LOSSLESS",art:"px7-flac-example-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Seat the exact FLAC blank. Records lossless 16-bit, 48 kHz PCM at the actual capture rate; not SACD/DSD."},
    {id:"mp3",title:"GOLD MP3 CD-R",art:"px7-mp3-example-blank.svg",tier:"CONDITIONAL CAPTURE",note:"Seat the exact MP3 blank. Records 320 kbps MP3; lossy encoding at the captured rate."},
    {id:"atrac",title:"MINIDISC / ATRAC1",art:"atrac1-apollo-minidisc.svg",tier:"CONDITIONAL CAPTURE",note:"Seat a verified blank in the lower port. Needs the ATRAC1 encoder."},
    {id:"aac",title:"DATAPLAY / AAC",art:"aac-apollo-dataplay-cyan.svg",tier:"CAPTURE / PLAYBACK",note:"AAC-LC M4A from an exact seated blank cartridge; 256 kbps target at 48 kHz stereo. Verified local AAC cartridges can play."},
    {id:"blank-dataplay",title:"BLANK DATAPLAY",art:"dataplay-blank.svg",tier:"PHYSICAL STOCK / NO AUDIO",note:"One empty cartridge. Set it out, then slide it into the lower cartridge slot. Real AAC capture requires an available local encoder and permitted input. No playback until recorded."},
    {id:"data",title:"DATA CD-R",art:"data-cdr-blank.svg",tier:"WAV CAPTURE / NO BURN",note:"Seat the exact 120 mm Data CD-R. Records private 48 kHz stereo PCM WAV; virtual backing, not optical burning."},
    {id:"mini-cdr",title:"MINI CD-R",art:"mini-cdr-blank.svg",tier:"WAV CAPTURE / NO BURN",note:"Seat the exact 80 mm Mini CD-R for private PCM WAV, not an ATRAC MiniDisc and not an optical burn."},
    {id:"aiff",title:"AIFF / PCM",art:"px7-aiff-provisional.svg",tier:"PROVISIONAL STOCK / CONDITIONAL CAPTURE",note:"Seat the exact provisional AIFF disc for 16-bit, 48 kHz stereo big-endian PCM. Final artwork pending."},
    {id:"alac",title:"ALAC / LOSSLESS",art:"px7-alac-provisional.svg",tier:"PROVISIONAL STOCK / CONDITIONAL CAPTURE",note:"Seat the exact provisional ALAC disc for bit-exact lossless 16-bit, 48 kHz stereo in M4A. Separate from AAC DataPlay."},
    {id:"wma",title:"WMA2 / ASF",art:"px7-wma2-provisional.svg",tier:"PROVISIONAL STOCK / CONDITIONAL CAPTURE",note:"Seat the exact provisional WMA2 disc for WMAv2 at 192 kbps, 48 kHz stereo in ASF. Other WMA versions are not qualified."},
    {id:"folder",title:"FOLDER CASSETTE",art:"mp3-apollo-cassette-front.svg",tier:"REFERENCE RACK",note:"The lower port and Tapes hold exact folders and saved-take references, not direct recording."}
].map(Object.freeze));
