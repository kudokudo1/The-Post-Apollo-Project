.pragma library

// One rounded jacket. Broad low-key shoulder shading plus a narrow crest
// retain the specified dark pigment around the outside of the cable.
function rounded(edge, light) {
    return [[.89,.13],[.73,.35],[.56,.63],[.35,.86],[.17,1]].map(([extent,t]) => ({
        extent,
        ink: Qt.rgba(edge.r+(light.r-edge.r)*t, edge.g+(light.g-edge.g)*t,
            edge.b+(light.b-edge.b)*t, 1)
    }));
}
