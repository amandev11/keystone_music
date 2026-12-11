#version 460 core
#include <flutter/runtime_effect.glsl>

// setFloat order: 0,1 resolution | 2 time | 3 bass | 4 mid | 5 treble | 6-8 primary | 9-11 secondary
// | 12-14 accent | 15 intensity | 16 speed | 17 beat | 18-33 sixteen spectrum bands (low to high).
uniform vec2 uResolution;
uniform float uTime;
uniform float uBass;
uniform float uMid;
uniform float uTreble;
uniform vec3 uPrimaryColor;
uniform vec3 uSecondaryColor;
uniform vec3 uAccentColor;
uniform float uIntensity;
uniform float uSpeed;
uniform float uBeat;
uniform vec4 uBandsA;
uniform vec4 uBandsB;
uniform vec4 uBandsC;
uniform vec4 uBandsD;

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
             mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float bandAt(int i) {
  int k = i / 4;
  int j = i - k * 4;
  vec4 v = k == 0 ? uBandsA : (k == 1 ? uBandsB : (k == 2 ? uBandsC : uBandsD));
  return j == 0 ? v.x : (j == 1 ? v.y : (j == 2 ? v.z : v.w));
}

// Smoothly interpolated spectrum at x in 0..1 (0 = lowest band).
float spec(float x) {
  float f = clamp(x, 0.0, 1.0) * 15.0;
  int i = int(floor(f));
  int next = i < 15 ? i + 1 : 15;
  return mix(bandAt(i), bandAt(next), smoothstep(0.0, 1.0, fract(f)));
}

vec3 aces(vec3 x) {
  return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

vec3 ramp(float t) {
  t = clamp(t, 0.0, 1.0);
  return t < 0.5 ? mix(uSecondaryColor, uPrimaryColor, t * 2.0)
                 : mix(uPrimaryColor, uAccentColor, (t - 0.5) * 2.0);
}

vec4 finish(vec3 col, vec2 uv) {
  float vig = 1.0 - smoothstep(0.25, 1.4, length(uv - 0.5) * 1.5);
  col *= mix(0.4, 1.0, vig);
  // Touch every uniform so the compiler keeps them all in order (setFloat indexes depend on it).
  float keep = uTime * 1e-7 + uBass + uMid + uTreble + uIntensity + uSpeed + uBeat + dot(uBandsA + uBandsB + uBandsC + uBandsD, vec4(1.0));
  col += (uPrimaryColor + uSecondaryColor + uAccentColor) * keep * 1e-6;
  return vec4(aces(col * 1.1), 1.0);
}

float T() { return uTime * uSpeed; }

const float HALF = 12.0;
const float MAXH = 11.0;

// Column height (in whole cubes) at an integer cell: a radial equaliser (bass in the middle, highs at the
// rim) with ripples that roll outward on the beat and a light terrain wobble.
float colHeight(vec2 c) {
  float r = length(c + 0.5) / (HALF * 1.1);
  float b = spec(r);
  float ripple = 0.5 + 0.5 * sin(T() * 2.2 - length(c) * 0.9);
  float h = b * uIntensity * MAXH * (0.72 + 0.28 * ripple);
  h += uBeat * (1.0 - r) * 2.2 * uIntensity;
  h += 0.7 + 0.5 * vnoise(c * 0.35 + T() * 0.15);
  return floor(clamp(h, 1.0, MAXH + 2.0));
}

vec3 sky(vec3 rd) {
  float g = clamp(rd.y * 0.5 + 0.5, 0.0, 1.0);
  vec3 c = mix(uSecondaryColor * 0.16, vec3(0.01, 0.012, 0.02), g);
  c += uPrimaryColor * 0.10 * pow(1.0 - abs(rd.y), 3.0);
  return c;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uResolution;
  vec2 q = (frag - 0.5 * uResolution) / uResolution.y;
  q.y = -q.y;
  float t = T();

  // Slow orbit, a little push on the beat.
  float a = t * 0.12 + 0.6;
  float dist = 25.0 - uBeat * 1.2;
  vec3 ro = vec3(sin(a) * dist, 15.0 + sin(t * 0.2) * 2.0, cos(a) * dist);
  vec3 target = vec3(0.0, 3.0, 0.0);
  vec3 fw = normalize(target - ro);
  vec3 rt = normalize(cross(vec3(0.0, 1.0, 0.0), fw));
  vec3 up = cross(fw, rt);
  vec3 rd = normalize(fw + (q.x * rt + q.y * up) * 0.95);

  // Voxel traversal (Amanatides & Woo).
  vec3 rdS = vec3(abs(rd.x) < 1e-5 ? 1e-5 : rd.x, abs(rd.y) < 1e-5 ? 1e-5 : rd.y, abs(rd.z) < 1e-5 ? 1e-5 : rd.z);
  vec3 p = floor(ro);
  vec3 stp = sign(rdS);
  vec3 tDelta = abs(1.0 / rdS);
  vec3 tMax = (p + step(0.0, rdS) - ro) / rdS;
  vec3 mask = vec3(0.0);
  bool hit = false;
  float tHit = 0.0;
  float hh = 0.0;
  for (int i = 0; i < 110; i++) {
    if (abs(p.x) <= HALF && abs(p.z) <= HALF && p.y >= 0.0) {
      hh = colHeight(p.xz);
      if (p.y < hh) { hit = true; break; }
    }
    if (p.y > MAXH + 3.0 && stp.y > 0.0) break;
    if (p.y < 0.0 && stp.y < 0.0) break;
    mask = step(tMax, tMax.yzx) * step(tMax, tMax.zxy);
    tHit = min(tMax.x, min(tMax.y, tMax.z));
    tMax += mask * tDelta;
    p += mask * stp;
  }

  vec3 col = sky(rd);
  if (hit) {
    vec3 n = -mask * stp;
    if (dot(mask, vec3(1.0)) < 0.5) n = vec3(0.0, 1.0, 0.0);
    vec3 pos = ro + rdS * tHit;
    vec2 cell = p.xz;
    float r = length(cell + 0.5) / (HALF * 1.1);
    float rel = p.y / (MAXH + 1.0);
    vec3 base = ramp(0.15 + rel * 0.75 + spec(r) * 0.25);
    vec3 l = normalize(vec3(-0.4, 0.9, 0.3));
    float diff = 0.45 + 0.55 * max(dot(n, l), 0.0);
    // Cube edges: a thin dark seam so every voxel reads as its own block.
    vec3 fp = fract(pos);
    vec2 e2 = n.y > 0.5 ? fp.xz : (abs(n.x) > 0.5 ? fp.yz : fp.xy);
    vec2 ed = min(e2, 1.0 - e2);
    float edge = smoothstep(0.0, 0.07, min(ed.x, ed.y));
    float isTop = p.y >= hh - 1.0 ? 1.0 : 0.0;
    float glow = isTop * (0.35 + 0.9 * spec(r) + 0.8 * uBeat);
    col = base * diff * mix(0.35, 1.0, edge) * 0.7;
    col += mix(base, uAccentColor, isTop) * glow * 0.55 * smoothstep(0.0, 0.25, edge);
    // Treble glints on the caps.
    float tw = pow(hash21(cell + floor(t * 7.0)), 18.0) * uTreble * 5.0;
    col += uAccentColor * tw * isTop;
    // Ground tiles stay dim until the music lifts them.
    col *= mix(0.55, 1.0, step(1.5, hh));
    // Fog.
    float fog = 1.0 - exp(-tHit * 0.022);
    col = mix(col, sky(rd), fog);
  }
  fragColor = finish(col, uv);
}
