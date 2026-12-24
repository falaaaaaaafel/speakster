// Shared by every surface: light falls in soft uneven strokes, shadows stay warm and never black.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

float strokes(vec3 place, vec3 normal, float size) {
	vec3 w = pow(abs(normal), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = place * size;
	return texture(brush, p.zy).r * w.x + texture(brush, p.xz).r * w.y + texture(brush, p.xy).r * w.z;
}

float painted(float lit, float stroke) {
	float a = lit + (stroke - 0.5) * 0.30;
	return smoothstep(0.02, 0.34, a) * 0.62 + smoothstep(0.42, 0.78, a) * 0.38;
}

// The city is a painting that lost its colours. Each spring is a place that has them again:
// its position on the ground, its reach and how strongly its edge shines. `bloom` is everywhere.
global uniform vec4 spring_1;
global uniform vec4 spring_2;
global uniform vec4 spring_3;
global uniform vec4 spring_4;
global uniform vec4 spring_5;
global uniform float bloom;

// x: how much colour there is, y: the golden edge of a place that is just waking up.
vec2 alive(vec3 world, float stroke) {
	float ragged = (stroke - 0.5) * 5.0;
	vec2 out_ = vec2(bloom, 0.0);
	vec4 springs[5] = {spring_1, spring_2, spring_3, spring_4, spring_5};
	for (int i = 0; i < 5; i++) {
		vec4 s = springs[i];
		if (s.z > 0.01) {
			float d = distance(world.xz, s.xy) + ragged + max(0.0, world.y - 9.0) * 0.5;
			out_.x = max(out_.x, smoothstep(s.z, s.z - 3.5, d));
			out_.y = max(out_.y, s.w * smoothstep(1.6, 0.0, abs(d - s.z + 1.0)));
		}
	}
	return out_;
}

// What is left without colour: the brown drawing under a painting, on old paper.
vec3 underdrawing(vec3 c) {
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	return mix(vec3(0.19, 0.145, 0.105), vec3(0.72, 0.60, 0.45), smoothstep(0.0, 0.46, l));
}
