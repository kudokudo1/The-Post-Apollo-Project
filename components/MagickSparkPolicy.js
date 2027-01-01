.pragma library
// Exact approved C′ star masks and current Kudo Soul colors. The 12 source
// fragments have the original group transform, shape geometry and paint
// order. We change only the fill token, never reconstruct or move stars.
// Original modified Noto artwork attribution: assets/icons/magick/LICENSE-NOTO-EMOJI.txt.
const PALETTE=Object.freeze({"yellow": "#F2BE4E", "orange": "#ED981A", "magenta": "#C74EC7", "rose": "#C94375", "cream": "#FFF4DC"});
const ROLES=Object.freeze(["yellow", "orange", "magenta", "rose", "cream"]);
const DEFAULT=Object.freeze(["yellow", "orange", "rose", "rose", "magenta", "cream", "rose", "orange", "yellow", "orange", "cream", "orange"]);
const CENTERS=Object.freeze([[63.847162, 37.783801, 29.430591], [92.169996, 19.985576, 16.05305], [90.411398, 57.633855, 13.645092], [33.453199, 63.008455, 13.645092], [48.682509, 79.815179, 18.728558], [21.217083, 86.324643, 16.721927], [47.34332, 55.429067, 8.989708], [48.037609, 96.968543, 7.191766], [87.094251, 84.296256, 8.347586], [16.696724, 66.605475, 4.147038], [77.706389, 24.088182, 6.688771], [72.475293, 67.474337, 6.688771]]);
const FRAGMENTS=Object.freeze([
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(67 21) scale(2.2)\" d=\"M0 -5 Q1.0 -1.0 5 0 Q1.0 1.0 0 5 Q-1.0 1.0 -5 0 Q-1.0 -1.0 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(91.67 8.89) scale(1.2)\" d=\"M0 -5 Q1.3 -1.3 5 0 Q1.3 1.3 0 5 Q-1.3 1.3 -5 0 Q-1.3 -1.3 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(87 39.5) scale(1.02)\" d=\"M0 -5 Q1.5 -1.5 5 0 Q1.5 1.5 0 5 Q-1.5 1.5 -5 0 Q-1.5 -1.5 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(40 39) scale(1.02)\" d=\"M0 -5 Q1.5 -1.5 5 0 Q1.5 1.5 0 5 Q-1.5 1.5 -5 0 Q-1.5 -1.5 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(51 54.04) scale(1.4)\" d=\"M0 -5 Q1.3 -1.3 5 0 Q1.3 1.3 0 5 Q-1.3 1.3 -5 0 Q-1.3 -1.3 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(28 57) scale(1.25)\" d=\"M0 -5 Q1.3 -1.3 5 0 Q1.3 1.3 0 5 Q-1.3 1.3 -5 0 Q-1.3 -1.3 0 -5Z\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><g transform=\"translate(52 34) scale(.14)\" fill=\"INK\"><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"17.75\" transform=\"rotate(0)\" /><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"17.75\" transform=\"rotate(90)\" /><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"17.75\" transform=\"rotate(180)\" /><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"17.75\" transform=\"rotate(270)\" /></g></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><g transform=\"translate(49 68) scale(.112)\" fill=\"INK\"><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"48\" /><rect x=\"-24\" y=\"-6.5\" width=\"48\" height=\"13\" /></g></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><g transform=\"translate(82 61) scale(.13)\" fill=\"INK\"><rect x=\"-6.5\" y=\"-24\" width=\"13\" height=\"48\" /><rect x=\"-24\" y=\"-6.5\" width=\"48\" height=\"13\" /></g></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><circle cx=\"26\" cy=\"40.5\" r=\"1.55\" fill=\"INK\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(79.5 11)\" d=\"M-1.35 -2.5 H1.35 V-1.35 H2.5 V1.35 H1.35 V2.5 H-1.35 V1.35 H-2.5 V-1.35 H-1.35 Z M-1.25 -1.25 H1.25 V1.25 H-1.25 Z\" fill=\"INK\" fill-rule=\"evenodd\" /></g>",
  "<g xmlns=\"http://www.w3.org/2000/svg\" transform=\"translate(7.705 120.79) rotate(-6) scale(1.2171909328) translate(-14 -84)\"><path transform=\"translate(71.5 46)\" d=\"M-1.35 -2.5 H1.35 V-1.35 H2.5 V1.35 H1.35 V2.5 H-1.35 V1.35 H-2.5 V-1.35 H-1.35 Z M-1.25 -1.25 H1.25 V1.25 H-1.25 Z\" fill=\"INK\" fill-rule=\"evenodd\" /></g>"
]);

// One local, cacheable vector texture per star and pigment. No shader,
// full-frame image swap, remote URL or mutable geometry.
function source(index,role) {
    if(!Number.isInteger(index)||index<0||index>=FRAGMENTS.length||!ROLES.includes(role))return "";
    return "data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128">'+FRAGMENTS[index].replace("INK",PALETTE[role])+'</svg>');
}
function halo(role) {
    if(!ROLES.includes(role))return "";
    // Actual SC10J cursor soulLight radial opacity profile, recolored only
    // for this star's assigned hue. Cream centre, warm chromatic outer ink.
    const ink=PALETTE[role];
    return "data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><defs><radialGradient id="h"><stop offset="0" stop-color="#FFF4DC" stop-opacity=".19"/><stop offset=".3" stop-color="'+ink+'" stop-opacity=".17"/><stop offset=".65" stop-color="'+ink+'" stop-opacity=".065"/><stop offset="1" stop-color="'+ink+'" stop-opacity="0"/></radialGradient></defs><circle cx="32" cy="32" r="32" fill="url(#h)"/></svg>');
}

// Opt-in tiny Soul control. Four readable enlarged signal stars replace
// the twelve-grain constellation only in the two tiny physical buttons.
// The single shared clock's 12 phases map onto these four spots; pigment
// selection, opacity and halo still come from that clock.
const COMPACT_SLOTS=Object.freeze([[15.2,7.7,8.1,"yellow"],[28.6,3.5,5.7,"orange"],[25.2,17.0,6.4,"rose"],[11.6,22.6,5.6,"magenta"]]);
function compactSpark(role) {
    if(!ROLES.includes(role))return "";
    return "data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-5 -5 10 10" width="32" height="32"><path d="M0 -5 Q1.55 -1.55 5 0 Q1.55 1.55 0 5 Q-1.55 1.55 -5 0 Q-1.55 -1.55 0 -5Z" fill="'+PALETTE[role]+'"/></svg>');
}
