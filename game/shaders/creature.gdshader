// Toon creature. INSTANCE_CUSTOM: x hit flash, y phase, z walk amount, w ghost/disabled.
shader_type spatial;
render_mode unshaded, cull_back;
global uniform float trip;
global uniform float beat;
uniform float fly = 0.0;
uniform float gait = 9.0;
uniform float sway = 0.05;
uniform vec3 rim : source_color = vec3(0.4, 0.9, 1.0);
varying flat vec4 cust;
varying vec3 wn;
varying float glow;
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
	cust = INSTANCE_CUSTOM;
	float limb = COLOR.a < 0.6 ? COLOR.a * 2.0 : 0.0;
	glow = COLOR.a > 0.8 ? 1.0 : 0.0;
	VERTEX = deform(VERTEX, limb, cust, TIME);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn);
	float l = dot(n, normalize(vec3(-0.45, 0.8, 0.5)));
	// halftone dots break up the terminator like cheap y2k print
	vec2 g = fract(FRAGCOORD.xy / 5.0) - 0.5;
	float dots = (0.36 - length(g)) * 0.5;
	float band = l + dots * 0.7;
	float k = band > 0.35 ? 1.12 : (band > -0.1 ? 0.78 : 0.46);
	vec3 shadow_tint = mix(vec3(0.55, 0.35, 1.0), vec3(1.0), clamp(k, 0.0, 1.0));
	vec3 c = COLOR.rgb * COLOR.rgb * k * shadow_tint * 1.15;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.5);
	c += rim * step(0.42, f) * 0.55 * step(-0.2, n.y);
	c = mix(c, COLOR.rgb * COLOR.rgb * 1.35, glow);
	c = mix(c, vec3(1.0, 0.95, 0.85), clamp(cust.x, 0.0, 1.0));
	float grey = dot(c, vec3(0.35));
	c = mix(c, vec3(grey * 0.6, grey * 0.5, grey), clamp(cust.w, 0.0, 1.0));
	ALBEDO = c;
}
