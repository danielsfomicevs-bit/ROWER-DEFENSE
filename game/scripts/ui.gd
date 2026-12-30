class_name UI
## Shared look: thorn-edged ink slabs, squashy buttons, cards.
const INK := Color("0b0314"); const SLAB := Color("1a0b2e"); const PALE := Color("f6ead2"); const DIM := Color("a58fc0"); const LIME := Color("7dff3a"); const PINK := Color("ff2f9e"); const CYAN := Color("35e6e6"); const YEL := Color("ffd92e"); const RED := Color("ff3b2a")
static var _f := {}; static var _t := {}
static func font(k := "b") -> Font:
	if not _f.has(k): _f[k] = load({"h": "res://assets/fonts/metal-mania-latin-400-normal.woff2", "b": "res://assets/fonts/chakra-petch-latin-600-normal.woff2", "B": "res://assets/fonts/chakra-petch-latin-700-normal.woff2"}[k])
	return _f[k]
static func tex(id: String) -> Texture2D:
	if not _t.has(id): _t[id] = load("res://assets/portraits/%s.png" % id)
	return _t[id]
static func safe(vp: Viewport) -> Vector2: # top, bottom insets in ui px
	var v := vp.get_visible_rect().size; var w := Vector2(DisplayServer.window_get_size()); var r := DisplayServer.get_display_safe_area()
	if not OS.has_feature("mobile") or w.y <= 0: return Vector2(16, 16)
	return Vector2(maxf(16, r.position.y * v.y / w.y), maxf(16, (w.y - r.end.y) * v.y / w.y))
## irregular slab with thorns on the corners. deterministic per seed
static func thorns(r: Rect2, sd: int, sp := 14.0) -> PackedVector2Array:
	var g := RandomNumberGenerator.new(); g.seed = sd; var p := PackedVector2Array(); var a := r.position; var b := r.end
	var cs := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	for i in 4:
		var c: Vector2 = cs[i]; var n: Vector2 = cs[(i + 1) % 4]; var d := (n - c).normalized(); var o := Vector2(d.y, -d.x); var L := c.distance_to(n); var pv := (c - cs[(i + 3) % 4] as Vector2).normalized()
		p.append(c - pv * sp * 1.1); p.append(c + (pv - d) * sp * 0.45); p.append(c + d * sp * 1.1)
		if L > 180:
			var t := g.randf_range(0.2, 0.8) * L; p.append(c + d * (t - sp)); p.append(c + d * (t + g.randf_range(-8, 8)) + o * sp * g.randf_range(0.5, 1.0)); p.append(c + d * (t + sp * 0.6))
	return p
static func slab(ci: CanvasItem, r: Rect2, fill: Color, line: Color, sd := 1, w := 5.0, sp := 14.0) -> void:
	var p := thorns(r, sd, sp); var sh := PackedVector2Array(); for q in p: sh.append(q + Vector2(0, 8))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.55 * fill.a)); ci.draw_colored_polygon(p, fill); p.append(p[0]); ci.draw_polyline(p, INK, w + 7, true); ci.draw_polyline(p, line, w, true)
static func text(ci: CanvasItem, s: String, c: Vector2, sz: int, col: Color, f := "b", al := HORIZONTAL_ALIGNMENT_CENTER, w := 1000.0, out := 0) -> void:
	var ft := font(f); var x := c.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else (w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)); var y := c.y + (ft.get_ascent(sz) - ft.get_descent(sz)) / 2
	if out: ci.draw_string_outline(ft, Vector2(x, y), s, al, w, sz, out, INK)
	ci.draw_string(ft, Vector2(x, y), s, al, w, sz, col)
static func fit(s: String, w: float, sz: int, f := "h") -> int:
	while sz > 14 and font(f).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: sz -= 2
	return sz
static func para(ci: CanvasItem, s: String, r: Rect2, sz: int, col: Color, al := HORIZONTAL_ALIGNMENT_CENTER, mid := false) -> void:
	var ft := font(); while sz > 16 and ft.get_multiline_string_size(s, al, r.size.x, sz).y > r.size.y: sz -= 1
	var oy := maxf(0, (r.size.y - ft.get_multiline_string_size(s, al, r.size.x, sz).y) / 2) if mid else 0.0
	ci.draw_multiline_string(ft, r.position + Vector2(0, oy + ft.get_ascent(sz)), s, al, r.size.x, sz, -1, col)
static func label(s: String, sz: int, col := PALE, f := "b", al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_override("font", font(f)); l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_outline_color", INK); l.add_theme_constant_override("outline_size", 10 if f == "h" else 6); l.horizontal_alignment = al; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
## one card, any size. s: {dim, sel, big, cost}
static func card(ci: CanvasItem, r: Rect2, c: Dictionary, s := {}) -> void:
	var d: Dictionary = Data.CARDS[c.id]; var col: Color = Data.EL_COL[d.el]; var dim: bool = s.get("dim", false); var W := r.size.x; var big: bool = s.get("big", false); var ls := col if not dim else col.darkened(0.6)
	slab(ci, r, SLAB.lerp(col, 0.10) if not dim else INK.lerp(SLAB, 0.5), Color.WHITE if s.get("sel", false) else ls, hash(c.id), 5, 12)
	var art := Rect2(r.position + Vector2(W * 0.07, W * 0.12), Vector2(W * 0.86, W * (0.72 if big else 0.84))); var cc := art.get_center(); var t: float = s.get("t", 0.0)
	for k in 3: ci.draw_arc(cc, W * (0.20 + 0.09 * k), t * (1 - k * 0.6) + k, t * (1 - k * 0.6) + k + TAU * 0.72, 26, Color(ls, 0.30 - 0.07 * k), 4, true)
	if d.kind == "idol": ci.draw_texture_rect(tex(c.id), Rect2(cc - Vector2.ONE * W * 0.40, Vector2.ONE * W * 0.80), false, Color.WHITE if not dim else Color(0.35, 0.3, 0.45))
	else: Glyph.put(ci, c.id, cc, W * 0.27, INK, W * 0.075); Glyph.put(ci, c.id, cc, W * 0.27, ls.lightened(0.25), W * 0.035)
	var nm := Data.up_name(c); text(ci, nm, Vector2(cc.x, r.position.y + W * (0.94 if big else 1.06)), fit(nm, W * 0.88, int(W * 0.155)), PALE if not dim else DIM.darkened(0.3), "h", HORIZONTAL_ALIGNMENT_CENTER, W, 8)
	if big:
		para(ci, d.d, Rect2(r.position + Vector2(W * 0.08, W * 1.05), Vector2(W * 0.84, r.size.y - W * 1.27)), int(W * 0.093), PALE)
		text(ci, (Data.EL_NAME[d.el] + " IDOL") if d.kind == "idol" else "RITE", Vector2(cc.x, r.end.y - W * 0.12), int(W * 0.08), col, "B", HORIZONTAL_ALIGNMENT_CENTER, W)
	if d.rar > 0: ci.draw_circle(Vector2(r.end.x - W * 0.12, r.position.y + W * 0.12), W * 0.045, Data.RAR_COL[d.rar], true, -1, true)
	var cp := r.position + Vector2(W * 0.12, W * 0.13); var k: int = s.get("cost", d.cost); ci.draw_circle(cp, W * 0.155, INK, true, -1, true); ci.draw_circle(cp, W * 0.125, Color("ff2a3d") if not dim else Color("4a1020"), true, -1, true); text(ci, str(k), cp, int(W * 0.19), Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, W * 0.4, 6)

class Btn extends Control:
	signal hit
	var text := ""; var sub := ""; var col := UI.PINK; var glyph := ""; var on := true; var solid := false; var sz := 46; var pr := 0.0; var held := false; var from := Vector2.ZERO; var badge := 0; var sd := 0; var card := {}; var cs := {}; var draw_x: Callable; var snd := "tap"; var pulse := false
	func _init(t := "", c := UI.PINK, size_ := Vector2(300, 140), g := "", s := "") -> void: text = t; col = c; glyph = g; sub = s; custom_minimum_size = size_; size = size_; sd = hash(t + g) & 0xffff; mouse_filter = Control.MOUSE_FILTER_PASS
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: held = true; from = e.global_position; accept_event()
			elif held:
				held = false
				if e.global_position.distance_to(from) < 40 and Rect2(Vector2.ZERO, size).grow(20).has_point(e.position):
					accept_event()
					if on: Snd.play(snd); Save.buzz(12); hit.emit()
					else: Snd.play("deny"); Save.buzz(30)
		elif e is InputEventMouseMotion and held and e.global_position.distance_to(from) > 40: held = false
	func _process(dt: float) -> void: pr = lerpf(pr, 1.0 if held else 0.0, minf(1, dt * 22)); queue_redraw()
	func _draw() -> void:
		var k := 1.0 - pr * 0.07 + (0.025 * sin(Time.get_ticks_msec() * 0.006) if pulse and on else 0.0); draw_set_transform(size / 2 * (1 - k), 0, Vector2(k, k)); var r := Rect2(Vector2(8, 6), size - Vector2(16, 18)); var c := col if on else col.darkened(0.55).lerp(Color("443355"), 0.5)
		if card.size(): cs.t = Time.get_ticks_msec() * 0.0006; UI.card(self, r, card, cs)
		else:
			UI.slab(self, r, (c.darkened(0.25) if solid else UI.SLAB.lerp(c, 0.12 + pr * 0.3)), c.lightened(0.15 if solid else 0.0), sd, 5, 13)
			var tc := UI.PALE if on else UI.DIM; var m := r.get_center()
			if glyph != "":
				if text == "": Glyph.put(self, glyph, m, minf(r.size.x, r.size.y) * 0.30, tc, 6)
				elif r.size.y > r.size.x * 0.75: Glyph.put(self, glyph, m - Vector2(0, r.size.y * 0.13), r.size.y * 0.23, c.lightened(0.3), 6); m.y += r.size.y * 0.30
				else: Glyph.put(self, glyph, Vector2(r.position.x + r.size.y * 0.5, m.y), r.size.y * 0.26, c.lightened(0.3) if not solid else tc, 6); m.x += r.size.y * 0.36
			if text != "":
				var wd := r.size.x - 30 - (r.size.y * 0.8 if glyph != "" and r.size.y <= r.size.x * 0.75 else 0.0)
				if sub != "": m.y -= r.size.y * 0.13
				UI.text(self, text, m, UI.fit(text, wd, sz), tc, "h", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8)
				if sub != "": UI.text(self, sub, m + Vector2(0, r.size.y * 0.34), UI.fit(sub, wd, 27, "b"), UI.PALE if solid else (c.lightened(0.35) if on else UI.DIM), "b", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if draw_x.is_valid(): draw_x.call(self, r)
		if badge > 0: draw_circle(Vector2(r.end.x - 6, r.position.y + 8), 25, UI.INK, true, -1, true); draw_circle(Vector2(r.end.x - 6, r.position.y + 8), 21, UI.RED, true, -1, true); UI.text(self, str(badge), Vector2(r.end.x - 6, r.position.y + 8), 26, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 50)
