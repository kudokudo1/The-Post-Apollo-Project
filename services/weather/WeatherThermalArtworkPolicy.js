.pragma library

// Presentation geometry in the recovered thermal SVG's local coordinates.
// Level and color are supplied by WeatherDockPolicy.temperatureState.
// No inference of frost, heat warnings or atmospheric conditions.
function fullLiquidPath() {
    return "M7.25 3.2 H9.75 V21.6 C9.75 22.15 10.531 22.127 11.081 22.747 A3.65 4.6 0 0 1 8.5 30.6 A3.65 4.6 0 0 1 5.919 22.747 C6.469 22.127 7.25 22.15 7.25 21.6 Z";
}
function meniscus(state) {
    return state && state.valid === true && typeof state.level === "number" &&
        isFinite(state.level) && state.level >= 0 && state.level <= 1
        ? 30.6 - 27.4 * state.level : 30.6;
}
