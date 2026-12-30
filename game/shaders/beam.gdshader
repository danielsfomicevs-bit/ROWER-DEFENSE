shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, depth_test_disabled;
void fragment() { float y = abs(UV.y * 2.0 - 1.0); float j = sin(UV.x * 40.0 + TIME * 70.0) * 0.16; float core = smoothstep(0.3, 0.05, abs(y + j * COLOR.a)); ALBEDO = (COLOR.rgb * exp(-y * 3.0) * (1.0 - y) + vec3(1.0) * core) * COLOR.a * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x); ALPHA = 1.0; }
