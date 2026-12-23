extends SceneTree
## 동작 이어 찍기: 주인공(대검)에게 가져온 동작(AnimationPlayer 클립)을 차례로 틀고 프레임마다 찍는다 — 평타 동작 고르기용.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tests/clip_film.gd -- --out=/tmp/cf --seq=heavy_a@1.0,gs_slam@1.2@0.3 --cam=game|side --size=480
## seq 한 칸 = 이름@재생 속도@시작 초(@끝 초)(@1h = 왼손 놓기). 다음 칸은 앞 칸이 끝 초에 닿으면 0.08초 섞어 넘어간다.
## 판(땅)·빛·카메라만 있는 빈 장면이라 지도 없이 빨리 뜬다. cam=game은 게임 카메라(내려다봄 55°, 확대 0.72),
## side는 옆에서(몸 동작·칼 궤적을 보기 쉬움). back은 게임 카메라 높이로 몸 뒤 조금 왼쪽에서(달리는 뒷모습).

var _out := "/tmp/clip_film"
var _seq: Array = []
var _cam := "game"
var _moves := {}
var _size := 480
var _tail := 0.4
var _zoom := 0.72
var _show_ang := 62.0   ## --ang= show 카메라 각(몸 앞에서 오른쪽으로 잰 각 = 90 − ang)
var _kind := "greatsword"   ## --kind= 무기(greatsword·bow·lamp_staff, g1.3.114)   ## --zoom= 게임 카메라 거리 배율(휠 확대 최대 0.72)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--seq="):
			for item in arg.substr(6).split(","):
				var p := item.split("@")
				_seq.append({"name": p[0], "speed": float(p[1]) if p.size() > 1 else 1.0,
					"from": float(p[2]) if p.size() > 2 and p[2] != "1h" else 0.0,
					"to": float(p[3]) if p.size() > 3 and p[3] != "1h" else -1.0, "one_hand": "1h" in p})
		elif arg.begins_with("--move="):   # 이름@push@거리 | 이름@ease@거리@시작@끝 — 그 동작 동안 몸째 뒤로(게임의 떠밀림·일어나며 옮김, g1.3.394), 카메라가 따라감
			for m in arg.substr(7).split(","):
				var q := m.split("@")
				_moves[q[0]] = q
		elif arg.begins_with("--cam="):
			_cam = arg.substr(6)
		elif arg.begins_with("--ang="):
			_show_ang = float(arg.substr(6))
		elif arg.begins_with("--kind="):
			_kind = arg.substr(7)
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.substr(7))
		elif arg.begins_with("--size="):
			_size = arg.substr(7).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.16, 0.18)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.30, 0.27)
	pm.material = fm
	floor_mesh.mesh = pm
	stage.add_child(floor_mesh)
	# 1m 눈금(움직인 거리 보기)
	for i in range(-6, 7):
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.005, 12)
		line.mesh = bm
		line.position = Vector3(i, 0.003, 0)
		stage.add_child(line)
	var cm := CharacterModel.new()
	stage.add_child(cm)
	cm.setup(true, "hero", _kind)
	cm.rotation.y = deg_to_rad(45.0)   # 게임 카메라 기준 화면 오른쪽 아래를 봄(+Z가 앞)
	var cam := Camera3D.new()
	stage.add_child(cam)
	var focus := Vector3(0, 1.0, 0)
	if _cam == "profile":   # 몸 왼쪽 옆에서 정확히(앞 +X에 직각 — 활 겨눔·지팡이 쏘기 보기, g1.3.114)
		cam.fov = 30.0
		cam.position = focus + cm.global_basis.z.normalized() * -9.0 * _zoom / 0.72 + Vector3(0, 0.3, 0)
	elif _cam == "near":   # 가까운 3/4(앞 오른쪽 위 25°) — 동작 대장간(g1.3.127) 다듬기 확인용
		cam.fov = 30.0
		var dn := (-cm.global_basis.z.normalized().rotated(Vector3.UP, deg_to_rad(-40.0)) * cos(deg_to_rad(22.0)) + Vector3(0, sin(deg_to_rad(22.0)), 0)) * 6.2 * _zoom / 0.72
		cam.position = focus + dn
	elif _cam == "show":   # 창·직업 고르기처럼 눈높이 앞 3/4(몸 오른쪽 앞 28°, 가슴 높이) — 서 있는 자세 보기(g1.3.397)
		cam.fov = 24.0
		focus = Vector3(0, 0.95, 0)
		cam.position = focus + (cm.global_basis.z.normalized().rotated(Vector3.UP, deg_to_rad(_show_ang)) * 6.4 + Vector3(0, 0.25, 0)) * _zoom / 0.72
	elif _cam == "side":
		cam.fov = 30.0
		var d := Vector3(1, 0, -1).normalized() * 9.0 * _zoom / 0.72   # 몸 오른쪽 옆에서
		cam.position = focus + d + Vector3(0, 0.6, 0)
	elif _cam == "back":   # 게임 카메라 높이(55°)로 몸 뒤 35° 옆에서(game은 바로 뒤) — 달려가는 뒷모습(성훈 님 12-22 달리는 캡처와 같은 각, g1.3.217)
		cam.fov = 38.0
		var pb := deg_to_rad(55.0)
		cam.position = focus + Vector3(0.0, sin(pb) * 18.0 * _zoom, cos(pb) * 18.0 * _zoom).rotated(Vector3.UP, deg_to_rad(45.0 + 35.0))
	else:
		cam.fov = 38.0
		var pitch := deg_to_rad(55.0)
		var dist := 18.0 * _zoom
		cam.position = focus + Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist).rotated(Vector3.UP, deg_to_rad(45.0))
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	for i in 10:
		await process_frame
	var idle := str(CharacterModel.KIND_MOVES[_kind]["idle"]) if CharacterModel.KIND_MOVES.has(_kind) else "gs_idle"
	cm.play(idle, 0.0, 1.0)
	for i in 10:
		await _shot(cm, "준비")
	var n := 0
	for s: Dictionary in _seq:
		var a: Animation = cm.anim.get_animation(s["name"]) if cm.anim.has_animation(s["name"]) else null
		if str(s["name"]).begins_with("skill:"):   # 게임 안 기술 박자 그대로(ActorView 기술 표의 from·hit·warp, g1.3.398)
			await _skill_shot(cm, str(s["name"]).substr(6))
			n += 1
			continue
		if a == null and cm.rig != null and MotionLib.has(str(s["name"])):   # 열쇠 자세(MotionRig, 파수꾼 서기 guard_idle) — 2초
			cm.play_motion(str(s["name"]), 1.0, 0.0, 0.2)
			print("%s 열쇠 자세 2초" % s["name"])
			for i in 60:
				await _shot(cm, str(s["name"]))
			continue
		if a == null:
			print(s["name"], " 없음")
			continue
		var to := float(s["to"]) if float(s["to"]) > 0.0 else a.length
		cm.play(s["name"], 0.08, float(s["speed"]))
		cm.anim.seek(float(s["from"]), true)
		if bool(s["one_hand"]):
			cm.set("_grip_goal", 0.0)
		print("%s 길이 %.2f · %.2f~%.2f초 · 속도 %.2f" % [s["name"], a.length, s["from"], to, s["speed"]])
		var last := -1.0
		var p0 := cm.position
		var c0 := cam.position
		var mv: Array = _moves.get(s["name"], [])
		while cm.anim.current_animation_position < to - 0.001 and cm.anim.is_playing():
			var now := cm.anim.current_animation_position
			if now < last - 0.001:   # 고리 동작이 감겼다 = 한 바퀴 끝
				break
			last = now
			if mv.size() >= 3:
				var d := 0.0
				if mv[1] == "push":
					d = float(mv[2]) * (1.0 - exp(-6.0 * now))
				else:
					var u := clampf((now - float(mv[3])) / (float(mv[4]) - float(mv[3])), 0.0, 1.0)
					d = float(mv[2]) * u * u * (3.0 - 2.0 * u)
				cm.position = p0 - cm.global_basis.z.normalized() * d
				cam.position = c0 + (cm.position - p0)
			await _shot(cm, "%s ×%.2f" % [s["name"], s["speed"]])
			n += 1
			if n > 900:
				break
	cm.play(idle, 0.2, 1.0)
	for i in int(_tail * 30.0):
		await _shot(cm, "준비")
	print("저장 ", _out, " ", _n)
	quit()


var _n := 0


## 기술 하나를 게임처럼 재생: 기술 표에서 동작·시작·맞는 순간·재생 빠르기(warp)를 찾아 장마다 빠르기를 바꿈. 맞는 순간 앞뒤 3장은 표시.
func _skill_shot(cm: CharacterModel, id: String) -> void:
	var sc: Dictionary = {}
	if ActorView.SKILL_CLIPS.has(StringName(id)):
		sc = ActorView.SKILL_CLIPS[StringName(id)]
	for cid: String in ActorView.CLASS_CLIPS:
		var sk: Dictionary = ActorView.CLASS_CLIPS[cid].get("skills", {})
		if sk.has(StringName(id)):
			sc = sk[StringName(id)]
	if sc.is_empty() or not cm.anim.has_animation(str(sc["anim"])):
		print(id, " 기술 없음")
		return
	var an := str(sc["anim"])
	var a: Animation = cm.anim.get_animation(an)
	var until := float(sc.get("until", 0.0))
	var to := until if until > 0.0 else a.length
	if bool(sc.get("one_hand", false)):
		cm.set("_grip_goal", 0.0)
	cm.play_from(an, float(sc.get("from", 0.0)), ActorView.clip_rate(sc, float(sc.get("from", 0.0))), 0.06)
	print("%s = %s 맞음 %.2f · %.2f~%.2f" % [id, an, float(sc["hit"]), float(sc.get("from", 0.0)), to])
	var g := 0.0
	var hit_g := -1.0
	while cm.anim.current_animation_position < to - 0.001 and cm.anim.is_playing():
		var pos := cm.anim.current_animation_position
		cm.set_anim_speed(ActorView.clip_rate(sc, pos))
		if hit_g < 0.0 and pos >= float(sc["hit"]):
			hit_g = g
			print("맞음 장 %d (%s, %.2f초)" % [_n, id, g])
		var tag := "%s %.2f초" % [id, g]
		if hit_g >= 0.0 and g - hit_g < 0.1:
			tag += " ◆맞음"
		await _shot(cm, tag)
		g += 1.0 / 30.0
		if g > 4.0:
			break
	cm.play(str(CharacterModel.KIND_MOVES[_kind]["idle"]) if CharacterModel.KIND_MOVES.has(_kind) else "gs_idle", 0.2, 1.0)
	for i in 12:
		await _shot(cm, "준비")


func _shot(_cm: CharacterModel, _label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var w := mini(img.get_width(), img.get_height())
	var x := (img.get_width() - w) / 2
	img = img.get_region(Rect2i(x, 0, w, w))
	img.resize(_size, _size)
	img.save_jpg(_out.path_join("f_%04d.jpg" % _n), 0.85)
	_n += 1
