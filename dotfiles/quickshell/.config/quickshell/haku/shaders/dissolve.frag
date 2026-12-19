#version 440
// The new wallpaper burning in through cloudy noise, an accent glow on the edge
// (wallpapers/WallTransition). Built with ./build.sh, which writes dissolve.frag.qsb.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    vec4 edge;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.0; a *= 0.5; }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float n = fbm(uv * size / 220.0);
    // a little past both ends, so it starts empty and ends whole
    float d = n - (progress * 1.3 - 0.15);
    float shown = 1.0 - smoothstep(-0.015, 0.0, d);
    float rim = (1.0 - smoothstep(0.0, 0.035, abs(d))) * (1.0 - progress * progress);
    vec3 col = mix(texture(source, uv).rgb, edge.rgb, rim * 0.9);
    float a = max(shown, rim);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
