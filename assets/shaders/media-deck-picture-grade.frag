#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec3 grade;
};
layout(binding=1) uniform sampler2D source;

void main() {
    vec4 frame=texture(source,qt_TexCoord0);
    if (frame.a <= 0.0001) { fragColor=vec4(0.0); return; }
    vec3 rgb=frame.rgb/frame.a;
    float y=dot(rgb,vec3(.299,.587,.114));
    if (abs(grade.x) > 0.001) {
        float i=dot(rgb,vec3(.596,-.274,-.322));
        float q=dot(rgb,vec3(.211,-.523,.312));
        float a=radians(grade.x*1.8);
        float ci=cos(a)*i-sin(a)*q, cq=sin(a)*i+cos(a)*q;
        rgb=vec3(y+.956*ci+.621*cq,y-.272*ci-.647*cq,y-1.106*ci+1.703*cq);
    }
    rgb=mix(vec3(y),rgb,1.0+grade.y*.01)+vec3(grade.z*.005);
    fragColor=vec4(clamp(rgb,0.0,1.0)*frame.a,frame.a)*qt_Opacity;
}
