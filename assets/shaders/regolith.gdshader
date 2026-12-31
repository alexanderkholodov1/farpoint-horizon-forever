shader_type spatial;
// The Moon's ground seen from a lander. The shape and the light come from the mesh (NASA's LOLA heights and the
// sunlight baked into its vertex colours, scripts/flight/terrain.gd). What LOLA's grid is too coarse to hold, the
// small craters and the grain of the regolith, is drawn here: OUR OWN detail, made by a formula and not measured,
// so the ground reads as ground at the scale of a lander. It changes how the surface looks, never its heights.
#include "res://assets/shaders/noise.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.82, 0.8, 0.77);   // the regolith's grey, a little warm
varying vec3 mp;
varying vec3 mn;
varying vec3 vcol;

void vertex() {
	mp = VERTEX;       // metres
	mn = NORMAL;
	vcol = COLOR.rgb;
}

// Bowl-shaped craters with a raised rim, one at most in each cell of a grid `cell` metres wide: their height (x) and
// its slope along the ground (y, z), worked out together. Measuring the slope from three heights drew each crater three
// times, and Direct3D took 4 s to compile it (issue #21).
vec3 craters(vec2 p, float cell, float seed) {
	vec2 g = floor(p / cell);
	vec3 h = vec3(0.0);
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 c = g + vec2(float(i), float(j));
			vec2 to = p - (c + vec2(hash13(vec3(c, seed)), hash13(vec3(c, seed + 3.1)))) * cell;
			float sz = hash13(vec3(c, seed + 11.3));
			float rad = cell * (0.06 + 0.3 * sz * sz);   // many small ones, few large
			float len = max(length(to), 1e-4);
			float d = len / rad;
			float here = step(0.66, hash13(vec3(c, seed + 7.7))) * step(d, 1.7);   // most cells are bare ground
			float inside = step(d, 1.0);
			float k = (d - 1.0) * 4.5;
			float rim = 0.3 * exp(-k * k);
			h += here * 0.22 * vec3((rim - inside * (1.0 - d * d)) * rad, (inside * 2.0 * d - 9.0 * k * rim) * to / len);
		}
	}
	return h;
}

// The fbm() of noise.gdshaderinc on a plane (its z at 0), with its slope: x the height, y and z the slope.
vec3 rough(vec2 p, float scale) {
	vec3 v = vec3(0.0);
	float a = 0.5;
	for (int k = 0; k < 5; k++) {
		vec2 q = p * scale;
		vec2 i = floor(q);
		vec2 f = q - i;
		vec2 u = f * f * (3.0 - 2.0 * f);
		vec2 du = 6.0 * f * (1.0 - f) * scale;
		float n00 = hash13(vec3(i, 0.0));
		float n10 = hash13(vec3(i + vec2(1.0, 0.0), 0.0));
		float n01 = hash13(vec3(i + vec2(0.0, 1.0), 0.0));
		float both = n00 - n10 - n01 + hash13(vec3(i + 1.0, 0.0));
		v += a * vec3(n00 + (n10 - n00) * u.x + (n01 - n00) * u.y + both * u.x * u.y, du * (vec2(n10, n01) - n00 + both * u.yx));
		scale *= 2.03;
		a *= 0.5;
	}
	return v;
}

// The height of the detail (x) and its slope (y, z).
vec3 relief(vec2 p) {
	// shallow: at the pole the Sun grazes the ground, so a little relief already throws long shade
	return craters(p, 70.0, 1.0) * 0.4 + craters(p, 19.0, 5.0) * 0.35 + craters(p, 6.0, 9.0) * 0.3 + (rough(p, 0.6) - vec3(0.5, 0.0, 0.0)) * 0.025;
}

void fragment() {
	vec2 p = mp.xz;
	float fade = 1.0 - smoothstep(180.0, 1400.0, length(VERTEX));   // the detail fades with distance (no shimmer)
	vec3 r = relief(p);
	vec3 n = normalize(mn + vec3(-r.y, 0.0, -r.z) * fade);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float grain = 0.88 + 0.24 * vnoise(vec3(p * 2.2, 3.0));
	float soil = 0.92 + 0.16 * fbm(vec3(p * 0.05, 9.0));        // fresh and old ground, lighter and darker
	ALBEDO = vcol * tint * mix(1.0, grain, fade) * soil * (1.0 + clamp(r.x, -1.0, 0.3) * 0.08 * fade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
