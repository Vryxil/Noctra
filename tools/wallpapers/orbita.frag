// Night limb of a gas giant with a shepherded ring system.
float ringMap(float r) { float d = smoothstep(1.32, 1.36, r) * smoothstep(2.62, 2.50, r); d *= .35 + .65 * fbm(vec2(r * 34., 2.)); d *= .55 + .45 * smoothstep(.35, .65, noise(vec2(r * 95., 7.)));
  d *= 1. - .93 * smoothstep(.022, .010, abs(r - 2.02)) ; d *= 1. - .6 * smoothstep(.012, .006, abs(r - 2.33)); return d; }
vec3 shade(vec2 uv) {
  vec3 ro = vec3(-1.05, .62, -3.5), rd = ray(uv, ro, vec3(.42, .22, 0.), 1.55, -.30), S = normalize(vec3(-.80, .30, .55));
  vec3 ice = vec3(.42, .62, 1.), c = vec3(0.);
  vec2 g = uv * 260.; float s = hash(floor(g)); c += step(.9965, s) * vec3(.7, .8, 1.) * .5 * smoothstep(.45, .0, length(fract(g) - .5)) * hash(floor(g) + 3.);
  c += vec3(.010, .014, .030) * fbm(uv * 1.8 + 4.) ;
  float b = dot(ro, rd), q = b * b - dot(ro, ro) + 1.; float tp = q > 0. ? -b - sqrt(q) : 1e5;
  float tr = -ro.y / rd.y; vec3 pr = ro + rd * tr; float rr = length(pr.xz), dens = tr > 0. ? ringMap(rr) : 0.;
  if (q > 0.) { vec3 n = ro + rd * tp; float l = dot(n, S), lat = n.y + .045 * fbm(vec2(atan(n.z, n.x) * 5., n.y * 9.)) + .02 * sin(n.y * 40.);
    float band = fbm(vec2(lat * 11., 1.5)); vec3 al = mix(vec3(.13, .19, .34), vec3(.62, .66, .74), band); al = mix(al, vec3(.50, .40, .42), smoothstep(.55, .8, noise(vec2(lat * 7., 9.))));
    float day = smoothstep(-.10, .75, l); vec3 col = al * day * .85; 
    float tt = -n.y / S.y; if (tt > 0.) col *= 1. - .82 * ringMap(length((n + S * tt).xz));
    float fr = pow(1. - max(dot(n, -rd), 0.), 3.2); col += ice * fr * smoothstep(-.35, .45, l) * 1.1; c = col; }
  else { float m = sqrt(dot(ro, ro) - b * b), h = m - 1.; vec3 n = normalize(ro - rd * b); float l = dot(n, S); if (b < 0.) c += ice * exp(-h * 26.) * smoothstep(-.45, .55, l) * .9; }
  if (tr > 0. && tr < tp) { float bb = dot(pr, S), qq = bb * bb - dot(pr, pr) + 1.; float sh = (qq > 0. && bb < 0.) ? .02 : 1.; float fw = pow(max(dot(rd, S), 0.), 5.);
    vec3 rc = mix(vec3(.72, .74, .80), vec3(.90, .74, .60), smoothstep(1.4, 2.5, rr)) * dens * sh * (.42 + 1.6 * fw); c = c * (1. - clamp(dens * 2.2, 0., .97)) + rc; }
  return c * 1.05;
}
