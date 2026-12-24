shader_type spatial;
render_mode cull_back;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D painting : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float night;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(world.z * 0.5 + TIME * 0.8) * 0.03 + sin(world.x * 0.8 - TIME) * 0.02;
}

void fragment() {
	vec2 p = world.xz * 0.11;
	vec3 a = texture(painting, p + vec2(0.0, TIME * 0.018)).rgb;
	vec3 b = texture(painting, p * vec2(-0.63, 0.71) + vec2(TIME * 0.007, TIME * 0.022)).rgb;
	vec3 river = mix(vec3(0.21, 0.42, 0.42), vec3(0.10, 0.17, 0.30), night);
	float ripple = dot(a + b, vec3(0.333)) * 0.5;
	vec3 c = river * (0.55 + ripple * 1.7);
	float life = alive(world, ripple).x;
	ALBEDO = mix(underdrawing(c * 1.2), c, life);
	float glint = smoothstep(0.52, 0.72, max(a.b, b.b)) * (0.8 + 0.2 * sin(TIME * 2.0 + world.x * 3.0));
	float far = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 sky = mix(vec3(0.95, 0.86, 0.72), vec3(0.30, 0.30, 0.50), night);
	EMISSION = mix(underdrawing(sky), sky, life) * (glint * 0.55 + far * 0.35);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
