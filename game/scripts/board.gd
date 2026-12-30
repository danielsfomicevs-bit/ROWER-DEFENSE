class_name Board extends Node3D
## Draws a Sim in 3D. Creatures, bonds, decals and shards are all instanced so a phone can take a full horde.
class Batch:
	var mm := MultiMesh.new(); var node := MultiMeshInstance3D.new(); var n := 0; var cap := 0
	func _init(parent: Node, mesh: Mesh, mat: Material, c: int, prio := 0) -> void:
		cap = c; mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = c; mm.visible_instance_count = 0
		node.multimesh = mm; node.material_override = mat; node.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 15, 40)); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(node)
		if prio: mat.render_priority = prio
	func push(x: Transform3D, c: Color, u: Color) -> void:
		if n >= cap: return
		mm.set_instance_transform(n, x); mm.set_instance_color(n, c); mm.set_instance_custom_data(n, u); n += 1
	func flush() -> void: mm.visible_instance_count = n; n = 0
const FOE_SCALE := 0.84
const IDOL_SCALE := 0.90
var run: Run; var sim: Sim; var cam := Camera3D.new(); var ground: MeshInstance3D; var gmat: ShaderMaterial
var cre := {}; var bond_b: Batch; var decal: Batch; var beam: Batch; var shard: MultiMesh; var shard_mat: ShaderMaterial; var shard_i := 0; var now := 0.0
var ring_l: Array = []; var beam_l: Array = []; var seal_n := {}; var bond_mat: ShaderMaterial; var props: Array = []
var zoom := 1.0; var yaw := 0.0; var pan := Vector2.ZERO; var trauma := 0.0; var intro := 0.0; var core_flash := 0.0; var core_look := 0.0; var trip := 0.2; var insets := Vector2(0.09, 0.24); var idle := false
var foc := {}; var core_model := "dreamer"; var lnk := {}
var ghost := {}  # {id, pos, ok, r, rite}
static func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)

func _ready() -> void:
	add_child(cam); cam.keep_aspect = Camera3D.KEEP_WIDTH; cam.fov = 30; cam.near = 1.0; cam.far = 90
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("070210"); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); ground = MeshInstance3D.new(); ground.mesh = pm; gmat = ShaderMaterial.new(); gmat.shader = load("res://shaders/ground.gdshader"); ground.material_override = gmat; add_child(ground)
	var r := RandomNumberGenerator.new(); r.seed = 5; var by := PackedByteArray(); by.resize(64 * 64); for i in by.size(): by[i] = r.randi() & 255
	var img := Image.create_from_data(64, 64, false, Image.FORMAT_L8, by); gmat.set_shader_parameter("noise", ImageTexture.create_from_image(img))
	var q := PlaneMesh.new(); q.size = Vector2(1, 1); var bq := PlaneMesh.new(); bq.size = Vector2(1, 1)
	decal = Batch.new(self, q, _sm("decal"), 220, -2)
	bond_mat = _sm("bond"); bond_b = Batch.new(self, bq, bond_mat, 60, 1); beam = Batch.new(self, bq, _sm("beam"), 48, 2)
	shard = MultiMesh.new(); shard.transform_format = MultiMesh.TRANSFORM_3D; shard.use_colors = true; var pr := PrismMesh.new(); pr.size = Vector3(1, 1.3, 0.8); shard.mesh = pr; shard.instance_count = 420
	for i in 420: shard.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 1, 0), Vector3.ZERO), Vector3.ZERO))
	var sn := MultiMeshInstance3D.new(); sn.multimesh = shard; shard_mat = _sm("shard"); sn.material_override = shard_mat; sn.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40)); add_child(sn)
	style()
func _sm(n: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); return m
func style() -> void:
	var v: Array = Data.VISIONS[Save.d.vision].c; var ar: Dictionary = Data.AREAS[run.area if run else "badtrip"]
	if Save.d.vision == "bruise": v = ar.c # each place keeps its own colours unless the player picked a vision
	for i in 4: gmat.set_shader_parameter("c%d" % i, Color(v[i]))
	gmat.set_shader_parameter("skin", ar.skin)
	var k: Dictionary = Data.INKS[Save.d.ink]; bond_mat.set_shader_parameter("ink_a", Color(k.a)); bond_mat.set_shader_parameter("ink_b", Color(k.b)); bond_mat.set_shader_parameter("pattern", k.p)
	get_viewport().scaling_3d_scale = minf(1.0, 1080.0 / maxf(1, DisplayServer.window_get_size().x)) * (1.0 if Save.d.set.hd else 0.62) # never shade more than 1080p
func creature(id: String, cap := 40) -> Batch:
	if cre.has(id): return cre[id]
	var foe: bool = Data.FOES.has(id); var fly: float = 1.0 if foe and Data.FOES[id].get("fly", false) else 0.0
	var rim: Color = Color("ff5a3a") if foe else (Data.EL_COL[Data.CARDS[id].el] if Data.CARDS.has(id) else Color("35e6e6")); var ink := Color("0a0212")
	var sw := 0.035 if foe else 0.05
	if id in ["column", "arch", "lattice", "spike", "tooth", "orb", "womb", "blocks", "organ", "tv", "pylon", "coral", "horse", "gate"]: sw = 0.0
	cre[id] = Batch.new(self, Models.mesh("tv" if id == "gate" else id), Models.material(id, rim, ink, fly, 7.0 if foe and Data.FOES[id].get("boss", false) else 10.0, sw, 0.0036), cap); return cre[id]

func bind(r: Run) -> void:
	run = r; sim = r.sim; intro = 0.0; ring_l.clear(); beam_l.clear(); for k in seal_n: seal_n[k].queue_free()
	seal_n.clear(); ghost = {}; foc = {}; core_model = Data.VESSELS[r.vessel].model; style(); _road(); gmat.set_shader_parameter("core", sim.core)
	var g := RandomNumberGenerator.new(); g.seed = r.sd + r.act; props.clear(); var pr: Array = Data.AREAS[r.area].props
	for k in 15:
		var side := -1.0 if k % 2 else 1.0; var z := -11.5 + (k / 2) * 2.35 + g.randf_range(-0.4, 0.4); var p := Vector2(side * g.randf_range(6.1, 7.6), z)
		props.append([pr[g.randi() % 5], p, g.randf_range(0.75, 1.15), g.randf_range(-0.7, 0.7)])
	for k in 5: props.append([pr[g.randi() % 5], Vector2(-4.5 + k * 2.3, -11.2 - g.randf() * 1.6), g.randf_range(0.8, 1.2), g.randf_range(-0.4, 0.4)])
	props = props.filter(func(x): return sim.road_dist(x[1]) > 1.6)
	for q in sim.wombs: props.append(["womb", q, 1.0, 0.0])
	for k in sim.gates.size(): props.append(["gate", sim.gates[k] + Vector2(0, -0.1), 0.95, [-0.9, 0.9][k] * signf(-sim.gates[k].x) * (1 if k else -1) * 0.8])
	for p in sim.paths: props.append(["arch", p[4], 1.15, atan2(p[8].x - p[4].x, p[8].y - p[4].y)])
func _road() -> void:
	var W := 128; var H := 160; var cl := PackedFloat32Array(); cl.resize(W * H); var by := PackedByteArray(); by.resize(W * H * 3); by.fill(0)
	for pi in sim.paths.size():
		var p := sim.paths[pi]
		for i in p.size():
			var c := (p[i] + Vector2(8, 10)) * 8.0; var ph := sim.plen[pi] * i / (p.size() - 1) * 0.9; var cs := int(127 + 127 * cos(ph)); var sn := int(127 + 127 * sin(ph))
			for y in range(maxi(0, int(c.y) - 13), mini(H, int(c.y) + 14)):
				for x in range(maxi(0, int(c.x) - 13), mini(W, int(c.x) + 14)):
					var v := 1.0 - Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / 12.8; var o := y * W + x
					if v > cl[o]: cl[o] = v; o *= 3; by[o] = int(v * 255); by[o + 1] = cs; by[o + 2] = sn
	gmat.set_shader_parameter("road", ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGB8, by)))

# ---------- camera ----------
func _camera(dt: float) -> void:
	intro = minf(1, intro + dt * 0.8); var e := 1.0 - pow(1.0 - intro, 3); trauma = maxf(0, trauma - dt * 1.7); var s := trauma * trauma * 0.55
	if zoom < 1.03: yaw = lerpf(yaw, 0, minf(1, dt * 4)); pan = pan.lerp(Vector2.ZERO, minf(1, dt * 5))
	var vs := get_viewport().get_visible_rect().size; var asp := vs.y / vs.x; var pitch := deg_to_rad(lerpf(38, 63, e)); var hw := tan(deg_to_rad(15.0))
	# fit the board between the top bar and the hand, whatever the phone's shape
	var vis := asp * (1.0 - insets.x - insets.y); var dist := maxf(10.6 / (2 * hw), 13.9 * sin(pitch) / (2 * hw * vis)) / zoom * lerpf(0.72, 1.0, e)
	var up_shift := (insets.y - insets.x) * 0.5 * asp * 2 * hw * dist / sin(pitch); var tg := Vector3(pan.x, 0, pan.y - 0.35 + up_shift * lerpf(0.4, 1, e))
	if foc.size(): # a boss walks in: lean in, then give the board back
		foc.t += dt; var fk := smoothstep(0.0, 0.35, foc.t) * smoothstep(1.7, 1.1, foc.t); tg = tg.lerp(v3(foc.f.pos, 1.1) + Vector3(0, 0, up_shift * 0.35), fk); dist *= lerpf(1.0, 0.5, fk); pitch = lerpf(pitch, deg_to_rad(40), fk)
		if foc.t > 1.7: foc = {}
	if idle: yaw = sin(now * 0.13) * 0.35
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch); cam.transform = Transform3D(b, tg + b.z * dist)
	cam.h_offset = (randf() - 0.5) * s; cam.v_offset = (randf() - 0.5) * s
func ground_at(p: Vector2) -> Vector2:
	var o := cam.project_ray_origin(p); var d := cam.project_ray_normal(p); if d.y > -0.01: return Vector2(0, -20)
	var h := o + d * (-o.y / d.y); return Vector2(h.x, h.z)
func screen(p: Vector2, y := 0.0) -> Vector2: return cam.unproject_position(v3(p, y))
func px_per_m() -> float: return screen(Vector2(0.5, 0)).distance_to(screen(Vector2(-0.5, 0)))

# ---------- fx ----------
func burst(p: Vector2, y: float, n: int, c: Color, spd := 5.0, size := 0.16, life := 0.7, up := 1.0) -> void:
	for i in n:
		var a := randf() * TAU; var h := randf(); var v := Vector3(cos(a) * spd * (0.35 + h * 0.65), spd * up * (0.4 + randf() * 0.9), sin(a) * spd * (0.35 + h * 0.65))
		shard.set_instance_transform(shard_i, Transform3D(Basis(v, Vector3(now + randf() * 0.03, life * (0.6 + randf() * 0.6), size * (0.5 + randf())), Vector3(7.0, randf_range(-9, 9), 0)), v3(p, y))); shard.set_instance_color(shard_i, c.lerp(Color.WHITE, 0.35) if i % 5 == 0 else c); shard_i = (shard_i + 1) % 420
func ring(p: Vector2, r: float, c: Color, life := 0.5) -> void: ring_l.append([p, r, c, 0.0, life])
func ray(a: Vector2, ya: float, b: Vector2, yb: float, c: Color, w := 0.5, life := 0.16) -> void: beam_l.append([v3(a, ya), v3(b, yb), c, w, life, life])
func shake(v: float) -> void: trauma = minf(1.0, trauma + v * lerpf(0.35, 1.0, Save.d.set.trip))
static func strip(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var d := b - a; var z := d.cross(Vector3.UP).normalized() if d.length() > 0.001 else Vector3.BACK; return Transform3D(Basis(d, z.cross(d).normalized(), -z * w), (a + b) * 0.5)

func fx(e: Array) -> void:
	match e[0]:
		"place": var c: Color = Data.EL_COL[e[1].el]; burst(e[1].pos, 0.2, 14, c, 4.0, 0.15); ring(e[1].pos, 1.3, c); shake(0.18)
		"level": burst(e[1].pos, 0.6, 22, Data.EL_COL[e[1].el], 5.5, 0.17, 0.8, 1.5); ring(e[1].pos, 1.7, Color.WHITE)
		"gone": burst(e[1], 0.5, 18, Data.EL_COL[e[2]], 4.0, 0.18)
		"bond": burst(e[1].b.pos, 0.5, 8, Data.EL_COL[e[1].b.el], 3.0, 0.1)
		"seal": var s: Sim.Seal = e[1]; for i in s.ids: ring(i.pos, 1.5, Data.EL_COL[s.el], 0.7); burst(i.pos, 0.6, 8, Data.EL_COL[s.el], 4.0)
		"awaken":
			var s: Sim.Seal = e[1]; shake(0.85); var c: Color = Data.EL_COL[s.el]; ring(s.c, 5.0, c, 0.8); ring(s.c, 3.2, Color.WHITE, 0.5)
			for i in s.ids: ray(s.c, 0.4, i.pos, 0.8, c, 1.1, 0.45); i.punch = 1
			burst(s.c, 0.4, 60, c, 9.0, 0.24, 1.0, 1.1)
		"shoot":
			var i: Sim.Idol = e[1]; var c: Color = Data.EL_COL[i.el]
			match i.id:
				"gazer": ray(i.pos, 0.95, e[2], 0.4, c, 0.42)
				"gnasher": ring(i.pos, sim.reach(i), c, 0.28)
				"bell": ring(i.pos, sim.reach(i) * 1.05, c, 0.75)
				"rot": burst(i.pos, 0.8, 4, Color("b6ff3a"), 2.5, 0.12, 0.9, 0.8)
		"chain": for k in e[1].size() - 1: ray(e[1][k], 0.9 if k == 0 else 0.4, e[1][k + 1], 0.4, Color("a8ff3a"), 0.6, 0.2)
		"slash": burst(e[1], 0.35, 4, Data.EL_COL[e[2].a.el], 3.4, 0.11, 0.4)
		"crux": ring(e[1], 1.05, Color("ffffff"), 0.32); burst(e[1], 0.2, 5, Color("ffd92e"), 4.0, 0.12, 0.4)
		"implode": ring(e[1], e[2] * 1.2, Data.EL_COL[Data.VOID], 0.5); burst(e[1], 0.3, 12, Color("9a5cff"), 4.5); shake(0.12)
		"burst": ring(e[1], e[2] * 1.2, Color("ff8c12"), 0.4); burst(e[1], 0.3, 16, Color("ff8c12"), 5.5); shake(0.15)
		"rite":
			var c: Color = Data.EL_COL[Data.CARDS[e[1]].el]; var p: Vector2 = e[2] if e[3] > 0 else sim.core; ring(p, maxf(e[3], 2.5) * 1.15, c, 0.6); burst(p, 0.4, 26, c, 6.5, 0.18)
			if e[1] == "molarfall": shake(0.7); burst(p, 0.4, 30, Color("f4e2bd"), 7.5, 0.26); beam_l.append([v3(p, 9), v3(p, 0), Color("fff0c0"), 2.6, 0.22, 0.22])
			elif e[1] == "scream": shake(0.35); ring(p, e[3] * 1.6, Color.WHITE, 0.4)
		"kill":
			var f: Sim.Foe = e[1]; var c := {grub="f08a8f", skitter="ff8c12", bloat="4b9bff", moth="ff2a94", mother="c0225a", cantor="fbe63a", shears="37dcdc", husk="f4e2bd", molar="f4e2bd", watcher="7a35e6", emeth="6bea2f", doll="ff8fd0", leech="c0225a", skip="9df7ff", veil="c49bff", jack="ffd92e", angler="19b3a6", host="ff3b2a"}.get(f.id, "ffffff") as String
			burst(f.pos, 0.4, 70 if f.boss else 9, Color(c), 9.0 if f.boss else 4.6, 0.3 if f.boss else 0.17, 1.4 if f.boss else 0.7, 1.2)
			if f.boss: shake(1.0); ring(f.pos, 6.0, Color(c), 1.0); ring(f.pos, 3.5, Color.WHITE, 0.7)
		"leak": core_flash = 1.0; shake(0.3 + 0.1 * e[1].bite); burst(sim.core, 0.9, 24, Color("ff2318"), 6.0)
		"power":
			var c: Color = Data.EL_COL[Data.VESSELS[e[1]].el]; shake(0.7); core_flash = 0.0; ring(sim.core, 9.0, c, 0.9); ring(sim.core, 5.0, Color.WHITE, 0.6); burst(sim.core, 1.2, 50, c, 9.0, 0.22, 1.0, 1.4); beam_l.append([v3(sim.core, 12), v3(sim.core, 0), c, 3.0, 0.5, 0.5])
			if e[1] == "weaver": for b in sim.bonds: ray(b.a.pos, 0.6, b.b.pos, 0.6, Color.WHITE, 2.6, 0.4)
		"truth": var c: Color = Data.EL_COL[e[2].el]; for k in 5: ring(e[2].c, 2.0 + k * 1.5, Color("ffd92e") if k % 2 else c, 0.5 + k * 0.16)
		"twist": ring(e[1].pos, 1.6, Data.TWIST_COL[e[1].twist], 0.7)
		"bounty": burst(e[1], 0.5, 14, Color("ffd92e"), 5.0, 0.2, 0.9, 1.5); ring(e[1], 1.8, Color("ffd92e"), 0.5)
		"immune": if randf() < 0.3: burst(e[1], 0.7, 2, Color("c49bff"), 2.0, 0.1, 0.3)
		"sleep": ring(e[1], 1.3, Color("9df7ff"), 0.8); burst(e[1], 0.9, 10, Color("ff8fd0"), 2.5, 0.12)
		"gate": for p in [e[1], e[2]]: ring(p, 1.3, Color("ff2f9e"), 0.4); burst(p, 0.6, 5, Color("9df7ff"), 3.5, 0.1, 0.4)
		"lid": ring(e[1], 1.6, Color("4b9bff"), 0.4)
		"spring": ring(e[1], 2.2, Color("ffd92e"), 0.6); burst(e[1], 0.3, 26, Color("ff2f9e"), 6.5, 0.16, 0.9, 1.6); shake(0.4)
		"devour": ray(e[1], 0.3, e[2], 1.4, Color("7dff3a"), 1.3, 0.55); burst(e[1], 0.3, 14, Color("7dff3a"), 4.0)
		"swap": for p in [e[1], e[2]]: ring(p, 1.5, Color("ff3b2a"), 0.6); burst(p, 0.8, 16, Color("9df7ff"), 5.0, 0.14)
		"thump": ring(e[1], 1.5, Color("ff2f9e"), 0.35)
		"gulp": ray(e[1], 1.0, e[2], 0.4, Color("9a5cff"), 1.2, 0.35); ring(e[2], 1.2, Color("9a5cff"), 0.5)
		"jackpot": burst(e[1], 0.5, 22, Color("ffd92e"), 6.0, 0.18, 0.9, 1.6); ring(e[1], 1.6, Color("ffd92e"), 0.45); shake(0.2)
		"splash": burst(e[1], 0.2, 6, Color("35e6e6"), 4.0, 0.13, 0.5, 1.4)
		"flood": for k in 9: burst(e[1] + Vector2(-4 + k, 0), 0.1, 3, Color("9df7ff"), 3.0, 0.13, 0.8, 1.6)
		"mend": ring(e[1], 2.4, Color("7dff3a"), 0.8)
		"tick": for i in sim.idols: ring(i.pos, 1.0, Color.WHITE, 0.25)
		"cleave": beam_l.append([v3(e[1] + Vector2(-1.4, 0), 2.6), v3(e[1] + Vector2(1.0, 0.2), 0.0), Color("ff3b2a"), 1.6, 0.35, 0.35]); burst(e[1], 0.5, 18, Color("ff3b2a"), 6.0, 0.2)
		"buff": burst(e[1].pos, 1.0, 5, Color("ff8c12"), 3.0, 0.12)
		"stomp": ring(e[1], e[2] * 1.05, Color("ff3b2a"), 0.6); shake(0.4)
		"petrify": ray(e[1], 1.2, e[2].pos, 0.6, Color("c9c9ff"), 0.8, 0.5)
		"warp": ring(e[1].pos, 4.0, Color("7dff3a"), 0.8); shake(0.8)
		"heal": ring(e[1], 2.0, Color("7dff9a"), 0.6)
		"blink": burst(e[1], 0.4, 6, Color("9a5cff"), 3.0)
		"cut": burst(e[1], 0.5, 10, Color("ff3b2a"), 4.0, 0.12)
		"sever": burst(e[1], 0.5, 7, Color("c9b8dd"), 3.0, 0.1)

# ---------- frame ----------
func render(dt: float) -> void:
	now += dt; shard_mat.set_shader_parameter("now", now); _camera(dt)
	if sim == null: return
	gmat.set_shader_parameter("flood", sim.flood)
	core_flash = maxf(0, core_flash - dt * 2.2); var pop := Color(0.02, 0, 0.05, 1); var idc := Color(0, 0, 1, 1)
	for f in sim.foes:
		var s: float = f.s * FOE_SCALE * (1.0 + f.flash * 0.10) * (1.12 if f.boss else 1.0); var y := 0.75 + 0.15 * sin(now * 3 + f.phase * 6) if f.fly else 0.0; var st := 0.0 if f.stun > 0 else 1.0; var sq := 0.62 if f.shield > 0 else 1.0
		var b := Basis(Vector3.UP, atan2(f.dir.x, f.dir.y) + (PI if f.back > 0 else 0.0)); b = b.scaled(Vector3(s * (1 + f.flash * 0.12), s * (1 - f.flash * 0.12) * sq, s))
		var c := Color.WHITE
		if f.slow > 0: c = Color(0.5, 0.95, 1.25)
		if f.rot > 0: c = Color(0.75, 1.2, 0.5)
		if f.mark > 0 and fmod(now * 6 + f.phase, 2.0) < 0.5: c = Color(0.8, 1.5, 0.6)
		if f.tether > 0: c = Color(0.7, 0.9, 1.4)
		if f.veil > 0: c = Color(1.1, 0.8, 1.5)
		if f.twist: decal.push(Transform3D(Basis.from_scale(Vector3(1.9, 1, 1.9) * f.s), v3(f.pos, 0.04)), Data.TWIST_COL[f.twist], Color(3, 0, 0, 0)); c = c.lerp(Data.TWIST_COL[f.twist] * 1.25, 0.45)
		if f.id == "veil": decal.push(Transform3D(Basis.from_scale(Vector3(4.2, 1, 4.2)), v3(f.pos, 0.03)), Color(0.77, 0.6, 1, 0.5), Color(1, 0, 0, 0))
		c.a = 1; creature(f.id, 4 if f.boss else 90).push(Transform3D(b, v3(f.pos, y)), c, Color(f.flash * 0.85, f.phase, st * (1 - f.slow_p), 0.55 if f.stun > 0.05 else 0.0))
		decal.push(Transform3D(Basis.from_scale(Vector3(1.5, 1, 1.25) * f.s * (2.0 if f.boss else 1.0)), v3(f.pos, 0.02)), pop, Color(2, 0, 0, 0))
	for i in sim.idols:
		var g := minf(1.0, i.born * 3.4 if sim.wave_on else 1.0); i.born += 0.0 if sim.wave_on else dt; g = minf(1.0, i.born * 3.4); var pk := sin(g * PI) * 0.35; var s := IDOL_SCALE * (0.9 + 0.12 * i.lvl) * (0.2 + 0.8 * g)
		i.punch = i.punch if sim.wave_on else maxf(0, i.punch - dt * 5); var q := i.punch * 0.2 + pk
		var b := Basis(Vector3.UP, i.aim).scaled(Vector3(s * (1 - q * 0.6), s * (1 + q), s * (1 - q * 0.6)))
		creature(i.id).push(Transform3D(b, v3(i.pos)), Color(1.3, 1.1, 0.9, 1) if i.frenzy > 0 else Color.WHITE, Color(i.punch * 0.25 + (0.25 + 0.25 * sin(now * 20) if i.frenzy > 0 else 0.0), i.phase, 1, 1.0 if i.numb > 0 else 0.0))
		decal.push(Transform3D(Basis.from_scale(Vector3(1.6, 1, 1.35)), v3(i.pos, 0.02)), pop, Color(2, 0, 0, 0))
	for x in sim.shots:
		match x.kind:
			0: creature("spike", 70).push(Transform3D(Basis(Vector3.UP, atan2(x.vel.x, x.vel.y)).scaled(Vector3.ONE * 0.75), v3(x.pos, 0.5)), Color.WHITE, Color(0, 0, 0, 0))
			1: creature("orb", 16).push(Transform3D(Basis(Vector3.UP, now * 9).scaled(Vector3.ONE * (0.8 + x.t * 0.8)), v3(x.pos, 0.9 + sin(x.t * PI) * 2.2 - x.t * 0.6)), Color.WHITE, Color(0, 0, 0, 0)); decal.push(Transform3D(Basis.from_scale(Vector3(2.7, 1, 2.7)), v3(x.to, 0.03)), Color(0.6, 0.36, 1, 0.8), Color(1, 0, 0, 0))
			2: var d := sim.at(x.pi, x.d - 0.2) - x.pos; creature("skitter", 90).push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)).scaled(Vector3.ONE * 0.42), v3(x.pos)), Color(2.0, 0.7, 0.3, 1), Color(0.2 + 0.2 * sin(now * 25), x.dur, 1, 0))
			3:
				var dw := sim.at(x.pi, x.d - 0.3) - x.pos; var nr := dw.normalized().orthogonal(); decal.push(Transform3D(Basis.from_scale(Vector3(2.3, 1, 2.3)), v3(x.pos, 0.05)), Color("35e6e6"), Color(0, 0.45 + 0.1 * sin(now * 20), 0, 0))
				for k in 5: creature("orb", 60).push(Transform3D(Basis(Vector3.UP, now * 6 + k).scaled(Vector3(1.0, 1.7 + sin(now * 14 + k), 1.0)), v3(x.pos + nr * (k - 2) * 0.27, 0.35)), Color(0.4, 1.6, 1.5, 1), Color(0.15, 0, 0, 0))
	for p in props: creature(p[0], 26).push(Transform3D(Basis(Vector3.UP, p[3]).scaled(Vector3.ONE * p[2]), v3(p[1], -0.1)), Color.WHITE, Color(0, p[3], 0, 0))
	# the Dreamer turns its third eye to whatever is closest to waking it
	var th: Sim.Foe = null; var td := 6.0
	for f in sim.foes: var dd := f.pos.distance_to(sim.core); if dd < td: td = dd; th = f
	core_look = lerp_angle(core_look, clampf(atan2(th.pos.x - sim.core.x, th.pos.y - sim.core.y), -1.1, 1.1) if th else sin(now * 0.4) * 0.25, minf(1, dt * 3))
	var cs := 0.78 * (1 + core_flash * 0.12 * sin(now * 40)); creature(core_model, 1).push(Transform3D((Basis(Vector3.UP, core_look) * Basis(Vector3.RIGHT, 0.0 if core_model == "dreamer" else -0.42)).scaled(Vector3.ONE * cs), v3(sim.core, 0.0 if core_model == "dreamer" else 0.22)), Color(1 + core_flash, 1 - core_flash * 0.5, 1 - core_flash * 0.5, 1) * (1.0 + (0.18 + 0.18 * sin(now * 9) if sim.wave_on and sim.power >= sim.power_need() else 0.0)), Color(core_flash * 0.4, 0.3, 0, clampf(0.5 - 1.5 * sim.sanity / float(sim.max_sanity), 0, 0.6)))
	decal.push(Transform3D(Basis.from_scale(Vector3(3.2, 1, 2.8)), v3(sim.core, 0.02)), pop, Color(2, 0, 0, 0))
	if sim.wave_on and sim.power >= sim.power_need() and not idle: decal.push(Transform3D(Basis.from_scale(Vector3.ONE * (3.6 + 0.3 * sin(now * 9))), v3(sim.core, 0.05)), Data.EL_COL[Data.VESSELS[run.vessel].el], Color(3, 0, 0, 0))
	if ghost.size():
		var c: Color = ghost.c if ghost.ok else Color("ff2020")
		if ghost.r > 0: decal.push(Transform3D(Basis.from_scale(Vector3(ghost.r * 2, 1, ghost.r * 2)), v3(ghost.pos, 0.05)), c, Color(3 if ghost.rite else 1, 0, 0, 0))
		if not ghost.rite: creature(ghost.id).push(Transform3D(Basis(Vector3.UP, sin(now * 5) * 0.12).scaled(Vector3.ONE * IDOL_SCALE), v3(ghost.pos, 0.18 + 0.08 * sin(now * 7))), Color.WHITE, Color(0.15 + 0.1 * sin(now * 9), 0, 1, 0.0 if ghost.ok else 1.0))
	for r in ring_l: r[3] += dt / r[4]; decal.push(Transform3D(Basis.from_scale(Vector3(r[1] * 2, 1, r[1] * 2)), v3(r[0], 0.06)), r[2], Color(0, clampf(r[3], 0, 1), 0, 0))
	ring_l = ring_l.filter(func(r): return r[3] < 1)
	for b in sim.bonds:
		var a := v3(b.a.pos, 0.55); var e := a.lerp(v3(b.b.pos, 0.55), b.knit); bond_b.push(strip(a, e, 1.0), Data.EL_COL[b.a.el], Color(Data.EL_COL[b.b.el], b.flash if b.cut <= 0 else -1.0))
		if not sim.wave_on: b.knit = minf(1, b.knit + dt * 3.5); b.flash = maxf(0, b.flash - dt * 3); b.cut = 0
	bond_mat.set_shader_parameter("ignite", minf(1.0, sim.ignite))
	for r in beam_l: r[4] -= dt; beam.push(strip(r[0], r[1], r[3]) if absf(r[0].x - r[1].x) + absf(r[0].z - r[1].z) > 0.1 else Transform3D(Basis(r[1] - r[0], Vector3.BACK, Vector3.RIGHT * r[3]), (r[0] + r[1]) / 2), Color(r[2], clampf(r[4] / r[5], 0, 1)), Color(0, 0, 0, 0))
	beam_l = beam_l.filter(func(r): return r[4] > 0)
	for k in cre: cre[k].flush()
	bond_b.flush(); decal.flush(); beam.flush(); _seals(dt)
func _seals(dt: float) -> void:
	var live := {}
	for s in sim.seals:
		live[s.key] = 1; s.born += 0.0 if sim.wave_on else dt; if not sim.wave_on: s.flash = maxf(0, s.flash - dt)
		if not seal_n.has(s.key):
			var mi := MeshInstance3D.new(); mi.mesh = _seal_mesh(s); var mt := _sm("seal"); mt.render_priority = -1; mi.material_override = mt; mi.position = v3(s.c, 0.04); mi.set_meta("el", s.el); add_child(mi); seal_n[s.key] = mi
			mt.set_shader_parameter("el", Data.EL_COL[s.el]); mt.set_shader_parameter("ink", Color("ffd92e") if s.truth != "" else Color(Data.INKS[Save.d.ink].a)); var mn := 9.0
			for i in s.poly.size(): mn = minf(mn, Geometry2D.get_closest_point_to_segment(s.c, s.poly[i], s.poly[(i + 1) % s.poly.size()]).distance_to(s.c))
			mt.set_shader_parameter("eye", clampf(mn * 0.85, 0.35, 1.0))
		var m: ShaderMaterial = seal_n[s.key].material_override; m.set_shader_parameter("charge", s.charge / s.need); m.set_shader_parameter("flash", s.flash if s.charge < s.need else 0.0); m.set_shader_parameter("born", s.born)
	for k in seal_n.keys(): if not live.has(k): seal_n[k].queue_free(); seal_n.erase(k)
func _seal_mesh(s: Sim.Seal) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var n := s.poly.size()
	for i in n:
		for p in [[Vector2.ZERO, 0.0], [s.poly[i] - s.c, 1.0], [s.poly[(i + 1) % n] - s.c, 1.0]]: v.append(v3(p[0])); u.append(Vector2(0, p[1])); u2.append(p[0])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = u2; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
