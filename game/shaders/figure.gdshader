shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/paint.gdshaderinc"
// Photographs of people in the light of an oil painting. Masks say what is skin, cloth and hair,
// so that a traveller can have any colour and any cloth.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D mask : filter_linear_mipmap, hint_default_black;
uniform bool flesh = false; // the head: light goes a little way into it
uniform bool holes = false; // hair and lashes
uniform float oil = 0.35; // 0: a photograph, 1: thick paint
uniform float own_life = 0.0; // the traveller and the companion never lose their colours

uniform vec4 skin_dye = vec4(1.0, 1.0, 1.0, 0.0); // how much lighter each colour gets; w: on
uniform vec4 second_dye = vec4(0.0); // upper clothes, or a veil
uniform vec4 third_dye = vec4(0.0); // lower clothes, or hair
uniform float second_light = 0.2; // how light this cloth is on the photograph
uniform float third_light = 0.2;
uniform sampler2D second_weave : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D third_weave : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform vec2 second_size = vec2(0.0); // how often the pattern repeats on the picture, 0 for plain cloth
uniform vec2 third_size = vec2(0.0);
uniform vec3 sleeves = vec3(1.0, 0.0, 0.0); // some arms lie on their side on the picture
uniform vec3 second_thread = vec3(1.0);
uniform vec3 third_thread = vec3(1.0);

varying float gold;

vec3 dyed(vec3 goal, float l, float own) {
	return goal * mix(1.0, clamp(l / own, 0.16, 2.4), 0.88);
}

void fragment() {
	vec4 t = texture(picture, UV);
	vec3 c = t.rgb;
	float shine = 0.0;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 part = texture(mask, UV).rgb;
	c = mix(c, c * skin_dye.rgb, part.r * skin_dye.w);
	c = mix(c, dyed(second_dye.rgb, l, second_light), part.g * second_dye.w);
	c = mix(c, dyed(third_dye.rgb, l, third_light), part.b * third_dye.w);
	if (second_size.x > 0.0) {
		vec2 lie = abs(UV.x - 0.5) > sleeves.x && UV.y > sleeves.y && UV.y < sleeves.z ? UV.yx : UV;
		vec3 w = texture(second_weave, lie * second_size).rgb * part.g;
		c = mix(c, dyed(second_thread, l, second_light), w.r);
		c = mix(c, c * 0.25, w.b * 0.8);
		shine = max(shine, w.g);
	}
	if (third_size.x > 0.0) {
		vec3 w = texture(third_weave, UV * third_size).rgb * part.b;
		c = mix(c, dyed(third_thread, l, third_light), w.r);
		c = mix(c, c * 0.25, w.b * 0.8);
		shine = max(shine, w.g);
	}
	float s = texture(brush, UV * 3.1).r;
	l = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(c, mix(vec3(l), c, 1.14) * vec3(1.05, 0.99, 0.90) * (0.86 + 0.28 * s), oil);
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	c *= 1.0 - edge * 0.30 * oil;
	float life = max(own_life, alive(NODE_POSITION_WORLD, 0.5).x);
	// Without colour people stay just warm enough that nobody looks like a statue.
	ALBEDO = mix(mix(underdrawing(c), c, 0.30), c, life);
	if (holes) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.40;
	}
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = holes ? 0.0 : 1.0;
	// On every head the eyeball lies at the same place of the picture, and it is wet.
	float eye = flesh ? smoothstep(0.075, 0.055, distance(UV, vec2(0.262, 0.930))) : 0.0;
	ROUGHNESS = mix(flesh ? 0.74 : (holes ? 0.82 : 0.985), 0.12, eye);
	ROUGHNESS = mix(ROUGHNESS, 0.30, shine);
	METALLIC = 0.0;
	SPECULAR = 0.25;
	gold = shine;
}

void light() {
	float stroke = texture(brush, UV * 2.3).r;
	float turned = dot(NORMAL, LIGHT);
	float plain = clamp(turned * 0.78 + 0.22, 0.0, 1.0);
	float lit = mix(plain, painted(turned * 0.5 + 0.35, stroke), oil * (flesh ? 0.35 : 0.75));
	// Skin glows red where the light just ends.
	vec3 soft = flesh ? mix(vec3(lit), vec3(clamp(turned * 0.68 + 0.32, 0.0, 1.0), lit, lit * 0.95), 0.40) : vec3(lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * soft * ATTENUATION / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float tight = mix(220.0, 9.0, ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR * pow(max(dot(NORMAL, h), 0.0), tight) * (1.0 - ROUGHNESS) * mix(0.45, 0.9, gold) * ATTENUATION;
}
