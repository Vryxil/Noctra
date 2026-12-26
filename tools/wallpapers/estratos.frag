// Folded translucent sheets stacked in depth, lit from inside.
vec3 pal(float t) { return mix(mix(vec3(.10, .07, .28), vec3(.48, .16, .52), smoothstep(0., .45, t)), mix(vec3(.95, .34, .36), vec3(1., .70, .44), smoothstep(.7, 1., t)), smoothstep(.35, .85, t)); }
vec3 shade(vec2 uv) {
  vec3 c = mix(vec3(.006, .005, .014), vec3(.020, .012, .040), smoothstep(-.5, .5, uv.y)); uv = rot(.24) * uv;
  for (int i = 0; i < 15; ++i) {
    float k = float(i), z = k / 14., y = .52 - 1.02 * z + .02 * k * .3;
    float x = uv.x * (1.15 - .35 * z) + k * .19;
    float f = y + .17 * sin(x * 1.55 + k * .37) * (1. - .5 * z) + .10 * (fbm(vec2(x * 1.05 + k * .12, k * .21)) - .5) + .035 * sin(x * 4.1 - k * .8);
    float e = .002, df = .17 * 1.55 * cos(x * 1.55 + k * .37) * (1. - .5 * z) + .035 * 4.1 * cos(x * 4.1 - k * .8);
    float d = (f - uv.y) / sqrt(1. + df * df); if (d < -e) { c *= 1. - .25 * exp(d * 34.) * (1. - z); continue; }
    float in1 = exp(-d * 4.6), rim = exp(-d * 150.), body = exp(-d * 1.3);
    float lit = .5 + .5 * sin(x * .95 - k * .42 + 1.3); lit = lit * lit;
    vec3 col = pal(clamp(.16 + .72 * z * .55 + .55 * lit * (1. - .35 * z), 0., 1.));
    vec3 s = col * (.020 + .30 * in1 * lit + .035 * body) + vec3(1., .82, .74) * rim * (.05 + .75 * lit * lit);
    s += col * .05 * fbm(vec2(x * 9., d * 60. + k)) * in1;
    c = mix(c, s, smoothstep(-e, e, d) * (.93 - .10 * (1. - z)));
  }
  return c * 1.15 * (1. - .28 * dot(uv, uv));
}
