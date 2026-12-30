// CPU-free particles: MODEL_MATRIX columns carry velocity, (birth, life, size), (gravity, spin, stretch).
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;
uniform float now = 0.0;
void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz; vec3 b = MODEL_MATRIX[1].xyz; vec3 g = MODEL_MATRIX[2].xyz; vec3 o = MODEL_MATRIX[3].xyz;
	float a = now - b.x; float k = a / b.y;
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0, -9999.0, 0.0); }
	else {
		float dr = (1.0 - exp(-a * 2.2)) / 2.2; vec3 p = o + v * dr; p.y += -g.x * a * a; if (p.y < 0.06) p.y = 0.06;
		float s = sin(a * g.y + b.x * 40.0), c = cos(a * g.y + b.x * 40.0); vec3 q = VERTEX; q.xz = mat2(vec2(c, s), vec2(-s, c)) * q.xz; q.xy = mat2(vec2(c, s), vec2(-s, c)) * q.xy;
		p += q * b.z * (1.0 - k * k); VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	}
}
void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * 1.3; }
