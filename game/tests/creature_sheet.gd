extends SceneTree
## 몬스터 생김새 모음(g1.3.129): 적 종류를 한 줄로 세우고 쿼터뷰(45°)와 가까운 앞모습으로 찍는다 — 몸 틀·실루엣·크기 비교용.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 \
##     -s res://tests/creature_sheet.gd -- --out=/tmp/cs --kinds=husk,hound,colossus [--rank=boss] [--anim=z_idle] [--t=0.4] [--view=iso|front|side]
## 한 줄 간격은 몸 반지름으로 정함. 사람 키 막대(1.8m)를 맨 왼쪽에 세워 크기를 잰다.

var _out := "/tmp/cs"
var _kinds := PackedStringArray(["husk"])
var _rank := ""
var _anim := ""
var _t := 0.4
var _view := "iso"
var _dist := 0.0
var _name := "sheet"
var _rot := -PI * 0.5   # 앞(모델 +X)이 화면 쪽
var _fit := false   # 키(+나는 높이)에 맞춰 카메라 거리·보는 높이를 정함 — 한 종류씩 칸에 꽉 차게 찍을 때


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--kinds="):
			_kinds = arg.substr(8).split(",")
		elif arg.begins_with("--rank="):
			_rank = arg.substr(7)
		elif arg.begins_with("--anim="):
			_anim = arg.substr(7)
		elif arg.begins_with("--t="):
			_t = arg.substr(4).to_float()
		elif arg.begins_with("--view="):
			_view = arg.substr(7)
		elif arg.begins_with("--dist="):
			_dist = arg.substr(7).to_float()
		elif arg.begins_with("--rot="):
			_rot = deg_to_rad(arg.substr(6).to_float())
		elif arg == "--fit":
			_fit = true
		elif arg.begins_with("--name="):
			_name = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var data := GameData.load_default()
	var cfg := data.section("enemies")
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.09, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_energy = 0.45
	fill.light_color = Color(0.7, 0.75, 0.9)
	stage.add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.19, 0.18)
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	var fx := CombatFx.new()
	stage.add_child(fx)
	# 사람 키 막대(1.8m)
	var pole := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 1.8, 0.08)
	pole.mesh = bm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.9, 0.85, 0.7)
	pole.material_override = pmat
	stage.add_child(pole)
	var x := 0.0
	var views: Array[EnemyView] = []
	var widths: Array[float] = []
	for kr: String in _kinds:
		var k := kr.split(":")[0]
		widths.append(maxf(float((cfg.get(k, {}) as Dictionary).get("radius", 0.5)) * float((cfg.get(k, {}) as Dictionary).get("scale", 1.0)) * 2.4, 1.2))
	var total := 0.0
	for w in widths:
		total += w + 0.6
	x = -total * 0.5
	pole.position = Vector3(x - 0.6, 0.9, 0)
	for i in _kinds.size():
		var parts := _kinds[i].split(":")
		var k: String = parts[0]
		var rank := parts[1] if parts.size() > 1 else _rank   # 종류마다 등급: gatekeeper:boss
		var c: Dictionary = cfg.get(k, {})
		var e := Enemy.new()
		e.setup(k, c, Vector2.ZERO)
		if rank != "":
			e.apply_rank(rank, data.section("spawn"), "")
		e.facing = -PI * 0.5   # 화면 쪽(+Z)을 보게
		var v := EnemyView.new()
		stage.add_child(v)
		v.setup(e, c, fx)
		x += widths[i] * 0.5 + 0.3
		v.position = Vector3(x, float(c.get("fly", 0.0)), 0)
		v.rotation.y = _rot
		x += widths[i] * 0.5 + 0.3
		var a := _anim if _anim != "" and _anim != "auto" else "z_idle"
		if _anim == "auto":
			a = v._loco[0]   # 종류마다 제 서기 동작(cfg loco — 사람 몸 sword_idle·사냥꾼 h_idle·짐승 z_idle)
		if not v.model.anim.has_animation(a):
			a = "sword_idle" if v.model.anim.has_animation("sword_idle") else v.model.anim.get_animation_list()[0]
		v.model.play(a, 0.0)
		v.model.anim.seek(_t * v.model.anim.current_animation_length, true)
		v.model.anim.pause()
		views.append(v)
	var mid := (views[0].position.x + views[-1].position.x) * 0.5
	stage.position.x = -mid   # 줄 가운데를 화면 가운데로
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30.0
	var d := _dist if _dist > 0.0 else maxf(total * 1.25, 8.0)
	var hmax := 0.0
	for kr: String in _kinds:
		var hc: Dictionary = cfg.get(kr.split(":")[0], {})
		hmax = maxf(hmax, float(hc.get("height", 1.8)) + float(hc.get("fly", 0.0)))
	if _fit and _view == "front":
		# 칸 맞춤: 숫자 키(cfg height)는 판정 키라 실제 모델(뿔·등불 장대·고리)보다 작다 → 그린 모델 크기를 잰다
		for v in views:
			if v.position.y > 0.0:
				v.position.y = 0.35   # 나는 몸은 칸에서 내려 찍는다(높이는 이름표에 적음)
		await process_frame
		for v in views:
			hmax = maxf(hmax if v.position.y == 0.0 else 0.0, _model_top(v))
		hmax = maxf(hmax, 1.8)   # 사람 키 막대까지는 늘 들어오게
		var r0 := float((cfg.get(_kinds[0].split(":")[0], {}) as Dictionary).get("radius", 0.5))
		pole.position.x = views[0].position.x - (r0 * 1.4 + 0.35)   # 막대를 몸 바로 곁에
		var vs := root.get_viewport().get_visible_rect().size
		var wmax := (views[-1].position.x - views[0].position.x) + r0 * 2.8 + 1.0
		for v in views:
			wmax = maxf(wmax, _model_span(v) + 1.6)   # 다리가 넓게 벌어진 몸(균열의 어미)
		d = _dist if _dist > 0.0 else maxf(hmax * 3.0, wmax / (0.536 * vs.x / vs.y))
		print("TOP %.2f" % hmax)
		cam.position = Vector3(0, hmax * 0.55 + d * 0.12, d)
		cam.look_at(Vector3(0, hmax * 0.5, 0))
	else:
		_place_cam(cam, d)
	for _i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	_save(cam, views)


## 모델 맨 위 높이(세운 자세 기준 메시 테두리 상자, 세상 좌표 y)
func _model_top(v: EnemyView) -> float:
	var top := 0.0
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var bb := mi.global_transform * mi.get_aabb()
		if bb.size.x > 20.0 or bb.size.z > 20.0:
			continue   # 바닥 고리(오라)처럼 넓은 판은 뺀다
		top = maxf(top, bb.end.y)
	return top


## 모델 좌우 폭(세상 x) — 바닥 고리 같은 넓은 판은 뺀다
func _model_span(v: EnemyView) -> float:
	var lo := INF
	var hi := -INF
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var bb := mi.global_transform * mi.get_aabb()
		if bb.size.x > 20.0 or bb.size.z > 20.0 or bb.size.y < 0.05:
			continue
		lo = minf(lo, bb.position.x)
		hi = maxf(hi, bb.end.x)
	return hi - lo if hi > lo else 0.0


func _place_cam(cam: Camera3D, d: float) -> void:
	match _view:
		"front":
			cam.position = Vector3(0, d * 0.22, d)
			cam.look_at(Vector3(0, 1.2, 0))
		"side":
			cam.position = Vector3(d, d * 0.2, 0.01)
			cam.look_at(Vector3(0, 1.2, 0))
		_:
			cam.position = Vector3(0, d * 0.7071, d * 0.7071)
			cam.look_at(Vector3(0, 0.8, 0))


func _save(cam: Camera3D, views: Array[EnemyView]) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s_%s.jpg" % [_out, _name, _view], 0.9)
	# 이름표 자리(발밑 화면 좌표) — 대조표를 만들 때 글자를 붙이는 데 쓴다
	for i in views.size():
		var foot := cam.unproject_position(views[i].global_position)
		print("POS %s %d %d" % [_kinds[i].split(":")[0], int(foot.x), int(foot.y)])
	print("찍음 ", _out)
	quit()
