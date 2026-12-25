extends SceneTree
## 예고 재질 견본판(g1.3.215): 지도를 짓지 않고 빈 땅에 재질·모양을 늘어놓고 정한 순간을 찍는다(재질 다듬기용, 몇 초).
##   … godot --path game … -s res://tests/tele_look.gd -- --out=/tmp/look.jpg [--t=0.3,0.8,0.97] [--floor=dirt|road] [--hold]
##   재질 뒤에 크기도 적을 수 있다: --set=shadow:circle:6
## 가로 = 재질, 세로 = 시간. 진짜 화면 확인은 tests/tele_shots.gd로.

const CELL := 6.6


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opt := {"out": "/tmp/look.jpg", "t": "0.35,0.8,0.98", "floor": "dirt", "linger": "0",
		"set": "earth:circle,sweep:cone,gouge:line,iron:line,bone:line,soul:circle,void:circle,char:circle,shadow:circle,rune:circle,rune:line,crystal:circle"}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	Graphics.setup_env(env.environment)
	env.environment.volumetric_fog_enabled = false
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.03)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.environment.ambient_light_energy = 0.35
	env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.82, 1.0)
	sun.light_energy = 0.55
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	root.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	fl.mesh = pm
	var mat := StandardMaterial3D.new()
	var tn := "road_cobble" if opt["floor"] == "road" else "ground_trail"
	mat.albedo_texture = load("res://assets/textures/%s_diff.jpg" % tn)
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/textures/%s_nor.jpg" % tn)
	mat.uv1_scale = Vector3(40, 40, 1)
	mat.albedo_color = Color(0.7, 0.66, 0.6)
	fl.material_override = mat
	root.add_child(fl)
	var tf := TelegraphFx.new()
	root.add_child(tf)
	var set_l := str(opt["set"]).split(",")
	var times := str(opt["t"]).split(",")
	var cols := mini(set_l.size(), 6)
	var rows := int(ceil(float(set_l.size()) / cols))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 30
	root.add_child(cam)
	var c := Vector3((cols - 1) * CELL * 0.5, 0, (rows - 1) * CELL * 0.5)
	cam.position = c + Vector3(0, 24, 24) * float(opt.get("far", "0.62")) * maxf(cols / 3.0, 0.5)
	cam.look_at(c)
	await process_frame
	var strip: Image = null
	for ti in times.size():
		tf.clear_all()
		for i in set_l.size():
			var mk := set_l[i].split(":")
			var at := Vector3((i % cols) * CELL, 0, (i / cols) * CELL)
			var dir := Vector2(0, 1)
			var r := 2.6
			if mk[1] == "line":
				at.z -= 2.8
				r = 5.8
			elif mk[1] == "cone":
				at.z -= 1.6
				r = 3.8
			if mk.size() > 2:
				r = float(mk[2])
			tf.show_area(i, at, dir, mk[1], r, 1.5 if mk[1] == "ring" else 0.0, 130.0, 1.6, 1.0, float(opt["linger"]), mk[0])
		var steps := int(round(float(times[ti]) * 60.0))
		for k in steps:
			RenderingServer.render_loop_enabled = k >= steps - 2
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if strip == null:
			strip = Image.create(img.get_width(), img.get_height() * times.size(), false, img.get_format())
		strip.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, img.get_height() * ti))
	strip.save_jpg(str(opt["out"]), 0.92)
	quit()
