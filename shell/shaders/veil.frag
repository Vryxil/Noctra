#version 440
// What is behind an open module: the wallpaper out of focus, one light, and
// darkness everywhere the light does not reach.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float presence;     // how much wallpaper colour survives
    float cover;        // how opaque the veil is
    float glow;
    vec2 size;
    vec2 light;         // 0..1
    vec4 abyss, glowA, glowB;
};
layout(binding = 1) uniform sampler2D backdrop;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void main() {
    vec2 ts = vec2(textureSize(backdrop, 0)), uv = qt_TexCoord0 - 0.5;
    float ta = ts.x / ts.y, sa = size.x / size.y;
    uv *= ta > sa ? vec2(sa / ta, 1.0) : vec2(1.0, ta / sa);
    vec3 bg = texture(backdrop, uv * 0.96 + 0.5).rgb;
    float l = dot(bg, vec3(0.2126, 0.7152, 0.0722));
    bg *= 0.42 / (0.42 + l);
    // by day the wallpaper only tints the paper
    float day = step(0.5, dot(abyss.rgb, vec3(0.3333)));
    bg = mix(bg, 0.74 + 0.34 * bg, day);
    vec2 q = (qt_TexCoord0 - light) * vec2(sa, 1.0);
    float near = exp(-dot(q, q) * 1.1);
    vec2 o = (qt_TexCoord0 - vec2(1.0) + light * vec2(1.0, 0.4)) * vec2(sa, 1.0);
    float far = exp(-dot(o, o) * 1.4);
    vec3 col = mix(abyss.rgb, bg, presence * (0.35 + 0.65 * near));
    col += (glowA.rgb * near * 0.11 + glowB.rgb * far * 0.035) * glow;
    col += (hash(gl_FragCoord.xy) - 0.5) / 128.0;
    fragColor = vec4(col, 1.0) * cover * qt_Opacity;
}
