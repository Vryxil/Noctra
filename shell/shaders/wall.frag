#version 440
// Wallpaper transitions: light sweeping across (0), depth (1), dissolve (2).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t, aspect;
    int mode;
    vec2 centre;
};
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void main() {
    vec2 uv = qt_TexCoord0;
    if (mode == 1) {
        vec2 c = uv - centre;
        float z = 1.0 + 0.10 * t;
        vec4 a = texture(from, centre + c / z), b = texture(to, centre + c * (0.90 + 0.10 * t));
        fragColor = mix(a, b, smoothstep(0.15, 0.85, t)) * qt_Opacity;
    } else if (mode == 2) {
        fragColor = mix(texture(from, uv), texture(to, uv), smoothstep(0.0, 1.0, t)) * qt_Opacity;
    } else {
        float d = length((uv - centre) * vec2(aspect, 1.0));
        float far = length(max(centre, 1.0 - centre) * vec2(aspect, 1.0));
        float front = t * (far + 0.55);
        float k = smoothstep(front, front - 0.55, d);
        vec2 dir = normalize((uv - centre) + 1e-4) / vec2(aspect, 1.0);
        float edge = k * (1.0 - k) * 4.0;
        vec4 b = texture(to, uv - dir * edge * 0.012), a = texture(from, uv + dir * edge * 0.006);
        vec4 c = mix(a, b, k);
        c.rgb += c.rgb * edge * 0.16 * (1.0 - t);
        fragColor = c * qt_Opacity;
    }
}
