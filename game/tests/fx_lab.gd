extends SceneTree
## 이펙트 실험대: 게임을 켜지 않고 입체 이펙트(fx_volume)만 때마다 찍는다.
## 쓰기: xvfb-run … godot --rendering-driver vulkan -s res://tests/fx_lab.gd -- --out=/tmp/lab --kinds=0,1,2,3,4
const T := {0: [0.03, 0.1, 0.2, 0.38, 0.6, 0.85], 1: [0.03, 0.1, 0.2, 0.38, 0.6, 0.85], 2: [0.03, 0.1, 0.2, 0.38, 0.6, 0.85],
	3: [0.12, 0.3, 0.55, 1.2, 2.0, 2.6], 4: [0.05, 0.09, 0.13, 0.2, 0.28, 0.36], 5: [0.15, 0.4, 0.8, 1.2, 1.6, 2.4],
	6: [0.08, 0.2, 0.5, 0.9, 1.3, 2.35], 7: [0.1, 0.4, 0.8, 1.2, 1.6, 2.4], 8: [0.3, 0.7, 1.1, 1.5, 1.9, 2.5],
	9: [0.1, 0.4, 0.8, 1.2, 1.6, 2.4], 10: [0.15, 0.4, 0.8, 1.2, 1.6, 2.4]}

func _initialize() -> void:
	_go()

func _go() -> void:
	var out := "/tmp/lab"
	var kinds := "0,1,2,3,4"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--kinds="): kinds = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(480, 360)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.01, 0.01, 0.012)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.25, 0.25, 0.3)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.35
	w.add_child(env)
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	(g.mesh as PlaneMesh).size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.17, 0.14)
	g.material_override = gm
	w.add_child(g)
	for q: Vector2 in [Vector2(1.3, 0.8), Vector2(-1.6, -0.6), Vector2(0.4, -1.8)]:
		var c := MeshInstance3D.new()
		c.mesh = CapsuleMesh.new()
		(c.mesh as CapsuleMesh).radius = 0.3
		(c.mesh as CapsuleMesh).height = 1.7
		c.material_override = gm
		c.position = Vector3(q.x, 0.85, q.y)
		w.add_child(c)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.light_energy = 5.0
	l.omni_range = 9.0
	l.position = Vector3(0, 1.4, 0)
	w.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 35
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 9.5, 9.5), Vector3(0, 0.6, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = RuneFx.volume_box()
	mm.instance_count = 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/view/shaders/fx_volume.gdshader")
	mat.set_shader_parameter(&"noise3", load("res://assets/fx/noise3d.png"))
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 50, 100))
	w.add_child(mi)
	if "--boom" in OS.get_cmdline_user_args():   # 터지는 순간의 뼈대(BoomFx)
		mm.set_instance_transform(0, RuneFx._hidden())
		var bm := BoomFx.new()
		w.add_child(bm)
		bm.build()
		l.light_energy = 0.0
		var sky := DirectionalLight3D.new()
		sky.light_energy = 0.35
		sky.rotation = Vector3(-1.0, 0.6, 0)
		w.add_child(sky)
		var tint: Array = [Color(1.0, 0.5, 0.13), Color(0.36, 0.62, 1.0)]
		for j in 2:
			bm.tick(j * 20.0 + 1.0)
			if "--arc" in OS.get_cmdline_user_args():
				bm.arc(Vector3(0, 1.0, 0), Vector2(0, 1), 3.4, 2.45, 5.0 if j == 0 else 2.4, tint[j], 0.12, 0.3, 1.15, 0.3, 0.12)
				bm.arc(Vector3(0, 0.75, 0), Vector2(0, 1), 3.2, 1.7, 4.7 if j == 0 else 2.2, tint[j], 0.12, 0.46, 0.7, 0.6, 0.12, 0.015)
			else:
				bm.burst(Vector3.ZERO, 3.0, tint[j], 1.0)
			l.light_color = tint[j]
			for i in 12:
				var t: float = [0.02, 0.06, 0.1, 0.15, 0.2, 0.27, 0.35, 0.45, 0.6, 0.9, 1.5, 3.0][i]
				l.light_energy = 9.0 * exp(-t * 6.0)
				bm.tick(j * 20.0 + 1.0 + t)
				for f in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/b%d_%02d.png" % [out, j, i])
		quit()
		return
	if "--volt" in OS.get_cmdline_user_args():   # 불 대신 번개
		l.light_color = Color(0.45, 0.68, 1.0)
	for ks in kinds.split(","):
		var k := int(ks)
		var half: Vector3 = [Vector3(2.4, 3.2, 2.4), Vector3(2.8, 2.8, 1.7), Vector3(2.6, 3.4, 1.5), Vector3(3.0, 2.6, 3.0), Vector3(3.6, 1.8, 3.6),
			Vector3(1.6, 4.4, 1.6), Vector3(3.6, 2.4, 1.7), Vector3(1.7, 5.5, 1.7), Vector3(4.5, 2.6, 4.5),
			Vector3(2.2, 3.2, 3.6), Vector3(3.6, 2.4, 3.6)][k]
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(half), Vector3.ZERO))
		mm.set_instance_color(0, [Color(.8, 1, 0, 0), Color(.8, 1, 0, 0), Color(.8, 1, 1, 0), Color(1, 1, 0, 0), Color(1, 1, 2.6, 3.3),
			Color(1, 1, 0, 0), Color(1, 1, 0, 0), Color(1, 1, 0, 0), Color(1, 1, 0, 0),
			Color(1, 1, 0, 0), Color(1, 1, 7.4, 3.0)][k])
		if "--volt" in OS.get_cmdline_user_args():
			var c0 := mm.get_instance_color(0)
			mm.set_instance_color(0, Color(-1.0, 1.0, c0.b, c0.a))
		for i in 6:
			var t: float = T[k][i]
			var custom := Color(k, t * 0.8, t, 0.37) if k < 3 else Color(k, t, clampf((t - 2.2) / 0.8, 0.0, 1.0) if k != 4 else 0.0, 0.37)
			mm.set_instance_custom_data(0, custom)
			for f in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%d_%d.png" % [out, k, i])
	if "--ice" in OS.get_cmdline_user_args():   # 얼음 송곳: 두 줄로 솟은 결정을 다른 쪽에서 본다
		mm.set_instance_transform(0, RuneFx._hidden())
		l.light_energy = 6.0
		l.light_color = Color(0.75, 0.9, 1.0)
		l.position = Vector3(1.0, 3.0, 4.0)
		var im := MultiMesh.new()
		im.transform_format = MultiMesh.TRANSFORM_3D
		im.use_colors = true
		im.use_custom_data = true
		im.mesh = RuneFx.crystal_mesh()
		im.instance_count = 18
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 18:
			var h := rng.randf_range(1.6, 2.6) if i % 3 == 0 else rng.randf_range(0.6, 1.2)
			var gr := Vector3(rng.randf_range(0.0, 0.6), 1, rng.randf_range(-0.4, 0.4)).normalized() * h
			im.set_instance_transform(i, Transform3D(Basis(gr, Vector3(0.02 * i, 2.0, h * 0.3), Vector3(rng.randf() * 30.0, rng.randf() * TAU, 0.16)), Vector3(-2.6 + 0.3 * i, 0, rng.randf_range(-0.7, 0.7) + 1.0)))
			im.set_instance_color(i, Color(0.4, 0.75, 1.0, 1.0))
		var ii := MultiMeshInstance3D.new()
		ii.multimesh = im
		var iq := ShaderMaterial.new()
		iq.shader = load("res://src/view/shaders/fx_crystal.gdshader")
		iq.set_shader_parameter(&"noise3", load("res://assets/fx/noise3d.png"))
		ii.material_override = iq
		ii.custom_aabb = mi.custom_aabb
		w.add_child(ii)
		for i in 6:
			iq.set_shader_parameter(&"clock", [0.12, 0.25, 0.4, 1.0, 1.9, 2.1][i])
			for f in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/9_%d.png" % [out, i])
	quit()
