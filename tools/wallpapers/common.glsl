#version 440
// Shared by every scene: camera, noise, GGX shading. Each scene defines
// float map(vec3 p, out float id) and vec3 shade(vec2 uv).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 res; float aa; };
#define PI 3.14159265
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float hash1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0., a = .5; for (int i = 0; i < 6; ++i) { s += a * noise(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; a *= .5; } return s; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.) / k; return min(a, b) - h * h * k * .25; }
float box(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.)) + min(max(q.x, max(q.y, q.z)), 0.) - r; }
float ggx(vec3 n, vec3 v, vec3 l, float rough) { vec3 h = normalize(v + l); float a = rough * rough, d = max(dot(n, h), 0.);
  float k = d * d * (a * a - 1.) + 1.; float fr = .04 + .96 * pow(1. - max(dot(h, v), 0.), 5.);
  return a * a / (PI * k * k) * fr * max(dot(n, l), 0.) / max(4. * dot(n, v) * dot(n, l), .05) * max(dot(n, l), 0.); }
vec3 tone(vec3 c) { c = (c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14); return pow(clamp(c, 0., 1.), vec3(1. / 2.2)); }
vec3 ray(vec2 uv, vec3 ro, vec3 ta, float f, float roll) { vec3 w = normalize(ta - ro), u = normalize(cross(w, vec3(sin(roll), cos(roll), 0.))), v = cross(u, w);
  return normalize(uv.x * u + uv.y * v + f * w); }
vec3 shade(vec2 uv);
void main() {
  vec3 c = vec3(0.); vec2 px = qt_TexCoord0 * res;
  int n = int(aa);
  for (int i = 0; i < n * n; ++i) { vec2 o = (vec2(i % n, i / n) + .5) / float(n) - .5; vec2 q = px + o; c += tone(shade(vec2(q.x - .5 * res.x, .5 * res.y - q.y) / res.y)); }
  c /= float(n * n);
  c += (hash(px * .731 + .13) - .5) / 190.;   // breaks 8-bit banding in the dark gradients
  fragColor = vec4(c, 1.);
}
#define NORMAL(p, e) normalize(vec3(map(p + vec3(e, 0, 0), _i) - map(p - vec3(e, 0, 0), _i), map(p + vec3(0, e, 0), _i) - map(p - vec3(0, e, 0), _i), map(p + vec3(0, 0, e), _i) - map(p - vec3(0, 0, e), _i)))
