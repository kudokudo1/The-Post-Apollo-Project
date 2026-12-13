.pragma library

// Presentation-only selector. Preserve classifier warning precedence and
// unknown measurements; no new requests or astronomy calculations.
function measured(value, max) {
    if (value === undefined || value === null || String(value).trim() === "") return -1;
    const n = Number(value);
    return isFinite(n) && n >= 0 && n <= max ? n : -1;
}
function moon(phase) {
    return ["new","waxing-crescent","first-quarter","waxing-gibbous","full",
            "waning-gibbous","last-quarter","waning-crescent"].indexOf(phase) >= 0
        ? "moon-" + phase : "";
}
// Stars-only clear night for an unknown lunar phase. Resolves to
// night/stars.svg; never implies a moon.
var CLEAR_NIGHT_STARS = "night-stars";
function uvBand(uv) {
    return uv < 3 ? "low" : uv < 6 ? "moderate" : uv < 8 ? "high" : uv < 11 ? "very-high" : "extreme";
}
// Missing cloud cover uses the middle composition, day and night.
function coverN(reading) {
    const cover = measured(reading.cloudCover, 100);
    return cover < 0 ? "2" : cover < 35 ? "1" : cover < 70 ? "2" : "3";
}
// Day art for the two solar labels. Unmeasured UV draws the low band as a
// neutral stand-in. Artwork only: readouts keep reporting UV as unmeasured.
function solarArt(label, reading) {
    const uv = measured(reading.uvIndex, 20);
    const band = uv >= 0 ? uvBand(uv) : "low";
    if (label === "SUNNY / CLEAR")
        return "sun-uv-" + band;
    if (label === "PARTLY SUNNY") {
        const n = coverN(reading);
        return band === "moderate" ? "partly-sunny-" + n + "-uv-moderate-preview"
            : "live/partly-sunny-" + n + "-uv-" + band;
    }
    return "";
}
function select(state, reading, cycle, mode) {
    // Explicit astronomy-only slot, independent of weather readiness or time of day.
    if (mode === "moon") return cycle ? moon(cycle.moonPhase) : "";
    if (!state || !reading || !cycle) return "";
    const label = String(state.label || "");
    if (mode === "night-weather" && cycle.solar === "night" && label === "SUNNY / CLEAR")
        return moon(cycle.moonPhase) || CLEAR_NIGHT_STARS;
    // A missing lunar phase must not hide a measured non-solar condition.
    if (mode === "night-weather" && cycle.solar === "night" && !moon(cycle.moonPhase)) {
        if (label === "PARTLY SUNNY") return "cloud-" + coverN(reading);
        mode = "weather";
    }
    // Dawn and dusk use the day art (presentation only).
    const daylight = ["day","dawn","dusk"].indexOf(cycle.solar) >= 0;
    if (mode !== "weather" && !daylight) return "";
    if ((mode === "sun" && label === "SUNNY / CLEAR")
            || (mode === "sun-cloud" && label === "PARTLY SUNNY"))
        return solarArt(label, reading);
    if (mode !== "weather") return "";
    // An unknown sun time must not hide a measured sunny condition. Sun art
    // never reaches night; nightForeground() excludes these labels.
    if ((label === "SUNNY / CLEAR" || label === "PARTLY SUNNY") && cycle.solar !== "night")
        return solarArt(label, reading);
    const code = Number(reading.weatherCode);
    const desc = String(reading.condition || "").trim().toLowerCase();
    if (label.indexOf("HIGH WIND //") === 0)
        return "wind";
    if (label === "AIRBORNE PARTICULATES") {
        if (desc === "dense smoke" || desc === "heavy smoke") return "smoke-dense";
        if (desc === "smoke") return "smoke";
        if (desc === "dust" || desc === "blowing dust") return "dust";
        if (desc === "sand" || desc === "blowing sand") return "sand";
        if (desc === "soot") return "soot";
        if (desc === "volcanic ash") return "volcanic-ash";
        return "";
    }
    if (label === "CLOUDS / FOG") {
        // The fallback provider reuses primary-provider condition codes.
        // Explicit condition text resolves known normalization collisions.
        if (desc === "dense fog") return "fog-dense";
        if (desc === "fog" || desc === "freezing fog") return "fog";
        if (desc === "mist") return "mist";
        if (desc === "light haze") return "haze-light";
        if (desc === "moderate haze") return "haze-moderate";
        if (desc === "dense haze" || desc === "heavy haze") return "haze-dense";
        // Unqualified haze takes the middle intensity.
        if (desc === "haze") return "haze-moderate";
        if (code === 143) return "mist";
        if (code === 248 || code === 260) return "fog";
        if (code === 122 || code === 119 || desc === "overcast" || desc === "cloudy") {
            const cover = measured(reading.cloudCover, 100);
            if (cover >= 0) return cover < 35 ? "cloud-1" : cover < 70 ? "cloud-2" : "cloud-3";
            return code === 122 || desc === "overcast" ? "cloud-3" : "cloud-2";
        }
        return "";
    }
    if (label === "HAIL / ICE PELLETS") return "hail";
    if (label === "RAIN") {
        if ([185,281,284,311,314].indexOf(code) >= 0) return "freezing-rain";
        if (/freez|ice|sleet|snow/.test(desc)) return "";
        // Patchy rain nearby has no measured intensity; use the sparse rain
        // composition as a presentation convention, not a rain-rate claim.
        if ([176,263,266,293,296,353].indexOf(code) >= 0) return "rain-light";
        if ([299,302].indexOf(code) >= 0) return "rain-moderate";
        if ([305,308,359].indexOf(code) >= 0) return "rain-heavy";
        if (code === 356) return "rain-moderate";
    }
    if (label === "SNOW / SLEET" && desc === "heavy snow") return "snow-heavy";
    if (label === "SNOW / SLEET" && desc === "blizzard") return "blizzard";
    if (label === "SNOW / SLEET" && code === 230 && !desc) return "blizzard";
    if (label === "SNOW / SLEET" && [182,317,320,362,365].indexOf(code) >= 0) return "sleet";
    if (label === "SNOW / SLEET" && !/sleet|freez|ice|blizzard/.test(desc)) {
        if ([323,326,368].indexOf(code) >= 0) return "snow-light";
        if ([329,332].indexOf(code) >= 0) return "snow-moderate";
        if ([335,338,371].indexOf(code) >= 0) return "snow-heavy";
    }
    return "";
}

 // Night foreground uses the same measured condition selection as daytime,
 // but never invents a solar UV reading or an unknown lunar phase.
function nightForeground(state, reading, cycle, mode) {
    if (!state || !reading || !cycle || cycle.solar !== "night" ||
            (mode !== "night-weather" && mode !== "weather") ||
            !moon(cycle.moonPhase)) return "";
    if (state.label === "PARTLY SUNNY") return "cloud-" + coverN(reading);
    // A clear night is the moon alone; never compose sun art at night.
    if (state.label === "SUNNY / CLEAR") return "";
    const foreground = select(state, reading, {solar:"day"}, "weather");
    return foreground; // All ordinary non-solar candidates have night derivatives.
}
