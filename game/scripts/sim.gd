class_name Sim extends RefCounted
## The whole battle as pure logic. The view reads state and drains `ev`; the balance bot runs it headless.
class Foe:
	var id: String; var hp: float; var mhp: float; var spd: float; var pi := 0; var d := 0.0; var off := 0.0
	var pos := Vector2.ZERO; var dir := Vector2.DOWN; var fly := false; var boss := false; var armor := 0.0; var bite := 1; var val := 1.0; var s := 1.0
	var slow := 0.0; var slow_p := 0.0; var stun := 0.0; var mark := 0.0; var back := 0.0; var bleed := 0.0; var bleed_t := 0.0; var rot := 0.0; var rot_t := 0.0
	var flash := 0.0; var arm := {}; var dead := false; var phase := 0.0; var act_t := 4.0; var stage := 0; var in_seal: Seal = null; var last := ""
	var twist := 0; var veil := 0.0; var shield := 0.0; var tether := 0.0; var src := Vector2.INF; var goal: Idol = null; var fdir := false; var cutby := false
class Idol:
	var id: String; var lvl := 1; var pos := Vector2.ZERO; var cd := 0.4; var links: Array = []; var numb := 0.0; var frenzy := 0.0
	var aim := 0.0; var punch := 0.0; var born := 0.0; var phase := 0.0; var el := 0; var card := {}; var crash := 0.0; var amp := 1.0
class Bond:
	var a: Idol; var b: Idol; var knit := 0.0; var cut := 0.0; var flash := 0.0; var pw := 0.0; var key := 0
class Seal:
	var ids: Array = []; var poly: PackedVector2Array; var el := 6; var n := 3; var c := Vector2.ZERO; var charge := 0.0; var need := 10.0; var pw := 0.0; var tick := 0.0; var key := ""; var flash := 0.0; var born := 0.0; var truth := ""; var wombs := 0
class Shot:
	var kind := 0; var pos := Vector2.ZERO; var vel := Vector2.ZERO; var life := 0.0; var dmg := 0.0; var pierce := 0; var hit := {}; var from := Vector2.ZERO; var to := Vector2.ZERO; var t := 0.0; var dur := 1.0; var pi := 0; var d := 0.0; var up := false

const BOND_K := 3.0; const X := 4.7; const Z0 := -6.9; const Z1 := 6.1; const STEP := 0.2; const ROAD := 0.85
const NIGHT_HP := 1.35; const NIGHT_K := 1.32
const HP_ACT := [1.5, 5.8, 15.5]; const HP_BOSS := [2.25, 7.8, 18.5]
var mods := {}; var relics := []; var act := 0; var depth := 0; var area := "comeup"; var fxr := 0; var vessel := "dropout"; var endless := -1; var cap := 4; var gen := 0
var jump: Array[int] = []; var gates: Array = []; var wombs: Array[Vector2] = []; var flood := Vector3(0, 0, 0); var flood_t := 6.0; var flood_side := 0; var flood_on := false; var power := 0.0; var metro := 0.0; var redtide := false; var known := {}
var paths: Array[PackedVector2Array] = []; var plen: Array[float] = []; var core := Vector2.ZERO
var foes: Array[Foe] = []; var idols: Array[Idol] = []; var bonds: Array[Bond] = []; var seals: Array[Seal] = []; var shots: Array[Shot] = []; var crux: Array[Vector3] = [] # x, z, power
var ev: Array = []; var ichor := 0.0; var sanity := 20; var max_sanity := 20
var wave_on := false; var queue: Array = []; var qt := 0.0; var t := 0.0; var drip := 0.0; var ignite := 0.0; var crux_t := 0.0
var combo := 0; var combo_t := 0.0; var over := false; var skull_used := false; var hpm := 1.0; var bkey := 0
var st := {kills=0, seals=0, awakens=0, best_seal=0, best_combo=0, crux_kills=0, powers=0, twisted=0, bosses_hit=0}; var slain := {}; var found: Array = []; var bounty := 0.0
var rng := RandomNumberGenerator.new()

func m(k: String) -> float: return mods.get(k, 0.0)
func has(r: String) -> bool: return r in relics

func setup(ar: String, sd: int) -> void:
	area = ar; act = Data.AREAS[ar].act; fxr = Data.AREAS[ar].fx; rng.seed = sd; paths.clear(); plen.clear(); jump.clear(); gates.clear(); wombs.clear()
	var j := func(v: float) -> float: return rng.randf_range(-v, v)
	var s := 1.0 if rng.randf() < 0.5 else -1.0
	if ar == "nursery":
		core = Vector2(0, 5.3); var c: Array = [[0, -8.6], [0, -6.9], [2.4, -5.9], [3.4, -3.9], [2.5, -1.8], [0, -1.1], [-2.5, -1.8], [-3.4, -3.8], [-2.2, -5.3], [-0.3, -4.6], [0.1, -3.0], [0, -1.1], [0, 0.8], [2.4, 1.9], [2.9, 3.6], [1.5, 4.9], [0, 5.3]]
		var p := PackedVector2Array()
		for i in c.size(): p.append(Vector2(c[i][0] * s, c[i][1] + (j.call(0.25) if i > 12 and i < 15 else 0.0)))
		_add(p)
	elif ar == "choir":
		core = Vector2(0, 5.3)
		for k in [1.0, -1.0]:
			var c: Array = [[-3.3 * k, -8.6], [-3.4 * k, -6.2], [-2.7 * k, -4.4], [-0.5 * k, -3.2], [0, -1.7], [2.7 * s, -0.7], [3.2 * s, 1.2], [0.4 * s, 2.0], [-2.8 * s, 2.6], [-2.6 * s, 4.5], [0, 5.3]]
			var p := PackedVector2Array(); for q in c: p.append(Vector2(q[0], q[1]))
			_add(p)
	elif ar == "channel":
		core = Vector2(0, 5.3); var c: Array = [[3.3, -8.6], [3.2, -6.0], [0.4, -5.3], [-2.9, -4.5], [-3.2, -2.6], [-0.6, -2.1], [2.3, -2.0]]; var c2: Array = [[-3.6, 0.4], [-1.0, 0.3], [2.4, 0.5], [3.4, 1.9], [1.6, 3.0], [-1.8, 2.9], [-3.0, 4.2], [-1.7, 5.2], [0, 5.3]]
		var p := PackedVector2Array(); for q in c: p.append(Vector2(q[0] * s, q[1]))
		var p2 := PackedVector2Array(); for q in c2: p2.append(Vector2(q[0] * s, q[1]))
		_add(p); var n1 := paths[0].size(); _add(p2); gates = [paths[0][n1 - 1], paths[1][0]]; paths[0].append_array(paths[1]); plen[0] = (paths[0].size() - 1) * STEP; paths.pop_back(); plen.pop_back(); jump.pop_back(); jump[0] = n1 - 1
	elif ar == "comeup":
		core = Vector2(0, 5.3); var c: Array = [[2.4, -8.6], [2.4, -6.6], [2.8, -5.1], [-0.2, -4.3], [-3.1, -3.3], [-2.9, -1.6], [0.2, -0.9], [3.1, 0.0], [2.8, 1.8], [-0.4, 2.3], [-2.9, 3.1], [-2.5, 4.7], [0, 5.3]]
		var p := PackedVector2Array()
		for i in c.size(): p.append(Vector2(c[i][0] * s + (j.call(0.45) if i > 1 and i < 11 else 0.0), c[i][1] + (j.call(0.3) if i > 2 and i < 11 else 0.0)))
		_add(p)
	elif ar == "peak":
		core = Vector2(0, 5.2)
		for k in [1.0, -1.0]:
			var c: Array = [[3.2, -8.6], [3.3, -6.4], [3.0 - j.call(0.4), -4.6], [0.2, -3.2], [-3.2 + j.call(0.3), -1.9], [-3.4, 0.2], [-2.6 + j.call(0.4), 2.2], [-3.1, 3.9], [-1.7, 5.1], [0, 5.2]]
			var p := PackedVector2Array()
			for q in c: p.append(Vector2(q[0] * k, q[1] + (0.35 if k * s > 0 else 0.0) * (1 if q[1] < 4 else 0)))
			_add(p)
	else:
		core = Vector2(0, -0.6); var p := PackedVector2Array([Vector2(s * 3.9, -8.8)]); var n := 26
		for i in n + 1:
			var f := float(i) / n; var an := -PI * 0.30 + f * TAU * 1.62; var r := lerpf(1.0, 0.0, pow(f, 0.92))
			p.append(core + Vector2(cos(an) * s * 4.15 * r, sin(an) * 6.1 * r + (0.25 * (1.0 - f))))
		_add(p)
	if fxr == 1:
		for k in 400:
			if wombs.size() >= 3: break
			var q := Vector2(rng.randf_range(-3.6, 3.6), rng.randf_range(-4.6, 3.4)); var d := road_dist(q)
			if d > 1.0 and d < 1.5 and wombs.all(func(w): return w.distance_to(q) > 2.6): wombs.append(q)

func _add(p: PackedVector2Array) -> void:
	var cv := Curve2D.new(); cv.bake_interval = 0.1
	for i in p.size():
		var a := p[maxi(i - 1, 0)]; var b := p[mini(i + 1, p.size() - 1)]; var h := (b - a) / 6.0
		cv.add_point(p[i], -h, h)
	var o := PackedVector2Array(); var L := cv.get_baked_length(); var n := int(L / STEP)
	for i in n + 1: o.append(cv.sample_baked(L * i / n))
	paths.append(o); plen.append(L); jump.append(-1)

func at(pi: int, d: float) -> Vector2:
	var p := paths[pi]; var f := clampf(d / plen[pi], 0, 1) * (p.size() - 1); var i := mini(int(f), p.size() - 2)
	if i == jump[pi]: return p[i] if f - i < 0.5 else p[i + 1]
	return p[i].lerp(p[i + 1], f - i)

func dispose() -> void: for i in idols: i.links.clear() # break reference cycles
func road_dist(q: Vector2) -> float:
	var b := 99.0
	for p in paths:
		for i in range(0, p.size(), 2): b = minf(b, p[i].distance_squared_to(q))
	return sqrt(b)
func can_place(q: Vector2, ignore: Idol = null) -> bool:
	if absf(q.x) > X or q.y < Z0 or q.y > Z1 or q.distance_to(core) < 1.35 or road_dist(q) < ROAD: return false
	for w in wombs: if w.distance_to(q) < 0.85: return false
	for w in gates: if w.distance_to(q) < 1.25: return false
	for i in idols: if i != ignore and i.pos.distance_to(q) < 1.05: return false
	return true
func snap(q: Vector2) -> Vector2:
	## nearest legal spot so fat fingers never miss
	if can_place(q): return q
	for r in [0.2, 0.4, 0.6, 0.8, 1.0]:
		for k in 16:
			var c: Vector2 = q + Vector2.from_angle(k * TAU / 16) * r
			if can_place(c): return c
	return Vector2.INF

# ---------- idols, bonds, seals ----------
func idol_at(q: Vector2, r := 0.75) -> Idol:
	var b: Idol = null
	for i in idols:
		var d := i.pos.distance_to(q)
		if d < r: r = d; b = i
	return b
func place(id: String, q: Vector2, up := false) -> Idol:
	var i := Idol.new(); i.id = id; i.pos = q; i.el = Data.CARDS[id].el; i.lvl = 2 if up else 1; i.phase = rng.randf(); i.card = {id=id, up=up}
	idols.append(i); ev.append(["place", i]); return i
func level_up(i: Idol) -> void: i.lvl = mini(i.lvl + 1, cap); _rebuild(); ev.append(["level", i])
func feed_cost(i: Idol) -> int: return int(ceil((Data.CARDS[i.id].cost + 1) * (0.8 + 0.7 * i.lvl)))
func lvm(i: Idol) -> float: return pow(1.65, i.lvl - 1) * (1.0 + m("scar"))
func pw(i: Idol) -> float: return Data.CARDS[i.id].pow * lvm(i)
func reach(i: Idol) -> float: return Data.CARDS[i.id].rng * (1 + 0.08 * (i.lvl - 1)) * (1.2 if has("eyelid") else 1.0) * maxf(0.4, 1 + m("rng"))
func bond_len(a: Idol, b: Idol) -> float: return 4.4 * maxf(0.4, 1 + m("blen") + (0.35 if has("worm") else 0.0)) * (1.5 if a.id == "nail" or b.id == "nail" else 1.0)
func can_bond(a: Idol, b: Idol) -> bool: return a != b and a.pos.distance_to(b.pos) <= bond_len(a, b)
func find_bond(a: Idol, b: Idol) -> Bond:
	for x in bonds: if (x.a == a and x.b == b) or (x.a == b and x.b == a): return x
	return null
func bond(a: Idol, b: Idol) -> void:
	## max two bonds per idol: a sigil is one unbroken line. Oldest bond gives way.
	if find_bond(a, b) or not can_bond(a, b): return
	for i in [a, b]: if i.links.size() >= 2: sever(i, i.links[0], false)
	a.links.append(b); b.links.append(a); var x := Bond.new(); x.a = a; x.b = b; bkey += 1; x.key = bkey; bonds.append(x)
	_rebuild(); ev.append(["bond", x])
func sever(a: Idol, b: Idol, loud := true) -> void:
	var x := find_bond(a, b)
	if x == null: return
	bonds.erase(x); a.links.erase(b); b.links.erase(a); _rebuild()
	if loud: ev.append(["sever", (a.pos + b.pos) / 2])
func remove_idol(i: Idol) -> void:
	for l in i.links.duplicate(): sever(i, l, false)
	idols.erase(i); ev.append(["gone", i.pos, i.el])

func _rebuild() -> void:
	for i in idols: i.amp = 1.0; for l in i.links: if l.id == "sub": i.amp += 0.4 + 0.1 * (l.lvl - 1)
	for b in bonds: b.pw = (pw(b.a) + pw(b.b)) * BOND_K * (1 + m("bond") + (0.4 if has("thread") else 0.0)) * (1 + 0.6 * (int(b.a.el == Data.THORN) + int(b.b.el == Data.THORN)) * 0.5)
	crux.clear()
	for i in bonds.size():
		for j in range(i + 1, bonds.size()):
			var x := bonds[i]; var y := bonds[j]
			if x.a == y.a or x.a == y.b or x.b == y.a or x.b == y.b: continue
			var q = Geometry2D.segment_intersects_segment(x.a.pos, x.b.pos, y.a.pos, y.b.pos)
			if q != null: crux.append(Vector3(q.x, q.y, (x.pw + y.pw) * 0.55 * (2.0 if has("cruxnail") else 1.0)))
	var old := {}
	for s in seals: old[s.key] = s
	seals.clear(); var seen := {}
	for i in idols:
		if seen.has(i): continue
		var chain := [i]; seen[i] = 1; var prev: Idol = null; var cur := i; var closed := false
		while true:
			var nx: Idol = null
			for l in cur.links: if l != prev and (not seen.has(l) or (l == i and chain.size() > 2)): nx = l; break
			if nx == null: break
			if nx == i: closed = true; break
			chain.append(nx); seen[nx] = 1; prev = cur; cur = nx
		if not closed:
			# walk the other way so every idol of an open strand is marked seen
			prev = chain[1] if chain.size() > 1 else null; cur = i
			while true:
				var nx: Idol = null
				for l in cur.links: if l != prev and not seen.has(l): nx = l
				if nx == null: break
				seen[nx] = 1; prev = cur; cur = nx
			continue
		var s := Seal.new(); s.ids = chain; s.n = chain.size(); var pts := PackedVector2Array(); var cnt := {}; var ks := []
		for k in chain: pts.append(k.pos); s.pw += pw(k); s.c += k.pos / s.n; ks.append(str(k.get_instance_id())); if k.el != Data.WILD: cnt[k.el] = cnt.get(k.el, 0) + 1
		var bc := 0
		for e in cnt: if cnt[e] > bc: bc = cnt[e]; s.el = e
		var hull := Geometry2D.convex_hull(pts); hull.remove_at(hull.size() - 1); s.poly = hull; s.truth = _truth(cnt, s.n, chain); for w in wombs: if Geometry2D.is_point_in_polygon(w, hull): s.wombs += 1
		s.pw *= [1.0, 1.25, 1.6, 2.0, 2.4][clampi(s.n - 3, 0, 4)] / s.n * 3.0 * (1 + m("seal")) * (2.0 if has("pentacle") and s.n >= 5 else 1.0)
		s.need = (4.5 + s.n) / maxf(0.35, 1 + m("charge") + (0.35 if has("blackmass") else 0.0)) / (1 + s.wombs); ks.sort(); s.key = ",".join(ks) + ":%d" % gen
		if old.has(s.key): s.charge = old[s.key].charge; s.tick = old[s.key].tick; s.born = old[s.key].born
		else: st.seals += 1; st.best_seal = maxi(st.best_seal, s.n); ev.append(["seal", s])
		seals.append(s)

func _truth(cnt: Dictionary, n: int, chain: Array) -> String:
	for k in Data.TRUES:
		var need: Array = Data.TRUES[k].need
		if need.is_empty():
			if cnt.size() == 1 and cnt.values()[0] == n: return k
			continue
		var c := cnt.duplicate(); var good := true
		for e in need: c[e] = c.get(e, 0) - 1; if c[e] < 0: good = false
		if good: return k
	return ""
func awaken(s: Seal, force := false) -> bool:
	if s.charge < s.need and not force: return false
	s.charge = s.need * 0.4 if has("hungryeye") else 0.0; s.flash = 1.0; st.awakens += 1; ev.append(["awaken", s])
	if s.truth != "" and not known.has(s.truth): known[s.truth] = 1; found.append(s.truth); ev.append(["truth", s.truth, s])
	var tr := s.truth; var hits := 0
	match tr:
		"maw": for f in near(s.c, 4.2): if not f.fly and not f.boss: f.d = _toward(f, s.c)
		"frozen": for f in foes: f.stun = maxf(f.stun, 0.8 if f.boss else 2.0)
		"witch": for f in foes: f.mark = 6.0
		"redtide": if not redtide: redtide = true; sanity = mini(max_sanity, sanity + 1); ev.append(["mend", core])
		"sun": for f: Foe in foes.duplicate(): hurt(f, s.pw * 4.0, "seal")
		"crown":
			for i in s.ids: for k in 8: _spine(i.pos, Vector2.from_angle(k * TAU / 8 + i.phase) * 9.0, 0.6, s.pw * 1.6)
	for f: Foe in foes.duplicate():
		if f.dead or not (Geometry2D.is_point_in_polygon(f.pos, s.poly) or _pdist(f.pos, s.poly) < 1.1): continue
		hits += 1; f.stun = maxf(f.stun, 0.4 if f.boss else 1.3); hurt(f, s.pw * 13.0, "seal")
		if tr == "obsess" and not f.dead: hurt(f, s.pw * 13.0, "seal")
		if tr == "flayed" and not f.dead: f.bleed = maxf(f.bleed, s.pw * 1.6); f.bleed_t = 5.0
		if tr == "touch" and f.dead: gain(1); ev.append(["drip", f.pos])
		if tr == "exile" and not f.dead: ev.append(["blink", f.pos]); f.d = maxf(0, f.d - 3.0) if f.boss else 0.0
	return true
func _toward(f: Foe, c: Vector2) -> float: # nearest spot on its own road to a point, within a short pull
	var b := f.d; var bd := f.pos.distance_to(c)
	for k in range(-14, 15): var d := clampf(f.d + k * 0.25, 0, plen[f.pi]); var q := at(f.pi, d).distance_to(c); if q < bd: bd = q; b = d
	return b
func _spine(p: Vector2, v: Vector2, life: float, dmg: float) -> void: var h := Shot.new(); h.kind = 0; h.pos = p; h.vel = v; h.life = life; h.dmg = dmg; h.pierce = 3; shots.append(h)
func imp(pi: int, d: float, dmg: float, from := Vector2.INF) -> void: var h := Shot.new(); h.kind = 2; h.dmg = dmg; h.life = 16; h.pi = pi; h.d = d; h.pos = at(pi, d) if from == Vector2.INF else from; shots.append(h)
# ---------- the vessel's own power ----------
func power_need() -> float: return (26.0 + act * 10) / (1 + m("nerve") + (0.5 if has("candle") else 0.0))
func use_power() -> bool:
	if power < power_need() or not wave_on: return false
	power = 0; st.powers += 1; ev.append(["power", vessel])
	match vessel:
		"dropout": for f in foes: f.stun = maxf(f.stun, 1.2 if f.boss else 2.5)
		"butcher":
			var l := foes.duplicate(); l.sort_custom(func(a, b): return a.hp > b.hp)
			for f: Foe in l.slice(0, 3): ev.append(["cleave", f.pos]); hurt(f, f.mhp * (0.15 if f.boss else 0.4), "seal")
		"weaver":
			for b in bonds:
				b.flash = 1.0; b.cut = 0
				for f: Foe in foes.duplicate(): if not f.dead and Geometry2D.get_closest_point_to_segment(f.pos, b.a.pos, b.b.pos).distance_to(f.pos) < 1.5: hurt(f, b.pw * 2.0, "bond")
		"prophet": gain(7); ev.append(["draw", 2])
		"raver": for i in idols: i.frenzy = maxf(i.frenzy, 6.0); i.numb = 0; ev.append(["buff", i])
		"digger": for k in 8: imp(k % paths.size(), plen[k % paths.size()] - 0.8 - 0.35 * k, 24.0 * hpm)
		"acolyte": for x in seals: awaken(x, true)
	return true
func _pdist(q: Vector2, p: PackedVector2Array) -> float:
	var b := 99.0
	for i in p.size(): b = minf(b, Geometry2D.get_closest_point_to_segment(q, p[i], p[(i + 1) % p.size()]).distance_to(q))
	return b

# ---------- rites ----------
func cast(id: String, q: Vector2, up := false) -> void:
	var c: Dictionary = Data.CARDS[id]; var k := 1.5 if up else 1.0; ev.append(["rite", id, q, c.r])
	var sc := 1.0 + act * 0.8 + maxf(0, endless - 14) * 0.25
	match id:
		"scream": for f in near(q, c.r * (1.2 if up else 1.0)): f.stun = maxf(f.stun, (0.8 if f.boss else 2.0) * k); hurt(f, c.dmg * k * sc, "rite")
		"molarfall": for f in near(q, c.r): hurt(f, c.dmg * k * sc, "rite")
		"rewind": for f in near(q, c.r * (1.2 if up else 1.0)): f.back = (1.0 if f.boss else 3.0) * k
		"bloodlet": lose(1); gain(5 * k)
		"frenzy": for i in idols: if i.pos.distance_to(q) < c.r + 0.3: i.frenzy = 8.0 * k; ev.append(["buff", i])
		"ignite": ignite = 6.0 * k
		"falsegod": for s in seals: s.charge = s.need; ev.append(["ready", s])
		"tether": for f in near(q, c.r * (1.25 if up else 1.0)): f.tether = 7.0 * k
		"overdose": for i in idols: i.frenzy = maxf(i.frenzy, 7.0 * k); i.crash = 3.0; ev.append(["buff", i])
		"lullaby": sanity = mini(max_sanity, sanity + int(2 * k))
func near(q: Vector2, r: float) -> Array[Foe]:
	var o: Array[Foe] = []
	for f in foes: if not f.dead and f.pos.distance_to(q) < r + 0.25 * f.s: o.append(f)
	return o
func gain(v: float) -> void: ichor = minf(ichor + v, 99)
func lose(v: int) -> void:
	if m("glass") > 0: v *= 2
	if has("scar"): mods["scar"] = m("scar") + 0.03 * v; _rebuild()
	sanity -= v; ev.append(["hurt", v])
	if sanity <= 0:
		if has("skull") and not skull_used: skull_used = true; sanity = 6; ev.append(["skull"])
		else: sanity = 0; over = true

# ---------- waves ----------
static func make_wave(ar: String, a: int, w: int, dp: int, dose: bool, r: RandomNumberGenerator, night := -1, extra := 0) -> Array:
	var g := []; var A: Dictionary = Data.AREAS[ar]; var L := a * 5 + w if night < 0 else night; var np := 2 if ar in ["peak", "choir"] else 1
	var add := func(id: String, n: int, gap: float, delay: float) -> void: g.append({id=id, n=mini(34, maxi(1, int(round(n * (1.45 if dose else 1.0))))), gap=gap, t=delay, pi=(g.size() % np), tw=0})
	var c := 1.0 + mini(L, 18) * 0.075 + dp * 0.05
	if w == Data.WAVES - 1:
		var bs: String = A.boss if night < 0 else Data.AREAS.values()[(r.randi() % 2) + a * 2 if night < 15 else r.randi() % 6].boss
		add.call(bs, 1, 1.0, 2.0); g[0].n = 1
		add.call("grub", int(7 * c), 1.5, 5.0); add.call("skitter", int(8 * c), 0.7, 14.0)
		if a > 0: add.call("husk", 2 + a, 3.0, 9.0)
		if a > 1: add.call("shears", 3, 4.0, 18.0); add.call("doll" if "doll" in A.pool else "moth", 6, 1.6, 24.0)
	elif L < 5:
		var fl: String = A.pool[1] if A.pool[1] in ["moth", "doll"] else "moth"
		add.call("grub", int((8 + w * 2) * c), 1.05 - 0.08 * w, 0.0)
		if w == 1: add.call("skitter", 9, 0.42, 5.0)
		if w == 2: add.call(fl, 6 if fl == "moth" else 4, 1.2, 4.0); add.call("skitter", 6, 0.4, 9.0)
		if w == 3: add.call("bloat", 3, 3.2, 3.0); add.call(fl, 4, 1.2, 8.0)
	else:
		var pool: Array = A.pool.duplicate() if night < 0 or A.act > 0 else Data.AREAS["peak"].pool.duplicate()
		if night >= 10: for x in ["skip", "leech", "veil", "doll"]: if not (x in pool): pool.append(x)
		add.call("grub", int((5 + w) * c), 0.8, 0.0); if np == 2: add.call("grub", int((5 + w) * c), 0.8, 1.0)
		var N := {skitter=9, moth=5, husk=4, bloat=3, shears=3, mother=3, cantor=2, doll=4, leech=4, skip=5, veil=2}; var GAP := {skitter=0.38, moth=1.0, husk=1.7, bloat=2.6, shears=2.2, mother=2.8, cantor=3.0, doll=1.3, leech=1.6, skip=1.0, veil=4.0}
		for k in 2 + (1 if w > 1 else 0) + (1 if a > 1 else 0):
			var id: String = pool[r.randi() % pool.size()]; pool.erase(id); add.call(id, int(ceil(N[id] * c * 0.72)), GAP[id], 3.0 + k * 4.5)
	# twisted horrors arrive from the second act on
	var ne := extra + (0 if L < 5 else (1 if L < 10 else 2)) + (1 if dose and L > 2 else 0) + (1 if L == 3 else 0)
	for k in ne: add.call(["grub", "bloat", "husk", "grub"][r.randi() % (2 if L < 5 else 4)], 1, 1.0, 4.0 + k * 5.0); g[-1].n = 1; g[-1].tw = 1 + r.randi() % 4
	return g
func start_wave(g: Array, w: int, dose: bool) -> void:
	hpm = HP_ACT[act] * (1.0 + 0.3 * w) * (1.0 + 0.22 * depth); queue.clear(); qt = 0.0; redtide = false; metro = 0
	if w == Data.WAVES - 1: hpm = HP_BOSS[act] * (1.0 + 0.22 * depth)
	if endless >= 0: hpm = NIGHT_HP * pow(NIGHT_K, endless); if w == Data.WAVES - 1: hpm *= 0.62 * 900.0 / Data.FOES[g[0].id].hp
	hpm *= (1.2 if dose else 1.0) * (1 + m("fhp")) * (1.12 if endless < 0 and fxr > 0 and act > 0 else 1.0)
	for x in g: for i in x.n: queue.append([x.t + i * x.gap, x.id, x.pi if x.n < 6 or paths.size() < 2 else (x.pi + i) % 2, x.get("tw", 0)])
	queue.sort_custom(func(a, b): return a[0] < b[0]); wave_on = true; ev.append(["wave", w])
func spawn(id: String, pi: int, d := 0.0, k := 1.0) -> Foe:
	var c: Dictionary = Data.FOES[id]; var f := Foe.new(); f.id = id; f.mhp = c.hp * hpm * k; f.hp = f.mhp; f.spd = c.spd * (1 + m("fspd")); f.pi = pi % paths.size(); f.d = d; f.fly = c.get("fly", false); f.boss = c.get("boss", false)
	f.armor = c.get("armor", 0.0) * sqrt(hpm); f.bite = c.bite; f.val = c.val; f.s = c.s; f.phase = rng.randf(); f.off = 0.0 if f.boss else rng.randf_range(-0.28, 0.28); f.pos = at(f.pi, d)
	if f.fly: f.off = rng.randf_range(-3.6, 3.6); f.src = Vector2(f.off, -8.6)
	if id == "doll" and idols.size(): f.goal = idols[rng.randi() % idols.size()]
	foes.append(f); ev.append(["spawn", f]); return f

func twist(f: Foe, k: int) -> void:
	f.twist = k; f.mhp *= 3.0; f.hp = f.mhp; f.s *= 1.32; f.val = 4.0; f.bite += 1; if k == 1: f.spd *= 1.5
	ev.append(["twist", f])
func hurt(f: Foe, v: float, src := "") -> void:
	if f.dead or v <= 0: return
	var big := false
	if src == "idol":
		if has("lidless") and rng.randf() < 0.18: v *= 2.5; big = true
		if f.twist == 2 and not f.cutby: ev.append(["immune", f.pos]); return
		v = maxf(v * (1 + m("dmg") + (0.5 if has("halo") else 0.0)) - f.armor, v * 0.2)
	if f.mark > 0: v *= 1.3
	if f.veil > 0: v *= 0.5
	if f.shield > 0: v *= 0.2
	if src == "dot" and has("septic"): v *= 2
	if f.tether > 0 and src != "share" and src != "dot":
		var cnt := 0
		for o: Foe in foes.duplicate():
			if o != f and o.tether > 0 and not o.dead: hurt(o, v * 0.12, "share"); cnt += 1
			if cnt >= 6: break # a pain shared by six; more would make crowds melt
	if f.dead: return
	var eff := minf(v, f.hp); f.hp -= v; f.last = src; f.flash = 1.0
	if src != "dot": ev.append(["hit", f.pos, v, src, big or src == "seal", eff])
	if f.id == "emeth" and f.stage < 2 and f.hp < f.mhp * [0.66, 0.33][f.stage]:
		f.stage += 1; f.hp = f.mhp * [0.66, 0.33][f.stage - 1]; f.d = maxf(0.0, f.d - plen[f.pi] * 0.45); f.stun = 1.0; ev.append(["warp", f])
		for i in 5: spawn("skitter", f.pi, maxf(0, f.d - 0.6 * i), 0.8)
	elif f.hp <= 0: _die(f)
func _die(f: Foe) -> void:
	f.dead = true; foes.erase(f); st.kills += 1; combo += 1; combo_t = 2.4; st.best_combo = maxi(st.best_combo, combo); if f.last == "crux": st.crux_kills += 1
	power = minf(power_need(), power + (8.0 if f.boss else (3.0 if f.twist else 1.0)))
	if f.boss: slain[f.id] = 1
	if f.twist: st.twisted += 1; bounty += 1; ev.append(["bounty", f.pos]); if f.twist == 3: for i in 2: var o := spawn(f.id, f.pi, maxf(0, f.d - 0.4 * i), 1.0); o.s *= 1.1
	if m("grave") > 0 and st.kills % 10 == 0 and f.last != "imp": imp(f.pi, f.d if not f.fly else plen[f.pi] * 0.8, 20.0 * hpm)
	var v := f.val * maxf(0.2, 1 + m("kill")); var s := f.in_seal
	if s and s.el == Data.GOLD: v *= 2
	for q in seals: # every death feeds every seal a little; dying inside feeds it whole
		if q.charge < q.need: q.charge = minf(q.need, q.charge + ((3.0 if f.boss else 1.0) if q == s else 0.3)); if q.charge >= q.need: q.flash = 0.5; ev.append(["ready", q])
	if combo % 10 == 0: v += 1; ev.append(["combo", combo])
	gain(v); ev.append(["kill", f, v])
	if f.id == "mother": for i in 4: spawn("skitter", f.pi, maxf(0, f.d - 0.25 * i), 0.8)

# ---------- step ----------
func step(dt: float) -> void:
	t += dt
	if combo > 0: combo_t -= dt; if combo_t <= 0: combo = 0; ev.append(["combo", 0])
	ignite = maxf(0, ignite - dt)
	if wave_on:
		qt += dt; while queue.size() and queue[0][0] <= qt: var q = queue.pop_front(); var nf := spawn(q[1], q[2], 1.7 if Data.FOES[q[1]].get("boss", false) else 0.0); if q[3] > 0: twist(nf, q[3])
		if has("openvein"): drip += dt; if drip > 5: drip -= 5; gain(1); ev.append(["drip", core])
	if fxr == 2 or flood.z > 0.01: _flood(dt)
	if wave_on and has("metronome"):
		metro += dt
		if metro >= 8: metro = 0; ev.append(["tick", core]); for i in idols: i.cd = minf(i.cd, 0.02)
	for s in seals: s.born += dt; s.flash = maxf(0, s.flash - dt * 1.2)
	_foes(dt); _bonds(dt); _seals(dt); _idols(dt); _shots(dt)
	if wave_on and queue.is_empty() and foes.is_empty() and not over: wave_on = false; shots.clear(); combo = 0; ev.append(["clear"])

func _flood(dt: float) -> void:
	## water rises over half the board, holds, drains, then takes the other half. The Angler drags its own.
	for f in foes: if f.id == "angler": flood = Vector3(lerpf(flood.x, f.pos.y - 2.2, minf(1, dt * 2)), lerpf(flood.y, f.pos.y + 2.2, minf(1, dt * 2)), minf(1, flood.z + dt)); return
	if fxr != 2 or not wave_on: flood.z = maxf(0, flood.z - dt); return
	flood_t -= dt
	if flood_t <= 0:
		flood_on = not flood_on; flood_t = 8.0 if flood_on else 7.0
		if flood_on: flood_side = 1 - flood_side; flood.x = -5.4 if flood_side else -0.9; flood.y = -0.9 if flood_side else 3.6; ev.append(["flood", Vector2(0, (flood.x + flood.y) / 2)])
	flood.z = move_toward(flood.z, 1.0 if flood_on else 0.0, dt * 0.9)
func wet(p: Vector2) -> bool: return flood.z > 0.5 and p.y > flood.x and p.y < flood.y
func _foes(dt: float) -> void:
	for v in foes:
		if v.id == "veil" and not v.dead: for o in near(v.pos, 2.1): if o != v and o.id != "veil": o.veil = 0.25
	for f: Foe in foes.duplicate():
		if f.dead: continue
		f.flash = maxf(0, f.flash - dt * 6); f.mark -= dt; f.slow -= dt; f.stun -= dt; f.veil -= dt; f.shield -= dt; f.tether -= dt
		if f.slow <= 0: f.slow_p = 0
		if f.bleed_t > 0: f.bleed_t -= dt; hurt(f, f.bleed * dt, "dot"); if f.dead: continue
		if f.rot_t > 0: f.rot_t -= dt; hurt(f, f.rot * dt, "dot"); if f.dead: continue
		if f.rot_t <= 0: f.rot = 0
		if f.boss: _boss(f, dt)
		elif f.id == "cantor":
			f.act_t -= dt
			if f.act_t <= 0: f.act_t = 2.5; ev.append(["heal", f.pos]); for o in near(f.pos, 2.0): if o != f: o.hp = minf(o.mhp, o.hp + o.mhp * 0.12)
		elif f.id == "skip" and f.stun <= 0:
			f.act_t -= dt
			if f.act_t <= 0: f.act_t = 2.7; ev.append(["blink", f.pos]); f.d += 1.5; ev.append(["blink", at(f.pi, f.d)])
		if f.stun > 0: continue
		var v := f.spd * (1.25 if wet(f.pos) else 1.0) * ((1.0 + 1.1 * (1.0 - f.hp / f.mhp)) if f.twist == 4 else 1.0) * (1 - minf(f.slow_p * (0.5 if f.boss else 1.0), 0.75)) * dt
		var d0 := f.d
		if f.back > 0: f.back -= dt; f.d = maxf(0, f.d - v)
		else: f.d += v
		var o := f.pos
		if f.fly:
			var to := core
			if f.goal and f.goal in idols: to = f.goal.pos
			elif f.goal: f.goal = null; f.src = f.pos; f.d = 0; f.off = 0
			var a := f.src; var L := a.distance_to(to) + 0.8; var k := f.d / L; f.pos = a.lerp(to, k) + Vector2(sin(k * 9 + f.phase * 6) * 0.7 * (1 - k) * minf(1, k * 8), 0)
			if k >= 0.95 and f.goal: f.goal.numb = 6.0; ev.append(["sleep", f.goal.pos]); f.dead = true; foes.erase(f); continue
			if k >= 0.97: _leak(f); continue
		else:
			if gates.size(): var gd := (jump[f.pi] + 0.5) * STEP; if d0 < gd and f.d >= gd: f.mark = 3.5; ev.append(["gate", gates[0], gates[1]])
			var p := at(f.pi, f.d); var q := at(f.pi, f.d + 0.25); var dr := (q - p).normalized() if q != p and q.distance_to(p) < 1.0 else f.dir; f.pos = p + dr.orthogonal() * f.off
			if f.d >= plen[f.pi] - 0.7: _leak(f); continue
			if gates.size() and f.pos.distance_to(o) > 1.0: f.dir = dr; continue
		if f.pos.distance_squared_to(o) > 1e-7: f.dir = f.dir.lerp((f.pos - o).normalized(), minf(1, dt * 9))
func _leak(f: Foe) -> void: f.dead = true; foes.erase(f); ev.append(["leak", f]); lose(f.bite)
func _boss(f: Foe, dt: float) -> void:
	f.act_t -= dt
	if f.act_t > 0 or f.stun > 0: return
	match f.id:
		"molar":
			f.act_t = 6.5; ev.append(["stomp", f.pos, 2.3]); for i in idols: if i.pos.distance_to(f.pos) < 2.3: i.numb = 2.2
			for i in 2: spawn("grub", f.pi, maxf(0, f.d - 0.5 * (i + 1)), 0.8)
		"watcher":
			f.act_t = 5.5; var l := idols.duplicate(); l.sort_custom(func(a, b): return a.pos.distance_squared_to(f.pos) < b.pos.distance_squared_to(f.pos))
			for i in mini(2, l.size()): l[i].numb = 3.6; ev.append(["petrify", f.pos, l[i]])
		"jack":
			f.stage = 1 - f.stage
			if f.stage: f.act_t = 2.6; f.shield = 2.6; f.stun = maxf(f.stun, 0.0); ev.append(["lid", f.pos])
			else:
				f.act_t = 4.2; f.d += 1.3; ev.append(["spring", at(f.pi, f.d)])
				for i in 2: var o := spawn("doll", f.pi, 0.0, 0.8); o.src = f.pos; o.off = 0; o.pos = f.pos
		"angler":
			f.act_t = 6.0; var ate := 0
			for s in seals: if s.charge > 0.5: ate += 1; s.charge *= 0.4; ev.append(["devour", s.c, f.pos])
			if ate: f.hp = minf(f.mhp, f.hp + f.mhp * 0.025 * ate); ev.append(["heal", f.pos])
			else: for i in 2: spawn("leech", f.pi, maxf(0, f.d - 0.6 * (i + 1)), 0.8)
		"host":
			f.act_t = 6.5
			if idols.size() > 1: var a := idols[rng.randi() % idols.size()]; var b := idols[(idols.find(a) + 1 + rng.randi() % (idols.size() - 1)) % idols.size()]; var q := a.pos; a.pos = b.pos; b.pos = q; gen += 1; _regen(); ev.append(["swap", a.pos, b.pos])
			for i in 2: spawn("skip", f.pi, maxf(0, f.d - 0.6 * (i + 1)), 0.8)
		"emeth":
			f.act_t = 5.0; ev.append(["stomp", f.pos, 2.4]); for b in bonds: if Geometry2D.get_closest_point_to_segment(f.pos, b.a.pos, b.b.pos).distance_to(f.pos) < 2.0: b.cut = 2.6; ev.append(["cut", (b.a.pos + b.b.pos) / 2])

func _regen() -> void: # positions changed under the ink: keep every seal's charge, rebuild its shape
	var ch := {}; for s in seals: ch[s.key.get_slice(":", 0)] = s.charge / s.need
	var n: int = st.seals; _rebuild(); st.seals = n; ev = ev.filter(func(e): return e[0] != "seal")
	for s in seals: s.charge = ch.get(s.key.get_slice(":", 0), 0.0) * s.need; s.born = 1.0
func _bonds(dt: float) -> void:
	for b in bonds:
		b.knit = minf(1, b.knit + dt * 3.5); b.cut = maxf(0, b.cut - dt); b.flash = maxf(0, b.flash - dt * 3)
		if b.cut > 0 or b.knit < 1: continue
		var a := b.a.pos; var d := b.b.pos - a; var L2 := d.length_squared(); var lo := a.min(b.b.pos) - Vector2(0.4, 0.4); var hi := a.max(b.b.pos) + Vector2(0.4, 0.4)
		for f: Foe in foes.duplicate():
			var p := f.pos
			if f.dead or p.x < lo.x or p.x > hi.x or p.y < lo.y or p.y > hi.y: continue
			if (a + d * clampf((p - a).dot(d) / L2, 0, 1)).distance_squared_to(p) > 0.09: continue
			if f.arm.get(b.key, -9.0) > t - 1.1: continue
			f.arm[b.key] = t; b.flash = 1.0; ev.append(["slash", p, b])
			for e in [b.a.el, b.b.el]:
				match e:
					Data.GAZE: f.mark = 3.0
					Data.MAW: f.bleed = b.pw * 0.3; f.bleed_t = 3.0
					Data.TIDE: _slow(f, 0.4, 1.8)
					Data.VOID: f.d = maxf(0, f.d - (0.3 if f.boss else 0.75))
					Data.GOLD: if rng.randf() < 0.14: gain(1); ev.append(["drip", p])
			if has("weepink"): _slow(f, 0.25, 1.5)
			for s in seals: # dying on the ring's own edge feeds it too
				if not (b.a in s.ids): continue
				f.in_seal = s
				if s.charge < s.need: s.charge = minf(s.need, s.charge + 0.3); if s.charge >= s.need: ev.append(["ready", s])
			f.cutby = true; var bd := b.pw * (3.0 if ignite > 0 else 1.0) * (2.0 if wet(p) else 1.0); hurt(f, bd, "bond")
			if has("wire"):
				var nb: Foe = null; var nd := 2.4
				for o in foes: if o != f and not o.dead and o.pos.distance_to(p) < nd: nd = o.pos.distance_to(p); nb = o
				if nb: ev.append(["chain", [p, nb.pos]]); hurt(nb, bd * 0.4, "bond")
			if f.id == "shears" and not f.dead: b.cut = 4.0; ev.append(["cut", p]); break
	if crux.size() and wave_on:
		crux_t -= dt
		if crux_t <= 0:
			crux_t = 1.6
			for c in crux:
				var l := near(Vector2(c.x, c.y), 1.0)
				if l.size(): ev.append(["crux", Vector2(c.x, c.y)]); for f in l: hurt(f, c.z, "crux")
func _slow(f: Foe, p: float, d: float) -> void: f.slow_p = maxf(f.slow_p, p); f.slow = maxf(f.slow, d)

func _seals(dt: float) -> void:
	for f in foes: f.in_seal = null
	for s in seals:
		s.tick += dt; var pulse := s.tick >= 0.5; if pulse: s.tick = 0
		for f: Foe in foes.duplicate():
			if f.dead or not Geometry2D.is_point_in_polygon(f.pos, s.poly): continue
			f.in_seal = s
			if f.id == "leech" and f.stun <= 0: s.charge = maxf(0, s.charge - 1.4 * dt)
			match s.el:
				Data.GAZE: f.mark = maxf(f.mark, 0.6)
				Data.TIDE: _slow(f, 0.3, 0.3)
				Data.MAW: if not f.boss and f.hp < f.mhp * 0.14: hurt(f, f.hp + 1, "seal"); continue
				Data.VOID: if pulse and rng.randf() < 0.3: f.d = maxf(0, f.d - (0.15 if f.boss else 0.9)); ev.append(["blink", f.pos])
			if pulse: hurt(f, s.pw * 0.6 * (2.0 if s.el == Data.THORN else 1.0), "tick")

func _idols(dt: float) -> void:
	for i in idols:
		i.born += dt; i.punch = maxf(0, i.punch - dt * 5); i.numb = maxf(0, i.numb - dt)
		if i.frenzy > 0: i.frenzy -= dt; if i.frenzy <= 0 and i.crash > 0: i.numb = maxf(i.numb, i.crash); i.crash = 0
		if i.numb > 0 or not wave_on: continue
		i.cd -= dt * (2.0 if i.frenzy > 0 else 1.0) * i.amp * (1.0 + m("rave") * minf(combo, 40) * 0.01)
		if i.cd > 0: continue
		var c: Dictionary = Data.CARDS[i.id]; var dmg: float = c.dmg * lvm(i); var R := reach(i)
		if i.id == "nail": i.cd = 9; continue
		if i.id == "sub": i.cd = c.cd; if i.links.size(): i.punch = 1; ev.append(["thump", i.pos])
		if i.id == "sub": continue
		if i.id == "midas": i.cd = c.cd / (1 + 0.45 * (i.lvl - 1)); i.punch = 1; gain(1); ev.append(["drip", i.pos]); continue
		if i.id == "brood" or i.id == "undertow":
			i.cd = c.cd; i.punch = 1; var s := Shot.new(); s.kind = 2 if i.id == "brood" else 3; s.dmg = dmg; s.life = 14 if s.kind == 2 else 3.4 + 0.5 * i.lvl; var b := 1e9
			for k in paths.size():
				for j in range(0, paths[k].size(), 3): var q := paths[k][j].distance_squared_to(i.pos); if q < b: b = q; s.pi = k; s.d = plen[k] * j / (paths[k].size() - 1)
			s.pos = i.pos; shots.append(s); ev.append(["shoot", i, i.pos]); continue
		# target: furthest along in range
		var tg: Foe = null; var best := -1.0
		for f in foes:
			if f.pos.distance_to(i.pos) > R + 0.2: continue
			var pr := f.d / plen[f.pi] if not f.fly else f.d / 13.0
			if pr > best: best = pr; tg = f
		if tg == null: continue
		i.cd = c.cd; i.punch = 1; i.aim = atan2(tg.pos.x - i.pos.x, tg.pos.y - i.pos.y); ev.append(["shoot", i, tg.pos])
		match i.id:
			"gazer": hurt(tg, dmg, "idol")
			"gnasher": for f in near(i.pos, R): hurt(f, dmg, "idol")
			"bell": for f in near(i.pos, R): _slow(f, 0.38, 1.5); hurt(f, dmg, "idol")
			"swallow": var bt := tg.boss; hurt(tg, dmg * (3.0 if bt else 1.0), "idol"); ev.append(["gulp", i.pos, tg.pos]); if not tg.dead and not bt: tg.d = 0; tg.stun = 0.5; if tg.fly: tg.src = Vector2(tg.off, -8.6)
			"jackpot":
				var x := rng.randf()
				if x > 0.93: hurt(tg, dmg * 6.0, "idol"); gain(1); ev.append(["jackpot", tg.pos])
				else: hurt(tg, dmg * x * 3.0, "idol")
			"rot": for f in near(i.pos, R): f.rot = minf(f.rot + dmg, dmg * 9); f.rot_t = 3.0; f.flash = maxf(f.flash, 0.3)
			"argus":
				var cur := tg; var used := {}; var pts := [i.pos]
				for k in 5:
					used[cur] = 1; pts.append(cur.pos); var from := cur.pos; hurt(cur, dmg * pow(0.85, k), "idol"); var nb: Foe = null; var bd := 2.2
					for f in foes: if not used.has(f) and f.pos.distance_to(from) < bd: bd = f.pos.distance_to(from); nb = f
					if nb == null: break
					cur = nb
				ev.append(["chain", pts])
			"thorn":
				for k in [-0.2, 0.0, 0.2]: _spine(i.pos, (tg.pos - i.pos).normalized().rotated(k) * 9.0, R / 9.0 + 0.12, dmg)
			"hollow": var s := Shot.new(); s.kind = 1; s.from = i.pos; s.to = tg.pos + tg.dir * tg.spd * 0.35; s.pos = i.pos; s.dur = 0.65; s.dmg = dmg; shots.append(s)

func _shots(dt: float) -> void:
	for s: Shot in shots.duplicate():
		match s.kind:
			0:
				s.pos += s.vel * dt; s.life -= dt
				for f: Foe in foes.duplicate():
					if not s.hit.has(f) and f.pos.distance_squared_to(s.pos) < 0.2: s.hit[f] = 1; s.pierce -= 1; hurt(f, s.dmg, "idol"); if s.pierce <= 0: break
				if s.life <= 0 or s.pierce <= 0: shots.erase(s)
			1:
				s.t += dt / s.dur; s.pos = s.from.lerp(s.to, minf(1, s.t))
				if s.t >= 1:
					shots.erase(s); ev.append(["implode", s.to, 1.35])
					for f in near(s.to, 1.35): if not f.fly and not f.boss: f.d = clampf(f.d + (0.5 if at(f.pi, f.d + 0.3).distance_to(s.to) < f.pos.distance_to(s.to) else -0.5), 0, 999); f.stun = maxf(f.stun, 0.25)
					for f in near(s.to, 1.35): hurt(f, s.dmg, "idol")
			2:
				s.life -= dt; s.t += dt; s.d -= 2.4 * dt; s.pos = s.pos.lerp(at(s.pi, s.d), minf(1, dt * 7)); var l := near(s.pos, 0.45)
				if l.size() or s.d <= 0 or s.life <= 0:
					shots.erase(s); if l.size(): ev.append(["burst", s.pos, 1.15]); for f in near(s.pos, 1.15): hurt(f, s.dmg, "idol"); if f.dead: pass
			3:
				s.life -= dt; s.d -= 3.2 * dt; s.pos = s.pos.lerp(at(s.pi, s.d), minf(1, dt * 7))
				for f in near(s.pos, 0.75):
					if s.hit.has(f): continue
					s.hit[f] = 1; ev.append(["splash", f.pos]); hurt(f, s.dmg, "idol"); if not f.fly and not f.dead: f.d = maxf(0, f.d - (0.4 if f.boss else 1.5)); f.stun = maxf(f.stun, 0.3)
				if s.d <= 0 or s.life <= 0: shots.erase(s)
