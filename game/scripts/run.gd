class_name Run extends RefCounted
## One descent: deck, relics, act/wave position, and the current battle sim. Saves at every wave break.
var vessel := "dropout"; var depth := 0; var sd := 0; var act := 0; var wave := 0; var deck: Array = []; var relics: Array = []; var mods := {}
var draw: Array = []; var hand: Array = []; var discard: Array = []; var rerolls := 0; var teeth := 0.0; var free_card := false; var dose := false
var sim: Sim; var sanity := 20; var max_sanity := 20; var skull_used := false; var stats := {kills=0, seals=0, awakens=0, best_seal=0, best_combo=0, crux_kills=0, doses=0, powers=0, twisted=0}; var slain := {}; var preview: Array = []
var area := "comeup"; var trail: Array = []; var night := -1; var curses: Array = []; var pot := 0; var visited: Array = []; var force_dose := false; var last_rite := ""; var known := {}
var pend := "" # what screen the player still owes: "", "card", "relic"
var rng := RandomNumberGenerator.new()

static func fresh(v: String, dp: int, altar: Dictionary, sd_ := 0, ar := "comeup", night_ := false) -> Run:
	var r := Run.new(); r.area = ar; r.trail = [ar]; r.night = 0 if night_ else -1; r.act = 0 if night_ else int(Data.AREAS[ar].act); for k in Save.d.trues: r.known[k] = 1
	r.vessel = v; r.depth = dp; r.sd = sd_ if sd_ else randi() % 1000000000; r.rng.seed = r.sd
	r.mods = Data.VESSELS[v].mods.duplicate()
	for k in altar: var a: Dictionary = Data.ALTAR[k]; r.mods[a.mod] = r.mods.get(a.mod, 0) + a.v * int(altar[k])
	for id in Data.VESSELS[v].deck: r.deck.append({id=id, up=false})
	r.max_sanity = 20 + int(r.mods.get("sanity", 0)); r.sanity = r.max_sanity; r.rerolls = int(r.mods.get("reroll", 0))
	if r.mods.get("relic", 0) > 0: r.add_relic(r.relic_offer(1)[0])
	r.begin_act(); return r
func hand_size() -> int: return 4 + int("finger" in relics)
func begin_act() -> void:
	if sim: sim.dispose()
	sim = Sim.new(); sim.setup(area, sd + act * 7919); sim.act = act; sim.vessel = vessel; sim.known = known; sim.endless = night; sim.cap = 6 if night >= 0 else 4; sim.mods = mods; sim.relics = relics; sim.depth = depth; sim.sanity = sanity; sim.max_sanity = max_sanity; sim.skull_used = skull_used; sim.ichor = 12 + mods.get("start", 0) + act * 6
	hand.clear(); discard.clear(); draw = deck.duplicate(true); shuffle(draw)
	# never open an act without something to build with
	draw.sort_custom(func(a, b): return a.get("o", 0) < b.get("o", 0)); var ido := draw.filter(func(c): return Data.CARDS[c.id].kind == "idol" and c.id != "nail")
	for i in mini(3, ido.size()): draw.erase(ido[i]); draw.append(ido[i])
	refill(); begin_wave()
func begin_wave() -> void:
	dose = force_dose; force_dose = false; sim.act = act; sim.endless = night; free_card = "echo" in relics; _roll(); 
func _roll() -> void:
	var r := RandomNumberGenerator.new(); r.seed = sd * 31 + act * 101 + wave * 13 + maxi(night, 0) * 7; preview = Sim.make_wave(area, act, wave, depth, dose, r, night, int(mods.get("elite", 0)))
func set_dose(v: bool) -> void: dose = v; _roll()
func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1): var j := rng.randi_range(0, i); var x = a[i]; a[i] = a[j]; a[j] = x
func draw_one(extra := 0) -> bool:
	if hand.size() >= hand_size() + extra: return false
	if draw.is_empty(): draw = discard; discard = []; shuffle(draw)
	if draw.is_empty(): return false
	hand.append(draw.pop_back()); return true
func refill() -> void: while draw_one(): pass
func cost(c: Dictionary) -> int: return 0 if free_card or (c.id == "nail" and "nailbed" in relics) else int(Data.CARDS[c.id].cost)
func pay(c: Dictionary) -> bool:
	var k := cost(c)
	if sim.ichor < k: return false
	sim.ichor -= k; free_card = false; hand.erase(c); return true
func play_idol(c: Dictionary, q: Vector2) -> Sim.Idol: return sim.place(c.id, q, c.up) if pay(c) else null
func merge(c: Dictionary, i: Sim.Idol) -> bool:
	if i.id != c.id or i.lvl >= sim.cap or not pay(c): return false
	sim.level_up(i); if c.up and i.lvl < sim.cap: sim.level_up(i)
	return true
func play_rite(c: Dictionary, q: Vector2) -> bool:
	if not pay(c): return false
	if not Data.CARDS[c.id].get("exhaust", false): discard.push_front(c)
	var id: String = c.id
	if id == "dejavu": id = last_rite if last_rite != "" else "scream"
	else: last_rite = id
	sim.cast(id, q, c.up); return true
func cycle() -> bool:
	if sim.ichor < 2 or (draw.is_empty() and discard.is_empty()): return false
	sim.ichor -= 2; var old := hand; hand = []; refill(); discard.append_array(old); refill(); return true
func refund(i: Sim.Idol) -> int: return int(ceil(Data.CARDS[i.id].cost * (1.5 if "vulture" in relics else 0.6) * i.lvl))
func sacrifice(i: Sim.Idol) -> void:
	sim.gain(refund(i)); discard.append(i.card); sim.remove_idol(i)
func feed(i: Sim.Idol) -> bool:
	var k := sim.feed_cost(i)
	if i.lvl >= sim.cap or sim.ichor < k: return false
	sim.ichor -= k; sim.level_up(i); return true
func start_wave() -> void: sim.start_wave(preview, wave, dose)
func is_boss() -> bool: return wave == Data.WAVES - 1
## called when the sim reports a cleared wave. returns "win", "relic" or "card"
func wave_done() -> String:
	sanity = sim.sanity; skull_used = sim.skull_used
	slain.merge(sim.slain); var g := (3.0 + act * 3 + wave) * (3.0 if is_boss() else 1.0) * (2.0 if dose else 1.0) + sim.bounty * (1.0 + act * 0.5); sim.bounty = 0
	teeth += g * (1 + pot * 0.01) * (1 + 0.25 * depth) * (1 + mods.get("teeth", 0.0) + (0.3 if "milktooth" in relics else 0.0))
	if dose: stats.doses += 1
	for k in sim.st:
		if k.begins_with("best"): stats[k] = maxi(stats[k], sim.st[k])
		elif stats.has(k): stats[k] += sim.st[k]; sim.st[k] = 0
	if is_boss():
		if act == 2 and night < 0: pend = ""; return "win"
		pend = "relic"
	else: pend = "card"
	return pend
func next(to := "") -> void:
	pend = ""
	if night >= 0: # INSOMNIA never moves house: the board stays, the night gets longer
		night += 1; wave = night % Data.WAVES; act = mini(2, night / Data.WAVES); sim.gain(5 + act * 2 + night / 4); refill(); begin_wave(); return
	if is_boss() and to != "": area = to; trail.append(to)
	if is_boss(): act += 1; wave = 0; begin_act()
	else: wave += 1; sim.gain(3 + act); refill(); begin_wave()
func card_offer(n: int) -> Array:
	var pool := []; var o := []
	for id in Data.CARDS: if Save.card_open(id): pool.append(id)
	for i in n:
		var w := []; var tot := 0.0
		for id in pool: var x: float = [10.0, 6.0 + act * 2 + (5 if dose else 0), 1.5 + act * 2 + (4 if dose else 0)][Data.CARDS[id].rar]; tot += x; w.append(x)
		var r := rng.randf() * tot; var k := 0
		while k < w.size() - 1 and r > w[k]: r -= w[k]; k += 1
		o.append({id=pool[k], up=rng.randf() < 0.08 + act * 0.12 + (0.35 if dose else 0.0)}); pool.remove_at(k)
	return o
func relic_offer(n: int) -> Array:
	var p := Data.RELICS.keys().filter(func(k): return not (k in relics)); shuffle(p); return p.slice(0, n)
func add_relic(k: String) -> void:
	relics.append(k)
	if k == "halo": max_sanity = maxi(5, max_sanity - 5); sanity = mini(sanity, max_sanity)
	if sim: sim.max_sanity = max_sanity; sim.sanity = sanity
func fork() -> Array: return Data.AREAS.keys().filter(func(k): return Data.AREAS[k].act == act + 1)
func curse_offer() -> Array:
	var p := Data.CURSES.keys().filter(func(k): return not (Data.CURSES[k].get("once", false) and k in curses)); shuffle(p); return p.slice(0, 3)
func add_curse(k: String) -> void:
	var c: Dictionary = Data.CURSES[k]; curses.append(k); pot += c.pot; mods[c.mod] = mods.get(c.mod, 0.0) + c.v; sim._rebuild()
func visit_due() -> bool: return (wave == 2 if night < 0 else night % 5 == 1) and visited.size() < Data.VISITS.size()
func visit() -> int:
	var r := RandomNumberGenerator.new(); r.seed = sd + act * 17 + maxi(0, night) * 3; var p := range(Data.VISITS.size()).filter(func(i): return not (i in visited)); return p[r.randi() % p.size()]
## applies one side of a visitation. Returns what actually happened, in words
func apply(o: Dictionary) -> String:
	var out: Array = []; var ups := func(n: int) -> void:
		var l := deck.filter(func(c): return not c.up); shuffle(l)
		for c in l.slice(0, n): c.up = true; out.append(Data.CARDS[c.id].n + "+"); for h in draw + hand + discard: if h.id == c.id and not h.up: h.up = true; break
	var san := func(v: int) -> void: sanity = clampi(sanity + v, 1, max_sanity); out.append("%+d sanity" % v)
	var rel := func() -> void: var k = relic_offer(1); if k.size(): add_relic(k[0]); out.append(Data.RELICS[k[0]].n + ": " + Data.RELICS[k[0]].d)
	sanity = sim.sanity
	for k in o:
		match k:
			"teeth": teeth = maxf(0, teeth + o[k]); out.append("%+d teeth" % o[k])
			"halft": teeth *= 0.5
			"maxs": max_sanity = maxi(3, max_sanity + int(o[k])); sanity = mini(sanity, max_sanity); out.append("max sanity %d" % max_sanity)
			"san": san.call(o[k])
			"up": ups.call(o[k])
			"relic": rel.call()
			"gamble": if rng.randf() < 0.5: rel.call()
			"ich": sim.gain(o[k]); out.append("+%d ichor" % o[k])
			"half": sim.ichor = floorf(sim.ichor * 0.5)
			"dose": force_dose = true
			"add": for id in o[k]: deck.append({id=id, up=false}); discard.append({id=id, up=false}); out.append(Data.CARDS[id].n)
			"rare": var p := Data.CARDS.keys().filter(func(x): return Data.CARDS[x].rar == 2); var id: String = p[rng.randi() % p.size()]; deck.append({id=id, up=false}); discard.append({id=id, up=false}); out.append(Data.CARDS[id].n)
			"burn": for i in o[k]: if deck.size() > 5: var c: Dictionary = deck.pop_at(rng.randi() % deck.size()); out.append("burned " + Data.CARDS[c.id].n); for pile in [draw, discard, hand]: var hit := false; for h in pile: if h.id == c.id: pile.erase(h); hit = true; break
	if o.has("gamble") and out.is_empty(): san.call(-4)
	sim.sanity = sanity; sim.max_sanity = max_sanity; return ", ".join(out) if out.size() else "nothing you can name"
# ---- persistence (between waves only)
func pack() -> Dictionary:
	var li := []; var bi := []
	for i in sim.idols: li.append([i.id, i.lvl, i.pos.x, i.pos.y, i.card.up])
	for b in sim.bonds: bi.append([sim.idols.find(b.a), sim.idols.find(b.b)])
	return {v=vessel, depth=depth, sd=sd, act=act, wave=wave, deck=deck, relics=relics, mods=mods, draw=draw, hand=hand, discard=discard, rr=rerolls, teeth=teeth, san=sim.sanity, ms=max_sanity, sk=skull_used, st=stats, ich=sim.ichor, idols=li, bonds=bi, pend=pend, dose=dose, area=area, trail=trail, night=night, curses=curses, pot=pot, visited=visited, slain=slain, pw=sim.power}
static func unpack(d: Dictionary) -> Run:
	var r := Run.new(); r.vessel = d.v; r.depth = int(d.depth); r.sd = int(d.sd); r.act = int(d.act); r.wave = int(d.wave); r.deck = d.deck; r.relics = d.relics; r.mods = d.mods; r.rerolls = int(d.rr); r.teeth = d.teeth; r.sanity = int(d.san); r.max_sanity = int(d.ms); r.skull_used = d.sk; r.pend = d.pend; r.area = d.get("area", ["comeup", "peak", "badtrip"][r.act]); r.trail = d.get("trail", [r.area]); r.night = int(d.get("night", -1)); r.curses = d.get("curses", []); r.pot = int(d.get("pot", 0)); r.visited = d.get("visited", []).map(func(x): return int(x)); r.slain = d.get("slain", {}); for k in Save.d.trues: r.known[k] = 1
	for k in d.st: r.stats[k] = int(d.st[k])
	r.rng.seed = r.sd + r.act * 100 + r.wave; r.begin_act(); r.draw = d.draw; r.hand = d.hand; r.discard = d.discard; r.sim.ichor = d.ich
	for i in d.idols: r.sim.place(i[0], Vector2(i[2], i[3]), i[4]).lvl = int(i[1])
	for b in d.bonds: r.sim.bond(r.sim.idols[int(b[0])], r.sim.idols[int(b[1])])
	r.sim.st.seals = 0; r.sim.power = d.get("pw", 0.0); r.sim.ev.clear(); r.dose = d.dose; r._roll(); return r
