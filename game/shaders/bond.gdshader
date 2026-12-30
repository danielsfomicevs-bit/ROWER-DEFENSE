// A drawn bond. COLOR = element A, custom.rgb = element B, custom.a: 0..1 flash, <0 severed.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, depth_test_disabled;
global uniform float beat;
uniform vec3 ink_a : source_color = vec3(0.2, 0.9, 0.9); uniform vec3 ink_b : source_color = vec3(1.0);
uniform int pattern = 0; uniform float ignite = 0.0;
varying vec4 cu; varying float len;
void vertex() { cu = INSTANCE_CUSTOM; len = length(MODEL_MATRIX[0].xyz); }
float h(float x) { return fract(sin(x * 91.7) * 4375.5); }
void fragment() {
	float x = UV.x * len; float y = UV.y * 2.0 - 1.0; float t = TIME;
	float cut = step(cu.a, -0.001); float fl = max(cu.a, 0.0);
	float w1 = (h(floor(x * 5.0 + floor(t * 14.0) * 3.0)) - 0.5) * (0.16 + fl * 0.7);
	float line = 0.0; float yy = y;
	if (pattern == 1) { yy = y + sin(x * 9.0 - t * 7.0) * 0.17; line = smoothstep(0.17, 0.08, abs(yy)); line += smoothstep(0.1, 0.03, length(vec2(fract(x * 1.5 - t) - 0.5, (y - 0.32) * 0.8))); }
	else if (pattern == 2) { float b = 0.10 + 0.10 * pow(0.5 + 0.5 * sin(x * 3.2 - t * 8.0), 4.0); line = smoothstep(b + 0.05, b, abs(y + sin(x * 2.3) * 0.12)); }
	else if (pattern == 3) { float s = h(floor(x * 12.0) + floor(t * 20.0)); line = step(abs(y), 0.05 + s * s * 0.32); }
	else if (pattern == 4) { float s = sin(x * 6.0 - t * 4.0) * 0.24; line = smoothstep(0.1, 0.04, abs(y - s)) + smoothstep(0.1, 0.04, abs(y + s)); }
	else if (pattern == 5) { line = smoothstep(0.08, 0.03, abs(y)); vec2 g = vec2(fract(x * 1.1 - t * 0.4) - 0.5, y * 0.55); line += smoothstep(0.03, 0.0, abs(abs(g.x) * 0.45 + abs(g.y) - 0.17)); }
	else { line = smoothstep(0.13, 0.06, abs(y + w1)); }
	vec3 el = mix(COLOR.rgb, cu.rgb, smoothstep(0.35, 0.65, UV.x));
	float halo = exp(-abs(y) * 3.4) * (0.55 + 0.3 * beat + fl * 1.3 + ignite * 0.8) * (1.0 - abs(y));
	vec3 c = el * halo + mix(mix(ink_a, ink_b, 0.5 + 0.5 * sin(x * 2.0 - t * 5.0)), el, 0.4) * min(line, 1.0) * (0.72 + fl * 1.8) + vec3(1.0, 0.4, 0.1) * ignite * line;
	float gap = step(0.5, fract(x * 1.6)) * step(0.6, h(floor(t * 9.0)));
	c = mix(c, vec3(0.5, 0.06, 0.1) * line * gap, cut);
	ALBEDO = c; ALPHA = 1.0;
}
