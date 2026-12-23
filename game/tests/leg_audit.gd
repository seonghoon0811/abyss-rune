extends SceneTree
## 걸으며 쏘기 다리 재기(g1.3.403, LegLayer): 주인공 몸에 기술 동작을 틀어 둔 채 몸을 여러 쪽(앞·옆·뒤)으로 옮기며, 뼈 보정까지 끝난
## 자세(화면에 그려지는 자세)에서 땅에 닿은 발이 땅 위로 얼마나 미끄러지는지·땅을 뚫는지·가슴이 겨눈 쪽을 그대로 보는지 잰다.
##   godot --headless --path game -s res://tests/leg_audit.gd -- [--kind=bow] [--clip=h_rapid] [--speed=4.5] [--base=1]
## 눈으로 보기(스스로 확인용): xvfb-run -a godot --path game --rendering-driver opengl3 --fixed-fps 60 --resolution 640x640 \
##   -s res://tests/leg_audit.gd -- --shots=/tmp/legs [--cam=side|game] — 쪽마다 0.5~2.5초를 3칸마다 찍음(땅 격자·빛 포함)
## 줄마다: 가는 쪽(몸 기준°, +왼쪽) · 디딘 발 미끄러짐 중앙값(m/s) · 발 가장 낮음(m) · 가슴 돌아감(°) · 뒷걸음 몫

var _kind := "bow"
var _clip := "h_rapid"
var _speed := 4.5
var _rows: Array = []
var _n := 0
var _shots := ""
var _cam: Camera3D


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_kind = _arg("kind", _kind)
	_clip = _arg("clip", _clip)
	_speed = float(_arg("speed", str(_speed)))
	_shots = _arg("shots", "")
	_run.call_deferred()


func _run() -> void:
	var body := Node3D.new()
	root.add_child(body)
	var m := CharacterModel.new()
	body.add_child(m)
	m.setup(true, "hero", _kind)
	var sk := m.skeleton
	sk.skeleton_updated.connect(_sample.bind(m, body))
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, 30, 0)
		root.add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.32, 0.34, 0.38)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
		root.add_child(env)
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(400, 400)
		pm.subdivide_width = 200
		pm.subdivide_depth = 200
		ground.mesh = pm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.45, 0.43, 0.4)
		gm.uv1_scale = Vector3(200, 200, 1)
		gm.albedo_texture = _checker()
		ground.material_override = gm
		root.add_child(ground)
		_cam = Camera3D.new()
		_cam.fov = 35.0
		root.add_child(_cam)
	var dt := 1.0 / 60.0
	print("동작 %s · 무기 %s · 초속 %.1fm" % [_clip, _kind, _speed])
	print(" 쪽(°)  미끄러짐 m/s  발 최저 m  가슴 돌아감°  뒷걸음")
	for deg: float in [0.0, 45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		_rows.clear()
		var a := deg_to_rad(deg)
		var base := _arg("base", "") != ""   # 견줌: 다리 층 없이 보통 달리기(그 무기 달리기를 속도에 맞춰)
		if base and deg != 0.0:
			continue
		m.play(m._leg_cycle() if base else _clip, 0.0, _speed / float(CharacterModel.STRIDE[m._leg_cycle()]) if base else 1.0)
		m.legs.weight = 0.0
		m.legs.back_k = 0.0
		for i in 150:
			_n = i
			if not base and (not m.anim.is_playing() or m.anim.current_animation_position > m.anim.current_animation_length - 0.3):
				m.anim.seek(0.4, true)   # 기술 동작 가운데를 되풀이(겨눈 윗몸)
			var dir_skel := Vector3(sin(a), 0.0, cos(a))
			var v := (sk.global_transform.basis * dir_skel).normalized() * _speed
			v.y = 0.0
			v = v.normalized() * _speed
			body.position += v * dt
			m.walk_legs(v, not base, dt)
			if _cam != null:
				var side := _arg("cam", "side") == "side"
				var off := Vector3(0.0, 1.6, 4.2) if side else Vector3(0.0, 5.5, 4.0)
				var aim := body.position + Vector3(0.0, 0.85, 0.0)
				var fwd := (sk.global_transform.basis * Vector3(0, 0, 1)).normalized()
				var left := (sk.global_transform.basis * Vector3(1, 0, 0)).normalized()
				_cam.global_position = aim + (left * off.z + Vector3.UP * off.y + fwd * 1.2 if side else fwd * -off.z * 0.5 + left * off.z * 0.6 + Vector3.UP * off.y)
				_cam.look_at(aim)
			await process_frame
			if _cam != null and i >= 30 and i % 3 == 0:
				root.get_viewport().get_texture().get_image().save_jpg("%s/%+04d_%03d.jpg" % [_shots, int(deg), i], 0.85)
		_report(deg, m)
	quit(0)


func _sample(m: CharacterModel, body: Node3D) -> void:
	var sk := m.skeleton
	var g := sk.global_transform
	var row := {"n": _n, "w": m.legs.weight, "back": m.legs.back_k}
	for b: String in ["ball_l", "ball_r"]:
		row[b] = g * sk.get_bone_global_pose(sk.find_bone(b)).origin
	var ch := sk.get_bone_global_pose(sk.find_bone("spine_03")).basis
	var f := ch * Vector3(0, 0, 1)
	row["chest"] = rad_to_deg(atan2(f.x, f.z))
	if not _rows.is_empty() and int(_rows[-1]["n"]) == _n:
		_rows.pop_back()
	_rows.append(row)


func _report(deg: float, m: CharacterModel) -> void:
	var slides: Array[float] = []
	var low := INF
	var chest: Array[float] = []
	var backs := 0.0
	var cnt := 0
	var floor_y := INF
	for i in range(30, _rows.size()):
		for b: String in ["ball_l", "ball_r"]:
			floor_y = minf(floor_y, (_rows[i][b] as Vector3).y)
	for i in range(30, _rows.size()):   # 켜지고 0.5초 뒤부터
		var r0: Dictionary = _rows[i - 1]
		var r1: Dictionary = _rows[i]
		if float(r1["w"]) < 0.99 and _arg("base", "") == "":
			continue
		cnt += 1
		backs += float(r1["back"])
		chest.append(absf(float(r1["chest"])))
		for b: String in ["ball_l", "ball_r"]:
			var p0: Vector3 = r0[b]
			var p1: Vector3 = r1[b]
			low = minf(low, p1.y)
			if p0.y < floor_y + 0.015 and p1.y < floor_y + 0.015:
				slides.append(Vector2(p1.x - p0.x, p1.z - p0.z).length() * 60.0)
	slides.sort()
	chest.sort()
	var med := slides[slides.size() / 2] if not slides.is_empty() else -1.0
	var ch := chest[chest.size() / 2] if not chest.is_empty() else -1.0
	print(" %+5.0f   %6.2f        %+.3f      %5.1f        %.2f   (디딘 칸 %d, 잰 칸 %d)" % [deg, med, low, ch, backs / maxf(cnt, 1), slides.size(), cnt])


func _checker() -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, Color(0.5, 0.48, 0.44) if (x < 4) == (y < 4) else Color(0.38, 0.36, 0.33))
	return ImageTexture.create_from_image(img)
