extends Node
var fin := 0; var sin_ := 0; var mode := "mix"; var nights := []
## Headless balance bot. args after --: runs altar_level(0..1) depth vessel use_bonds(0/1)
var bn := 0; var idn := 0; var sn := 0; var wn := 0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]); var al := float(a[1]); var dp := int(a[2]); var bonds := a.size() < 5 or a[4] == "1"; if a.size() > 5: mode = a[5]
	var altar := {}; for k in Data.ALTAR: altar[k] = int(round(Data.ALTAR[k].max * al))
	if al < 1: altar.erase("relic"); altar.erase("choice")
	if al > 0.4: Save.d.cards = Data.CARDS.keys()
	var w := 0; var reach := {}; var teeth := 0.0; var tt := 0.0; var bd := {}
	for i in n:
		var r := Run.fresh(a[3], dp, altar, 1000 + i * 77, pick(0, i), mode == "night"); var res := play(r, bonds, bd); teeth += r.teeth; tt += r.stats.get("time", 0.0)
		if res: w += 1; reach["WIN"] = reach.get("WIN", 0) + 1
		else: var k := "%d-%d" % [r.act + 1, r.wave + 1]; reach[k] = reach.get(k, 0) + 1
	if mode == "night": nights.sort(); print("NIGHT %s altar %.1f: %s teeth %d time %.0fs" % [a[3], al, nights, teeth / n, tt / n]); get_tree().quit(); return
	var ks := reach.keys(); ks.sort(); var s := ""; for k in ks: s += "%s:%d " % [k, reach[k]]
	var tot := 0.0; for k in bd: tot += bd[k]
	var ds := ""; for k in bd: ds += "%s %d%% " % [k, 100 * bd[k] / tot]
	print("in seal %.1f%%" % (100.0 * sin_ / fin)); print("%s altar %.1f depth %d bonds %s | win %d/%d | teeth %d | wavetime %.0fs | %s| idols %.1f bonds %.1f seals %.1f | dmg %s" % [a[3], al, dp, bonds, w, n, teeth / n, tt / n, s, float(idn) / wn, float(bn) / wn, float(sn) / wn, ds]); get_tree().quit()
func pick(act: int, i: int) -> String: var l := [["comeup", "nursery"], ["peak", "choir"], ["badtrip", "channel"]][act] as Array; return l[0] if mode == "old" else (l[1] if mode == "new" else l[i % 2])
func play(r: Run, bonds: bool, bd: Dictionary) -> bool:
	var g := RandomNumberGenerator.new(); g.seed = r.sd; var time := 0.0
	while true:
		for k in 14: plan(r, g, bonds)
		r.start_wave(); var guard := 0; var think := 0.0
		while r.sim.wave_on and not r.sim.over and guard < 9000:
			r.sim.step(0.05); for f in r.sim.foes: fin += 1; if f.in_seal: sin_ += 1
			time += 0.05; guard += 1; think -= 0.05
			for e in r.sim.ev: if e[0] == "hit": bd[e[3]] = bd.get(e[3], 0.0) + e[5]
			r.sim.ev.clear()
			if think <= 0: think = 0.6; r.draw_one(); plan(r, g, bonds); fight(r)
		bn += r.sim.bonds.size(); idn += r.sim.idols.size(); sn += r.sim.seals.size(); wn += 1
		if r.sim.over: r.stats["time"] = time; r.wave_done(); nights.append(r.night); return false
		var x := r.wave_done()
		if x == "win": r.stats["time"] = time; return true
		if r.visit_due(): var vi := r.visit(); r.visited.append(vi); r.apply(Data.VISITS[vi][["a", "b"][g.randi() % 2]])
		if r.night >= 0 and r.night % 3 == 2: r.add_curse(r.curse_offer()[0])
		if x == "relic": r.add_relic(r.relic_offer(3)[0]); r.sanity = mini(r.max_sanity, r.sanity + 5)
		var o := r.card_offer(3); var ni := r.deck.filter(func(c): return Data.CARDS[c.id].kind == "idol").size(); var best = null; var bs := 0.0
		for c in o: var sc: float = Data.CARDS[c.id].rar + (3 if c.up else 0) + (2.0 if (Data.CARDS[c.id].kind == "idol") == (ni < 15) else 0.0); if sc > bs: bs = sc; best = c
		if best: r.deck.append(best); r.discard.append(best.duplicate())
		r.next(pick(r.act + 1, r.sd) if r.night < 0 and r.is_boss() else "")
	return false
func plan(r: Run, g: RandomNumberGenerator, bonds: bool) -> void:
	var s := r.sim
	for c in r.hand.duplicate():
		var cd: Dictionary = Data.CARDS[c.id]
		if cd.kind != "idol" or s.ichor < r.cost(c): continue
		var same := s.idols.filter(func(i): return i.id == c.id and i.lvl < 3)
		if same.size() and s.idols.size() > 7: r.merge(c, same[0]); return
		var b := Vector2.INF; var bs := -1.0
		for k in 26:
			var q := Vector2(g.randf_range(-s.X, s.X), g.randf_range(s.Z0 + 1.5, s.Z1))
			if not s.can_place(q): continue
			var sc := 0.0; var rg := minf(maxf(cd.rng, 1.6), 2.6)
			for p in s.paths: for i in range(0, p.size(), 5): if p[i].distance_to(q) < rg: sc += 1
			if bonds: for i in s.idols: var dd: float = i.pos.distance_to(q); if dd < 4.0 and i.links.size() < 2: sc += 2.0
			if sc > bs: bs = sc; b = q
		if b != Vector2.INF: r.play_idol(c, b)
		return
	if bonds:
		var fr := s.idols.filter(func(i): return i.links.is_empty())
		var bt := []; var bv := 5
		for i in fr.size(): for j in range(i + 1, fr.size()):
			if not s.can_bond(fr[i], fr[j]): continue
			for k in range(j + 1, fr.size()):
				if not (s.can_bond(fr[j], fr[k]) and s.can_bond(fr[k], fr[i])): continue
				var v := 0; var tri := PackedVector2Array([fr[i].pos, fr[j].pos, fr[k].pos])
				for p in s.paths: for q in range(0, p.size(), 2): if Geometry2D.is_point_in_polygon(p[q], tri): v += 1
				for w in s.wombs: if Geometry2D.is_point_in_polygon(w, tri): v += 6
				if v > bv: bv = v; bt = [fr[i], fr[j], fr[k]]
		if bt.size(): s.bond(bt[0], bt[1]); s.bond(bt[1], bt[2]); s.bond(bt[2], bt[0]); return
		# otherwise string any loose end across the road to whichever partner cuts it most
		for i: Sim.Idol in s.idols:
			if i.links.size() >= 2: continue
			var bj: Sim.Idol = null; var bc := 0
			for j: Sim.Idol in s.idols:
				if j == i or j.links.size() >= 2 or s.find_bond(i, j) or not s.can_bond(i, j): continue
				var c := 0
				for p in s.paths: for q in range(0, p.size() - 1): if Geometry2D.segment_intersects_segment(p[q], p[q + 1], i.pos, j.pos) != null: c += 1
				if c > bc: bc = c; bj = j
			if bj: s.bond(i, bj); return
	if r.hand.all(func(c): return Data.CARDS[c.id].kind != "idol") or s.ichor > 14:
		var l := s.idols.duplicate(); l.sort_custom(func(a, b): return a.lvl < b.lvl); if l.size(): r.feed(l[0])
func fight(r: Run) -> void:
	var s := r.sim; if s.foes.size() > 5 and s.use_power(): pass
	for x in s.seals: if x.charge >= x.need and s.foes.filter(func(f): return Geometry2D.is_point_in_polygon(f.pos, x.poly)).size() > 2: s.awaken(x)
	for c in r.hand.duplicate():
		var cd: Dictionary = Data.CARDS[c.id]
		if cd.kind != "rite" or s.ichor < r.cost(c) or c.id in ["bloodlet", "falsegod"]: continue
		var b: Sim.Foe = null; var bn := 3
		for f in s.foes: var n := s.near(f.pos, maxf(cd.r, 1.5)).size() + (4 if f.boss else 0); if n > bn: bn = n; b = f
		if b: var q := b.pos; r.play_rite(c, q); return

func crosses(s: Sim, i: Sim.Idol, j: Sim.Idol) -> int:
	var c := 0
	for p in s.paths: for q in range(0, p.size() - 1): if Geometry2D.segment_intersects_segment(p[q], p[q + 1], i.pos, j.pos) != null: c += 1
	return c
