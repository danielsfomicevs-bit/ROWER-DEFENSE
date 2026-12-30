// The world skin: pixel-sorted drips, scribbled circles, the raw road, and the spiral void past the edge.
shader_type spatial;
render_mode unshaded, cull_back;
global uniform float trip; global uniform float beat; global uniform float hue; global uniform float sane;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D road : repeat_disable, filter_linear;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
uniform vec2 core = vec2(0.0, 5.0); uniform int skin = 0; uniform vec3 flood = vec3(0.0);
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
float n(vec2 p) { return texture(noise, p / 64.0).r; }
void fragment() {
	float t = TIME;
	vec2 p = w;
	p += vec2(sin(p.y * 0.9 + t * 0.5), cos(p.x * 0.8 + t * 0.4)) * 0.10 * trip;
	// pixel-sort: quantised columns that melt downwards by a per-column length
	float col = floor(w.x * 9.0);
	float len = n(vec2(col * 1.7, 3.0)) * 0.9 + n(vec2(col * 0.31, 9.0)) * 1.6;
	vec2 q = vec2(floor(p.x * 9.0) / 9.0, p.y - len * (0.8 + 0.5 * sin(t * 0.25 + col)));
	float a = n(q * vec2(5.0, 2.2) + n(q * 2.0 + t * 0.12) * 5.0);
	float b = n(q * vec2(9.0, 1.3) + 20.0 - t * 0.2);
	vec3 c = mix(c0 * 1.1, c1, smoothstep(0.40, 0.70, a) * 0.92);
	c = mix(c, c2, smoothstep(0.62, 0.80, b) * 0.62);
	c = mix(c, c3 * 0.8, smoothstep(0.80, 0.90, n(q * vec2(11.0, 0.9) + 41.0 + t * 0.15)) * 0.55);
	c *= 0.75 + 0.35 * fract(q.y * 1.4 + a);
	if (skin == 1) { // nursery wallpaper, peeling
		vec2 k = (p + vec2(0.0, len * 0.35)) * 0.62; vec2 kd = vec2(k.x + k.y, k.x - k.y); float ch = mod(floor(kd.x) + floor(kd.y), 2.0); vec2 kf = fract(kd) - 0.5; float st = length(kf) * (1.0 + 0.35 * cos(atan(kf.y, kf.x) * 5.0));
		c = mix(c0 * 1.25, c1 * 0.62, ch); c = mix(c, mix(c2, c1, ch) * 0.8, smoothstep(0.2, 0.17, st)); c = mix(c, c0 * 0.7, smoothstep(0.60, 0.78, b) * 0.85); c *= 0.8 + 0.3 * a;
	} else if (skin == 2) { // sea floor with moving light
		float cw = sin(p.x * 2.1 + sin(p.y * 1.6 + t * 0.7) * 1.6) + sin(p.y * 2.6 - t * 0.5 + sin(p.x * 1.9 - t * 0.4) * 1.7); c = mix(c0 * 1.2, c1 * 0.85, smoothstep(0.35, 0.75, a)); c = mix(c, c2 * 0.75, smoothstep(0.22, 0.0, abs(cw)) * 0.5); c = mix(c, c3 * 0.55, smoothstep(0.84, 0.92, n(q * vec2(8.0, 3.0) + 11.0)) * 0.6);
	} else if (skin == 3) { // dead channel: blocks of static that lose sync
		float tt = floor(t * 7.0); vec2 bl = floor(vec2(p.x * 1.6 + step(0.93, n(vec2(floor(p.y * 3.0) * 7.0, tt))) * 1.5, p.y * 7.0)); float s1 = n(bl * 3.7 + tt * 5.0); float s2 = n(bl * vec2(1.3, 9.1) + 30.0);
		c = mix(c0 * 1.6, c1 * 0.85, s1 * 0.8); c = mix(c, c2 * 0.7, step(0.90, s2)); c = mix(c, c3 * 0.45, step(0.955, n(bl * 5.1 + tt * 2.0))); c *= 0.72 + 0.4 * step(0.5, fract(w.y * 9.0));
	}
	// chalk circles, like the margins of the painting
	vec2 g = p * 0.62; vec2 id = floor(g); vec2 f = fract(g) - 0.5;
	float r = 0.24 + 0.24 * n(id * 7.3); float ring = abs(length(f + (vec2(n(id * 3.1), n(id * 5.7 + 4.0)) - 0.5) * 0.5) - r + 0.02 * n(p * 16.0));
	c = mix(c, c0 * 0.35, smoothstep(0.022, 0.012, ring) * 0.8);
	// road: r = closeness, gb = travel phase
	vec3 rd = texture(road, (w + vec2(8.0, 10.0)) / vec2(16.0, 20.0)).rgb;
	float d = (1.0 - rd.r) * 1.6; float ph = atan(rd.b - 0.5, rd.g - 0.5);
	float ed = 0.46 + 0.05 * (n(w * 22.0) - 0.5) + 0.02 * beat;
	float flow = 0.5 + 0.5 * cos(ph * 2.0 - t * 4.0 + d * 5.0);
	vec3 meat = mix(c3 * 0.34, c3 * 0.92, flow * 0.55 + 0.45 * n(vec2(ph * 6.0, d * 30.0) + w * 6.0));
	meat = mix(meat, c1 * 1.3, 0.30 * smoothstep(0.1, 0.45, d) + 0.35 * smoothstep(0.70, 0.86, n(vec2(ph * 9.0 - t * 1.5, d * 60.0) + w * 3.0)));
	c = mix(c, vec3(0.012, 0.004, 0.02), smoothstep(ed + 0.16, ed + 0.05, d));
	c = mix(c, meat, smoothstep(ed, ed - 0.03, d));
	c = mix(c, c3 * 1.15, smoothstep(0.045, 0.02, abs(d - ed + 0.02)) * (0.65 + 0.35 * flow));
	// standing water: brighter crests, everything under it tinted
	if (flood.z > 0.01) {
		float ew = 0.12 * sin(w.x * 3.0 + t * 2.0) + 0.08 * sin(w.x * 7.0 - t * 3.0); float hf = (flood.y - flood.x) * 0.5 * smoothstep(0.0, 1.0, flood.z); float dz = abs(w.y + ew - (flood.x + flood.y) * 0.5) - hf;
		float cr = sin(w.y * 5.0 + sin(w.x * 2.2 + t) * 1.8 - t * 2.4) * sin(w.x * 3.1 + sin(w.y * 2.0 - t) * 1.5); float inw = smoothstep(0.05, -0.05, dz);
		c = mix(c, c * vec3(0.45, 0.8, 1.05) + c2 * 0.30 + c2 * smoothstep(0.55, 0.9, cr) * 0.7, inw * 0.9); c = mix(c, vec3(0.85, 1.0, 1.0), smoothstep(0.09, 0.03, abs(dz + 0.02)) * flood.z);
	}
	// past the edge: spiral void
	vec2 e = abs(w - vec2(0.0, -0.4)) - vec2(5.3, 7.1); float out_d = max(e.x, e.y) + (n(vec2(floor((w.x + w.y) * 5.0) * 3.0, 2.0)) - 0.5) * 1.1;
	if (out_d > 0.0 && d > 0.62) {
		vec2 v = w - core; float ra = length(v); float an = atan(v.y, v.x);
		float sp = sin(an * 5.0 + ra * 1.15 - t * (0.8 + trip)) ; float s2 = sin(an * 2.0 - log(ra + 1.0) * 9.0 + t * 0.6);
		vec3 vd = mix(c0 * 0.35, c1 * 0.5, smoothstep(0.1, 0.6, sp)); vd = mix(vd, c2 * 0.42, smoothstep(0.75, 0.95, s2) * 0.8);
		vd = mix(vd, c3 * (0.5 + beat * 0.5), smoothstep(0.22, 0.0, out_d));
		c = mix(c, vd, smoothstep(0.0, 0.05, out_d));
	}
	float lu = dot(c, vec3(0.33)); c = mix(vec3(lu), c, 0.45 + 0.55 * sane);
	float h = hue; vec3 k = vec3(0.57735); c = c * cos(h) + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - cos(h));
	ALBEDO = max(c, vec3(0.0));
}
