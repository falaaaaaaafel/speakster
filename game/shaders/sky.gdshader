shader_type sky;
// A painted sky for the day and one for the evening, mirrored so that no seam shows.
uniform sampler2D day : source_color, repeat_enable, filter_linear;
uniform sampler2D dusk : source_color, repeat_enable, filter_linear;
global uniform float night;
global uniform float evening;
global uniform float bloom;

void sky() {
	float turn = atan(EYEDIR.x, EYEDIR.z) / TAU + 0.63;
	float u = abs(fract(turn * 2.0 + TIME * 0.0006) * 2.0 - 1.0) * 0.96 + 0.02;
	float v = 1.0 - clamp(EYEDIR.y * 1.15 + 0.06, 0.02, 0.98);
	vec3 c = mix(texture(day, vec2(u, v)).rgb, texture(dusk, vec2(u, v)).rgb, evening);
	float top = smoothstep(0.55, 1.0, EYEDIR.y);
	c = mix(c, mix(vec3(0.36, 0.55, 0.75), vec3(0.45, 0.36, 0.52), evening), top);
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(mix(vec3(0.40, 0.34, 0.27), vec3(0.90, 0.83, 0.70), l), c, 0.2 + 0.8 * bloom);
	vec3 dark = c * vec3(0.10, 0.13, 0.26);
	float star = step(0.9975, fract(sin(dot(floor(EYEDIR.xz / (EYEDIR.y + 0.3) * 90.0), vec2(12.98, 78.2))) * 43758.5)) * smoothstep(0.1, 0.4, EYEDIR.y);
	COLOR = mix(c, dark + star * 0.7, night);
}
