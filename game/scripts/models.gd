class_name Models
## Loads sculpted .bsm meshes and builds their toon + ink materials. Everything is cached.
static var _mesh := {}
static var _mat := {}

static func mesh(id: String) -> ArrayMesh:
	if _mesh.has(id): return _mesh[id]
	var b := FileAccess.get_file_as_bytes("res://assets/models/%s.bsm" % id)
	var nv := b.decode_u32(0); var ni := b.decode_u32(4); var o := 8
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
	a[Mesh.ARRAY_NORMAL] = b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
	var c := PackedColorArray(); c.resize(nv)
	for i in nv: c[i] = Color8(b[o + i * 4], b[o + i * 4 + 1], b[o + i * 4 + 2], b[o + i * 4 + 3])
	o += nv * 4
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mesh[id] = m
	return m

static func material(key: String, rim: Color, ink: Color, fly := 0.0, gait := 9.0, sway := 0.05, width := 0.0045) -> ShaderMaterial:
	if _mat.has(key): return _mat[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/creature.gdshader")
	var o := ShaderMaterial.new(); o.shader = load("res://shaders/outline.gdshader")
	for x in [m, o]:
		x.set_shader_parameter("fly", fly); x.set_shader_parameter("gait", gait); x.set_shader_parameter("sway", sway)
	m.set_shader_parameter("rim", rim); o.set_shader_parameter("ink", ink); o.set_shader_parameter("width", width)
	m.next_pass = o
	_mat[key] = m
	return m
