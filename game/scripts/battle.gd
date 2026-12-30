class_name Battle extends Control
## Everything the player touches during a descent: planting, drawing sigils, awakening, rites, tempo and feedback.
signal cleared(kind); signal died; signal want_pause; signal saved
var run: Run; var sim: Sim; var board: Board; var speed := 1.0; var slowmo := 0.0; var t := 0.0; var refill_t := 0.0; var active := false; var ended := 0.0
var H := 1920.0; var W := 1080.0; var sf := Vector2(16, 16)
var drag := -1; var dcard := {}; var dpos := Vector2.ZERO; var dfrom := Vector2.ZERO; var stroke: Sim.Idol = null; var stroke0: Sim.Idol = null; var stroked := false; var dt_touch := 0.0; var touches := {}; var pinch := 0.0; var pinch_a := 0.0
var sel: Sim.Idol = null; var info := {}; var floats: Array = []; var banner := {}; var cpos := {}; var flash := Color(0, 0, 0, 0); var ich_pop := 0.0; var san_pop := 0.0; var shown_ich := 0.0; var toast := {}
var b_begin: UI.Btn; var b_dose: UI.Btn; var b_cycle: UI.Btn; var b_pause: UI.Btn; var b_speed: UI.Btn; var b_feed: UI.Btn; var b_sac: UI.Btn; var b_cut: UI.Btn; var b_skip: UI.Btn; var b_pow: UI.Btn; var fresh_foe := ""; var shock := 0.0; var hyst := 0.0

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	b_pause = _b("", UI.DIM, Vector2(124, 124), "pause", func(): want_pause.emit())
	b_speed = _b("1X", UI.DIM, Vector2(124, 124), "", _speed); b_speed.sz = 44
	b_begin = _b("BEGIN", UI.LIME, Vector2(400, 150), "", begin); b_begin.solid = true; b_begin.sz = 66; b_begin.snd = "wave"; b_begin.pulse = true
	b_dose = _b("DOUBLE DOSE", UI.PINK, Vector2(300, 150), "", _dose, "harder, rarer loot"); b_dose.sz = 42
	b_cycle = _b("CYCLE", UI.CYAN, Vector2(190, 150), "", _cycle, "new hand: 2"); b_cycle.sz = 36
	b_feed = _b("FEED", UI.LIME, Vector2(330, 150), "graft", _feed); b_sac = _b("SACRIFICE", UI.RED, Vector2(330, 150), "burn", _sac); b_cut = _b("SEVER", UI.DIM, Vector2(330, 150), "sever", _cut, "cut its bonds")
	b_pow = _b("", UI.PINK, Vector2(470, 150), "", power); b_pow.sz = 46; b_pow.snd = "tap"; b_pow.draw_x = _draw_pow
	b_skip = _b("SKIP LESSON", UI.DIM, Vector2(260, 100), "", _skip); b_skip.sz = 28
func _b(tx: String, c: Color, s: Vector2, g: String, f: Callable, sub := "") -> UI.Btn: var b := UI.Btn.new(tx, c, s, g, sub); b.mouse_filter = MOUSE_FILTER_STOP; add_child(b); b.hit.connect(f); return b
func bind(r: Run, bd: Board) -> void:
	run = r; sim = r.sim; board = bd; active = true; ended = 0; sel = null; info = {}; floats.clear(); cpos.clear(); drag = -1; dcard = {}; stroke = null; shown_ich = sim.ichor; visible = true; Snd.area(run.area); b_pow.text = Data.VESSELS[run.vessel].pw; b_pow.col = Data.EL_COL[Data.VESSELS[run.vessel].el]; fresh_foe = ""
	for g in run.preview: if fresh_foe == "" and not (g.id in Save.d.met): fresh_foe = g.id
	if run.wave == 0 and run.night <= 0: say(Data.AREAS[run.area].n, Data.AREAS[run.area].rule, UI.PINK, 4.0)
	else: say(wave_name(), "", UI.PINK)
func wave_name() -> String: return "NIGHT %d" % (run.night + 1) if run.night >= 0 else "WAVE %d" % (run.wave + 1)
func power() -> void:
	if sim.use_power(): return
	Snd.play("deny"); tip("Kill to charge it" if sim.wave_on else "Save it for the horde")
func _draw_pow(c: Control, r: Rect2) -> void:
	var k := clampf(sim.power / sim.power_need(), 0, 1); var q := Rect2(r.position + Vector2(24, 11), Vector2(r.size.x - 48, 13)); c.draw_rect(q, UI.INK); c.draw_rect(Rect2(q.position, Vector2(q.size.x * k, 13)), b_pow.col.lightened(0.5 * absf(sin(t * 6)) if k >= 1 else 0.0))
func say(a: String, b := "", c := UI.LIME, d := 2.0) -> void: banner = {a=a, b=b, c=c, t=0.0, d=d}
func tip(s: String) -> void: toast = {s=s, t=1.6}
func fl(p: Vector2, s: String, c: Color, sz := 34, y := 0.9) -> void:
	if floats.size() > 46: floats.pop_front()
	floats.append({p=p + Vector2(randf_range(-0.2, 0.2), 0), s=s, c=c, z=sz, t=0.0, y=y})

# ---------- actions ----------
func _speed() -> void: speed = 2.0 if speed == 1.0 else (3.0 if speed == 2.0 else 1.0); b_speed.text = "%dX" % int(speed)
func begin() -> void:
	if sim.wave_on or not active: return
	sel = null; info = {}; run.start_wave(); Save.buzz(40); Snd.mood(2 if run.is_boss() or run.dose else 1)
	say(wave_name(), "something big is behind the door" if run.is_boss() else "", UI.RED if run.is_boss() else UI.LIME, 1.6)
	for g in run.preview: if not (g.id in Save.d.met): Save.d.met.append(g.id)
	fresh_foe = ""
func _dose() -> void: run.set_dose(not run.dose); Snd.play("rite" if run.dose else "cut", 1.3)
func _cycle() -> void:
	if run.cycle(): Snd.play("card"); cpos.clear()
	else: Snd.play("deny"); tip("Cycling needs 2 ichor and cards left to draw")
func _feed() -> void:
	if sel and run.feed(sel): Snd.play("place", 1.3); Save.buzz(25)
	else: Snd.play("deny")
func _sac() -> void:
	if sel: run.sacrifice(sel); sel = null; Snd.play("bite", 0.7)
func _cut() -> void:
	if sel: for l in sel.links.duplicate(): sim.sever(sel, l)
	sel = null
func _skip() -> void: Save.d.tut = 1; Save.write()
func try_awaken(p: Vector2) -> bool:
	if sim.wave_on and sim.power >= sim.power_need() and board.screen(sim.core, 0.8).distance_to(p) < board.px_per_m() * 1.15: return sim.use_power()
	for s in sim.seals:
		if s.charge >= s.need and sim.wave_on and board.screen(s.c).distance_to(p) < maxf(100, board.px_per_m() * 0.8): return sim.awaken(s)
	return false

# ---------- touch ----------
func hand_y() -> float: return H - sf.y - 318
func card_rect(i: int) -> Rect2:
	var n := run.hand.size(); var cw := minf(236, (W - 40) / maxi(n, 4)); return Rect2(W / 2 + (i - (n - 1) / 2.0) * cw - cw / 2 + 6, hand_y(), cw - 12, 306)
func _unhandled_input(e: InputEvent) -> void:
	if not active or ended > 0 or not visible: return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1: _down(e.position, e.index)
			elif touches.size() == 2: _cancel(); var v := touches.values(); pinch = v[0].distance_to(v[1]); pinch_a = (v[1] - v[0]).angle()
		else:
			touches.erase(e.index)
			if e.index == drag: _up(e.position); drag = -1
	elif e is InputEventScreenDrag:
		if not touches.has(e.index): return
		touches[e.index] = e.position
		if touches.size() == 2:
			var v := touches.values(); var d: float = v[0].distance_to(v[1]); var a: float = (v[1] - v[0]).angle(); board.zoom = clampf(board.zoom * d / maxf(pinch, 1), 1.0, 2.4); board.yaw = clampf(board.yaw + angle_difference(pinch_a, a), -0.7, 0.7); pinch = d; pinch_a = a; _pan(e.relative * 0.5)
		elif e.index == drag:
			if dcard.is_empty() and stroke == null: _pan(e.relative)
			else: _move(e.position)
func _pan(r: Vector2) -> void:
	if board.zoom > 1.03: board.pan = (board.pan - (r / board.px_per_m()).rotated(-board.yaw)).clamp(Vector2(-4, -6), Vector2(4, 6))
func _cancel() -> void: dcard = {}; stroke = null; board.ghost = {}; drag = -1
func _down(p: Vector2, i: int) -> void:
	drag = i; dfrom = p; dpos = p; dt_touch = t; info = {}
	if sel == null: for k in run.hand.size(): if card_rect(k).grow(4).has_point(p): dcard = run.hand[k]; Snd.play("pick"); Save.buzz(8); return
	if p.y > hand_y() - 160: return
	if try_awaken(p): _cancel(); return
	var g := board.ground_at(p); stroke = sim.idol_at(g + Vector2(0, 0.3), maxf(0.8, 62 / board.px_per_m())); stroke0 = stroke; stroked = false
	if stroke == null: sel = null
	else: Snd.play("tap", 1.4)
func _move(p: Vector2) -> void:
	dpos = p
	if dcard.size(): _ghost(); return
	var g := board.ground_at(p); var o := sim.idol_at(g + Vector2(0, 0.25), 0.85)
	if o and o != stroke:
		if sim.find_bond(stroke, o): sim.sever(stroke, o); stroke = o; stroked = true; Save.buzz(15)
		elif sim.can_bond(stroke, o): sim.bond(stroke, o); stroke = o; stroked = true; Save.buzz(22)
		elif toast.get("t", 0.0) <= 0: tip("Too far. A NAIL stretches further."); Snd.play("deny")
func _ghost() -> void:
	var c: Dictionary = Data.CARDS[dcard.id]; var g := board.ground_at(dpos - Vector2(0, 130))
	if dpos.y > hand_y() - 20: board.ghost = {}; return
	if c.kind == "rite": board.ghost = {} if c.r <= 0 else {id="", pos=g, ok=true, r=c.r, rite=true, c=Data.EL_COL[c.el]}; return
	var m := sim.idol_at(g, 0.7)
	if m and m.id == dcard.id and m.lvl < sim.cap: board.ghost = {id=dcard.id, pos=m.pos, ok=true, r=1.1, rite=true, c=Color.WHITE, merge=m}; return
	var s := sim.snap(g); board.ghost = {id=dcard.id, pos=s if s != Vector2.INF else g, ok=s != Vector2.INF, r=maxf(c.rng, 0.7) if c.rng < 8 else 1.2, rite=false, c=Data.EL_COL[c.el]}
func _up(p: Vector2) -> void:
	if dcard.size():
		var c := dcard; var d: Dictionary = Data.CARDS[c.id]; dpos = p; _ghost(); var g := board.ghost; board.ghost = {}; dcard = {}
		if p.distance_to(dfrom) < 24: info = {} if info.get("c") == c else {c=c}; Snd.play("card"); return
		if p.y > hand_y() - 20: return
		if sim.ichor < run.cost(c): Snd.play("deny"); tip("Not enough ichor"); ich_pop = 1; Save.buzz(30); return
		if d.kind == "rite":
			if not sim.wave_on and not (c.id in ["bloodlet", "lullaby"]): Snd.play("deny"); tip("Save rites for the horde"); return
			if c.id == "dejavu" and run.last_rite == "": Snd.play("deny"); tip("Cast another rite first"); return
			if c.id == "falsegod" and sim.seals.is_empty(): Snd.play("deny"); tip("You have no seals to wake"); return
			run.play_rite(c, g.pos if g.size() else sim.core); Snd.play("rite" if c.id != "scream" else "hurt", 1.0 if c.id != "scream" else 1.9); Save.buzz(45)
			if c.id == "molarfall": slowmo = 0.12
		elif g.get("merge"): run.merge(c, g.merge); Snd.play("place", 1.5); Save.buzz(35)
		elif g.size() and g.ok: run.play_idol(c, g.pos); Save.buzz(30)
		else: Snd.play("deny"); tip("Nothing grows there")
		refill_t = 0.35
	elif stroke0:
		if not stroked and p.distance_to(dfrom) < 40: sel = stroke0 if sel != stroke0 else null; Snd.play("card")
		stroke = null; stroke0 = null

# ---------- frame ----------
func _process(dt: float) -> void:
	if not visible or run == null: return
	var v := get_viewport_rect().size; W = v.x; H = v.y; sf = UI.safe(get_viewport()); t += dt; _layout()
	board.insets = Vector2((sf.x + (240 if not sim.wave_on else 190)) / H, (sf.y + 500) / H)
	Snd.wet = sim.flood.z; slowmo = maxf(0, slowmo - dt); shock = maxf(0, shock - dt * 2.2); var ts := 0.0 if not active else (speed if slowmo <= 0 else 0.22)
	if active and ended <= 0:
		var left := dt * ts
		while left > 0.0001: var s := minf(left, 0.034); sim.step(s); left -= s
		if refill_t > 0: refill_t -= dt * maxf(1, speed); if refill_t <= 0: if run.draw_one(): Snd.play("card", 1.1, -4)
		elif run.hand.size() < run.hand_size() and run.draw.size() + run.discard.size() > 0: refill_t = 0.4
	elif ended > 0:
		ended -= dt; sim.t += dt
		if ended <= 0:
			active = false
			if sim.over: died.emit()
			else: cleared.emit(run.wave_done())
	var evs := sim.ev; sim.ev = []; for e in evs: board.fx(e); _ev(e)
	if sel and not (sel in sim.idols): sel = null
	if sel and drag < 0: board.ghost = {id="", pos=sel.pos, ok=true, r=maxf(0.8, sim.reach(sel) if sim.reach(sel) < 8 else 0.8), rite=false, c=Data.EL_COL[sel.el]}; board.ghost.rite = true
	elif drag < 0: board.ghost = {}
	var tr: float = 0.18 + run.act * 0.16 + minf(0.25, maxi(0, run.night) * 0.012) + minf(0.35, sim.combo / 90.0) + (0.2 if run.dose else 0.0) + (0.12 if run.is_boss() and sim.wave_on else 0.0); board.trip = lerpf(board.trip, tr, minf(1, dt * 1.5))
	for f in floats: f.t += dt * 1.5
	floats = floats.filter(func(f): return f.t < 1); if banner.size(): banner.t += dt; if banner.t > banner.d: banner = {}
	if toast.size(): toast.t -= dt; if toast.t <= 0: toast = {}
	flash.a = maxf(0, flash.a - dt * 2.5); ich_pop = maxf(0, ich_pop - dt * 4); san_pop = maxf(0, san_pop - dt * 1.5); shown_ich = move_toward(shown_ich, sim.ichor, dt * 30); queue_redraw()
func _ev(e: Array) -> void:
	match e[0]:
		"hit":
			if e[2] < 1.5: return
			var c: Color = {idol=UI.PALE, bond=UI.CYAN, crux=UI.YEL, seal=UI.PINK, tick=Color("ff9ad0"), rite=Color("ffb01f"), share=Color("9df7ff")}.get(e[3], UI.PALE)
			if e[3] != "tick" or e[2] > 12: fl(e[1], str(int(e[2])), c, clampi(int(24 + sqrt(e[2]) * 2.4), 26, 64) + (12 if e[4] else 0))
		"kill":
			Snd.play("pop", 0.8 + minf(sim.combo, 48) * 0.028, -3, 0.03); ich_pop = 0.6
			if e[1].boss: slowmo = 0.9; flash = Color(1, 1, 1, 0.8); Snd.play("awaken", 0.8); Snd.play("roar", 1.3); Save.buzz(400, 1.0); shock = 1.0
		"combo":
			if e[1] >= 10: hyst = 1.0; Snd.play("ichor", 1.0 + e[1] * 0.01)
		"shoot": Snd.play({gazer="gaze", gnasher="bite", thorn="thorn", bell="bell", hollow="void", brood="place", rot="cut", argus="gaze", undertow="splash", swallow="void", jackpot="ichor", sub="place"}.get(e[1].id, "gaze"), randf_range(0.92, 1.1), -9, 0.07)
		"spawn":
			if e[1].boss: board.foc = {f=e[1], t=0.0}; slowmo = 1.1; Snd.play("roar", 0.9); Snd.play("wave", 0.6); Save.buzz(250, 0.8); say(Data.FOES[e[1].id].n, Data.FOES[e[1].id].d, UI.RED, 2.6)
		"power": Snd.play("power"); Snd.play("awaken", 0.7, -4); slowmo = 0.35; flash = Color(b_pow.col, 0.6); shock = 1.0; Save.buzz(220, 1.0); say(b_pow.text, "", b_pow.col, 1.3)
		"draw": for k in e[1]: run.draw_one(2)
		"truth":
			Snd.play("truth"); slowmo = 0.5; Save.buzz(300, 0.7); var tr: Dictionary = Data.TRUES[e[1]]; say(tr.n, "TRUE SIGIL FOUND  +20 teeth.  " + tr.d, UI.YEL, 3.6); run.teeth += 20
			if not (e[1] in Save.d.trues): Save.d.trues.append(e[1]); Save.stat_max("trues", Save.d.trues.size()); Save.write()
		"twist": fl(e[1].pos, Data.TWISTS[e[1].twist], Data.TWIST_COL[e[1].twist], 46, 1.6); Snd.play("static", 0.8, -4)
		"bounty": Snd.play("coin", 1.0, -2); fl(e[1], "+TOOTH", UI.YEL, 44, 1.4)
		"immune": if randf() < 0.12: fl(e[1], "veiled", Color("c49bff"), 28, 1.2)
		"sleep": Snd.play("bell", 0.7, -4); fl(e[1], "asleep", Color("9df7ff"), 36, 1.3)
		"gate": Snd.play("static", 1.3, -10, 0.12)
		"lid": Snd.play("place", 0.6)
		"spring": Snd.play("spring"); Save.buzz(60)
		"devour": Snd.play("bite", 0.6); fl(e[1], "devoured", UI.RED, 40, 0.8)
		"swap": Snd.play("static", 0.7); shock = 0.7; Save.buzz(90); fl(e[1], "swapped", UI.RED, 38, 1.5)
		"thump": Snd.play("pop", 0.35, -13, 0.3)
		"gulp": Snd.play("void", 0.8, -3)
		"jackpot": Snd.play("coin"); fl(e[1], "JACKPOT", UI.YEL, 54, 1.4); ich_pop = 0.8
		"splash": Snd.play("splash", 1.0, -12, 0.12)
		"flood": Snd.play("splash", 0.5, 0); fl(e[1], "THE WATER RISES", UI.CYAN, 50, 0.6)
		"tick": Snd.play("gaze", 0.6, -6)
		"mend": Snd.play("reward", 1.3, -6); fl(e[1], "+1 sanity", UI.LIME, 40, 2.2)
		"cleave": Snd.play("bite", 0.8)
		"slash": Snd.play("bond", 1.6 + randf() * 0.4, -12, 0.06)
		"crux": Snd.play("thorn", 0.7, -6)
		"drip": Snd.play("ichor", 1.0, -8); fl(e[1], "+1", UI.RED, 34, 1.4); ich_pop = 0.8
		"place": Snd.play("place")
		"bond": Snd.play("bond", [0.75, 0.89, 1.0, 1.12, 1.33, 1.5][mini(5, sim.bonds.size() % 6)])
		"sever": Snd.play("cut")
		"cut": Snd.play("cut", 0.8, -4)
		"seal":
			if Save.d.tut == 0: e[1].charge = e[1].need * 0.85
			Snd.play("seal", 1.0 + 0.06 * (e[1].n - 3)); Save.buzz(70); var tk: String = e[1].truth
			if tk != "" and sim.known.has(tk): say(Data.TRUES[tk].n, Data.TRUES[tk].d, UI.YEL, 2.0)
			elif tk != "": say(Data.seal_name(e[1].n), "This one has a name. Awaken it to learn it.", UI.YEL, 2.4)
			else: say(Data.seal_name(e[1].n), Data.EL_SEAL[e[1].el], Data.EL_COL[e[1].el], 1.7)
			if e[1].wombs: fl(e[1].c, "THE EGG FEEDS IT", UI.YEL, 40, 0.7)
		"ready": Snd.play("reward", 0.8, -4, 0.4); Save.buzz(40)
		"awaken": Snd.play("awaken"); slowmo = 0.28; flash = Color(Data.EL_COL[e[1].el], 0.55); shock = 1.0; Save.buzz(160, 1.0)
		"hurt": Snd.play("hurt"); san_pop = 1; flash = Color(0.8, 0, 0.1, 0.5); shock = maxf(shock, 0.5); Save.buzz(130, 1.0)
		"skull": say("NOT YET", "the second skull cracks", UI.PALE)
		"stomp": Snd.play("awaken", 1.5, -4)
		"petrify": Snd.play("void", 1.4)
		"warp": Snd.play("roar", 1.2); say("NO", "it refuses to stay dead", UI.LIME, 1.3); shock = 1.0
		"heal": Snd.play("seal", 1.8, -14)
		"implode", "burst": Snd.play("pop", 0.5, -2)
		"clear": ended = 1.1; say("SURVIVED", "the walls stop breathing for a moment", UI.LIME, 1.6); Snd.play("win" if run.is_boss() else "reward"); Snd.mood(0); _cancel()
	if sim.over and ended <= 0 and active: ended = 1.8; Snd.play("lose"); Snd.mood(0); flash = Color(0, 0, 0, 1); say("YOU WOKE UP", "wrong", UI.RED, 3.0); _cancel()

func _layout() -> void:
	var pl := active and not sim.wave_on and ended <= 0; var y := hand_y() - 164; var s := sel != null and active
	b_pause.position = Vector2(14, sf.x); b_speed.position = Vector2(W - 138, sf.x); b_begin.visible = pl and not s; b_dose.visible = pl and not s and Save.d.tut > 0; b_cycle.visible = active and not s and ended <= 0 and Save.d.tut > 0
	b_begin.position = Vector2(W / 2 - 200, y); b_dose.position = Vector2(W - 316, y); b_cycle.position = Vector2(W - 206, y) if not pl else Vector2(166, y)
	if pl: b_cycle.position.x = 150; b_begin.position.x = W / 2 - 195
	b_dose.sub = "swallowed" if run.dose else "harder, rarer loot"; b_dose.solid = run.dose; b_cycle.on = sim.ichor >= 2; b_begin.on = Save.d.tut > 0 or step_i() >= 3
	for b in [b_feed, b_sac, b_cut]: b.visible = s
	if s:
		var x := W / 2 - 510; for b in [b_feed, b_cut, b_sac]: b.position = Vector2(x, hand_y() + 150); x += 345
		var mx := sel.lvl >= sim.cap; b_feed.sub = "fully grown" if mx else "%d ichor: level %d" % [sim.feed_cost(sel), sel.lvl + 1]; b_feed.on = not mx and sim.ichor >= sim.feed_cost(sel); b_sac.sub = "+%d, card returns" % run.refund(sel); b_cut.on = sel.links.size() > 0
	b_pow.visible = active and sim.wave_on and not s and ended <= 0 and Save.d.tut > 0; b_pow.position = Vector2(W / 2 - 265, y); b_pow.pulse = sim.power >= sim.power_need(); b_pow.solid = b_pow.pulse; b_pow.sub = Data.VESSELS[run.vessel].pd if b_pow.pulse else "%d of %d kills" % [int(sim.power), int(ceil(sim.power_need()))]
	b_skip.visible = active and Save.d.tut == 0; b_skip.position = Vector2(W - 294, sf.x + 388)

# ---------- drawing ----------
func _draw() -> void:
	if run == null: return
	if flash.a > 0.01: draw_rect(Rect2(0, 0, W, H), Color(flash, flash.a * 0.6 * lerpf(0.12, 1.0, Save.d.set.trip)))
	for f in sim.foes:
		if f.hp < f.mhp and not f.boss: var p := board.screen(f.pos, 1.25 * f.s + (0.6 if f.fly else 0.0)); draw_rect(Rect2(p - Vector2(30, 5), Vector2(60, 11)), UI.INK); draw_rect(Rect2(p - Vector2(28, 3), Vector2(56 * clampf(f.hp / f.mhp, 0, 1), 7)), UI.RED if f.armor <= 0 else Color("d8c79a"))
	for i in sim.idols:
		var p := board.screen(i.pos + Vector2(0, 0.52)); for k in (i.lvl if i.lvl < 5 else 1): draw_circle(p + Vector2((k - (i.lvl - 1) / 2.0) * 17, 0), 8, UI.INK, true, -1, true); draw_circle(p + Vector2((k - (i.lvl - 1) / 2.0) * 17, 0), 5, Data.EL_COL[i.el], true, -1, true)
		if i.lvl > 4: UI.text(self, str(i.lvl), p + Vector2(0, -2), 34, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 60, 10)
		if not sim.wave_on and i.links.size() < 2 and sim.idols.size() > 1: draw_arc(board.screen(i.pos), board.px_per_m() * 0.5, t * 2 + i.phase * 6, t * 2 + i.phase * 6 + 4.2, 20, Color(1, 1, 1, 0.35 + 0.2 * sin(t * 5)), 4, true)
	if stroke and drag >= 0:
		var a := board.screen(stroke.pos, 0.5); var o := false; draw_line(a, dpos, UI.INK, 16, true); draw_line(a, dpos, Color(Data.INKS[Save.d.ink].a), 8, true); draw_circle(dpos, 15, Color.WHITE, true, -1, true)
		for i in sim.idols: if i != stroke and sim.can_bond(stroke, i): draw_arc(board.screen(i.pos, 0.4), board.px_per_m() * 0.62, 0, TAU, 28, Color(UI.LIME, 0.5 + 0.4 * sin(t * 9)), 6, true); o = true
		if not o and sim.idols.size() > 1: UI.text(self, "nothing in reach", dpos - Vector2(0, 70), 32, UI.RED, "B", HORIZONTAL_ALIGNMENT_CENTER, 500, 8)
	if sim.wave_on:
		for s in sim.seals: if s.charge >= s.need: var p := board.screen(s.c); var k := 1 + 0.12 * sin(t * 10); draw_arc(p, 88 * k, 0, TAU, 40, Color.WHITE, 7, true); UI.text(self, "AWAKEN" if s.truth == "" else (Data.TRUES[s.truth].n if sim.known.has(s.truth) else "WHAT IS THIS?"), p + Vector2(0, 116), 40, Color.WHITE if s.truth == "" else UI.YEL, "h", HORIZONTAL_ALIGNMENT_CENTER, 420, 12)
	for f in floats: var k: float = f.t; var z := int(f.z * (1.5 - minf(k * 5, 0.5))); UI.text(self, f.s, board.screen(f.p, f.y + k * 0.9), z, Color(f.c, 1 - k * k), "B", HORIZONTAL_ALIGNMENT_CENTER, 300, int(9 * (1 - k)))
	_top(); _bottom(); _tut()
	if banner.size():
		var k: float = banner.t; var a := clampf(minf(k * 6, (banner.d - k) * 4), 0, 1); var s := 1.0 + 0.7 * pow(maxf(0, 1 - k * 5), 2); var y := H * 0.36 if not sim.wave_on and sim.idols.is_empty() else (sf.x + 330 if Save.d.tut > 0 else H * 0.60); draw_set_transform(Vector2(W / 2, y), sin(k * 9) * 0.02 * maxf(0, 1 - k), Vector2(s, s)); draw_colored_polygon(PackedVector2Array([Vector2(-W, -78), Vector2(-120, -96), Vector2(W, -70), Vector2(W, 74), Vector2(160, 98), Vector2(-W, 80)]), Color(UI.INK, 0.72 * a))
		UI.text(self, banner.a, Vector2(0, -14 if banner.b != "" else 0), UI.fit(banner.a, W - 60, 112), Color(banner.c, a), "h", HORIZONTAL_ALIGNMENT_CENTER, W, int(18 * a)); var lg: bool = UI.font("b").get_string_size(banner.b, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x > W - 60
		if lg: draw_colored_polygon(PackedVector2Array([Vector2(-W, 78), Vector2(W, 72), Vector2(W, 128), Vector2(-W, 122)]), Color(UI.INK, 0.72 * a))
		if banner.b != "": UI.para(self, banner.b, Rect2(-W / 2 + 40, 38, W - 80, 88 if lg else 44), 34, Color(UI.PALE, a), HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)
func _top() -> void:
	var y := sf.x; var r := Rect2(150, y + 8, W - 300, 54); var k := clampf(sim.sanity / float(sim.max_sanity), 0, 1); var c := UI.LIME.lerp(UI.RED, 1 - k)
	UI.slab(self, r, UI.INK, UI.PALE.lerp(UI.RED, san_pop), 5, 4, 9); draw_rect(Rect2(r.position + Vector2(10, 10), Vector2((r.size.x - 20) * k, 34)), c.darkened(0.15 - 0.15 * sin(t * 4)))
	for i in range(1, sim.max_sanity): draw_line(r.position + Vector2(10 + (r.size.x - 20) * i / sim.max_sanity, 10), r.position + Vector2(10 + (r.size.x - 20) * i / sim.max_sanity, 44), UI.INK, 3)
	UI.text(self, "SANITY %d/%d" % [sim.sanity, sim.max_sanity], r.get_center(), 30, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 500, 9)
	UI.text(self, ("%s   NIGHT %d   POT +%d%%" % [Data.AREAS[run.area].n, run.night + 1, run.pot] if run.night >= 0 else "%s   %d/%d%s" % [Data.AREAS[run.area].n, run.wave + 1, Data.WAVES, "   DEPTH %d" % run.depth if run.depth else ""]), Vector2(W / 2, y + 92), 34, UI.PALE, "h", HORIZONTAL_ALIGNMENT_CENTER, W - 300, 9)
	var bs: Sim.Foe = null; for f in sim.foes: if f.boss: bs = f
	if bs: var q := Rect2(60, y + 138, W - 120, 46); UI.slab(self, q, UI.INK, UI.RED, 9, 4, 10); draw_rect(Rect2(q.position + Vector2(8, 8), Vector2((q.size.x - 16) * clampf(bs.hp / bs.mhp, 0, 1), 30)), Color("d3122a")); UI.text(self, Data.FOES[bs.id].n, q.get_center(), 32, Color.WHITE, "h", HORIZONTAL_ALIGNMENT_CENTER, 900, 9)
	elif not sim.wave_on and active and ended <= 0:
		var cnt := {}; var tw := {}; for g in run.preview: cnt[g.id] = cnt.get(g.id, 0) + g.n; if g.get("tw", 0): tw[g.id] = g.tw
		var n := cnt.size(); var i := 0
		for id in cnt: var p := Vector2(W / 2 + (i - (n - 1) / 2.0) * 128, y + 176); draw_circle(p, 54, Color(UI.INK, 0.8), true, -1, true); draw_arc(p, 54, 0, TAU, 32, Data.TWIST_COL[tw[id]] if tw.has(id) else UI.RED if Data.FOES[id].get("boss", false) else UI.DIM, 4, true); draw_texture_rect(UI.tex(id), Rect2(p - Vector2(46, 48), Vector2(92, 92)), false); UI.text(self, "x%d" % cnt[id], p + Vector2(32, 42), 32, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 120, 10); i += 1
		if fresh_foe != "" and Save.d.tut > 0 and banner.is_empty(): UI.slab(self, Rect2(40, y + 252, W - 80, 104), Color(UI.INK, 0.9), UI.RED, 31, 4, 10); UI.para(self, "NEW  %s.  %s" % [Data.FOES[fresh_foe].n, Data.FOES[fresh_foe].d], Rect2(66, y + 264, W - 132, 80), 34, UI.PALE, HORIZONTAL_ALIGNMENT_CENTER, true)
		elif tw.size() and banner.is_empty() and Save.d.tut > 0: var tk: int = tw.values()[0]; UI.text(self, "TWISTED %s: %s, %s" % [Data.FOES[tw.keys()[0]].n, Data.TWISTS[tk].to_lower(), Data.TWIST_D[tk]], Vector2(W / 2, y + 270), 32, Data.TWIST_COL[tk].lightened(0.2), "B", HORIZONTAL_ALIGNMENT_CENTER, W, 10)
	hyst = maxf(0, hyst - get_process_delta_time() * 0.9)
	if hyst > 0: UI.text(self, "HYSTERIA +1", Vector2(W - 150, y + 316 - 30 * (1 - hyst)), 40, Color(UI.YEL, minf(1, hyst * 3)), "h", HORIZONTAL_ALIGNMENT_CENTER, 300, 10)
	if sim.combo > 4: var s := 1 + 0.25 * maxf(0, sim.combo_t - 2.1) / 0.3; UI.text(self, "x%d" % sim.combo, Vector2(W - 84, y + 236), int(70 * s), UI.YEL, "h", HORIZONTAL_ALIGNMENT_CENTER, 200, 14); draw_rect(Rect2(W - 134, y + 280, 100 * clampf(sim.combo_t / 2.4, 0, 1), 7), UI.YEL)
func _bottom() -> void:
	if not active: return
	var ip := Vector2(82, hand_y() - 86); draw_circle(ip, 64 + ich_pop * 8, UI.INK, true, -1, true); draw_circle(ip, 55 + ich_pop * 8, Color("c4122a").lightened(ich_pop * 0.4), true, -1, true); Glyph.put(self, "ichor", ip - Vector2(0, 8), 62, Color(1, 1, 1, 0.22), 5); UI.text(self, str(int(shown_ich)), ip, 62, Color.WHITE, "B", HORIZONTAL_ALIGNMENT_CENTER, 160, 12)
	if sel:
		var d: Dictionary = Data.CARDS[sel.id]; UI.slab(self, Rect2(20, hand_y() - 20, W - 40, 160), UI.SLAB, Data.EL_COL[d.el], 3, 5); draw_texture_rect(UI.tex(sel.id), Rect2(34, hand_y() - 10, 140, 140), false)
		UI.text(self, "%s  LV %d" % [d.n, sel.lvl], Vector2(190, hand_y() + 18), 44, UI.PALE, "h", HORIZONTAL_ALIGNMENT_LEFT, 800, 8); var dm := float(d.dmg) * sim.lvm(sel) * (1 + sim.m("dmg")); UI.para(self, ("%d damage every %.1fs.  " % [dm, d.cd] if dm > 0 else "") + "Bond power %d. Its bonds: %s." % [sim.pw(sel), Data.EL_BOND[d.el]], Rect2(190, hand_y() + 46, W - 240, 84), 30, UI.DIM.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT); return
	for i in run.hand.size():
		var c: Dictionary = run.hand[i]; var r := card_rect(i); var id := c.get("uid", 0) as int; if id == 0: c["uid"] = randi() + 1; id = c.uid
		var cur: Vector2 = cpos.get(id, Vector2(W + 200, H)); var tg := r.position + Vector2(0, 6 * sin(t * 2 + i)); var held := drag >= 0 and dcard == c
		if held: tg = dpos - r.size * Vector2(0.5, 0.5); if dpos.y < hand_y() - 20: tg = Vector2(dpos.x - r.size.x * 0.3, H - 90)
		cur = cur.lerp(tg, minf(1, get_process_delta_time() * (26 if held else 13))); cpos[id] = cur; UI.card(self, Rect2(cur, r.size), c, {dim=sim.ichor < run.cost(c), cost=run.cost(c), t=t * 0.5, sel=held})
	if dcard.size() and drag >= 0 and dpos.y < hand_y() - 20: var g := board.ghost; var m := "LEVEL UP" if g.get("merge") else (("RELEASE TO CAST" if Data.CARDS[dcard.id].r <= 0 else "") if Data.CARDS[dcard.id].kind == "rite" else ""); if m != "": UI.text(self, m, dpos - Vector2(0, 230), 48, Color.WHITE, "h", HORIZONTAL_ALIGNMENT_CENTER, 700, 12)
	if info.size(): UI.card(self, Rect2(W / 2 - 210, hand_y() - 800, 420, 610), info.c, {big=true, t=t * 0.5})
	if toast.size(): UI.text(self, toast.s, Vector2(W / 2, hand_y() - 205), 38, Color(UI.PALE, minf(1, toast.t * 3)), "B", HORIZONTAL_ALIGNMENT_CENTER, W, 12)

# ---------- first descent lesson ----------
func step_i() -> int:
	if sim.wave_on: return 5 if sim.seals.any(func(s): return s.charge >= s.need) else 4
	return 3 if sim.seals.size() else (0 if sim.idols.size() < 3 else (1 if sim.bonds.size() < 1 else 2))
func _tut() -> void:
	if Save.d.tut > 0 or not active: return
	if sim.st.awakens > 0 or run.wave > 1: Save.d.tut = 1; Save.write(); return
	var k := step_i(); var s: String = ["Drag 3 idols onto the flesh, close to the road and to each other", "Now draw. Press an idol and trace to the next one", "Keep tracing back to the first idol. Close the ring", "Your sigil is awake. BEGIN", "Every death feeds the ring. Dying inside feeds it most", "THE EYE IS OPEN. TAP IT"][k]
	var r := Rect2(40, sf.x + 250, W - 80, 128)
	UI.slab(self, r, Color(UI.INK, 0.92), UI.YEL, 21, 5); UI.para(self, s, Rect2(r.position + Vector2(24, 12), r.size - Vector2(48, 24)), 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true); var f := fmod(t * 0.6, 1.0); var e := smoothstep(0.1, 0.8, f); var a := Vector2.ZERO; var b := Vector2.ZERO
	if k == 0 and run.hand.size(): a = card_rect(0).get_center(); b = board.screen(sim.at(0, sim.plen[0] * [0.42, 0.55, 0.5][sim.idols.size()]) + Vector2([1.1, -1.1, 1.2][sim.idols.size()], 0.9))
	elif k in [1, 2] and sim.idols.size() > 2: var l := sim.idols; var i := mini(sim.bonds.size(), 2); a = board.screen(l[i].pos, 0.4); b = board.screen(l[(i + 1) % 3].pos, 0.4)
	elif k == 3: a = b_begin.position + Vector2(300, 90); b = a
	else: return
	if drag < 0: var p := a.lerp(b, e); draw_line(a, p, Color(1, 1, 1, 0.35), 10, true); draw_circle(p, 38, Color(1, 1, 1, 0.35), true, -1, true); draw_arc(p, 38 + 22 * f, 0, TAU, 32, Color(1, 1, 1, 1 - f), 6, true)
