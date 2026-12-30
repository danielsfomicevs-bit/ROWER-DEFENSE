// The trip itself: breathing warp, chromatic split, pixel-sort smear, print dither. Scales with trip, decays with sanity.
shader_type canvas_item;
global uniform float trip; global uniform float beat; global uniform float sane;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float shock = 0.0; uniform float smear = 1.0; uniform vec3 edge : source_color = vec3(0.3, 0.0, 0.4);
void fragment() {
	vec2 uv = SCREEN_UV; vec2 c = uv - 0.5; float t = TIME; float bad = 1.0 - sane; float am = trip * 0.6 + bad * 0.8;
	uv += vec2(sin(uv.y * 11.0 + t * 1.3), cos(uv.x * 9.0 + t * 1.1)) * 0.0022 * am;
	uv -= c * (beat * 0.004 * trip + shock * 0.05 * sin(length(c) * 26.0 - t * 22.0) * 0.4);
	float cl = floor(uv.x * 150.0); float hs = fract(sin(cl * 12.99 + floor(t * 7.0)) * 43758.5);
	uv.y += step(0.988 - 0.05 * shock - 0.012 * bad, hs) * 0.02 * am;
	float s = (0.0011 + 0.006 * shock + 0.0035 * bad * bad) * (0.4 + trip) * (0.3 + 3.0 * dot(c, c));
	vec3 o = vec3(texture(screen, uv + c * s * 6.0).r, texture(screen, uv).g, texture(screen, uv - c * s * 6.0).b);
	if (smear > 0.5) {
		float ln = 0.010 + 0.05 * fract(sin(cl * 78.2) * 917.1) * am;
		for (int i = 1; i <= 4; i++) { float k = float(i) / 4.0; vec3 q = texture(screen, uv + vec2(0.0, -ln * k)).rgb; float l = max(q.r, max(q.g, q.b)); o = max(o, q * smoothstep(0.72, 0.98, l) * (1.0 - k) * 0.55 * am); }
	}
	vec2 px = floor(FRAGCOORD.xy / 2.0); float di = fract(dot(mod(px, 4.0), vec2(0.5, 0.25)) + fract(px.x * 0.5) * 0.25) - 0.5;
	o += di * 0.035;
	float v = dot(c, c) * 1.9; o = mix(o, edge * (0.15 + 0.5 * bad), smoothstep(0.32, 1.05, v + bad * 0.22 * (1.0 + 0.4 * sin(t * 3.0))));
	COLOR = vec4(o, 1.0);
}
