#version 440
// Experimental square-corner rear halo. Same-color source-over composition.
// Qt 6.10 RectangularShadow geometry reference:
// https://doc.qt.io/qt-6.10/qml-qtquick-effects-rectangularshadow.html
// Default blur 10, radius 0, antialiasing on; do not assume arbitrary radii.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 faceSize;
    vec2 renderSize;
    vec4 glowColor;
    float tightSpread;
    float wideSpread;
    float tightOpacity;
    float wideOpacity;
} u;

float contribution(vec2 p, float spread, float strength) {
    vec2 extent = u.faceSize * 0.5 + vec2(spread + 10.0);
    if (any(greaterThan(abs(p), extent))) return 0.0;
    vec2 outside = max(abs(p) - (extent - vec2(19.0)), vec2(0.0));
    float falloff = 1.0 - smoothstep(0.0, 22.0, length(outside));
    return strength * falloff * falloff;
}
void main() {
    vec2 p = (qt_TexCoord0 - vec2(0.5)) * u.renderSize;
    float t = contribution(p, u.tightSpread, u.tightOpacity);
    float w = contribution(p, u.wideSpread, u.wideOpacity);
    float alpha = t + w - t * w * u.glowColor.a;
    fragColor = u.glowColor * (alpha * u.qt_Opacity);
}
