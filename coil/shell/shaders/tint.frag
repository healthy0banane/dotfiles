#version 440
// Wallpaper grading, in this order:
//  1. gradient map for black-and-white wallpapers: brightness → three song
//     colours (shadows, mids, highlights), blended in by `amount`
//  2. time of day: multiply by `grade.rgb` (strength `grade.a`), then `dim`
// Rebuild after editing:  qsb --qt6 -o tint.frag.qsb tint.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float amount;
    float dim;
    vec4 dark;
    vec4 mid;
    vec4 light;
    vec4 grade;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
    vec3 mapped = l < 0.5 ? mix(dark.rgb, mid.rgb, smoothstep(0.0, 0.5, l))
                          : mix(mid.rgb, light.rgb, smoothstep(0.5, 1.0, l));
    vec3 rgb = mix(c.rgb, mapped * c.a, amount);
    rgb = mix(rgb, rgb * grade.rgb, grade.a) * dim;
    fragColor = vec4(rgb, c.a) * qt_Opacity;
}
