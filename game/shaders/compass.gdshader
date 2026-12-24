shader_type canvas_item;
// The part of the painted map around the traveller, cut to a circle.
uniform sampler2D map : filter_linear_mipmap, repeat_disable;
uniform vec2 middle = vec2(0.5);
uniform float turn = 0.0;
uniform float reach = 0.27;

void fragment() {
	vec2 p = UV - 0.5;
	float away = length(p) * 2.0;
	float s = sin(-turn), c = cos(-turn);
	vec2 at = middle + mat2(vec2(c, s), vec2(-s, c)) * p * reach * 2.0;
	vec3 paint = texture(map, clamp(at, 0.002, 0.998)).rgb;
	paint = mix(paint, vec3(0.16, 0.08, 0.03), smoothstep(0.72, 1.0, away) * 0.5);
	COLOR = vec4(paint, 1.0 - smoothstep(0.955, 0.975, away));
}
