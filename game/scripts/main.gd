extends Node
## Flow: warning -> home -> vessel -> descent (battle, reward, relic, comedown) -> results. Also altar, grimoire, mirror, omens, settings.
var board: Board; var battle: Battle; var ui: CanvasLayer; var post: ColorRect; var scr: Control; var scr_name := ""; var back: Callable; var run: Run; var demo: Run; var demo_t := 0.0; var trip := 0.2; var fps_t := 0.0; var fps_low := 0; var mode := "descent"; var chain: Array = []

func _ready() -> void:
	randomize(); board = Board.new(); add_child(board)
	var pl := CanvasLayer.new(); pl.layer = 0; add_child(pl); post = ColorRect.new(); post.set_anchors_preset(Control.PRESET_FULL_RECT); post.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/post.gdshader"); post.material = m; pl.add_child(post)
	ui = CanvasLayer.new(); ui.layer = 1; add_child(ui)
	battle = Battle.new(); battle.visible = false; ui.add_child(battle); battle.cleared.connect(_cleared); battle.died.connect(func(): _results(false)); battle.want_pause.connect(_pause)
	quality()
	if Save.d.warned: home()
	else: warn()
func quality() -> void: post.material.set_shader_parameter("smear", 1.0 if Save.d.set.hd else 0.0); board.style()
func _process(dt: float) -> void:
	var pl := battle.visible and battle.run == run and run != null
	if pl: board.idle = false
	elif demo: _demo(dt)
	board.render(dt * (0.22 if battle.slowmo > 0 and pl else 1.0) if not get_tree().paused else 0.0)
	var amt: float = Save.d.set.trip; trip = lerpf(trip, board.trip if pl else 0.3, minf(1, dt * 2)); var sn := 1.0
	if pl: sn = clampf(run.sim.sanity / float(maxi(1, run.sim.max_sanity)), 0, 1)
	RenderingServer.global_shader_parameter_set("trip", trip * amt); RenderingServer.global_shader_parameter_set("sane", lerpf(1.0, smoothstep(0.0, 0.7, sn), amt)); RenderingServer.global_shader_parameter_set("hue", sin(board.now * 0.11) * 0.55 * trip * amt)
	post.material.set_shader_parameter("shock", battle.shock * amt if pl else 0.0)
	# quietly drop to the light renderer on phones that cannot hold 40fps
	fps_t += dt
	if fps_t > 3.0 and pl and OS.has_feature("mobile"):
		fps_t = 0; fps_low = fps_low + 1 if Engine.get_frames_per_second() < 40 else 0
		if fps_low >= 3 and Save.d.set.hd: Save.d.set.hd = false; Save.write(); quality()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST: _back()
	elif w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if battle and battle.visible and battle.active and scr == null and OS.has_feature("mobile"): _pause()
func _back() -> void:
	if back.is_valid(): back.call()
	elif battle.visible and battle.active: _pause()
	elif scr_name == "home": get_tree().quit()

# ---------- living menu backdrop ----------
func _demo_start() -> void:
	demo = Run.new(); demo.sd = 4; demo.act = 2; demo.area = "badtrip"; demo.begin_act(); var s := demo.sim; s.mods = {}; s.sanity = 9999; s.max_sanity = 9999; var ids := ["gazer", "gnasher", "thorn", "bell", "hollow"]; var l := []
	for i in 5: var q := s.snap(s.core + Vector2.from_angle(-PI / 2 + i * TAU / 5) * Vector2(2.6, 3.3)); if q != Vector2.INF: l.append(s.place(ids[i], q))
	for i in l.size(): var a = l[i]; var b = l[(i + 2) % l.size()]; s.mods["blen"] = 2.0; s.bond(a, b)
	s.wave_on = true; s.hpm = 1.6; board.bind(demo); board.idle = true; board.insets = Vector2(0.0, 0.10); board.zoom = 1.0
func _demo(dt: float) -> void:
	board.idle = true; demo_t -= dt; var s := demo.sim
	if demo_t <= 0: demo_t = 0.75; s.spawn(["grub", "grub", "skitter", "husk", "shears", "moth", "bloat", "cantor"].pick_random(), 0)
	s.queue = [[1e9, "grub", 0]]; s.step(minf(dt, 0.05)); s.sanity = 9999
	for x in s.seals: if x.charge >= x.need: s.awaken(x)
	for e in s.ev: if e[0] != "leak": board.fx(e)
	s.ev.clear(); board.trauma = minf(board.trauma, 0.15)

# ---------- screen helpers ----------
func _open(n: String, veil := 0.72, from := 0.0) -> VBoxContainer:
	_close(); scr = Control.new(); scr.set_anchors_preset(Control.PRESET_FULL_RECT); scr_name = n; ui.add_child(scr); back = Callable(); scr.process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new(); bg.color = Color(UI.INK, veil); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.anchor_top = from; scr.add_child(bg); var sf := UI.safe(get_viewport())
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.anchor_top = from; v.offset_left = 36; v.offset_right = -36; v.offset_top = sf.x + 14 if from == 0 else 20.0; v.offset_bottom = -sf.y - 14; v.add_theme_constant_override("separation", 18); scr.add_child(v)
	scr.modulate.a = 0; var tw := scr.create_tween().set_parallel(); tw.tween_property(scr, "modulate:a", 1.0, 0.16); v.pivot_offset = get_viewport().get_visible_rect().size / 2; v.scale = Vector2(1.05, 1.05); tw.tween_property(v, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); return v
func _close() -> void: if scr: scr.queue_free(); scr = null; scr_name = ""; back = Callable()
func _btn(p: Node, t: String, c: Color, s: Vector2, f: Callable, g := "", sub := "", solid := false) -> UI.Btn: var b := UI.Btn.new(t, c, s, g, sub); b.solid = solid; p.add_child(b); b.hit.connect(f); return b
func _plaque(p: Node, h: float) -> UI.Btn: var b := UI.Btn.new("", UI.DIM, Vector2(0, h)); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(b); return b # looks like a slab, is not a button
func _row(p: Node, sep := 16) -> HBoxContainer: var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", sep); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(h); return h
func _gap(p: Node, h := 0.0) -> void:
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.custom_minimum_size.y = h
	if h == 0: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(c)
func _scroll(p: Node) -> VBoxContainer:
	var s := ScrollContainer.new(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; s.scroll_deadzone = 24; p.add_child(s); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 16); v.mouse_filter = Control.MOUSE_FILTER_PASS; s.add_child(v); return v
func _w() -> float: return get_viewport().get_visible_rect().size.x - 72.0
func _head(v: Node, t: String, f: Callable) -> void:
	var h := _row(v); var b := _btn(h, "", UI.DIM, Vector2(130, 124), f, "back"); b.snd = "card"; var l := UI.label(t, 64, UI.PALE, "h"); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_OFF; h.add_child(l); _teeth(h); back = f
func _teeth(p: Node) -> void: var c := Control.new(); c.custom_minimum_size = Vector2(190, 110); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.draw.connect(func(): _draw_teeth(c)); p.add_child(c)
func _draw_teeth(c: Control) -> void: Glyph.put(c, "tooth", Vector2(36, 56), 34, UI.YEL, 6); UI.text(c, str(int(Save.d.teeth)), Vector2(78, 56), 44, UI.YEL, "B", HORIZONTAL_ALIGNMENT_LEFT, 200, 8)
func _confirm(t: String, sub: String, yes: String, f: Callable, no: Callable) -> void:
	var v := _open("confirm", 0.86); _gap(v); v.add_child(UI.label(t, 72, UI.RED, "h")); v.add_child(UI.label(sub, 38, UI.PALE)); _gap(v, 30); var h := _row(v); _btn(h, "NO", UI.DIM, Vector2(400, 150), no); _btn(h, yes, UI.RED, Vector2(400, 150), f, "", "", true); _gap(v); back = no

# ---------- screens ----------
func warn() -> void:
	_demo_start(); var v := _open("warn", 0.9); _gap(v); v.add_child(UI.label("BEFORE YOU GO UNDER", 74, UI.PINK, "h")); v.add_child(UI.label("BAD SIGIL uses flashing light, warping and moving patterns. If you are photosensitive or prone to motion sickness, start gently. You can change this in settings any time.", 40)); _gap(v, 24)
	var f := func(x: float) -> void: Save.d.set.trip = x; Save.d.warned = true; Save.write(); home()
	_btn(v, "FULL TRIP", UI.LIME, Vector2(0, 170), f.bind(1.0), "eye", "as intended", true); _btn(v, "GENTLE", UI.CYAN, Vector2(0, 170), f.bind(0.15), "lullaby", "almost no warping, shaking colour or flashes"); _gap(v)
func home() -> void:
	run = null; battle.visible = false; battle.run = null; get_tree().paused = false; Snd.mood(0); _demo_start(); var v := _open("home", 0.0); var h := _row(v); _teeth(h); _gap(h); (h.get_child(1) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL; _btn(h, "", UI.DIM, Vector2(124, 124), settings.bind(home), "gear")
	var lg := TextureRect.new(); lg.texture = load("res://assets/icons/logo.png"); lg.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL; lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; lg.custom_minimum_size.y = _w() * 0.62; lg.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(lg); _gap(v)
	Snd.area(""); var veteran: bool = Save.d.tut > 0 or Save.d.runs > 0
	if Save.d.run != null:
		var r: Dictionary = Save.d.run; var nt := int(r.get("night", -1)); _btn(v, "CONTINUE", UI.LIME, Vector2(0, 180), _resume, "eye", "INSOMNIA, night %d" % (nt + 1) if nt >= 0 else "%s, wave %d" % [Data.AREAS[r.get("area", ["comeup", "peak", "badtrip"][int(r.act)])].n, int(r.wave) + 1], true).pulse = true
		var h2 := _row(v, 10); _btn(h2, "NEW DESCENT", UI.PINK, Vector2(_w() / 2 - 5, 140), vessels.bind("descent")).sz = 40; _btn(h2, "INSOMNIA", UI.CYAN, Vector2(_w() / 2 - 5, 140), vessels.bind("night"), "", "endless. best: night %d" % Save.d.stats.best_night).sz = 40
	else:
		var b := _btn(v, "DESCEND", UI.LIME, Vector2(0, 200), vessels.bind("descent") if veteran else _start.bind("dropout", 0), "eye", "", true); b.pulse = true; b.sz = 84
		if veteran: _btn(v, "INSOMNIA", UI.CYAN, Vector2(0, 150), vessels.bind("night"), "lidless", "the horde never ends. leave with the pot, or lose half").sz = 54
	var g := _row(v, 10); var bw := (_w() - 30) / 4
	_btn(g, "ALTAR", UI.RED, Vector2(bw, 200), altar, "altar").badge = Data.ALTAR.keys().filter(func(k): return Save.altar(k) < Data.ALTAR[k].max and Save.d.teeth >= Save.altar_cost(k)).size()
	_btn(g, "GRIMOIRE", UI.CYAN, Vector2(bw, 200), grimoire, "book"); _btn(g, "MIRROR", UI.PINK, Vector2(bw, 200), mirror, "mirror"); _btn(g, "OMENS", UI.YEL, Vector2(bw, 200), omens, "omen").badge = Save.omens_ready().size()
	for c in g.get_children(): c.sz = 36
func vessels(md := "") -> void:
	if md != "": mode = md
	var v := _open("vessels", 0.80); _head(v, "WHO GOES UNDER" if mode == "descent" else "WHO CAN'T SLEEP", home); var l := _scroll(v)
	for id in Data.VESSELS:
		var d: Dictionary = Data.VESSELS[id]; var own: bool = id in Save.d.vessels; var b := _btn(l, "", UI.LIME if Save.d.vessel == id else UI.DIM, Vector2(0, 312), _pick_vessel.bind(id)); b.draw_x = _draw_vessel.bind(d, own, Save.d.vessel == id)
	if mode == "night":
		v.add_child(UI.label("One board. No end. Every third night you take on a delusion that makes it worse and the pot bigger. Wake up between waves and keep it all. Die and lose half.", 32, UI.PALE)); v.add_child(UI.label("BEST: NIGHT %d" % Save.d.stats.best_night, 44, UI.YEL, "h")); var gn := _btn(v, "STAY AWAKE", UI.CYAN, Vector2(0, 180), func(): _start(Save.d.vessel, 0), "lidless", "", true); gn.pulse = true; gn.sz = 76; return
	var h := _row(v, 20); var dn := _btn(h, "-", UI.DIM, Vector2(130, 124), _depth.bind(-1)); dn.on = Save.d.depth > 0; var lb := UI.label("DEPTH %d\n%s" % [Save.d.depth, "the shallow end" if Save.d.depth == 0 else "horrors +%d%%, teeth +%d%%" % [22 * Save.d.depth, 25 * Save.d.depth]], 38, UI.PINK, "B"); lb.custom_minimum_size.x = 520; h.add_child(lb); var up := _btn(h, "+", UI.DIM, Vector2(130, 124), _depth.bind(1)); up.on = Save.d.depth < Save.d.depth_max
	if Save.d.depth >= Save.d.depth_max: v.add_child(UI.label("Survive this depth to unlock the next", 28, UI.DIM))
	var g := _btn(v, "GO UNDER", UI.LIME, Vector2(0, 180), func(): _start(Save.d.vessel, int(Save.d.depth)), "eye", "", true); g.pulse = true; g.sz = 76
func _draw_vessel(c: Control, r: Rect2, d: Dictionary, own: bool, sel: bool) -> void:
	c.draw_texture_rect(UI.tex(d.model), Rect2(r.position + Vector2(8, 40), Vector2(208, 208)), false, Color.WHITE if own else Color(0.25, 0.2, 0.35)); UI.text(c, d.n, r.position + Vector2(220, 42), 48, UI.LIME if sel else UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 800, 8); UI.para(c, d.d, Rect2(r.position + Vector2(220, 72), Vector2(r.size.x - 240, 74)), 31, UI.DIM.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT)
	var pc: Color = Data.EL_COL[d.el]; UI.text(c, d.pw, r.position + Vector2(220, 170), 34, pc if own else pc.darkened(0.3), "h", HORIZONTAL_ALIGNMENT_LEFT, 300, 6); UI.para(c, d.pd, Rect2(r.position + Vector2(220 + UI.font("h").get_string_size(d.pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 16, 154), Vector2(r.size.x - 256 - UI.font("h").get_string_size(d.pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x, 60)), 28, UI.PALE, HORIZONTAL_ALIGNMENT_LEFT)
	if not own: Glyph.put(c, "tooth", r.position + Vector2(246, 248), 28, UI.YEL, 5); UI.text(c, "%d to unlock" % d.cost, r.position + Vector2(284, 248), 38, UI.YEL if Save.d.teeth >= d.cost else UI.RED, "B", HORIZONTAL_ALIGNMENT_LEFT, 500); return
	var x := 246.0; var cnt := {}; for i in d.deck: cnt[i] = cnt.get(i, 0) + 1
	for i in cnt:
		var p := r.position + Vector2(x, 248); if Data.CARDS[i].kind == "idol": c.draw_texture_rect(UI.tex(i), Rect2(p - Vector2(36, 38), Vector2(72, 72)), false)
		else: Glyph.put(c, i, p, 26, Data.EL_COL[Data.CARDS[i].el], 5)
		UI.text(c, str(cnt[i]), p + Vector2(32, 22), 26, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 60, 8); x += 92
func _pick_vessel(id: String) -> void:
	if not (id in Save.d.vessels):
		if not Save.spend(Data.VESSELS[id].cost): Snd.play("deny"); return
		Save.d.vessels.append(id); Snd.play("reward")
	Save.d.vessel = id; Save.write(); vessels()
func _depth(k: int) -> void: Save.d.depth = clampi(int(Save.d.depth) + k, 0, int(Save.d.depth_max)); Save.write(); vessels()
func _start(v: String, dp: int) -> void:
	if mode == "night": _begin(v, 0, Data.AREAS.keys().pick_random()); return
	if Save.d.tut == 0 and Save.d.runs == 0: _begin(v, dp, "comeup"); return
	_fork(0, "WHERE DOES IT START?", func(k: String): _begin(v, dp, k), vessels)
func _begin(v: String, dp: int, k: String) -> void: Save.d.runs += 1; run = Run.fresh(v, dp, Save.d.altar, 0, k, mode == "night"); Save.stat_max("best_act", 1); _enter()
## the fork: each act is a choice between two places, and the place decides the road, the rule, the horrors and the boss
func _fork(act: int, title: String, f: Callable, ret := Callable()) -> void:
	var v := _open("fork", 0.84)
	if ret.is_valid(): _head(v, title, ret)
	else: v.add_child(UI.label(title, 72, UI.PINK, "h"))
	_gap(v)
	for k in Data.AREAS: if Data.AREAS[k].act == act: _btn(v, "", UI.LIME, Vector2(0, 640), f.bind(k)).draw_x = _draw_area.bind(k)
	_gap(v)
func _draw_area(c: Control, r: Rect2, k: String) -> void:
	var a: Dictionary = Data.AREAS[k]; var cs: Array = a.c.map(func(x): return Color(x)); var q := r.grow(-14); var t := Time.get_ticks_msec() * 0.001; var ph := 300.0
	c.draw_rect(Rect2(q.position, Vector2(q.size.x, ph)), cs[0].lightened(0.06)); var n := 26
	for i in n: # melting columns in the place's own colours
		var w := q.size.x / n; var hh := ph * (0.35 + 0.3 * sin(i * 1.9 + t * 0.6) * sin(i * 0.7) + 0.25 * absf(sin(i * 2.7))); c.draw_rect(Rect2(q.position.x + i * w, q.position.y, w + 1, hh), cs[1] if i % 3 else cs[2].darkened(0.25))
	var pts := PackedVector2Array(); for i in 40: pts.append(q.position + Vector2(q.size.x * i / 39.0, ph * 0.72 + sin(i * 0.33 + t * 0.4) * ph * 0.16))
	c.draw_polyline(pts, UI.INK, 58, true); c.draw_polyline(pts, cs[3].darkened(0.2), 42, true); var mp: Array = a.pool; var beaten: bool = a.boss in Save.d.bosses
	for i in 3: c.draw_texture_rect(UI.tex(mp[(i * 2 + 1) % mp.size()] if mp.size() > 2 else mp[i % 2]), Rect2(q.position + Vector2(30 + i * 170, 118 + 14 * sin(t * 3 + i)), Vector2(170, 170)), false)
	c.draw_texture_rect(UI.tex(a.boss), Rect2(q.position + Vector2(q.size.x - 330, 0), Vector2(310, 310)), false, Color.WHITE if beaten else Color(0.03, 0.0, 0.06)); if not beaten: UI.text(c, "?", q.position + Vector2(q.size.x - 175, 160), 110, cs[3], "h", HORIZONTAL_ALIGNMENT_CENTER, 200, 14)
	UI.text(c, a.n, q.position + Vector2(24, ph + 56), 66, cs[3].lightened(0.2), "h", HORIZONTAL_ALIGNMENT_LEFT, 960, 10); UI.text(c, a.sub, q.position + Vector2(24, ph + 112), 33, UI.DIM.lightened(0.3), "b", HORIZONTAL_ALIGNMENT_LEFT, 960)
	UI.para(c, a.rule, Rect2(q.position + Vector2(24, ph + 146), Vector2(q.size.x - 48, 86)), 36, UI.PALE, HORIZONTAL_ALIGNMENT_LEFT); UI.text(c, "BOSS  " + (Data.FOES[a.boss].n if beaten else "you haven't met"), q.position + Vector2(24, ph + 262), 34, UI.RED, "h", HORIZONTAL_ALIGNMENT_LEFT, 900, 6)
func _resume() -> void:
	chain = []
	run = Run.unpack(Save.d.run)
	if run.pend != "": board.bind(run); battle.bind(run, board); battle.active = false; (_reward if run.pend == "card" else _relic).call()
	else: _enter()
func _enter() -> void: demo = null; chain = []; _close(); board.bind(run); battle.bind(run, board); Snd.mood(0); _save_run(); if run.wave == 0: Snd.play("wave", 0.7)
func _save_run() -> void: Save.d.run = JSON.parse_string(JSON.stringify(run.pack())); Save.write()

# ---------- after a wave ----------
func _cleared(k: String) -> void:
	chain = []; if run.night < 0: Save.stat_max("best_act", run.act + 1)
	else: Save.stat_max("best_night", run.night + 1)
	if k == "win": _results(true)
	else: _save_run(); (_reward if k == "card" else _relic).call()
func _reward(offer := []) -> void:
	demo = null; mode = "night" if run.night >= 0 else "descent"; var n := 3 + int(run.mods.get("choice", 0)); if offer.is_empty(): offer = run.card_offer(n)
	var v := _open("reward", 0.62); _gap(v); v.add_child(UI.label("SOMETHING OFFERS ITSELF", 62, UI.LIME, "h")); v.add_child(UI.label("Take one card into your deck" + (". The double dose sweetened it." if run.dose else ""), 34, UI.DIM.lightened(0.3))); var cw := (_w() - 24) / 3 if n == 3 else (_w() - 160) / 2; var h := _row(v, 12); var ch := cw * 1.62
	for i in offer.size():
		if n == 4 and i == 2: h = _row(v, 12)
		var b := _btn(h, "", UI.LIME, Vector2(cw, ch), _take.bind(offer[i])); b.card = offer[i]; b.cs = {big=true}; b.snd = "reward"; b.pivot_offset = Vector2(cw, ch) / 2; b.scale = Vector2.ZERO; var tw := b.create_tween(); tw.tween_interval(0.08 + i * 0.09); tw.tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var g := _row(v); var rr := _btn(g, "REROLL", UI.CYAN, Vector2(300, 150), _reroll, "cycle", "%d left" % run.rerolls); rr.on = run.rerolls > 0; rr.sz = 38; _btn(g, "DECK", UI.DIM, Vector2(280, 150), func(): _deck("", func(): _reward(offer)), "deck", "%d cards" % run.deck.size()).sz = 38; _btn(g, "REFUSE", UI.RED, Vector2(300, 150), _refuse, "", "+4 ichor instead").sz = 38
	if run.night >= 0: _btn(v, "WAKE UP", UI.YEL, Vector2(0, 150), func(): _confirm("WAKE UP NOW?", "You survived %d nights. Leave with all %d teeth." % [run.night + 1, int(run.teeth)], "WAKE UP", func(): _results(true), func(): _reward(offer)), "tooth", "keep all %d teeth. dying keeps %d" % [int(run.teeth), int(run.teeth / 2)])
	_gap(v)
func _reroll() -> void: run.rerolls -= 1; _save_run(); _reward()
func _take(c: Dictionary) -> void: run.deck.append(c); run.discard.append(c.duplicate()); _next()
func _refuse() -> void: run.sim.gain(4); _next()
## everything that can happen between two waves, in order, each at most once
func _next() -> void:
	if not ("visit" in chain) and run.visit_due(): chain.append("visit"); _visit(); return
	if not ("curse" in chain) and run.night >= 0 and run.night % 3 == 2: chain.append("curse"); _curse(); return
	if run.night < 0 and run.is_boss(): _fork(run.act + 1, "THE ROAD SPLITS", func(k: String): run.next(k); _after_next()); return
	run.next(); _after_next()
func _visit() -> void:
	var i := run.visit(); run.visited.append(i); var d: Dictionary = Data.VISITS[i]; Snd.play("void", 0.6); var v := _open("visit", 0.86); _gap(v)
	var pic := Control.new(); pic.custom_minimum_size.y = 560; pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(pic)
	pic.draw.connect(func():
		var c := pic.size / 2; var t := Time.get_ticks_msec() * 0.001
		for k in 9: pic.draw_arc(c, 90 + k * 26 + 8 * sin(t * 2 + k), t * (0.5 - k * 0.12) + k, t * (0.5 - k * 0.12) + k + TAU * 0.7, 40, Color([UI.PINK, UI.CYAN, UI.LIME][k % 3], 0.6 - k * 0.05), 7, true)
		var z := 500 + 14 * sin(t * 1.7); pic.draw_texture_rect(UI.tex(d.m), Rect2(c - Vector2(z, z) / 2, Vector2(z, z)), false))
	var tick := Timer.new(); tick.wait_time = 0.03; tick.autostart = true; tick.timeout.connect(pic.queue_redraw); pic.add_child(tick)
	v.add_child(UI.label(d.n, 72, UI.PINK, "h")); v.add_child(UI.label(d.t, 40)); _gap(v, 16)
	for o in [d.a, d.b]: _btn(v, o.t, UI.LIME if o == d.a else UI.CYAN, Vector2(0, 176), _visit_pick.bind(o, d), "", o.d)
	_gap(v)
func _visit_pick(o: Dictionary, d: Dictionary) -> void:
	var got := run.apply(o); Snd.play("reward" if randf() < 0.5 else "seal"); var v := _open("visit2", 0.88); _gap(v); v.add_child(UI.label(d.n, 60, UI.PINK, "h")); v.add_child(UI.label(got, 44, UI.YEL, "B")); _gap(v, 20); _btn(v, "IT IS GONE", UI.LIME, Vector2(0, 160), _next, "eye", "", true); _gap(v)
func _curse() -> void:
	var v := _open("curse", 0.84); _gap(v); v.add_child(UI.label("CHOOSE A DELUSION", 72, UI.RED, "h")); v.add_child(UI.label("You have been awake too long. It stays until you wake up or die. The pot is at +%d%%." % run.pot, 36)); _gap(v, 10); Snd.play("wave", 0.7)
	for k in run.curse_offer(): _btn(v, "", UI.RED, Vector2(0, 190), _curse_take.bind(k)).draw_x = _draw_curse.bind(k)
	_btn(v, "WAKE UP INSTEAD", UI.YEL, Vector2(0, 140), func(): _results(true), "tooth", "leave with all %d teeth" % int(run.teeth)); _gap(v)
func _draw_curse(c: Control, r: Rect2, k: String) -> void:
	var d: Dictionary = Data.CURSES[k]; UI.text(c, d.n, r.position + Vector2(40, r.size.y * 0.34), 52, UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 700, 8); UI.text(c, d.d, r.position + Vector2(40, r.size.y * 0.70), 34, UI.DIM.lightened(0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, 700); UI.text(c, "+%d%%" % d.pot, Vector2(r.end.x - 130, r.get_center().y - 14), 62, UI.YEL, "h", HORIZONTAL_ALIGNMENT_CENTER, 240, 8); UI.text(c, "teeth", Vector2(r.end.x - 130, r.get_center().y + 36), 28, UI.YEL, "b", HORIZONTAL_ALIGNMENT_CENTER, 200)
func _curse_take(k: String) -> void: run.add_curse(k); Snd.play("hurt", 0.7); Save.buzz(80); _next()
func _after_next() -> void:
	_close()
	if run.wave == 0 and run.night < 0: board.bind(run)
	battle.bind(run, board); _save_run()
func _relic() -> void:
	demo = null; var v := _open("relic", 0.78); _gap(v); v.add_child(UI.label("IT LEFT SOMETHING BEHIND", 62, UI.YEL, "h")); v.add_child(UI.label("Choose a relic. It changes the rest of this descent.", 34, UI.DIM.lightened(0.3))); _gap(v, 10)
	for k in run.relic_offer(3): _btn(v, "", UI.YEL, Vector2(0, 200), _relic_take.bind(k)).draw_x = _draw_relic.bind(k)
	_gap(v)
func _draw_relic(c: Control, r: Rect2, k: String) -> void:
	Glyph.put(c, k, r.position + Vector2(104, r.size.y / 2), 56, UI.YEL, 8); UI.text(c, Data.RELICS[k].n, r.position + Vector2(200, r.size.y * 0.33), 48, UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 800, 8); UI.text(c, Data.RELICS[k].d, r.position + Vector2(200, r.size.y * 0.70), 32, UI.DIM.lightened(0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 210)
func _relic_take(k: String) -> void:
	run.add_relic(k); Snd.play("reward"); run.pend = "relic"
	if run.night >= 0: _reward(); return
	_comedown()
func _comedown() -> void:
	var v := _open("comedown", 0.82); _gap(v); v.add_child(UI.label("THE COMEDOWN", 80, UI.CYAN, "h")); v.add_child(UI.label("One quiet minute before it gets worse. Your idols will not follow you, but your deck will. Choose one.", 36)); _gap(v, 16)
	_btn(v, "BREATHE", UI.LIME, Vector2(0, 170), func(): run.sanity = mini(run.max_sanity, run.sanity + 7); _next(), "lullaby", "recover 7 sanity (%d/%d now)" % [run.sanity, run.max_sanity])
	_btn(v, "GRAFT", UI.CYAN, Vector2(0, 170), func(): _deck("graft", _comedown), "graft", "upgrade a card: idols arrive at level 2, rites hit 50% harder"); _btn(v, "BURN", UI.RED, Vector2(0, 170), func(): _deck("burn", _comedown), "burn", "remove a card from your deck forever"); _gap(v)
func _deck(mode: String, ret: Callable) -> void:
	var v := _open("deck", 0.9); _head(v, {"": "YOUR DECK", "graft": "GRAFT ONE", "burn": "BURN ONE", "pause": "YOUR DECK"}[mode], ret); var l := _scroll(v); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); l.add_child(g); var cw := (_w() - 24) / 4
	for c in run.deck: var b := _btn(g, "", UI.LIME, Vector2(cw, cw * 1.3), _deck_pick.bind(mode, c, ret)); b.card = c; b.cs = {dim=mode == "graft" and c.up}
	if run.relics.size(): l.add_child(UI.label("RELICS", 44, UI.YEL, "h")); for k in run.relics: _plaque(l, 160).draw_x = _draw_relic.bind(k)
func _deck_pick(mode: String, c: Dictionary, ret: Callable) -> void:
	if mode == "graft":
		if c.up: Snd.play("deny")
		else: c.up = true; Snd.play("reward"); _next()
	elif mode == "burn":
		if run.deck.size() > 5: run.deck.erase(c); Snd.play("rite"); _next()
		else: Snd.play("deny")
	else: _peek(c, func(): _deck(mode, ret))
func _peek(c: Dictionary, ret: Callable, buy := "") -> void:
	var v := _open("peek", 0.92); _gap(v); var h := _row(v); var b := _btn(h, "", UI.LIME, Vector2(620, 960), ret); b.card = c; b.cs = {big=true}; var d: Dictionary = Data.CARDS[c.id]
	if d.kind == "idol": v.add_child(UI.label("As a bond: %s.\nAs a seal: %s." % [Data.EL_BOND[d.el], Data.EL_SEAL[d.el]], 34, Data.EL_COL[d.el].lightened(0.3)))
	var g := _row(v); _btn(g, "BACK", UI.DIM, Vector2(400, 150), ret)
	if buy != "": var u := _btn(g, "UNLOCK", UI.YEL, Vector2(440, 150), _unlock.bind(buy), "tooth", "%d teeth" % d.lock, true); u.on = Save.d.teeth >= d.lock
	_gap(v); back = ret
func _pause() -> void:
	if not battle.active or battle.ended > 0: return
	get_tree().paused = true; var res := func() -> void: get_tree().paused = false; _close()
	var v := _open("pause", 0.84); _gap(v); v.add_child(UI.label("HOLD YOUR BREATH", 78, UI.PINK, "h")); _gap(v, 16); _btn(v, "KEEP GOING", UI.LIME, Vector2(0, 170), res, "eye", "", true); _btn(v, "DECK AND RELICS", UI.CYAN, Vector2(0, 150), func(): _deck("pause", _pause), "deck"); _btn(v, "SETTINGS", UI.DIM, Vector2(0, 150), settings.bind(_pause), "gear")
	_btn(v, "SAVE AND LEAVE", UI.DIM, Vector2(0, 150), home, "back", "resumes at the start of this wave" if run.sim.wave_on else "resumes from the last wave break"); _btn(v, "WAKE UP", UI.RED, Vector2(0, 150), func(): _confirm("WAKE UP?", "This run ends here. " + ("Leaving mid-night costs half the pot." if run.night >= 0 else "You keep the teeth you earned."), "END IT", func(): get_tree().paused = false; _results(false), _pause), "x", "end this descent"); _gap(v); back = res
func _results(win: bool) -> void:
	get_tree().paused = false; battle.active = false; Snd.mood(0)
	if not win: run.sanity = 0; var bonus := 2.0 + run.act * 2; run.teeth += bonus; for k in run.sim.st: if run.stats.has(k): run.stats[k] = maxi(run.stats[k], run.sim.st[k]) if k.begins_with("best") else run.stats[k] + run.sim.st[k]
	elif run.night < 0: run.teeth += 60 * (1 + 0.25 * run.depth); Snd.play("win")
	else: Snd.play("win")
	var night := run.night >= 0; if night and not win: run.teeth *= 0.5
	run.slain.merge(run.sim.slain); for k in run.slain: if not (k in Save.d.bosses): Save.d.bosses.append(k)
	Save.stat_max("bosses", Save.d.bosses.size())
	var tt := int(round(run.teeth)); Save.d.teeth += tt; var s := run.stats
	for k in ["kills", "seals", "awakens", "crux_kills", "doses", "powers", "twisted"]: Save.stat_add(k, int(s[k]))
	for k in ["best_seal", "best_combo"]: Save.stat_max(k, int(s[k]))
	var wn := run.act * 5 + run.wave + (1 if win else 0); var rec: bool = wn > Save.d.stats.best_wave and not night; var nd := false; var nc := run.night + (1 if win else 0)
	if night: rec = nc >= Save.d.stats.best_night and nc > 0; Save.stat_max("best_night", nc)
	else: Save.stat_max("best_wave", wn)
	if win and not night: Save.stat_add("wins", 1); Save.stat_max("best_depth_won", run.depth); nd = run.depth >= Save.d.depth_max; Save.d.depth_max = maxi(int(Save.d.depth_max), run.depth + 1)
	Save.d.run = null; Save.write()
	var v := _open("results", 0.86); _gap(v); v.add_child(UI.label(("YOU WOKE UP" if night else "YOU MADE IT OUT") if win else "YOU LOST YOUR MIND", 86, UI.LIME if win else UI.RED, "h")); v.add_child(UI.label(("%s, %d nights%s%s" % [Data.AREAS[run.area].n, nc, "" if win else ". half the pot is gone", "   BEST YET" if rec else ""] if night else "%s, wave %d%s" % [Data.AREAS[run.area].n, run.wave + 1, "   NEW RECORD" if rec else ""]), 38, UI.YEL if rec else UI.DIM.lightened(0.3), "B")); if nd: v.add_child(UI.label("DEPTH %d UNLOCKED" % (run.depth + 1), 56, UI.PINK, "h"))
	var c := UI.label("+0 TEETH", 110, UI.YEL, "h"); v.add_child(c); var tw := c.create_tween(); tw.tween_interval(0.35); tw.tween_method(func(x: float): c.text = "+%d TEETH" % int(x); Snd.play("ichor", 0.8 + x / maxf(tt, 1), -10, 0.05), 0.0, float(tt), minf(1.6, 0.3 + tt * 0.01))
	v.add_child(UI.label("%d horrors    %d seals    %d awakenings    best combo x%d" % [s.kills, s.seals, s.awakens, s.best_combo], 34)); _gap(v, 10)
	var near: Array = Data.OMENS.keys().filter(func(k): return not (k in Save.d.omens)); near.sort_custom(func(a, b): return _prog(a) > _prog(b)); for k in near.slice(0, 2): _omen_row(v, k, func(): _results_omen(k))
	var aff := Data.ALTAR.keys().filter(func(k): return Save.altar(k) < Data.ALTAR[k].max and Save.d.teeth >= Save.altar_cost(k)).size(); _gap(v)
	mode = "night" if night else "descent"; _btn(v, "AGAIN", UI.LIME, Vector2(0, 180), func(): _start(Save.d.vessel, int(Save.d.depth)), "eye", "", true).pulse = true; var g := _row(v); var ab := _btn(g, "ALTAR", UI.RED, Vector2(_w() / 2 - 10, 150), altar, "altar", "%d upgrades within reach" % aff if aff else "spend your teeth"); ab.badge = aff; _btn(g, "HOME", UI.DIM, Vector2(_w() / 2 - 10, 150), home); back = home
func _results_omen(k: String) -> void: if _prog(k) >= 1: Save.claim(k); Snd.play("reward"); omens()

# ---------- meta ----------
func altar() -> void:
	if run: run = null; battle.visible = false; battle.run = null
	if demo == null: _demo_start()
	var v := _open("altar", 0.82); _head(v, "THE ALTAR", home); v.add_child(UI.label("Feed it teeth. What it gives, it gives forever.", 34, UI.DIM.lightened(0.3))); var l := _scroll(v)
	for k in Data.ALTAR:
		var d: Dictionary = Data.ALTAR[k]; var n := Save.altar(k); var mx: bool = n >= d.max; var b := _btn(l, "", UI.LIME if mx else UI.RED, Vector2(0, 168), _buy_altar.bind(k)); b.on = mx or Save.d.teeth >= Save.altar_cost(k); b.draw_x = _draw_altar.bind(k, d, n, mx)
func _draw_altar(c: Control, r: Rect2, k: String, d: Dictionary, n: int, mx: bool) -> void:
	UI.text(c, d.n, r.position + Vector2(36, 42), 46, UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 700, 8); UI.text(c, d.d, r.position + Vector2(36, 86), 31, UI.DIM.lightened(0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, 700)
	for i in d.max: var p := r.position + Vector2(50 + i * 44, 124); c.draw_circle(p, 15, UI.INK, true, -1, true); c.draw_circle(p, 11, UI.RED if i < n else Color("3a2450"), true, -1, true)
	if mx: UI.text(c, "SATED", Vector2(r.end.x - 130, r.get_center().y), 40, UI.LIME, "h", HORIZONTAL_ALIGNMENT_CENTER, 220)
	else: Glyph.put(c, "tooth", Vector2(r.end.x - 180, r.get_center().y), 28, UI.YEL, 5); UI.text(c, str(Save.altar_cost(k)), Vector2(r.end.x - 140, r.get_center().y), 46, UI.YEL if Save.d.teeth >= Save.altar_cost(k) else UI.RED, "B", HORIZONTAL_ALIGNMENT_LEFT, 140, 8)
func _keep(f: Callable) -> void: # rebuild a list screen without losing the scroll position
	var y := 0; for s in scr.find_children("*", "ScrollContainer", true, false): y = s.scroll_vertical
	f.call(); await get_tree().process_frame; await get_tree().process_frame; if scr: for s in scr.find_children("*", "ScrollContainer", true, false): s.scroll_vertical = y
func _buy_altar(k: String) -> void:
	if Save.altar(k) >= Data.ALTAR[k].max or not Save.spend(Save.altar_cost(k)): return
	Save.d.altar[k] = Save.altar(k) + 1; Save.write(); Snd.play("bite", 0.8); Snd.play("reward", 1.0, -6); Save.buzz(40); _keep(altar)
func grimoire() -> void:
	var v := _open("grimoire", 0.88); _head(v, "GRIMOIRE", home); var l := _scroll(v); l.add_child(UI.label("CARDS  Tap to read. Unlocked cards can appear in descents.", 32, UI.DIM.lightened(0.3))); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); l.add_child(g); var cw := (_w() - 24) / 4
	for id in Data.CARDS: var o := Save.card_open(id); var b := _btn(g, "", UI.LIME, Vector2(cw, cw * 1.3), _peek.bind({id=id, up=false}, grimoire, "" if o else id)); b.card = {id=id, up=false}; b.cs = {dim=not o}; if not o: b.draw_x = _draw_lock.bind(id)
	l.add_child(UI.label("TRUE SIGILS  %d/%d" % [Save.d.trues.size(), Data.TRUES.size()], 52, UI.YEL, "h")); l.add_child(UI.label("Rings with the right elements have a second power. Draw one and awaken it to learn its name.", 32, UI.DIM.lightened(0.3)))
	for k in Data.TRUES: var tb := _plaque(l, 176); tb.col = UI.YEL if k in Save.d.trues else UI.DIM; tb.draw_x = _draw_true.bind(k)
	l.add_child(UI.label("HORRORS", 52, UI.RED, "h"))
	for id in Data.FOES: _plaque(l, 176).draw_x = _draw_foe.bind(id)
func _draw_lock(c: Control, r: Rect2, id: String) -> void: var p := r.get_center(); c.draw_circle(p, 50, Color(UI.INK, 0.8), true, -1, true); Glyph.put(c, "tooth", p - Vector2(0, 14), 22, UI.YEL, 4); UI.text(c, str(Data.CARDS[id].lock), p + Vector2(0, 24), 30, UI.YEL, "B", HORIZONTAL_ALIGNMENT_CENTER, 100)
func _draw_true(c: Control, r: Rect2, k: String) -> void:
	var d: Dictionary = Data.TRUES[k]; var own: bool = k in Save.d.trues; var need: Array = d.need if d.need.size() else [6, 6, 6]; var m := r.position + Vector2(96, r.size.y / 2); var pts := PackedVector2Array(); var n := need.size(); var skp := 2 if n == 5 else 1
	for i in n: pts.append(m + Vector2.from_angle(-PI / 2 + i * TAU / n) * 58)
	for i in n: c.draw_line(pts[i], pts[(i + skp) % n], UI.YEL if own else Color("4a3a66"), 6, true)
	for i in n: c.draw_circle(pts[i], 17, UI.INK, true, -1, true); c.draw_circle(pts[i], 13, Data.EL_COL[need[i]] if own else Color("4a3a66"), true, -1, true)
	UI.text(c, d.n if own else "?????", r.position + Vector2(190, 50), 46, UI.PALE if own else UI.DIM, "h", HORIZONTAL_ALIGNMENT_LEFT, 800, 8); UI.text(c, d.d if own else d.hint, r.position + Vector2(190, 106), 32, UI.DIM.lightened(0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, 800)
func _draw_foe(c: Control, r: Rect2, id: String) -> void: c.draw_texture_rect(UI.tex(id), Rect2(r.position + Vector2(16, 6), Vector2(150, 150)), false); UI.text(c, Data.FOES[id].n, r.position + Vector2(190, 50), 46, UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 800, 8); UI.text(c, Data.FOES[id].d, r.position + Vector2(190, 106), 32, UI.DIM.lightened(0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, 800)
func _unlock(id: String) -> void: if Save.spend(Data.CARDS[id].lock): Save.d.cards.append(id); Save.write(); Snd.play("win"); _peek({id=id, up=false}, grimoire)
func mirror() -> void:
	var v := _open("mirror", 0.84, 0.46); _head(v, "MIRROR", home); var l := _scroll(v); l.add_child(UI.label("INK  How your sigils look", 36, UI.CYAN, "B"))
	_swatches(l, Data.INKS, Save.d.inks, "ink"); l.add_child(UI.label("VISION  What the world melts into", 36, UI.PINK, "B")); _swatches(l, Data.VISIONS, Save.d.visions, "vision")
func _swatches(l: Node, src: Dictionary, own: Array, key: String) -> void:
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); l.add_child(g)
	for id in src: var b := _btn(g, "", UI.LIME if Save.d[key] == id else UI.DIM, Vector2((_w() - 20) / 3, 190), _wear.bind(src, own, key, id)); b.draw_x = _draw_swatch.bind(src[id], id in own, key)
func _draw_swatch(c: Control, r: Rect2, d: Dictionary, own: bool, key: String) -> void:
	var m := r.get_center(); var t := Time.get_ticks_msec() * 0.003
	if key == "ink":
		var p := PackedVector2Array(); for i in 25: var x := i / 24.0; p.append(Vector2(lerpf(r.position.x + 34, r.end.x - 34, x), m.y - 26 + sin(x * [7.0, 16.0, 5.0, 40.0, 11.0, 3.0][d.p] - t * 2) * [6.0, 14.0, 9.0, 12.0, 18.0, 2.0][d.p]))
		c.draw_polyline(p, Color(d.a), 14, true); c.draw_polyline(p, Color(d.b), 5, true)
	else: for i in 4: c.draw_rect(Rect2(r.position.x + 34 + i * (r.size.x - 68) / 4, m.y - 56, (r.size.x - 68) / 4, 54 + 10 * sin(t + i * 1.7)), Color(d.c[i]))
	UI.text(c, d.n, m + Vector2(0, 26), UI.fit(d.n, r.size.x - 30, 34), UI.PALE, "h", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
	if not own: UI.text(c, "%d teeth" % d.cost if d.cost > 0 else "omen: " + Data.OMENS[d.omen].n, m + Vector2(0, 60), 26, UI.YEL if d.cost > 0 and Save.d.teeth >= d.cost else UI.RED, "B", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
func _wear(src: Dictionary, own: Array, key: String, id: String) -> void:
	if not (id in own):
		if src[id].cost < 0 or not Save.spend(src[id].cost): Snd.play("deny"); return
		own.append(id); Snd.play("reward")
	Save.d[key] = id; Save.write(); board.style(); for k in board.seal_n: board.seal_n[k].material_override.set_shader_parameter("ink", Color(Data.INKS[Save.d.ink].a))
	_keep(mirror)
func _prog(k: String) -> float: return minf(1.0, float(Save.d.stats.get(Data.OMENS[k].s, 0)) / Data.OMENS[k].t)
func omens() -> void:
	if run: run = null; battle.visible = false; battle.run = null
	if demo == null: _demo_start()
	var v := _open("omens", 0.84); _head(v, "OMENS", home); var l := _scroll(v); var ks := Data.OMENS.keys(); ks.sort_custom(func(a, b): return (_prog(a) if not (a in Save.d.omens) else -1.0) > (_prog(b) if not (b in Save.d.omens) else -1.0)); for k in ks: _omen_row(l, k, _claim.bind(k))
func _omen_row(p: Node, k: String, f: Callable) -> void: var done: bool = k in Save.d.omens; var b := _btn(p, "", UI.LIME if _prog(k) >= 1 and not done else UI.DIM, Vector2(0, 156), f); b.draw_x = _draw_omen.bind(k, done); b.pulse = _prog(k) >= 1 and not done; b.mouse_filter = Control.MOUSE_FILTER_PASS if b.pulse else Control.MOUSE_FILTER_IGNORE
func _draw_omen(c: Control, r: Rect2, k: String, done: bool) -> void:
	var d: Dictionary = Data.OMENS[k]; var g := _prog(k); UI.text(c, d.n, r.position + Vector2(34, 38), 42, UI.DIM if done else UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 700, 7); UI.text(c, d.d, r.position + Vector2(34, 78), 29, UI.DIM.lightened(0.0 if done else 0.35), "b", HORIZONTAL_ALIGNMENT_LEFT, 740); var q := Rect2(r.position + Vector2(34, 104), Vector2(r.size.x - 290, 16)); c.draw_rect(q, UI.INK); c.draw_rect(Rect2(q.position, Vector2(q.size.x * g, 16)), UI.YEL if not done else UI.DIM)
	if done: UI.text(c, "TAKEN", Vector2(r.end.x - 120, r.get_center().y), 36, UI.DIM, "h", HORIZONTAL_ALIGNMENT_CENTER, 220)
	elif g >= 1: UI.text(c, "CLAIM", Vector2(r.end.x - 120, r.get_center().y - 22), 44, UI.LIME, "h", HORIZONTAL_ALIGNMENT_CENTER, 220, 8); UI.text(c, "+%d teeth" % d.r, Vector2(r.end.x - 120, r.get_center().y + 24), 30, UI.YEL, "B", HORIZONTAL_ALIGNMENT_CENTER, 220)
	else: UI.text(c, "+%d teeth" % d.r, Vector2(r.end.x - 120, r.get_center().y - 18), 32, UI.YEL, "B", HORIZONTAL_ALIGNMENT_CENTER, 220); UI.text(c, "%d/%d" % [mini(int(Save.d.stats.get(d.s, 0)), d.t), d.t], Vector2(r.end.x - 120, r.get_center().y + 22), 28, UI.DIM, "b", HORIZONTAL_ALIGNMENT_CENTER, 220)
func _claim(k: String) -> void: if _prog(k) >= 1 and not (k in Save.d.omens): Save.claim(k); Snd.play("reward"); Save.buzz(50); _keep(omens)
func settings(ret: Callable) -> void:
	var v := _open("settings", 0.9); _head(v, "SETTINGS", ret); _gap(v)
	for x in [["MUSIC", "music"], ["SOUND", "sfx"], ["TRIP INTENSITY", "trip"]]:
		v.add_child(UI.label(x[0], 44, UI.PALE, "h")); var h := _row(v, 10); var cur: float = Save.d.set[x[1]]
		for i in 6: var b := _btn(h, "", UI.LIME, Vector2((_w() - 50) / 6, 120), _opt.bind(x[1], i / 5.0, ret)); b.solid = cur >= i / 5.0 - 0.02 and i > 0; b.col = UI.LIME if b.solid or (i == 0 and cur < 0.1) else UI.DIM; b.text = "OFF" if i == 0 else ""; b.sz = 34
	v.add_child(UI.label("Trip intensity controls warping, flashes and colour drift.", 28, UI.DIM)); _gap(v, 10)
	_btn(v, "VIBRATION  %s" % ("ON" if Save.d.set.haptic else "OFF"), UI.CYAN, Vector2(0, 140), _opt.bind("haptic", not Save.d.set.haptic, ret)); _btn(v, "GRAPHICS  %s" % ("FULL" if Save.d.set.hd else "LIGHT"), UI.CYAN, Vector2(0, 150), _opt.bind("hd", not Save.d.set.hd, ret), "", "light saves battery on older phones")
	if ret == Callable(home): _btn(v, "REPLAY LESSON", UI.DIM, Vector2(0, 130), func(): Save.d.tut = 0; Save.write(); Snd.play("reward"); home())
	_gap(v)
func _opt(k: String, x, ret: Callable) -> void: Save.d.set[k] = x; Save.write(); Snd.volumes(); quality(); settings(ret)
