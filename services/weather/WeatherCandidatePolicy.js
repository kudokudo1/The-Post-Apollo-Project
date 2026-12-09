.pragma library

// Explicit, limited widget preview allowlist. Registry remains candidate-only.
// Never replace warnings, unknown conditions, twilight or night compositions
// with an inferred daytime symbol. No guessed UV, cloud or precipitation levels.
function select(state, reading, cycle, mode) {
    if (!state || !reading || !cycle || cycle.solar !== "day" || mode !== "weather")
        return "";
    const label = String(state.label || "");
    const code = Number(reading.weatherCode);
    const desc = String(reading.condition || "").toLowerCase();
    if (label.indexOf("HIGH WIND //") === 0)
        return "wind";
    if (label === "CLOUDS / FOG") {
        if (code === 122 || desc === "overcast") return "cloud-3";
        if (code === 119 || desc === "cloudy") return "cloud-2";
        return "";
    }
    if (label === "RAIN") {
        if (/freez|ice|sleet|snow/.test(desc)) return "";
        if ([263,266,293,296,353].indexOf(code) >= 0) return "rain-light";
        if ([299,302].indexOf(code) >= 0) return "rain-moderate";
        if ([305,308,359].indexOf(code) >= 0) return "rain-heavy";
    }
    if (label === "SNOW / SLEET" && !/sleet|freez|ice|blizzard/.test(desc)) {
        if ([323,326,368].indexOf(code) >= 0) return "snow-light";
        if ([329,332].indexOf(code) >= 0) return "snow-moderate";
        if ([335,338,371].indexOf(code) >= 0) return "snow-heavy";
    }
    return "";
}
