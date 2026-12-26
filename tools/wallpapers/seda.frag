// A length of dark silk, close enough to lose its scale.
float sm(vec2 p) { return .68 * noise(p) + .32 * noise(p * 2.03 + 7.1); }
float cloth(vec2 p) {
  p = rot(-.42) * p; vec2 q = vec2(sm(p * .95 + 1.7), sm(p * .95 + vec2(5.2, 1.3)));
  float a = sin((p.y * 3.1 + 2.3 * q.x + .9 * sin(p.x * 1.1 + q.y * 3.)) * 1.55);
  float b = sin((p.y * 6.4 - 1.1 * p.x + 3.4 * q.y) * 1.2);
  return .62 * a * (.6 + .4 * q.y) + .20 * b + .16 * sm(p * 1.3 + 2. * q);
}
vec3 shade(vec2 uv) {
  vec2 p = uv * 1.12 + vec2(.2, .1); float e = .004, h = cloth(p);
  vec3 n = normalize(vec3(-(cloth(p + vec2(e, 0)) - h) / e, -(cloth(p + vec2(0, e)) - h) / e, 3.0));
  vec3 l = normalize(vec3(-.55, .62, .56)), v = vec3(0, 0, 1);
  float df = max(dot(n, l), 0.), sh = pow(max(dot(n, normalize(l + v)), 0.), 22.), gr = pow(1. - max(n.z, 0.), 2.2);
  float lightfall = exp(-dot(uv - vec2(-.45, .30), uv - vec2(-.45, .30)) * 1.15);
  vec3 base = mix(vec3(.012, .050, .046), vec3(.040, .20, .150), smoothstep(-.6, .8, h));
  vec3 c = base * (.10 + 1.25 * df * df) + vec3(.55, .82, .60) * sh * .26 + vec3(.10, .24, .30) * gr * .30 * df;
  c *= .10 + 1.05 * lightfall; c *= .97 + .06 * noise(rot(-.42) * uv * vec2(700., 1500.));
  return c;
}
