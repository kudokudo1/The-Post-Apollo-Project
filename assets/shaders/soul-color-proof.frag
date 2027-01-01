#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};
layout(binding=1) uniform sampler2D source;
layout(binding=2) uniform sampler2D lut;

vec3 samplePlane(vec2 rg,float plane) {
    vec2 tile=vec2(mod(plane,9.0),floor(plane/9.0));
    // Byte sample centres: no bleed across adjacent blue planes.
    vec2 xy=tile*65.0+rg*64.0+0.5;
    return texture(lut,xy/vec2(585.0,520.0)).rgb;
}
void main() {
    vec4 p=texture(source,qt_TexCoord0);
    if(p.a<=0.0){fragColor=vec4(0.0);return;}
    vec3 rgb=clamp(p.rgb/p.a,0.0,1.0);
    float z=rgb.b*64.0;
    vec3 outRgb=mix(samplePlane(rgb.rg,floor(z)),samplePlane(rgb.rg,min(64.0,floor(z)+1.0)),fract(z));
    fragColor=vec4(outRgb*p.a,p.a)*qt_Opacity;
}
