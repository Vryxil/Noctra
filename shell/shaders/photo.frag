#version 440
// Picture with continuous corners, crop-to-fill, optional fade to nothing.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius, zoom, dim, fade, dpr;
    vec2 size, centre;
    vec4 shade;
};
layout(binding = 1) uniform sampler2D source;
float sd(vec2 p, vec2 b, float r) {
    float n = mix(2.75, 2.0, smoothstep(0.72, 0.98, r / min(b.x, b.y)));
    vec2 q = abs(p) - b + r, m = max(q, 0.0);
    return min(max(q.x, q.y), 0.0) + pow(pow(m.x, n) + pow(m.y, n), 1.0 / n) - r;
}
void main() {
    vec2 ts = vec2(textureSize(source, 0)), uv = qt_TexCoord0 - 0.5;
    float ta = ts.x / ts.y, sa = size.x / size.y;
    vec2 k = (ta > sa ? vec2(sa / ta, 1.0) : vec2(1.0, ta / sa)) / zoom;
    vec4 c = texture(source, uv * k + 0.5 + (centre - 0.5) * (1.0 - k));
    c.rgb = mix(c.rgb, shade.rgb * c.a, dim);
    c.rgb = mix(c.rgb, shade.rgb * c.a, fade * smoothstep(0.25, 1.0, qt_TexCoord0.y));
    float d = sd(uv * size, size * 0.5 - 0.5 / dpr, min(radius, min(size.x, size.y) * 0.5));
    fragColor = c * (1.0 - smoothstep(-0.7 / dpr, 0.7 / dpr, d)) * qt_Opacity;
}
