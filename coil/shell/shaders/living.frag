#version 440
// "Living" overlay for black-and-white wallpapers: animated film grain plus
// slow dust motes drifting up, tinted with the accent. Drawn on top of the
// wallpaper with premultiplied alpha.
// Rebuild after editing:  qsb --qt6 -o living.frag.qsb living.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float strength;
    vec2 res;
    vec4 tint;
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 17.31)); }

// one layer of motes: a sparse grid, each cell maybe holding one soft dot
float motes(vec2 uv, float scale, float speed, float seed) {
    vec2 p = uv * scale;
    p.y += time * speed;
    p.x += sin(time * 0.21 + p.y * 0.7 + seed) * 0.35;
    vec2 cell = floor(p);
    vec2 f = fract(p) - 0.5;
    vec2 h = hash2(cell + seed);
    if (h.x < 0.62) return 0.0;                         // most cells empty
    vec2 o = (hash2(cell + seed * 3.1) - 0.5) * 0.6;
    float size = 0.035 + 0.05 * h.y;
    float d = length(f - o);
    float twinkle = 0.55 + 0.45 * sin(time * (0.8 + h.y * 1.7) + h.x * 30.0);
    return smoothstep(size, 0.0, d) * twinkle;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 a = vec2(res.x / res.y, 1.0);

    // grain: changes 18×/s, 2-pixel blocks
    float g = hash(floor(uv * res / 2.0) + floor(time * 18.0) * 13.7) - 0.5;
    float ga = abs(g) * 0.10 * strength;
    vec3 gc = g > 0.0 ? vec3(1.0) : vec3(0.0);

    float m = motes(uv * a, 22.0, -0.05, 1.0) * 0.45
            + motes(uv * a, 38.0, -0.08, 7.0) * 0.30
            + motes(uv * a, 14.0, -0.03, 3.0) * 0.65;
    m = clamp(m * strength, 0.0, 0.85);
    vec3 mc = mix(vec3(1.0), tint.rgb, 0.55);

    // premultiplied: grain under the motes
    vec3 rgb = gc * ga * (1.0 - m) + mc * m;
    float alpha = ga * (1.0 - m) + m;
    fragColor = vec4(rgb, alpha) * qt_Opacity;
}
