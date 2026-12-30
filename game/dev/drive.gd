extends Node
## Plays the real game through real touch input and takes screenshots. args: scenario
var M: Node; var out := "/tmp/claude-0/s/023499674075/scratchpad/"
func w(s: float) -> void: RenderingServer.render_loop_enabled = false; await get_tree().create_timer(s, true, false, true).timeout
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in 5: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + n + ".jpg", 0.9)
func touch(p: Vector2, dn: bool, i := 0) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = dn; get_viewport().push_input(e, true)
func move(p: Vector2, r: Vector2, i := 0) -> void: var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = r; get_viewport().push_input(e, true)
func drag(pts: Array, hold := false) -> void:
	touch(pts[0], true); var last: Vector2 = pts[0]
	for k in range(1, pts.size()): for i in 8: var p: Vector2 = pts[k - 1].lerp(pts[k], (i + 1) / 8.0); move(p, p - last); last = p; await get_tree().process_frame
	if not hold: touch(last, false)
	await get_tree().process_frame
func press(t: String) -> void:
	for b in M.find_children("*", "Control", true, false):
		if b is UI.Btn and b.is_visible_in_tree() and (b.text == t or b.glyph == t):
			var p: Vector2 = b.get_global_rect().get_center()
			for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = p; e.global_position = p; get_viewport().push_input(e, true); await get_tree().process_frame
			print("press ", t); return
	print("MISSING BUTTON ", t)
func _ready() -> void:
	var sc := OS.get_cmdline_user_args()[0]; DirAccess.remove_absolute("user://badsigil.json"); DirAccess.remove_absolute("user://badsigil.json.bak"); Save.load_it(); Save.d.set.haptic = false
	if sc != "first": Save.d.warned = true; Save.d.tut = 1; Save.d.teeth = 400; Save.d.runs = 3; Save.d.stats.merge({kills=520, seals=3, best_act=2, best_seal=4}, true)
	M = load("res://main.tscn").instantiate(); add_child(M); await w(1.2); await call(sc); print("DONE ", sc); get_tree().quit()
func plant(q: Vector2, idx := 0) -> void: var B: Battle = M.battle; await drag([B.card_rect(idx).get_center(), B.board.screen(q) + Vector2(0, 130)]); await w(0.55)
func first() -> void:
	await shot("a1_warn"); await press("FULL TRIP"); await w(1.6); await shot("a2_home"); await press("DESCEND"); await w(1.8); await shot("a3_tut")
	var B: Battle = M.battle; var s := B.sim; var c := s.at(0, s.plen[0] * 0.5)
	for k in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(0, 1.5)]: await plant(s.snap(c + k))
	print("idols ", s.idols.size(), " ichor ", s.ichor); var i := s.idols
	if i.size() > 2: await drag([B.board.screen(i[0].pos), B.board.screen(i[1].pos), B.board.screen(i[2].pos), B.board.screen(i[0].pos)])
	await w(0.7); print("bonds ", s.bonds.size(), " seals ", s.seals.size()); await shot("a4_seal"); await press("BEGIN"); await w(8); await shot("a5_wave")
	for k in 60:
		await w(0.4); if s.seals.size() and s.seals[0].charge >= s.seals[0].need: await shot("a6_ready"); touch(B.board.screen(s.seals[0].c), true); await get_tree().process_frame; touch(B.board.screen(s.seals[0].c), false); await w(0.12); await shot("a7_awaken"); break
		if k % 4 == 0 and s.seals.size(): print("charge ", s.seals[0].charge, "/", s.seals[0].need, " foes ", s.foes.size(), " kills ", s.st.kills, " wave ", s.wave_on)
		if not s.wave_on: break
	B.speed = 3; for k in 60: await w(0.4); if M.scr_name == "reward": break
	print("awakens ", s.st.awakens + M.run.stats.awakens, " scr ", M.scr_name, " sanity ", s.sanity); await w(0.6); await shot("a8_reward")
func menus() -> void:
	await shot("b1_home")
	for x in [["ALTAR", "b2"], ["GRIMOIRE", "b3"], ["MIRROR", "b4"], ["OMENS", "b5"], ["gear", "b6"], ["DESCEND", "b7"]]: await press(x[0]); await w(0.6); await shot(x[1]); if x[0] != "DESCEND": await press("back"); await w(0.4)
func late() -> void:
	# a developed act 2 and act 3 board, boss, relic, comedown, results
	Save.d.cards = ["argus", "brood", "rot"]; var R := Run.fresh("dropout", 2, {idol=5, ink=5, start=3}, 77); R.act = 1; R.area = "peak"; R.wave = 3; R.relics = ["thread", "finger"]; R.begin_act(); M.run = R; M._enter(); await w(1.5)
	_fill(R, 9); R.sim.ichor = 30; await w(1.0); await shot("c1_plan"); await press("DOUBLE DOSE"); await press("BEGIN"); await w(9); await shot("c2_wave"); await w(4); await shot("c3_wave")
	R = Run.fresh("weaver", 0, {idol=5, ink=5}, 5); R.act = 2; R.area = "badtrip"; R.wave = 4; R.begin_act(); M.run = R; M._enter(); await w(1.4); _fill(R, 11); await w(0.8); await shot("c4_act3"); await press("BEGIN"); await w(11); await shot("c5_boss"); M._relic(); await w(0.6); await shot("c6_relic"); M.run.act = 1; M._comedown(); await w(0.6); await shot("c7_comedown"); M._results(false); await w(2.2); await shot("c8_results")
func _fill(R: Run, n: int) -> void:
	var s := R.sim; var ids := ["gazer", "gnasher", "thorn", "bell", "hollow", "rot", "argus", "nail", "midas", "brood", "gnasher"]; var g := RandomNumberGenerator.new(); g.seed = 3
	for k in 400:
		if s.idols.size() >= n: break
		var q := Vector2(g.randf_range(-4, 4), g.randf_range(-5, 5)); if s.can_place(q) and s.road_dist(q) < 1.4 and s.idol_at(q, 1.7) == null: s.place(ids[s.idols.size() % 11], q).lvl = 1 + g.randi() % 3
	var B = load("res://dev/bot.gd").new(); for k in 12: B.plan(R, g, true)
	B.free()

func nth(i: int) -> void:
	var l: Array = M.scr.find_children("*", "Control", true, false).filter(func(b): return b is UI.Btn and b.mouse_filter != Control.MOUSE_FILTER_IGNORE); var p: Vector2 = l[i].get_global_rect().get_center()
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = p; e.global_position = p; get_viewport().push_input(e, true); await get_tree().process_frame
func ok(n: String, v: bool) -> void: print("PASS " if v else "FAIL ", n)
func flow() -> void:
	var R := Run.fresh("dropout", 0, {}, 91); M.run = R; M._enter(); var B: Battle = M.battle; await w(0.6); B.speed = 3; var s := R.sim; var c := s.at(0, s.plen[0] * 0.3)
	for k in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(0, 1.5)]: await plant(s.snap(c + k))
	var i := s.idols; await drag([B.board.screen(i[0].pos), B.board.screen(i[1].pos), B.board.screen(i[2].pos), B.board.screen(i[0].pos)]); ok("sigil closed by one stroke", s.seals.size() == 1)
	touch(B.board.screen(i[0].pos), true); await w(0.05); touch(B.board.screen(i[0].pos), false); await w(0.1); ok("tap selects idol", B.sel == i[0]); await shot("d1_sel"); var n0 := s.ichor; s.gain(20); await w(0.1); await press("FEED"); ok("feed levels up", i[0].lvl == 2); await press("SEVER"); ok("sever cuts bonds", s.bonds.size() == 1 and B.sel == null)
	await press("CYCLE"); await press("BEGIN"); for k in 80: await w(0.4); if M.scr_name == "reward": break
	ok("wave clears to reward", M.scr_name == "reward"); var dn := R.deck.size(); await w(0.7); await nth(0); await w(0.4); ok("card joins deck", R.deck.size() == dn + 1 and R.wave == 1 and B.active)
	await press("DOUBLE DOSE"); ok("dose toggles", R.dose); var ni := s.idols.size(); var nb := s.bonds.size(); await press("pause"); await w(0.3); ok("pause", get_tree().paused); await shot("d2_pause"); await press("SAVE AND LEAVE"); await w(0.5); ok("home after leave", M.scr_name == "home" and not get_tree().paused)
	Save.load_it(); await press("CONTINUE"); await w(0.6); R = M.run; ok("resume restores board", R.wave == 1 and R.sim.idols.size() == ni and R.sim.bonds.size() == nb and R.sim.idols[0].lvl == 2 and R.deck.size() == dn + 1 and R.hand.size() > 0)
	R.wave = 4; R.sim.st.kills = 5; M._cleared(R.wave_done()); await w(0.7); ok("boss gives relic", M.scr_name == "relic"); await nth(1); await w(0.5); ok("comedown", M.scr_name == "comedown" and R.relics.size() == 1); await press("GRAFT"); await w(0.4); await nth(1); await w(0.6); ok("fork before act 2", M.scr_name == "fork"); await shot("d3_fork"); await nth(1); await w(0.6); ok("chose the choir", R.area == "choir"); ok("graft then act 2", R.act == 1 and R.wave == 0 and R.deck.any(func(x): return x.up) and B.active and R.sim.paths.size() == 2); await shot("d4_act2")
	Save.d.set.haptic = false; R.sim.lose(99); await w(3.5); ok("death to results", M.scr_name == "results" and Save.d.run == null); await press("ALTAR"); await w(0.4); var t0: int = Save.d.teeth; await nth(1); await w(0.4); ok("altar purchase", int(Save.d.teeth) < t0 and Save.d.altar.size() == 1); await press("back"); await w(0.4)
	R = Run.fresh("dropout", 0, {}, 5); R.act = 2; R.area = "channel"; R.wave = 4; R.begin_act(); M.run = R; M._enter(); await w(0.4); M._cleared(R.wave_done()); await w(0.8); ok("win unlocks depth", M.scr_name == "results" and int(Save.d.depth_max) == 1); await shot("d5_win")
func _area(ar: String, v: String, n: int) -> void:
	Save.d.cards = Data.CARDS.keys(); var R := Run.fresh(v, 0, {idol=4, ink=4}, 21, ar); R.wave = 4; R.begin_act(); M.run = R; M._enter(); await w(1.0); await shot("e_%s1" % ar); _fill(R, n); for i in R.sim.idols: i.lvl = 3 if i.lvl < 3 else i.lvl
	R.sim._rebuild(); await w(3.4); await shot("e_%s2" % ar); await press("BEGIN"); await w(2.9); await shot("e_%s3" % ar); await w(6.5); await shot("e_%s4" % ar); await w(5.5); R.sim.power = 99; await w(0.3); await shot("e_%s5" % ar); await press(Data.VESSELS[v].pw); await w(0.25); await shot("e_%s6" % ar); ok("power fired in " + ar, R.sim.st.powers == 1)
func nursery() -> void: await _area("nursery", "raver", 8)
func choir() -> void: await _area("choir", "butcher", 9)
func channel() -> void: await _area("channel", "weaver", 10)
func screens() -> void:
	Save.d.trues = ["witch", "obsess"]; Save.d.vessels = Data.VESSELS.keys(); Save.d.bosses = ["molar"]; M.home(); await w(0.8); await shot("f1_home"); await press("DESCEND"); await w(0.5); await shot("f2_vessels"); await press("GO UNDER"); await w(0.5); ok("fork at the start", M.scr_name == "fork"); await shot("f3_fork"); await press("back"); await w(0.4); await press("back"); await w(0.4)
	await press("GRIMOIRE"); await w(0.4); for c in M.scr.find_children("*", "ScrollContainer", true, false): c.scroll_vertical = 1900
	await w(0.3); await shot("f4_trues"); await press("back"); await w(0.4); M.run = Run.fresh("digger", 0, {}, 4); M._visit(); await w(0.5); await shot("f5_visit"); await nth(0); await w(0.4); await shot("f6_after")
	for i in Data.VISITS.size(): for k in ["a", "b"]: M.run.apply(Data.VISITS[i][k])
	var od := M.run.pack() as Dictionary; for k in ["area", "trail", "night", "curses", "pot", "visited", "slain", "pw"]: od.erase(k)
	od = JSON.parse_string(JSON.stringify(od)); od.act = 1; var old := Run.unpack(od); ok("a 1.0 save still loads", old.area == "peak" and old.sim.paths.size() == 2 and old.night == -1 and old.deck.size() == M.run.deck.size())
	ok("every visitation applies", M.run.sanity > 0 and M.run.deck.size() > 0)
func night() -> void:
	await press("INSOMNIA"); await w(0.4); await shot("g1_night"); await press("STAY AWAKE"); await w(0.8); var R: Run = M.run; var B: Battle = M.battle; ok("night begins", R.night == 0 and B.active); var ar := R.area; var s := R.sim; var c := s.at(0, s.plen[0] * 0.4)
	for k in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(0, 1.5)]: await plant(s.snap(c + k))
	var ni := s.idols.size(); B.speed = 3; await press("BEGIN"); 
	for f in 80:
		await w(0.4)
		if M.scr_name == "reward": break
		for q in s.foes.duplicate(): s.hurt(q, 9999.0, "rite")
	ok("night 1 clears", M.scr_name == "reward"); await w(0.5); await shot("g2_reward"); await nth(0); await w(0.4); ok("night 2 on the same board", R.night == 1 and R.sim == s and s.idols.size() == ni)
	R.night = 2; R.wave = 2; M._cleared(R.wave_done()); await w(0.4); await nth(0); await w(0.4); ok("delusion offered", M.scr_name == "curse"); await shot("g3_curse"); await nth(0); await w(0.4); ok("delusion taken", R.curses.size() == 1 and R.pot > 0 and R.night == 3 and B.active); await shot("g4_board")
	await press("pause"); await w(0.3); await press("SAVE AND LEAVE"); await w(0.4); Save.load_it(); await press("CONTINUE"); await w(0.5); R = M.run; ok("night resumes", R.night == 3 and R.curses.size() == 1 and R.sim.idols.size() == ni and R.area == ar)
	R.night = 4; R.wave = 4; M._cleared(R.wave_done()); await w(0.4); ok("boss night gives relic", M.scr_name == "relic"); await nth(0); await w(0.4); ok("then a card", M.scr_name == "reward"); var t0 := int(Save.d.teeth); var pot := int(round(R.teeth)); await press("WAKE UP"); await w(0.4); await press("WAKE UP"); await w(0.5); ok("waking keeps the pot", M.scr_name == "results" and int(Save.d.teeth) - t0 == pot and int(Save.d.stats.best_night) == 5); await w(2); await shot("g5_out")
