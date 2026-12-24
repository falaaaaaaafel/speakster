shader_type spatial;
render_mode cull_back;
#include "res://shaders/paint.gdshaderinc"
// Everything that stands still: a painting, darkened by hand where houses meet the ground.
uniform sampler2D painting : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float glass = 0.0; // how much the dark panes of a window shine at night
uniform float cut = 0.0; // pictures with holes
uniform float sway = 0.0; // leaves and cloth in the wind
uniform vec4 glow : source_color = vec4(0.0); // lamps at night
global uniform float night;
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (sway > 0.0) {
		float w = sin(TIME * 1.3 + world.x * 0.7 + world.z * 0.9) + 0.5 * sin(TIME * 2.9 + world.x * 1.9);
		VERTEX += vec3(w, w * 0.25, w * 0.7) * sway * UV2.x;
	}
}

void fragment() {
	vec4 p = texture(painting, UV);
	if (cut > 0.0) {
		ALPHA = p.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	vec3 c = p.rgb * COLOR.rgb * 2.0;
	// The same painting twice at another size hides that it repeats.
	float stroke = strokes(world, facing, 0.11);
	c *= 0.90 + 0.20 * stroke;
	vec2 life = alive(world, stroke);
	// Without colour the drawing would exaggerate every shaded side, so it hears less of them.
	vec3 plain = p.rgb * mix(vec3(0.5), COLOR.rgb, 0.45) * 2.0 * (0.90 + 0.20 * stroke);
	vec3 drawing = underdrawing(plain);
	if (life.x < 0.99) {
		drawing *= hatched(world, facing, stroke);
	}
	ALBEDO = mix(drawing, c, life.x);
	EMISSION = vec3(1.0, 0.72, 0.30) * life.y * 1.4 + glow.rgb * glow.a * (0.15 + night * 2.4) * life.x;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (glass > 0.0) {
		float pane = smoothstep(0.30, 0.10, max(p.r, p.g)) * p.a;
		float lit = step(0.35, fract(sin(floor(COLOR.a * 255.0) * 12.9) * 43.7));
		EMISSION += vec3(1.0, 0.66, 0.28) * pane * glass * night * lit * 1.5 * life.x;
		ALBEDO += vec3(0.10, 0.15, 0.20) * pane * (1.0 - night) * life.x;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float lit = painted(dot(NORMAL, LIGHT) * 0.85 + 0.06, strokes(world, facing, 0.35)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
