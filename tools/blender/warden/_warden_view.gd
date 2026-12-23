extends SceneTree
## 파수꾼 한 벌 glb를 게임 엔진 안에서 보기(커밋 안 함). 실행 중 glb를 읽어(가져오기 없이) 'stand' 자세로 찍음.
## xvfb-run -a -s "-screen 0 1600x1200x24" godot --path game --resolution 900x1200 -s res://tests/_warden_view.gd -- --glb=/tmp/x.glb --out=/tmp/wv [--hero=1]
var _out := "/tmp/wv"
var _glb := ""
var _hero := false
var _light := "concept"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): _out = arg.substr(6)
		elif arg.begins_with("--glb="): _glb = arg.substr(6)
		elif arg.begins_with("--hero="): _hero = arg.substr(7) == "1"
		elif arg.begins_with("--light="): _light = arg.substr(8)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_stage(world)
	if _hero:
		var h := CharacterModel.new()
		world.add_child(h)
		h.setup(true)
		h.play("idle", 0.0)
	else:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_file(_glb, st)
		if err != OK:
			push_error("glb 못 읽음 %s" % err); quit(); return
		var scn := doc.generate_scene(st)
		world.add_child(scn)
		var ap := scn.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap:
			print("동작 ", ap.get_animation_list())
			ap.play(ap.get_animation_list()[0]); ap.seek(0.0, true); ap.pause()
		var tris := 0
		for mi in scn.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				var idx: Variant = a[Mesh.ARRAY_INDEX]
				tris += (int((idx as PackedInt32Array).size()) / 3) if idx != null else (int((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3)
			print("그물 ", mi.name, " 면 누계 ", tris, " 재질칸 ", m.get_surface_count())
			for s2 in m.get_surface_count():
				var mat := m.surface_get_material(s2) as BaseMaterial3D
				if mat: print("  ", mat.resource_name, " cull ", mat.cull_mode)
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	cam.make_current()
	var specs := [["full_front", 4.2, 5.0, 0.95, 0.0], ["full_34", 4.2, 8.0, 0.95, 35.0], ["full_back", 4.2, 8.0, 0.95, 200.0],
		["torso", 1.7, 8.0, 1.3, 25.0], ["face", 0.9, 4.0, 1.68, 15.0], ["game", 14.0, 55.0, 0.9, 45.0]]
	for s: Array in specs:
		cam.global_transform = _orbit(s[1], s[2], s[3], s[4])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("%s.png" % s[0]))
	print("저장 ", _out)
	quit()

func _stage(world: Node3D) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.03, 0.035)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.09, 0.085, 0.08); floor.material_override = fm
	world.add_child(floor)
	if _light == "concept":
		e.ambient_light_color = Color(0.55, 0.57, 0.62); e.ambient_light_energy = 0.35
		var key := DirectionalLight3D.new(); key.rotation_degrees = Vector3(-35, 40, 0)
		key.light_color = Color(0.92, 0.9, 0.88); key.light_energy = 1.4; key.shadow_enabled = true; world.add_child(key)
		var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, 200, 0)
		rim.light_color = Color(0.75, 0.8, 0.95); rim.light_energy = 0.8; world.add_child(rim)
	else:
		e.ambient_light_color = Color(0.4, 0.42, 0.5); e.ambient_light_energy = 0.12
		var moon := DirectionalLight3D.new(); moon.rotation_degrees = Vector3(-35, 315, 0)
		moon.light_color = Color(0.8, 0.84, 0.95); moon.light_energy = 0.35; moon.shadow_enabled = true; world.add_child(moon)
		var fire := OmniLight3D.new(); fire.position = Vector3(1.8, 0.8, 1.6)
		fire.light_color = Color(1.0, 0.62, 0.3); fire.light_energy = 3.0; fire.omni_range = 8.0; fire.shadow_enabled = true
		world.add_child(fire)

func _orbit(dist: float, elev_deg: float, height: float, yaw_deg: float) -> Transform3D:
	var el := deg_to_rad(elev_deg)
	var y := deg_to_rad(yaw_deg)
	var target := Vector3(0, height, 0)
	var off := Vector3(sin(y) * cos(el), sin(el), cos(y) * cos(el)) * dist
	return Transform3D(Basis(), target + off).looking_at(target, Vector3.UP)
