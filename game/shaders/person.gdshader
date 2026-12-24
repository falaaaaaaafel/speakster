shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
// Colours come in numbered slots, so one body can wear anything.
uniform vec3 palette[16] : source_color;
uniform bool single = false; // one colour for things that somebody wears
uniform float own_life = 0.0; // the traveller and the companion never lose their colours
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = VERTEX;
	facing = NORMAL;
}

void fragment() {
	int slot = single ? 0 : int(UV.x * 16.0);
	vec3 colour = palette[slot];
	float s = strokes(place, normalize(facing), 0.9);
	ALBEDO = colour * (0.90 + 0.20 * s);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO *= mix(1.0, 0.55, edge * 0.8);
	float life = max(own_life, alive(NODE_POSITION_WORLD, 0.5).x);
	ALBEDO = mix(underdrawing(ALBEDO), ALBEDO, life);
}

void light() {
	float stroke = strokes(place.zxy, normalize(facing).zxy, 0.7);
	float lit = painted(dot(NORMAL, LIGHT) * 0.5 + 0.35, stroke) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
