shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
// Colours come in numbered slots, so one body can wear anything.
uniform vec3 palette[16] : source_color;
uniform bool single = false; // one colour for things that somebody wears
uniform float own_life = 0.0; // the traveller and the companion never lose their colours
uniform int skin_slot = 0;
uniform int brow_slot = -1;
uniform int eye_slot = -1;
uniform int hair_slot = -1;
uniform bool veiled = false; // the hair is under a scarf
uniform bool woman = true;
uniform float mouth = 0.0; // how far it is open
uniform float smile = 0.5;
uniform float blink = 0.0;
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = VERTEX;
	facing = NORMAL;
	if (veiled && !single && int(UV.x * 16.0) == hair_slot) {
		VERTEX = vec3(0.0); // folded away
	} else if (veiled && !single) { // the chest steps back, or buttons would look through the scarf
		VERTEX -= NORMAL * 0.02 * smoothstep(1.08, 1.16, VERTEX.y) * smoothstep(1.46, 1.40, VERTEX.y);
	}
}

// The face is drawn by hand on the head: the body itself only has two dark squares for eyes.
vec3 face(vec3 skin, vec2 p) {
	vec3 brow = palette[max(brow_slot, 0)], iris = palette[max(eye_slot, 0)];
	vec2 q = vec2(abs(p.x), p.y);
	vec3 c = skin;
	float cheek = exp(-dot(q - vec2(0.56, -0.44), q - vec2(0.56, -0.44)) * 22.0);
	c = mix(c, vec3(0.80, 0.30, 0.24), cheek * (woman ? 0.26 : 0.14));
	c = mix(c, skin * 0.72, exp(-dot((p - vec2(0.0, -0.585)) * vec2(4.6, 13.0), (p - vec2(0.0, -0.585)) * vec2(4.6, 13.0))) * 0.55);
	// Eyes: the white, the iris with a light in it, and the line of the lashes.
	vec2 e = q - vec2(0.455, 0.005);
	float lid = 0.118 * (1.0 - blink) * (1.0 - pow(abs(e.x) / 0.195, 2.0));
	float low = -0.070 * (1.0 - blink) * (1.0 - pow(abs(e.x) / 0.195, 2.0));
	float inside = smoothstep(0.012, -0.012, e.y - lid) * smoothstep(-0.012, 0.012, e.y - low) * step(abs(e.x), 0.195);
	vec3 eye = mix(vec3(0.90, 0.86, 0.80), iris * 2.2 + vec3(0.05, 0.03, 0.02), smoothstep(0.100, 0.085, length(e - vec2(0.0, 0.018))));
	eye = mix(eye, vec3(0.02), smoothstep(0.050, 0.038, length(e - vec2(0.0, 0.018))));
	eye = mix(eye, vec3(1.0), smoothstep(0.030, 0.018, length(vec2(p.x < 0.0 ? -e.x : e.x, e.y) - vec2(-0.035, 0.055))));
	eye *= 0.72 + 0.28 * smoothstep(0.10, 0.02, e.y);
	c = mix(c, eye, inside);
	float lash = woman ? 0.026 : 0.017;
	float line = smoothstep(lash, lash * 0.4, abs(e.y - lid - 0.006)) * step(abs(e.x), woman ? 0.225 : 0.195);
	c = mix(c, vec3(0.05, 0.028, 0.02), line * 0.92);
	c = mix(c, skin * 0.70, smoothstep(0.020, 0.0, abs(e.y - lid - 0.062)) * step(abs(e.x), 0.17) * 0.6);
	// Brows, a soft arch.
	float arch = 0.262 + (woman ? 0.045 : 0.022) - 1.1 * pow(q.x - 0.50, 2.0);
	float thick = (woman ? 0.026 : 0.042) * smoothstep(0.80, 0.52, q.x);
	c = mix(c, brow, smoothstep(thick + 0.012, thick - 0.006, abs(p.y - arch)) * smoothstep(0.20, 0.27, q.x) * step(q.x, 0.76) * 0.92);
	// Lips.
	float wide = (woman ? 0.235 : 0.245) + smile * 0.02 - mouth * 0.05;
	float u = clamp(q.x / wide, 0.0, 1.0);
	float middle = -0.785 + smile * 0.055 * u * u;
	float upper = middle + mouth * 0.035 + (woman ? 0.058 : 0.036) * (1.0 - u * u) * (0.80 + 0.35 * smoothstep(0.0, 0.32, u));
	float lower = middle - mouth * 0.085 - (woman ? 0.076 : 0.054) * (1.0 - u * u);
	float lips = smoothstep(0.014, -0.006, p.y - upper) * smoothstep(-0.014, 0.006, p.y - lower) * step(q.x, wide);
	vec3 lip = woman ? mix(skin * 0.80, vec3(0.62, 0.13, 0.14), 0.62) : mix(skin * 0.78, vec3(0.50, 0.16, 0.13), 0.34);
	c = mix(c, lip * (p.y > middle ? 0.86 : 1.06), lips);
	float open = mouth * 0.05 * (1.0 - u * u) + 0.008;
	c = mix(c, vec3(0.13, 0.03, 0.03), smoothstep(open + 0.010, open - 0.002, abs(p.y - middle + mouth * 0.02)) * smoothstep(wide * 1.12, wide * 0.92, q.x) * 0.85);
	return c;
}

void fragment() {
	int slot = single ? 0 : int(UV.x * 16.0);
	vec3 colour = palette[slot];
	if (!single && UV2.x < 4.0 && (slot == skin_slot || slot == brow_slot || slot == eye_slot)) {
		colour = face(palette[skin_slot], UV2);
	}
	float s = strokes(place, normalize(facing), 0.9);
	ALBEDO = colour * (0.90 + 0.20 * s);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO *= mix(1.0, 0.55, edge * 0.8);
	float life = max(own_life, alive(NODE_POSITION_WORLD, 0.5).x);
	// Clothes stay just different enough from skin that nobody looks like a bare statue.
	ALBEDO = mix(mix(underdrawing(ALBEDO), ALBEDO, 0.30), ALBEDO, life);
}

void light() {
	float stroke = strokes(place.zxy, normalize(facing).zxy, 0.7);
	float lit = painted(dot(NORMAL, LIGHT) * 0.5 + 0.35, stroke) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
