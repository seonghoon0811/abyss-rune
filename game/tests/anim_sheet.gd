extends SceneTree
## 동작 낱장 모음: 주인공(또는 감염자)에게 동작을 여러 시점에서 멈춰 세우고 쿼터뷰 각도로 찍어 한 장에 모은다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/anim_sheet.gd -- --out=/tmp/sheet --anims=heavy_a,heavy_b --body=hero --frames=6
## 공격 동작을 고르고 타격 순간(검 끝 속도 최고)이 화면에서 어떻게 보이는지 확인하는 용도.

var _out := "/tmp/sheet"
var _anims := PackedStringArray(["heavy_a", "heavy_b", "heavy_c"])
var _body := "hero"
var _crystals := false   ## --crystals: 룬 박힌 거구의 등 결정(g1.3.7)을 붙여 찍는다
var _frames := 6


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--anims="):
			_anims = arg.substr(8).split(",")
		elif arg.begins_with("--body="):
			_body = arg.substr(7)
		elif arg == "--crystals":
			_crystals = true
		elif arg.begins_with("--frames="):
			_frames = arg.substr(9).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22, 0.22, 0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	stage.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_mi.material_override = fm
	stage.add_child(floor_mi)
	var holder := Node3D.new()
	stage.add_child(holder)
	var m := CharacterModel.new()
	holder.add_child(m)
	m.setup(_body == "hero", _body)
	if _crystals:
		m.add_rune_crystals()
	holder.rotation.y = -deg_to_rad(-45.0 + 90.0)   # 카메라 쪽 오른편을 향해(정면 +X)
	var cam := Camera3D.new()
	cam.fov = 34
	stage.add_child(cam)
	var yaw := deg_to_rad(45.0)
	var pitch := deg_to_rad(52.0)
	cam.position = Vector3(0.0, sin(pitch) * 4.0, cos(pitch) * 4.0).rotated(Vector3.UP, yaw) + Vector3(0, 0.9, 0)
	cam.look_at(Vector3(0, 0.9, 0))
	cam.current = true
	var tiles: Array[Image] = []
	for a in _anims:
		if not m.anim.has_animation(a):
			print("없는 동작: ", a)
			continue
		var length := m.anim.get_animation(a).length
		for f in _frames:
			var t := length * float(f) / float(_frames - 1)
			m.play(a, 0.0)
			m.anim.seek(t, true)
			m.anim.pause()
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_viewport().get_texture().get_image()
			img.resize(320, 240)
			tiles.append(img)
		print("%s 길이 %.2f" % [a, length])
	var cols := _frames
	var rows := ceili(float(tiles.size()) / cols)
	var sheet := Image.create(320 * cols, 240 * rows, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		tiles[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tiles[i], Rect2i(0, 0, 320, 240), Vector2i((i % cols) * 320, (i / cols) * 240))
	sheet.save_jpg(_out + "/sheet_%s.jpg" % _body, 0.85)
	print("저장 ", _out)
	quit()
