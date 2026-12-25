// One medal, drawn from a handful of numbers. No model files.
// Each medal_*.frag names its LOOK and includes this file, so that a phone
// only runs the shape it needs. The medal has a radius of about 1 and lies in
// the plane z = 0. lib/ui/medals/medal_shader.dart sets the values below in
// this order.
#include <flutter/runtime_effect.glsl>

precision highp float;

#define RIPPLES 1
#define BLOOM 2
#define HORIZON 3
#define CUT 4
#define TWIST 5

uniform vec2 uSize;       // of the drawing, in the units of the canvas
uniform vec2 uTurn;       // tipped back, turned to the side
uniform float uZoom;
uniform float uSoft;      // half a pixel, in the units of the canvas
uniform float uLobes;     // rings, petals, corners or windings
uniform float uLayers;    // rows of petals, hills or faces
uniform vec2 uNumber;     // half width of the number, how far it is moved up
uniform float uGloss;
uniform float uShut;      // 1: before the flower or the stone opens
uniform float uFly;       // how far the number is still above the medal
uniform vec2 uWave;       // height and phase of ripples and windings
uniform float uSunY;
uniform vec3 uInk;        // middle of a flower, ink on ripples, dark faces
uniform vec3 uSun;        // sun, bright faces
uniform vec3 uNumberInk;
uniform vec4 uTone0;
uniform vec4 uTone1;
uniform vec4 uTone2;
uniform vec4 uTone3;
uniform vec4 uTone4;
uniform vec4 uTone5;
uniform sampler2D uField; // the number as a distance field

out vec4 fragColor;

const float PI = 3.14159265;

struct Hit {
  float d;
  vec3 color;
  float flat_; // 1: the flat part that carries the number
};

mat2 rot(float a) {
  float c = cos(a), s = sin(a);
  return mat2(c, -s, s, c);
}

// A plate whose outline has the distance s, from lo to hi, with round edges.
float slab(float s, float z, float lo, float hi, float r) {
  vec2 w = vec2(s, abs(z - (lo + hi) * .5) - (hi - lo) * .5) + r;
  return min(max(w.x, w.y), 0.) + length(max(w, 0.)) - r;
}

// The distance to the outline of the number, negative inside.
float number(vec2 p) {
  vec2 u = vec2(p.x, uNumber.y - p.y) / uNumber.x * .5 + .5;
  if (u.x < 0. || u.y < 0. || u.x > 1. || u.y > 1.) return .3;
  return (.5 - texture(uField, u).r) * uNumber.x * .375;
}

vec3 tone(int i) {
  if (i == 0) return uTone0.rgb;
  if (i == 1) return uTone1.rgb;
  if (i == 2) return uTone2.rgb;
  if (i == 3) return uTone3.rgb;
  if (i == 4) return uTone4.rgb;
  return uTone5.rgb;
}

#if LOOK == RIPPLES
Hit map(vec3 p) {
  float r = length(p.xy);
  float k = cos(length(p.xy - vec2(-.55, .62)) * uLobes - uWave.y);
  float top = .16 + uWave.x * .032 * k * smoothstep(1., .86, r);
  Hit h = Hit(slab(r - 1., p.z, -.12, top, .05) * .70,
              mix(uTone0.rgb, uTone1.rgb, smoothstep(-.4, 1., k)), 0.);
  if (uNumber.x > .01) {
    float low = uFly > .001 ? uFly : 0.;
    float t = slab(number(p.xy), p.z, low, .29 + uFly, .03) * .85;
    if (t < h.d) { h.d = t; h.color = uInk; }
  }
  return h;
}
#endif

#if LOOK == BLOOM
// A petal from the middle to R, w wide.
float petal(vec2 p, float k, float R, float w, float turn) {
  float s = 2. * PI / k;
  float a = mod(atan(p.y, p.x) + turn + s * .5, s) - s * .5;
  vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
  float h = R * .5, d = (h * h - w * w) / (2. * w);
  return length(vec2(abs(q.x - h) * .98, q.y + d)) - (d + w);
}

Hit map(vec3 p) {
  float r = length(p.xy);
  float high = uLayers * .12 - .10;
  Hit h = Hit(slab(r - .35, p.z, -.05, high + .13, .05), uInk, 1.);
  float o = mix(1., .62, uShut), bend = mix(.16, .85, uShut);
  for (int i = 0; i < 4; i++) {
    float k = float(i);
    if (k >= uLayers) break;
    float R = 1. - k * .62 / uLayers;
    float w = R * min(.40, 1.75 / uLobes);
    float z = p.z - .02 - k * .12 - bend * r * r;
    float e = slab(petal(p.xy / o, uLobes, R, w, k * PI / uLobes) * o, z,
                   -.045, .035, .03) * mix(.72, .42, uShut);
    if (e < h.d) h = Hit(e, tone(i), 0.);
  }
  return h;
}
#endif

#if LOOK == HORIZON
float ridge(float x, float k) {
  float a = abs(fract(x * .62 + k * .41) - .5) * 2.;
  float b = abs(fract(x * 1.27 + k * .77) - .5) * 2.;
  return max(.52 * a, .40 * b) - .05;
}

Hit map(vec3 p) {
  float o = length(p.xy) - 1.;
  float rim = slab(o, p.z, -.14, .34, .045);
  Hit h = Hit(max(rim, -slab(o + .09, p.z, 0., 1., .02)), uTone0.rgb, 0.);
  float e = slab(o + .05, p.z, -.1, .03, .01);
  if (e < h.d) h = Hit(e, uTone1.rgb, 0.);
  e = max(slab(length(p.xy - vec2(.28, uSunY)) - .27, p.z, -.02, .09, .02),
          o + .09);
  if (e < h.d) h = Hit(e, uSun, 0.);
  float low = uLayers < 3. ? .12 : 0.;
  for (int i = 0; i < 4; i++) {
    float k = float(i);
    if (k >= uLayers) break;
    bool front = k > uLayers - 1.5;
    float y = front
        ? -.24 + .10 * cos(p.x * 2.2 + .5)
        : .02 - low - .30 * k / (uLayers - 1.)
            + ridge(p.x + (k + 2.) * .23, k + 2.);
    e = slab(max((p.y - y) * .62, o + .085), p.z, -.02,
             .09 + .17 * (k + 1.) / uLayers, .012);
    if (e < h.d) h = Hit(e, tone(i + 2), front ? 1. : 0.);
  }
  return h;
}
#endif

#if LOOK == CUT
// A face at the distance r from the middle, h high, tipped by t.
float face(float x, float z, float r, float h, float t) {
  return (x - r) * sin(t) + (z - h) * cos(t);
}

Hit map(vec3 p) {
  float r = length(p.xy), z = p.z;
  float a = atan(p.y, p.x) + .2, s = 2. * PI / uLobes;
  float n0 = floor(a / s + .5), n1 = floor(a / s);
  float i0 = mod(n0, uLobes), i1 = mod(n1, uLobes);
  float x0 = r * cos(a - n0 * s), x1 = r * cos(a - (n1 + .5) * s);
  float A = 1.03 * cos(PI / uLobes) + uShut * .5;
  float id = 0., d = max(z - .31, r - 1.03);
  float e = max(max(x0 - A, -z - .16), (x0 - A) * .6 + (-z - .04) * .8);
  if (e > d) { d = e; id = i0 + 1.; }
  e = face(x0, z, A, 0., uLayers < 1.5 ? .72 : uLayers < 2.5 ? .78 : .98);
  if (e > d) { d = e; id = i0 + 1.; }
  if (uLayers > 1.5) {
    e = uLayers < 2.5 ? face(x1, z, A - .17, .175, .40)
                      : face(x1, z, A - .11, .15, .64);
    if (e > d) { d = e; id = i1 + 21.; }
  }
  if (uLayers > 2.5) {
    e = face(x0, z, A - .27, .265, .30);
    if (e > d) { d = e; id = i0 + 41.; }
  }
  // Each face has a tone of its own.
  float t = id < .5 ? .62 : fract(sin(id * 12.99 + uLobes * 3.1) * 437.5);
  return Hit(d * .92, mix(uInk, uSun, t), z > .295 ? 1. : 0.);
}
#endif

#if LOOK == TWIST
Hit map(vec3 p) {
  float r = length(p.xy);
  vec2 u = vec2(r - .70, p.z);
  float k = cos(3. * atan(u.y, u.x) + uLobes * atan(p.y, p.x) + uWave.y);
  Hit h = Hit((length(u) - .235 - .048 * k * uWave.x) * .62,
              mix(uTone0.rgb, uTone1.rgb, smoothstep(-.6, .8, k)), 0.);
  float e = slab(r - .44, p.z, -.07, .12, .05);
  if (e < h.d) h = Hit(e, uTone0.rgb, 1.);
  return h;
}
#endif

#if LOOK == CUT || LOOK == TWIST
const float METAL = 1.;
#else
const float METAL = 0.;
#endif

vec3 normalAt(vec3 p) {
#if LOOK == RIPPLES
  // Wider than a pixel of the number field, whose steps would show as stripes.
  vec2 e = vec2(.006, -.006);
#else
  vec2 e = vec2(.0016, -.0016);
#endif
  return normalize(e.xyy * map(p + e.xyy).d + e.yyx * map(p + e.yyx).d +
                   e.yxy * map(p + e.yxy).d + e.xxx * map(p + e.xxx).d);
}

vec3 linear(vec3 c) { return pow(c, vec3(2.2)); }

// A lamp in the direction c, s large, with soft edges.
float lamp(vec3 d, vec3 c, vec2 s, float soft) {
  vec3 f = normalize(c), u = normalize(cross(f, vec3(0., 1., .01)));
  float k = dot(d, f);
  if (k <= 0.) return 0.;
  vec2 q = abs(vec2(dot(d, u), dot(d, cross(u, f))) / k) - s;
  return smoothstep(soft, -soft, max(q.x, q.y));
}

float shadow(vec3 p, vec3 L) {
  float s = 1., t = .02;
  for (int i = 0; i < 22; i++) {
    float h = map(p + L * t).d;
    s = min(s, 8. * h / t + .02);
    t += clamp(h, .012, .12);
    if (h < .0008 || t > 1.6) break;
  }
  s = clamp(s, 0., 1.);
  return s * s * (3. - 2. * s);
}

float corners(vec3 p, vec3 N) {
  float o = 0., k = 1.;
  for (int i = 1; i < 6; i++) {
    float h = .026 * float(i);
    o += (h - map(p + N * h).d) * k;
    k *= .72;
  }
  return clamp(1. - 3.4 * o, 0., 1.);
}

vec3 toRoom(vec3 v) {
  v.xz = rot(-uTurn.y) * v.xz;
  v.yz = rot(-uTurn.x) * v.yz;
  return v;
}

vec3 toMedal(vec3 v) {
  v.yz = rot(uTurn.x) * v.yz;
  v.xz = rot(uTurn.y) * v.xz;
  return v;
}

vec3 light(vec3 p, vec3 dir, float grain) {
  Hit hit = map(p);
  vec3 base = linear(hit.color), N = normalAt(p);
  float ink = 0.;
#if LOOK != RIPPLES
  // The number is pressed into the flat part.
  if (uNumber.x > .01 && hit.flat_ > .5 && N.z > .6) {
    float x = number(p.xy), e = .006;
    vec2 g = vec2(number(p.xy + vec2(e, 0.)) - number(p.xy - vec2(e, 0.)),
                  number(p.xy + vec2(0., e)) - number(p.xy - vec2(0., e))) /
        (2. * e);
    N = normalize(N + vec3(-g * smoothstep(.014, 0., abs(x)) * .55, 0.));
    ink = smoothstep(grain, -grain, x);
    base = mix(base, linear(uNumberInk), ink);
  }
#endif
  vec3 L = toMedal(normalize(vec3(-.55, .85, .80)));
  float sun = clamp(dot(N, L), 0., 1.);
  float lit = sun > 0. ? shadow(p + N * .022, L) : 0.;
  float open = corners(p, N);
#if LOOK == CUT
  N = normalize(N + vec3(p.xy * .10, 0.));
#endif
  vec3 R = toRoom(reflect(dir, N));
  float sky = .5 + .5 * toRoom(N).y;
  float edge = .04 + .96 * pow(1. - clamp(dot(N, -dir), 0., 1.), 5.);
  float room = .22 + .25 * smoothstep(-.4, 1., R.y) +
      2.2 * lamp(R, vec3(-.55, .75, .75), vec2(.55, .30), .22) +
      .9 * lamp(R, vec3(.95, .15, .45), vec2(.14, .9), .12);
  vec3 dim = mix(vec3(.34, .32, .31), vec3(.60, .61, .62), sky);
  vec3 c = base * (dim * open + sun * lit * vec3(1.16, 1.13, 1.08)) *
      mix(1., .62, METAL);
  c += base * room * uGloss * .55 * open +
      vec3(room) * edge * uGloss * mix(.4, 1., lit) * open * 1.3;
#if LOOK == CUT || LOOK == TWIST
  // Metal shows the room in its own colour: dark floor, bright sky.
#if LOOK == CUT
  float up = R.y * 1.1 - R.x * .75;
  float shine = 1.15 * (.12 +
      .95 * smoothstep(-.35, .25, up) * (1. - .60 * smoothstep(.30, .62, up)) +
      1.25 * smoothstep(.66, .90, up));
#else
  float shine = .20 + .95 * smoothstep(-.25, .9, R.y) +
      1.5 * lamp(R, vec3(-.55, .75, .75), vec2(.55, .30), .35) +
      .8 * lamp(R, vec3(.95, .15, .45), vec2(.2, .9), .2);
#endif
  c += base * shine * .62 * open * mix(.65, 1., lit) * (1. - step(.5, ink));
  c = (1. - exp(-c * 1.25)) * 1.08;
#endif
  c = c / (1. + max(max(c.r, c.g), c.b) * .24) * 1.12;
  return pow(clamp(c, 0., 1.), vec3(1. / 2.2));
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  float scale = .1768 / uZoom / min(uSize.x, uSize.y);
  vec2 uv = (at * 2. - uSize) * vec2(1., -1.) * scale;
  // The rays turn instead of the medal, the light stays with the room.
  vec3 o = vec3(0., 0., 7.5), dir = normalize(vec3(uv, -1.));
  o.yz = rot(uTurn.x) * o.yz;
  o.xz = rot(uTurn.y) * o.xz;
  dir = toMedal(dir);
  o.z += .1 * smoothstep(.2, 1.4, abs(uTurn.x));

  fragColor = vec4(0.);
  float b = dot(o, dir), D = b * b - dot(o, o) + 2.4;
  if (D < 0.) return;
  float t = -b - sqrt(D), end = -b + sqrt(D);
  // The size of half a pixel at the medal.
  float grain = uSoft * scale * 2. * 7.5;
  float near = 1e5, tNear = t;
  bool hit = false;
  for (int i = 0; i < 90; i++) {
    float d = map(o + dir * t).d;
    if (d < near) { near = d; tNear = t; }
    if (d < .0012) { hit = true; break; }
    t += d * .92;
    if (t > end) break;
  }
  // A ray that just misses gives the outline a soft edge.
  float cover = hit ? 1. : 1. - near / (grain * 2.);
  if (cover <= 0.) return;
  fragColor = vec4(light(o + dir * tNear, dir, grain * 2.) * cover, cover);
}
