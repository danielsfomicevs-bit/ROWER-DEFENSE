extends Node3D
## Renders card/bestiary portraits and the app icon from the real models.
func _ready() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(256, 256); vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var cam := Camera3D.new(); vp.add_child(cam); cam.fov = 26
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; var n := MultiMeshInstance3D.new(); n.multimesh = mm; vp.add_child(n)
	DirAccess.make_dir_recursive_absolute("res://assets/portraits")
	for id in Data.CARDS.keys().filter(func(k): return Data.CARDS[k].kind == "idol") + Data.FOES.keys() + Data.VESSELS.values().map(func(v): return v.model) + ["stranger"]:
		mm.instance_count = 0; mm.mesh = Models.mesh(id); mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, 0.32), Vector3.ZERO)); mm.set_instance_custom_data(0, Color(0, 0.1, 0.4, 0)); mm.set_instance_color(0, Color.WHITE)
		n.material_override = Models.material("p_" + id, Color("35e6e6"), Color("0a0212"), 0.0, 1.0, 0.01, 0.012); var bb: AABB = mm.mesh.get_aabb(); var c := bb.get_center(); var r := maxf(bb.size.y * (1.06 if bb.size.y > 2.6 else 1.0), maxf(bb.size.x, bb.size.z) * (1.16 if id in ["v_butcher", "host", "jack", "v_digger", "v_acolyte", "veil"] else 0.98)) * 0.5
		cam.position = c + Vector3(0, 0.32, 1).normalized() * r / tan(deg_to_rad(10.8)); cam.look_at(c)
		for k in 3: await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://assets/portraits/%s.png" % id)
	vp.size = Vector2i(640, 640); mm.instance_count = 0; mm.mesh = Models.mesh("watcher"); mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3.ZERO)); mm.set_instance_custom_data(0, Color(0, 0.1, 0, 0)); mm.set_instance_color(0, Color.WHITE); n.material_override = Models.material("icon", Color("ff2f9e"), Color("0a0212"), 0.0, 1.0, 0.0, 0.012); cam.position = Vector3(0, 1.75, 5.6); cam.look_at(Vector3(0, 1.45, 0)); cam.fov = 28
	for k in 3: await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://dev/icon_raw.png"); get_tree().quit()
