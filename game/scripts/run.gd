class_name Run extends RefCounted
## One descent: deck, relics, act/wave position, and the current battle sim. Saves at every wave break.
var vessel := "dropout"; var depth := 0; var sd := 0; var act := 0; var wave := 0; var deck: Array = []; var relics: Array = []; var mods := {}
var draw: Array = []; var hand: Array = []; var discard: Array = []; var rerolls := 0; var teeth := 0.0; var free_card := false; var dose := false
var sim: Sim; var sanity := 20; var max_sanity := 20; var skull_used := false; var stats := {kills=0, seals=0, awakens=0, best_seal=0, best_combo=0, crux_kills=0, doses=0}; var preview: Array = []
var pend := "" # what screen the player still owes: "", "card", "relic"
var rng := RandomNumberGenerator.new()

static func fresh(v: String, dp: int, altar: Dictionary, sd_ := 0) -> Run:
	var r := Run.new(); r.vessel = v; r.depth = dp; r.sd = sd_ if sd_ else randi() % 1000000000; r.rng.seed = r.sd
	r.mods = Data.VESSELS[v].mods.duplicate()
	for k in altar: var a: Dictionary = Data.ALTAR[k]; r.mods[a.mod] = r.mods.get(a.mod, 0) + a.v * int(altar[k])
	for id in Data.VESSELS[v].deck: r.deck.append({id=id, up=false})
	r.max_sanity = 20 + int(r.mods.get("sanity", 0)); r.sanity = r.max_sanity; r.rerolls = int(r.mods.get("reroll", 0))
	if r.mods.get("relic", 0) > 0: r.add_relic(r.relic_offer(1)[0])
	r.begin_act(); return r
func hand_size() -> int: return 4 + int("finger" in relics)
func begin_act() -> void:
	if sim: sim.dispose()
	sim = Sim.new(); sim.setup(act, sd + act * 7919); sim.mods = mods; sim.relics = relics; sim.depth = depth; sim.sanity = sanity; sim.max_sanity = max_sanity; sim.skull_used = skull_used; sim.ichor = 12 + mods.get("start", 0) + act * 6
	hand.clear(); discard.clear(); draw = deck.duplicate(true); shuffle(draw)
	# never open an act without something to build with
	draw.sort_custom(func(a, b): return a.get("o", 0) < b.get("o", 0)); var ido := draw.filter(func(c): return Data.CARDS[c.id].kind == "idol" and c.id != "nail")
	for i in mini(3, ido.size()): draw.erase(ido[i]); draw.append(ido[i])
	refill(); begin_wave()
func begin_wave() -> void:
	dose = false; free_card = "echo" in relics; _roll(); 
func _roll() -> void:
	var r := RandomNumberGenerator.new(); r.seed = sd * 31 + act * 101 + wave * 13; preview = Sim.make_wave(act, wave, depth, dose, r)
func set_dose(v: bool) -> void: dose = v; _roll()
func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1): var j := rng.randi_range(0, i); var x = a[i]; a[i] = a[j]; a[j] = x
func draw_one() -> bool:
	if hand.size() >= hand_size(): return false
	if draw.is_empty(): draw = discard; discard = []; shuffle(draw)
	if draw.is_empty(): return false
	hand.append(draw.pop_back()); return true
func refill() -> void: while draw_one(): pass
func cost(c: Dictionary) -> int: return 0 if free_card else int(Data.CARDS[c.id].cost)
func pay(c: Dictionary) -> bool:
	var k := cost(c)
	if sim.ichor < k: return false
	sim.ichor -= k; free_card = false; hand.erase(c); return true
func play_idol(c: Dictionary, q: Vector2) -> Sim.Idol: return sim.place(c.id, q, c.up) if pay(c) else null
func merge(c: Dictionary, i: Sim.Idol) -> bool:
	if i.id != c.id or i.lvl >= 4 or not pay(c): return false
	sim.level_up(i); if c.up and i.lvl < 4: sim.level_up(i)
	return true
func play_rite(c: Dictionary, q: Vector2) -> bool:
	if not pay(c): return false
	if not Data.CARDS[c.id].get("exhaust", false): discard.push_front(c)
	sim.cast(c.id, q, c.up); return true
func cycle() -> bool:
	if sim.ichor < 2 or (draw.is_empty() and discard.is_empty()): return false
	sim.ichor -= 2; var old := hand; hand = []; refill(); discard.append_array(old); refill(); return true
func sacrifice(i: Sim.Idol) -> void:
	sim.gain(ceil(Data.CARDS[i.id].cost * 0.6 * i.lvl)); discard.append(i.card); sim.remove_idol(i)
func feed(i: Sim.Idol) -> bool:
	var k := sim.feed_cost(i)
	if i.lvl >= 4 or sim.ichor < k: return false
	sim.ichor -= k; sim.level_up(i); return true
func start_wave() -> void: sim.start_wave(preview, wave, dose)
func is_boss() -> bool: return wave == Data.WAVES - 1
## called when the sim reports a cleared wave. returns "win", "relic" or "card"
func wave_done() -> String:
	sanity = sim.sanity; skull_used = sim.skull_used
	var g := (3.0 + act * 3 + wave) * (3.0 if is_boss() else 1.0) * (2.0 if dose else 1.0)
	teeth += g * (1 + 0.25 * depth) * (1 + mods.get("teeth", 0.0) + (0.3 if "milktooth" in relics else 0.0))
	if dose: stats.doses += 1
	for k in sim.st:
		if k.begins_with("best"): stats[k] = maxi(stats[k], sim.st[k])
		else: stats[k] += sim.st[k]; sim.st[k] = 0
	if is_boss():
		if act == 2: pend = ""; return "win"
		pend = "relic"
	else: pend = "card"
	return pend
func next() -> void:
	pend = ""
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
# ---- persistence (between waves only)
func pack() -> Dictionary:
	var li := []; var bi := []
	for i in sim.idols: li.append([i.id, i.lvl, i.pos.x, i.pos.y, i.card.up])
	for b in sim.bonds: bi.append([sim.idols.find(b.a), sim.idols.find(b.b)])
	return {v=vessel, depth=depth, sd=sd, act=act, wave=wave, deck=deck, relics=relics, mods=mods, draw=draw, hand=hand, discard=discard, rr=rerolls, teeth=teeth, san=sim.sanity, ms=max_sanity, sk=skull_used, st=stats, ich=sim.ichor, idols=li, bonds=bi, pend=pend, dose=dose}
static func unpack(d: Dictionary) -> Run:
	var r := Run.new(); r.vessel = d.v; r.depth = int(d.depth); r.sd = int(d.sd); r.act = int(d.act); r.wave = int(d.wave); r.deck = d.deck; r.relics = d.relics; r.mods = d.mods; r.rerolls = int(d.rr); r.teeth = d.teeth; r.sanity = int(d.san); r.max_sanity = int(d.ms); r.skull_used = d.sk; r.pend = d.pend
	for k in d.st: r.stats[k] = int(d.st[k])
	r.rng.seed = r.sd + r.act * 100 + r.wave; r.begin_act(); r.draw = d.draw; r.hand = d.hand; r.discard = d.discard; r.sim.ichor = d.ich
	for i in d.idols: r.sim.place(i[0], Vector2(i[2], i[3]), i[4]).lvl = int(i[1])
	for b in d.bonds: r.sim.bond(r.sim.idols[int(b[0])], r.sim.idols[int(b[1])])
	r.sim.st.seals = 0; r.sim.ev.clear(); r.dose = d.dose; r._roll(); return r
