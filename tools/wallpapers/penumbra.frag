// Three vast soft bodies crossing in front of one another. The edge between
// light and shade is the subject.
vec3 body(vec3 c, vec2 uv, vec2 o, float r, vec2 l, vec3 lit, vec3 deep, float soft) {
  vec2 p = uv - o; float d = length(p) - r; vec2 n = p / max(length(p), 1e-4);
  float z = sqrt(max(r * r - dot(p, p), 0.)) / r; vec3 nn = normalize(vec3(p / r, z + .001));
  float k = dot(nn, normalize(vec3(l, .25)));
  float day = smoothstep(-.35, 1.05, k); day = pow(day, 2.1);
  vec3 s = mix(deep, lit, day); s += lit * pow(1. - z, 4.) * smoothstep(-.1, .9, dot(n, l)) * .55;
  float a = smoothstep(soft, -soft, d);
  c *= 1. - .55 * exp(-max(d, 0.) * 7.) * smoothstep(.4, -.8, dot(n, l));
  c += lit * exp(-max(d, 0.) * 5.5) * smoothstep(-.1, 1., dot(n, l)) * .22 * (1. - a);
  return mix(c, s, a);
}
vec3 shade(vec2 uv) {
  float g = fbm(uv * 1.4 + 3.) - .5;
  vec3 c = mix(vec3(.010, .012, .030), vec3(.050, .026, .060), smoothstep(-.6, .7, uv.x * .5 + uv.y + g * .3));
  c += vec3(.95, .42, .25) * exp(-dot(uv - vec2(.62, .44), uv - vec2(.62, .44)) * 3.4) * .30;
  vec2 l = normalize(vec2(.72, .60));
  c = body(c, uv, vec2(.36, .10), .50, l, vec3(1.0, .46, .27), vec3(.030, .012, .034), .0016);
  c = body(c, uv, vec2(-.36, -.38), .56, l, vec3(.70, .24, .33), vec3(.012, .009, .026), .0022);
  c = body(c, uv, vec2(.98, -.62), .52, normalize(vec2(-.35, .9)), vec3(.52, .25, .42), vec3(.010, .008, .022), .0030);
  c *= .93 + .14 * noise(uv * 900.);
  return c * .46 * (1.10 - .34 * dot(uv, uv));
}
