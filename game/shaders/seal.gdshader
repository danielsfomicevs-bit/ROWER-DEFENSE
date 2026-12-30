// The awakened area of a closed sigil. UV.y = 0 centre..1 edge (nested polygons), UV2 = local metres.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
global uniform float beat; global uniform float trip;
uniform vec3 el : source_color; uniform vec3 ink : source_color; uniform float charge = 0.0; uniform float flash = 0.0; uniform float born = 0.0; uniform float eye = 0.55;
void fragment() {
	float r = UV.y; float t = TIME; vec2 p = UV2; float an = atan(p.y, p.x); float len = length(p); float rdy = step(0.999, charge);
	float a = 0.24 + 0.16 * charge;
	float poly = abs(fract(r * 4.0 - t * (0.25 + charge * 0.9)) - 0.5); float nest = smoothstep(0.36, 0.46, poly) * (0.26 + 0.35 * charge);
	float rays = smoothstep(0.5, 1.0, sin(an * 14.0 + sin(len * 5.0 - t * 2.0) * 1.4)) * smoothstep(0.55, 0.95, r) * 0.5;
	float ticks = step(0.62, r) * step(r, 0.72) * step(0.5, fract(an * 5.73 + t * 0.35)) * step(0.4, fract(an * 1.91 - t * 0.2)) * 0.55;
	float edge = smoothstep(0.93, 1.0, r) * 0.7;
	vec3 c = el * (0.7 + 0.5 * nest); a += nest + rays * 0.5 + ticks + edge * 0.5; c = mix(c, ink, ticks * 0.7);
	// the eye opens with charge
	float op = mix(0.15, 0.66, charge) * eye; vec2 e = p / eye; float lid = abs(p.y) + (p.x * p.x) / (eye * eye) * op * 0.9 - op; float ins = smoothstep(0.02, -0.02, lid) * step(abs(p.x), eye * 1.05);
	float ir = length(p) / (eye * 0.52); float sp = step(0.0, sin(an * 3.0 + ir * 9.0 - t * (3.0 + rdy * 6.0)));
	vec3 ic = mix(vec3(1.0, 0.96, 0.85), vec3(0.03, 0.0, 0.06), smoothstep(1.12, 1.04, ir)); ic = mix(ic, mix(el, el * 0.25, sp), smoothstep(0.98, 0.92, ir)); ic = mix(ic, vec3(0.02, 0.0, 0.04), smoothstep(0.36, 0.3, ir));
	float rim = smoothstep(0.09, 0.03, abs(lid)) * step(abs(p.x), eye * 1.12);
	c = mix(c, ink, rim); a = max(a, rim * 0.9); c = mix(c, ic, ins); a = max(a, ins);
	c += el * rdy * (0.25 + 0.35 * sin(t * 9.0)) * (1.0 - ins); a += rdy * 0.18;
	c = mix(c, vec3(1.0), flash * 0.8); a = mix(a, 1.0, flash * 0.75);
	float open = clamp(born * 2.4, 0.0, 1.0); a *= smoothstep(1.0 - open - 0.02, 1.0 - open + 0.08, 1.02 - r * 0.0 - (1.0 - r));
	ALBEDO = c; ALPHA = clamp(a, 0.0, 0.94);
}
