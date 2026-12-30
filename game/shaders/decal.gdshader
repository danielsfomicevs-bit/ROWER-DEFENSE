// Flat ground marks. custom.x kind: 0 shockwave 1 range ring 2 blob shadow 3 target reticle. custom.y progress/validity.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
varying vec4 cu;
void vertex() { cu = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float an = atan(p.y, p.x); float a = 0.0; vec3 c = COLOR.rgb; float k = cu.y;
	if (cu.x < 0.5) { float th = 0.16 * (1.0 - k); float sp = 0.07 * abs(sin(an * 11.0)) ; float R = mix(0.1, 0.92, 1.0 - (1.0 - k) * (1.0 - k)); a = smoothstep(th + sp, 0.0, abs(r - R + sp)) * (1.0 - k) * 1.3; a += (1.0 - k) * 0.25 * step(r, R); }
	else if (cu.x < 1.5) { float ds = step(0.35, fract(an * 6.366 + TIME * 0.5)); a = smoothstep(0.035, 0.01, abs(r - 0.965)) * ds + 0.13 * step(r, 0.97); }
	else if (cu.x < 2.5) { a = smoothstep(1.0, 0.35, r) * 0.55; }
	else { float s = abs(sin(an * 2.0 + TIME * 2.0)); a = smoothstep(0.05, 0.02, abs(r - 0.9)) + smoothstep(0.5, 0.9, r) * step(r, 0.9) * 0.4 + step(0.985, s) * step(0.55, r) * step(r, 0.9) + 0.12 * step(r, 0.9); }
	ALBEDO = c; ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
