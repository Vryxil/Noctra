#version 440
// One wallpaper becoming another: first light (0), depth (1), dissolve (2).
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
void main() {
    vec2 uv = qt_TexCoord0, c = uv - centre;
    if (mode == 1) {
        float z = 1.0 + 0.10 * t;
        vec4 a = texture(from, centre + c / z), b = texture(to, centre + c * (0.90 + 0.10 * t));
        fragColor = mix(a, b, smoothstep(0.15, 0.85, t)) * qt_Opacity;
    } else if (mode == 2) {
        fragColor = mix(texture(from, uv), texture(to, uv), smoothstep(0.0, 1.0, t)) * qt_Opacity;
    } else {
        // The old picture falls into half-light and the new one is lit from the
        // centre out, its own bright parts first, the way a room meets the dawn.
        const float soft = 0.42, dusk = 0.40;
        vec4 a = texture(from, centre + c / (1.0 + 0.045 * t)), b = texture(to, centre + c * (0.94 + 0.06 * t));
        float far = length(max(centre, 1.0 - centre) * vec2(aspect, 1.0));
        float d = length(c * vec2(aspect, 1.0)) / far, lum = dot(b.rgb, vec3(0.30, 0.59, 0.11));
        float when = d * 0.70 + (1.0 - lum) * 0.30, now = mix(-dusk, 1.0 + soft, t);
        float k = smoothstep(when, when + soft, now), shade = smoothstep(when - dusk, when, now) * (1.0 - k);
        a.rgb *= 1.0 - 0.58 * shade;
        vec4 o = mix(a, b, k);
        o.rgb += b.rgb * k * (1.0 - k) * 1.1 * (1.0 - t);
        fragColor = o * qt_Opacity;
    }
}
