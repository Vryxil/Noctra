// The last light on a still sheet of water.
vec3 sky(vec2 p) {
  float y = p.y; vec3 c = mix(vec3(.98, .36, .20), vec3(.52, .20, .34), smoothstep(.0, .13, y));
  c = mix(c, vec3(.105, .085, .24), smoothstep(.08, .34, y)); c = mix(c, vec3(.014, .018, .055), smoothstep(.26, .72, y));
  float cl = fbm(vec2(p.x * 1.3 + 4., y * 9. - .4)); cl = smoothstep(.46, .80, cl) * smoothstep(.62, .06, y);
  c = mix(c, mix(vec3(1., .50, .30), vec3(.16, .10, .22), smoothstep(.02, .30, y)), cl * .55);
  c += vec3(1., .62, .34) * exp(-length((p - vec2(.30, .0)) * vec2(1., 2.6)) * 5.) * .75;
  return c * .78;
}
vec3 shade(vec2 uv) {
  float hz = -.12, y = uv.y - hz;
  if (y > 0.) return sky(vec2(uv.x, y)) ;
  float z = .10 / (-y + .004), w = fbm(vec2(uv.x * z * 1.6, z * 7.)) - .5 + .5 * (noise(vec2(uv.x * z * 5., z * 26.)) - .5);
  vec2 r = vec2(uv.x + w * .035, -y * 1.02 + w * .10 * smoothstep(0., .12, -y)); r.y = abs(r.y);
  vec3 c = sky(r) * mix(.86, .34, smoothstep(0., .42, -y)); c = mix(c, vec3(.010, .012, .034), smoothstep(.02, .55, -y) * .60);
  return c * (1. + .5 * exp(-abs(y) * 220.));
}
