shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/paint.gdshaderinc"
// What lies far away is one painting that melts into the air at its edges.
uniform sampler2D painting : source_color, filter_linear_mipmap;
uniform vec4 air : source_color = vec4(0.87, 0.86, 0.82, 1.0);
global uniform float night;
global uniform float evening;

void fragment() {
	vec4 p = texture(painting, UV);
	vec3 c = mix(p.rgb, air.rgb, 0.24);
	c = mix(c, c * vec3(1.05, 0.80, 0.78), evening);
	c = mix(c, c * vec3(0.12, 0.15, 0.28), night);
	c = mix(mix(underdrawing(c), air.rgb, 0.3), c, 0.25 + 0.75 * bloom);
	ALBEDO = c;
	ALPHA = p.a * COLOR.a;
}
