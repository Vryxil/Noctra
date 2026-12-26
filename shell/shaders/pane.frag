#version 440
// The one material of the shell: a sheet of frosted glass with continuous
// corners, lit from a single place on screen. No outline, no bevel; the edge is
// only visible where it faces the light.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius, pad, density, glass, glow, rim, shade, dpr, flip;
    vec2 size;          // item size including the shadow margin
    vec2 origin;        // window position on the screen
    vec2 win;           // window size
    vec2 stage;         // screen size
    vec2 light;         // screen px
    vec4 tint, glowColor;
};
layout(binding = 1) uniform sampler2D backdrop;

float sd(vec2 p, vec2 b, float r) {
    float n = mix(2.75, 2.0, smoothstep(0.72, 0.98, r / min(b.x, b.y)));
    vec2 q = abs(p) - b + r, m = max(q, 0.0);
    return min(max(q.x, q.y), 0.0) + pow(pow(m.x, n) + pow(m.y, n), 1.0 / n) - r;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    vec2 b = size * 0.5 - pad;
    float r = min(radius, min(b.x, b.y));
    float d = sd(p, b, r);
    float aa = 0.7 / dpr;
    vec2 px = vec2(gl_FragCoord.x, flip > 0.5 ? win.y * dpr - gl_FragCoord.y : gl_FragCoord.y) / dpr + origin;
    vec2 toLight = light - px;
    vec2 ld = normalize(toLight + 1e-3);

    // Shadow falls away from the light.
    float reach = max(pad * 0.92, 1.0);
    float ds = sd(p + ld * pad * 0.10 - vec2(0.0, pad * 0.16), b - pad * 0.05, r);
    float s = clamp(1.0 - (ds + reach * 0.18) / (reach * 0.82), 0.0, 1.0);
    vec4 shadow = vec4(0.0, 0.0, 0.0, s * s * s * shade);

    float inside = 1.0 - smoothstep(-aa, aa, d);
    vec3 col = tint.rgb;
    if (glass > 0.0) {
        vec2 ts = vec2(textureSize(backdrop, 0));
        vec2 uv = px / stage - 0.5;
        float ta = ts.x / ts.y, sa = stage.x / stage.y;
        uv *= ta > sa ? vec2(sa / ta, 1.0) : vec2(1.0, ta / sa);
        vec3 bg = texture(backdrop, uv + 0.5).rgb;
        float l = dot(bg, vec3(0.2126, 0.7152, 0.0722));
        bg = max(mix(vec3(l), bg, 1.35), 0.0);
        bg *= 0.62 / (0.62 + l);                        // tame bright wallpapers, keep dark ones open
        bg = mix(bg, 0.72 + 0.32 * bg, step(0.5, dot(tint.rgb, vec3(0.3333))));
        col = mix(bg, tint.rgb, density);
    }
    float near = exp(-length(toLight) / stage.y * 1.5);
    col += glowColor.rgb * near * glow;
    // Edge light: one soft pixel, only on the side that faces the source.
    vec2 e = vec2(0.75, 0.0);
    vec2 n = normalize(vec2(sd(p + e.xy, b, r) - sd(p - e.xy, b, r), sd(p + e.yx, b, r) - sd(p - e.yx, b, r)) + 1e-5);
    float face = max(dot(n, ld), 0.0);
    float band = smoothstep(-1.6, -0.4, d);
    col += mix(vec3(1.0), glowColor.rgb, 0.35) * band * rim * (0.10 + 0.90 * face * face) * (0.55 + 0.45 * near);
    col += (hash(gl_FragCoord.xy) - 0.5) / 160.0;

    float a = inside * tint.a;
    fragColor = (vec4(col * a, a) + shadow * (1.0 - a)) * qt_Opacity;
}
