// Ridges dissolving into morning mist.
float ridge(float x, float k) { return .20 * (fbm(vec2(x * (1.1 + k * .16) + k * 7.3, k * 3.1)) - .5) * (1. + k * .30) + .05 * (fbm(vec2(x * 6. + k * 2., k)) - .5) + .012 * noise(vec2(x * 60., k)) * smoothstep(3., 7., k); }
vec3 shade(vec2 uv) {
  vec2 sun = vec2(-.34, .20);
  float up = uv.y + .5, ds = length(uv - sun);
  vec3 sky = mix(vec3(.62, .52, .36), vec3(.075, .15, .165), smoothstep(.45, 1.05, up));
  vec3 c = sky * .62 + vec3(1., .72, .40) * (exp(-ds * 5.5) * .75 + exp(-ds * ds * 900.) * 1.1);
  for (int i = 0; i < 8; ++i) {
    float k = float(i), z = k / 7., base = .16 - .60 * pow(z, 1.15);
    float h = base + ridge(uv.x * (1.25 - .3 * z) + .3, k), d = h - uv.y;
    float a = smoothstep(-.0012, .0012, d);
    vec3 near = mix(vec3(.30, .34, .27), vec3(.006, .016, .017), pow(z, .55));
    float mist = exp(-max(d, 0.) * (3.2 + 2.2 * (1. - z))), fogband = .5 + .5 * fbm(vec2(uv.x * .5 - k, d * 2.2 + k));
    vec3 fog = mix(vec3(.60, .52, .36), vec3(.10, .17, .17), z) * (.75 + .6 * exp(-abs(uv.x - sun.x) * 1.9));
    vec3 s = mix(fog * (.55 + .45 * fogband), near, clamp(mist * (.62 + .38 * z) + z * .22, 0., 1.));
    s += vec3(1., .72, .42) * exp(-max(d, 0.) * 90.) * .10 * (1. - z) * exp(-ds * 2.4);
    c = mix(c, s, a);
  }
  return c * (1.02 - .30 * dot(uv, uv));
}
