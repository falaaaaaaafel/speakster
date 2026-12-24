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
