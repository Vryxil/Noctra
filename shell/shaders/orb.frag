#version 440
// A small world in half-light: the emblem of the shell. The terminator is
// driven by real state (hour of the day, power profile).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t, unrest, halo, dpr;
    float side;         // px
    vec4 dir;           // light direction, xyz
    vec4 lit, deep, air;
};
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
    vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 3; ++i) { s += a * noise(p); p = p * 2.03 + 3.1; a *= 0.5; } return s; }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0 * 1.42;        // sphere radius 1, margin for the air
    float r = length(p);
    vec3 L = normalize(dir.xyz);
    float aa = 1.42 * 2.0 / (side * dpr);
    vec3 col = vec3(0.0);
    float a = 0.0;
    if (r < 1.0) {
        vec3 n = vec3(p.x, -p.y, sqrt(1.0 - r * r));
        // A smooth body. Its surface only stirs as much as the state it stands for.
        float w = fbm(vec3(n.x * 0.9, n.y * 1.5, n.z * 0.9) * 1.2 + vec3(t * 0.05, t * 0.02, t * 0.03));
        float stir = fbm(n * (1.3 + unrest) + w * 2.4 * unrest + vec3(0.0, t * 0.06 * unrest, t * 0.04)) - 0.44;
        vec3 nn = normalize(n + stir * vec3(1.0, 1.0, 0.2) * 1.5 * unrest);
        float k = dot(nn, L);
        float day = smoothstep(-0.42, 1.08, k); day = day * day * (1.25 - 0.25 * day);
        float limb = pow(max(1.0 - n.z, 0.0), 3.5) * smoothstep(-0.2, 0.9, dot(n, L));
        vec3 shadeSide = deep.rgb * (0.42 + 0.25 * n.y);
        col = mix(shadeSide, lit.rgb * (0.96 + stir * 0.7 * unrest), day);
        col = mix(col, mix(deep.rgb, lit.rgb, 0.55), exp(-pow(abs(k - 0.02) / 0.22, 2.0)) * 0.16);
        col += air.rgb * limb * 0.38;
        col += (hash(vec3(gl_FragCoord.xy, 1.0)) - 0.5) / 90.0;
        a = 1.0 - smoothstep(1.0 - aa * 1.5, 1.0, r);
        col *= a;
    }
    // atmosphere outside the limb, only on the lit side
    vec2 dirn = r > 0.0 ? vec2(p.x, -p.y) / r : vec2(0.0);
    float face = smoothstep(-0.55, 1.0, dot(dirn, L.xy) + L.z * 0.35);
    float out_ = exp(-max(r - 1.0, 0.0) * 10.0) * 0.20 + exp(-max(r - 1.0, 0.0) * 3.2) * 0.12;
    out_ *= face * smoothstep(1.42, 1.05, r) * step(0.985, r) * halo;
    col += air.rgb * out_ * (1.0 - a);
    fragColor = vec4(col, max(a, out_ * 0.6 * (1.0 - a))) * qt_Opacity;
}
