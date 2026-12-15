extends SceneTree
## 자료 확인 화면: 사람 모델·대검 쥔 모양·동작·바닥 질감·바위·나무를 한 장면에 놓고 여러 각도로 찍어
## 한 장(3x3 칸)으로 모은다. 화면이 필요하다:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/lookdev.gd -- --out=/tmp/lookdev
## 발 미끄러짐 확인용으로 걷기·뛰기 동작의 실제 보폭 속도(m/s)도 출력한다.

var _out := "/tmp/lookdev"
var _cam: Camera3D
var _hero: CharacterModel
var _kit := EnvKit.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_build_stage(world)
	_hero = CharacterModel.new()
	world.add_child(_hero)
	_hero.setup(true)
	_cam = Camera3D.new()
	_cam.fov = 38
	world.add_child(_cam)
	_cam.make_current()
	for n: String in ["walk", "jog", "gs_run", "sprint", "z_walk", "z_run"]:
		print("보폭 %s %.2f m/s" % [n, _stride_speed(n)])

	var shots: Array[Image] = []
	# 1) 게임 시점(55° 내려다봄, 24m)
	shots.append(await _shot("gs_idle", 0.5, _game_view(Vector3.ZERO)))
	# 2~3) 대검 쥔 모양 가까이(옆·앞)
	shots.append(await _shot("gs_idle", 0.5, _orbit(3.2, 15.0, 1.1, 90.0)))
	shots.append(await _shot("gs_idle", 0.5, _orbit(3.2, 15.0, 1.1, 0.0)))
	# 4~7) 3타 베기 장면
	shots.append(await _shot("heavy_a", 0.42, _orbit(4.5, 25.0, 1.0, 40.0)))
	shots.append(await _shot("heavy_b", 0.3, _orbit(4.5, 25.0, 1.0, 40.0)))
	shots.append(await _shot("heavy_c", 0.4, _orbit(4.5, 25.0, 1.0, 40.0)))
	shots.append(await _shot("ground_pound", 0.6, _orbit(4.5, 25.0, 1.0, 40.0)))
	# 8) 대검 들고 뛰기, 9) 등(망토·방패)
	shots.append(await _shot("gs_run", 0.3, _orbit(4.5, 20.0, 1.0, 60.0)))
	shots.append(await _shot("gs_idle", 0.5, _orbit(3.6, 18.0, 1.1, 215.0)))
	_save_sheet(shots, _out.path_join("lookdev.png"))
	shots.clear()
	# 두 손 쥐기 확인(아트 규칙 8-3: 두 손이 같은 손잡이를 쥠): 손 높이에서 가까이
	for spec: Array in [["gs_idle", 0.5, 0.0], ["gs_idle", 0.5, 40.0], ["gs_run", 0.15, 90.0], ["gs_run", 0.45, 60.0],
			["walk", 0.3, 50.0], ["heavy_a", 0.2, 40.0], ["heavy_b", 0.25, 40.0], ["gs_swing", 0.3, 40.0],
			["ground_pound", 0.3, 40.0]]:
		shots.append(await _shot(spec[0], spec[1], _orbit(2.2, 10.0, 1.0, spec[2])))
	_save_sheet(shots, _out.path_join("grip.png"))
	shots.clear()
	shots.append(await _shot("gs_idle", 0.5, _game_view(Vector3.ZERO)))
	shots[0].save_png(_out.path_join("game_view.png"))
	print("저장 ", _out)
	quit()


func _build_stage(world: Node3D) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.025)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.52, 0.6)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.05, 0.06)
	e.fog_density = 0.012
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_color = Color(0.62, 0.66, 0.8)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	world.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.5, 2.6, 1.5)
	lamp.light_color = Color(1.0, 0.72, 0.45)
	lamp.light_energy = 2.2
	lamp.omni_range = 11.0
	world.add_child(lamp)
	var looks := ["grass", "road", "stone", "farm", "trail", "crypt"]
	for i in looks.size():
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(12, 12)
		plane.mesh = pm
		plane.material_override = _kit.ground(looks[i])
		plane.position = Vector3((i % 3 - 1) * 12.0, 0.0, (i / 3) * 12.0 - 6.0)
		world.add_child(plane)
	var props := [["rock_dark_a", Vector3(-4, 0, -3)], ["rock_moss_set", Vector3(5, 0, -4)], ["dead_tree_a", Vector3(-6, 0, 4)],
		["dead_tree_c", Vector3(7, 0, 5)], ["stump", Vector3(3, 0, 4)], ["fallen_log", Vector3(-3, 0, 7)],
		["barrel", Vector3(2.5, 0, -2)], ["crate", Vector3(3.5, 0, -1.2)], ["chest", Vector3(-2.5, 0, 1.5)],
		["lantern", Vector3(1.6, 0, 1.6)], ["fire_pit", Vector3(-8, 0, -1)], ["boulder_big", Vector3(10, 0, -2)],
		["rock_grey", Vector3(-10, 0, 2)], ["dead_tree_b", Vector3(12, 0, 8)]]
	for p: Array in props:
		var n := _kit.instance(p[0])
		n.position = p[1]
		world.add_child(n)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8, 3, 1.2)
	wall.mesh = bm
	wall.material_override = _kit.wall()
	wall.position = Vector3(0, 1.5, -9)
	world.add_child(wall)


func _game_view(target: Vector3, dist := 24.0) -> Transform3D:
	var pitch := deg_to_rad(55.0)
	var offset := Vector3(0, sin(pitch), cos(pitch)) * dist
	return Transform3D(Basis(), target + offset).looking_at(target, Vector3.UP)


func _orbit(dist: float, elev_deg: float, height: float, yaw_deg: float) -> Transform3D:
	var e := deg_to_rad(elev_deg)
	var y := deg_to_rad(yaw_deg)
	var target := Vector3(0, height, 0)
	var off := Vector3(sin(y) * cos(e), sin(e), cos(y) * cos(e)) * dist
	return Transform3D(Basis(), target + off).looking_at(target, Vector3.UP)


func _shot(anim_name: String, t: float, cam: Transform3D) -> Image:
	_hero.play(anim_name, 0.0)
	_hero.anim.seek(t, true)
	_hero.anim.pause()
	_cam.global_transform = cam
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _save_sheet(imgs: Array[Image], path: String) -> void:
	var w := 640
	var h := 360
	var sheet := Image.create(w * 3, h * 3, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im := imgs[i]
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % 3) * w, (i / 3) * h))
	sheet.save_png(path)


## 걷기 동작에서 땅에 닿은 발(가장 낮은 높이 근처)이 몸에 대해 뒤로 가는 속도 = 그 동작이 맞는 이동 속도.
func _stride_speed(anim_name: String) -> float:
	var a := _hero.anim.get_animation(anim_name)
	_hero.play(anim_name, 0.0)
	var sk := _hero.skeleton
	var dt := 1.0 / 60.0
	var speeds: Array[float] = []
	for bone: String in ["ball_l", "ball_r"]:
		var b := sk.find_bone(bone)
		var pos: Array[Vector3] = []
		var t := 0.0
		while t < a.length:
			_hero.anim.seek(t, true)
			pos.append(sk.get_bone_global_pose(b).origin)
			t += dt
		var min_y := INF
		for q in pos:
			min_y = minf(min_y, q.y)
		for i in range(1, pos.size()):
			if pos[i].y < min_y + 0.01 and pos[i - 1].y < min_y + 0.01:
				speeds.append(-(pos[i].z - pos[i - 1].z) / dt)
	if speeds.is_empty():
		return 0.0
	speeds.sort()
	return speeds[speeds.size() / 2]
