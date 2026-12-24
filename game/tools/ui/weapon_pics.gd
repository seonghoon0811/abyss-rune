extends SceneTree
## 게임 무기 모델을 창에 쓸 그림(512, 투명 바탕)으로 찍는다. 무기 모델이 바뀌면 다시:
##   xvfb-run -a godot --path game --rendering-driver opengl3 -s res://tools/ui/weapon_pics.gd
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for d: Array in [["greatsword", 2.0, 0.62, 0.8], ["bow", 1.75, 0.0, 0.38], ["lamp_staff", 1.95, -0.345, 0.32],
			["crossbow", 0.0, 0.0, 0.36, "dual_crossbow", 2], ["crossbow", 0.0, 0.0, 0.36, "crossbow", 1], ["heavy_crossbow", 0.0, 0.0, 0.38, "heavy_crossbow", 1]]:   # 쇠뇌 = [모델, -, -, 빛, 그림 이름, 자루 수]
		var out := str(d[4]) if d.size() > 4 else str(d[0])
		if only != "" and not only.split(",").has(out):
			continue
		var vp := SubViewport.new()
		vp.size = Vector2i(512, 512)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0, 0, 0, 0)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.9, 0.86, 0.8)
		env.environment.ambient_light_energy = 0.45
		env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		vp.add_child(env)
		for l: Array in [[Vector3(-35, -40, 0), Color(1, 0.93, 0.84), 3.0], [Vector3(20, 130, 0), Color(1.0, 0.55, 0.22), 3.5], [Vector3(-10, 50, 0), Color(1, 0.75, 0.5), 1.6]]:
			var s := DirectionalLight3D.new()
			s.rotation_degrees = l[0]; s.light_color = l[1]; s.light_energy = l[2] * float(d[3])
			vp.add_child(s)
		var w := (load("res://assets/weapons/%s.glb" % d[0]) as PackedScene).instantiate() as Node3D
		var box := AABB()
		for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
			box = m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.get_aabb())
		var piv := Node3D.new()
		vp.add_child(piv)
		piv.add_child(w)
		w.position = -box.get_center()
		piv.rotation_degrees.z = -42
		var n := int(d[5]) if d.size() > 5 else 1
		if d.size() > 4:   # 쇠뇌: 활대가 보이게 위에서 비스듬히
			piv.rotation_degrees = Vector3(52, 0, 0)
			var tilt := Node3D.new()
			vp.add_child(tilt)
			piv.reparent(tilt)
			tilt.rotation_degrees.z = 40
			if n == 2:
				var q := piv.duplicate() as Node3D
				tilt.add_child(q)
				tilt.rotation_degrees.z = 48
				piv.position.y = box.size.z * 0.27
				q.position = Vector3(0.0, -box.size.z * 0.27, -0.6)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = box.size.y * 0.80 if d.size() <= 4 else maxf(box.size.x, box.size.z) * (1.0 if n == 1 else 1.25)
		vp.add_child(cam)
		cam.position = Vector3(0, 0, 4)
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://assets/ui/weapon_pics/%s.png" % out)
	for d: Array in PAIRS:
		if only != "" and not only.split(",").has(str(d[0])):
			continue
		await _pieces(d)
	quit()


## 여러 조각으로 된 무기(12-24, 파수꾼 새 무기 셋): [그림 이름, 빛, 화면 높이(m), [모델, 자리, 기울기(도)] …]
const PAIRS := [
	["sns", 0.8, 1.22, ["sns_sword", Vector3(0.10, 0.05, -0.4), Vector3(0, 0, -46)], ["sns_shield", Vector3(-0.08, -0.04, 0.2), Vector3(-6, 14, 8)]],
	["sns_sword", 0.8, 1.0, ["sns_sword", Vector3.ZERO, Vector3(0, 0, -42)]],
	["shield", 0.8, 1.12, ["sns_shield", Vector3.ZERO, Vector3(-6, 14, 8)]],
	["greataxe", 0.8, 1.66, ["ga_axe", Vector3(-0.09, -0.04, 0), Vector3(0, 0, -40)]],
	["dual_axe", 0.8, 0.92, ["da_axe", Vector3(0.07, 0.0, 0.2), Vector3(0, 0, -34)], ["da_axe", Vector3(-0.07, 0.0, -0.2), Vector3(0, 180, -34)]],
	["axe", 0.8, 0.8, ["da_axe", Vector3.ZERO, Vector3(0, 0, -40)]]]


func _pieces(d: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.86, 0.8)
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	for l: Array in [[Vector3(-35, -40, 0), Color(1, 0.93, 0.84), 3.0], [Vector3(20, 130, 0), Color(1.0, 0.55, 0.22), 3.5], [Vector3(-10, 50, 0), Color(1, 0.75, 0.5), 1.6]]:
		var s := DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_color = l[1]
		s.light_energy = float(l[2]) * float(d[1])
		vp.add_child(s)
	for k in range(3, d.size()):
		var p: Array = d[k]
		var w := (load("res://assets/weapons/%s.glb" % p[0]) as PackedScene).instantiate() as Node3D
		var box := AABB()
		for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
			box = m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.get_aabb())
		print(p[0], " ", box)
		var piv := Node3D.new()
		vp.add_child(piv)
		piv.add_child(w)
		w.position = -box.get_center()
		piv.position = p[1]
		piv.rotation_degrees = p[2]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(d[2])
	vp.add_child(cam)
	cam.position = Vector3(0, 0, 4)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://assets/ui/weapon_pics/%s.png" % d[0])
	vp.queue_free()
