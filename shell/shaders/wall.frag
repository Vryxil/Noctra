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
        // Through one picture and into the next. Both come towards you: the old one
        // opens from the centre and rushes past, out of focus; the new one was
        // further away, in the shade, and settles in its place.
        vec2 r = c * vec2(aspect, 1.0);
        float far = length(max(centre, 1.0 - centre) * vec2(aspect, 1.0)), d = length(r) / far;
        float go = t * t * (3.0 - 2.0 * t), k = smoothstep(0.0, 0.95, mix(0.0, 1.95, go) - d);
        float near = 1.0 + 0.85 * go * go, rush = 0.55 * go * (1.0 - go) * (0.25 + d);
        float grain = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
        vec4 a = vec4(0.0);
        for (int i = 0; i < 12; ++i) a += texture(from, centre + c / (near + rush * (float(i) + grain) / 12.0));
        a /= 12.0;
        float rest = smoothstep(0.0, 1.0, min(1.0, 0.10 + 0.90 * t));
        vec2 q = centre + c / mix(0.72, 1.0, 1.0 - pow(1.0 - rest, 1.6));
        vec4 b = texture(to, 1.0 - abs(1.0 - abs(q)));          // past its border it folds back, under the old one
        b.rgb *= mix(0.62, 1.0, smoothstep(0.15, 0.85, t));
        fragColor = mix(a, b, k) * qt_Opacity;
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
