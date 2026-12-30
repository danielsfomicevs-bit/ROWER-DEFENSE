// Inverted-hull ink line, constant on-screen width.
shader_type spatial;
render_mode unshaded, cull_front;
global uniform float trip;
global uniform float beat;
uniform float fly = 0.0;
uniform float gait = 9.0;
uniform float sway = 0.05;
uniform float width = 0.0045;
uniform vec3 ink : source_color = vec3(0.04, 0.01, 0.07);
vec3 deform(vec3 v, float limb, vec4 c, float t) {
	float ph = c.y * 6.283;
	float s = sin(t * gait + ph + v.z * 4.0 + (v.x > 0.0 ? 3.14 : 0.0));
	v.z += s * limb * 0.26 * c.z * (1.0 - fly);
	v.y += max(0.0, cos(t * gait + ph + v.z * 4.0 + (v.x > 0.0 ? 3.14 : 0.0))) * limb * 0.2 * c.z * (1.0 - fly);
	v.y += sin(t * gait * 1.4 + ph) * limb * abs(v.x) * 0.55 * fly;
	float h = max(v.y, 0.0);
	v.x += sin(t * 2.1 + ph + h * 2.2) * h * sway * (1.0 + trip);
	v.z += cos(t * 1.7 + ph + h * 1.9) * h * sway * 0.8;
	v *= 1.0 + 0.03 * sin(t * 3.0 + ph) + beat * 0.03;
	return v;
}
void vertex() {
	float limb = COLOR.a < 0.6 ? COLOR.a * 2.0 : 0.0;
	vec3 v = deform(VERTEX, limb, INSTANCE_CUSTOM, TIME);
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec2 n = normalize((PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xy + vec2(1e-5));
	p.xy += n * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * width * p.w;
	POSITION = p;
}
void fragment() { ALBEDO = ink; }
