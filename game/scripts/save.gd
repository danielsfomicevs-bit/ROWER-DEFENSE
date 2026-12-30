extends Node
## Persistent progress. One JSON file, written atomically.
const PATH := "user://badsigil.json"
var d := {}
const FRESH := {teeth=0, altar={}, cards=[], vessels=["dropout"], vessel="dropout", inks=["raw"], ink="raw", visions=["bruise"], vision="bruise", depth=0, depth_max=0, omens=[], runs=0, trues=[], met=[], bosses=[], tut=0, seen=0, warned=false,
	stats={kills=0, seals=0, awakens=0, best_seal=0, best_combo=0, crux_kills=0, best_act=0, doses=0, wins=0, best_depth_won=0, best_wave=0, powers=0, trues=0, twisted=0, best_night=0, bosses=0},
	set={music=0.8, sfx=0.9, haptic=true, trip=1.0, hd=true}, run=null}
func _ready() -> void: load_it()
func load_it() -> void:
	d = FRESH.duplicate(true)
	for p in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary:
			for k in j:
				if not d.has(k): continue
				if d[k] is Dictionary and j[k] is Dictionary: d[k].merge(j[k], true)
				else: d[k] = j[k]
			return
func write() -> void:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(d)); f.close()
	var da := DirAccess.open("user://")
	if FileAccess.file_exists(PATH): da.rename(PATH, PATH + ".bak")
	da.rename(PATH + ".tmp", PATH)
func altar(k: String) -> int: return int(d.altar.get(k, 0))
func altar_cost(k: String) -> int: var a: Dictionary = Data.ALTAR[k]; return int(round(a.cost * pow(a.mul, altar(k))))
func spend(n: int) -> bool:
	if d.teeth < n: return false
	d.teeth -= n; return true
func card_open(id: String) -> bool: return not Data.CARDS[id].has("lock") or id in d.cards
func stat_max(k: String, v: int) -> void: d.stats[k] = maxi(int(d.stats.get(k, 0)), v)
func stat_add(k: String, v: int) -> void: d.stats[k] = int(d.stats.get(k, 0)) + v
func omens_ready() -> Array: return Data.OMENS.keys().filter(func(k): return not (k in d.omens) and int(d.stats.get(Data.OMENS[k].s, 0)) >= Data.OMENS[k].t)
func claim(k: String) -> void:
	if k in d.omens: return
	d.omens.append(k); d.teeth += Data.OMENS[k].r
	for i in Data.INKS: if Data.INKS[i].get("omen", "") == k and not (i in d.inks): d.inks.append(i)
	for i in Data.VISIONS: if Data.VISIONS[i].get("omen", "") == k and not (i in d.visions): d.visions.append(i)
	write()
func buzz(ms: int, amp := 0.5) -> void: if d.set.haptic: Input.vibrate_handheld(ms, amp)
