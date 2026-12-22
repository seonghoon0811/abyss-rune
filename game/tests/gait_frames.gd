extends SceneTree
## 걸음 이어 찍기(g1.3.219): 적 하나를 바둑판 땅 위에서 정해진 상태·속도로 움직이며 몇 컷을 잇달아 찍는다 —
## 다리가 움직이는지, 디딘 발이 땅 칸에 붙어 있는지 고치기 전·후를 나란히 보려고. 카메라는 몸을 옆 위에서 따라간다.
##   xvfb-run -a -s "-screen 0 520x420x24" godot --path game --rendering-driver vulkan --resolution 520x420 --fixed-fps 60 \
##     -s res://tests/gait_frames.gd -- --out=/tmp/gf --kind=hound --state=idle --speed=1.1 [--frames=6] [--gap=0.15]
## --path(g1.3.250): 서 있다 걷고, 뛰고, 뛰면서 직각으로 꺾고, 멈추고, 제자리에서 돌아선다(5.4초). --n=3이면 같은 종류 셋이 나란히.

var _out := "/tmp/gf"
var _kind := "hound"
var _state := "idle"
var _speed := 1.0
var _frames := 6
var _gap := 0.15
var _path := false
var _n := 1


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--kind="):
			_kind = arg.substr(7)
		elif arg.begins_with("--state="):
			_state = arg.substr(8)
		elif arg.begins_with("--speed="):
			_speed = arg.substr(8).to_float()
		elif arg.begins_with("--frames="):
			_frames = arg.substr(9).to_int()
		elif arg.begins_with("--gap="):
			_gap = arg.substr(6).to_float()
		elif arg == "--path":
			_path = true
		elif arg.begins_with("--n="):
			_n = arg.substr(4).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _checker() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var a := (x / 128 + y / 128) % 2 == 0
			var c := Color(0.36, 0.34, 0.31) if a else Color(0.22, 0.21, 0.2)
			if x % 128 < 3 or y % 128 < 3:
				c = Color(0.55, 0.5, 0.42)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _run() -> void:
	var data := GameData.load_default()
	var cfg := data.section("enemies")
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.1, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.environment.ambient_light_energy = 0.8
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = _checker()
	gm.uv1_scale = Vector3(200, 200, 1)   # 칸 하나 = 1m
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	var fx := CombatFx.new()
	stage.add_child(fx)
	var c: Dictionary = cfg[_kind]
	var foes: Array[Enemy] = []
	var views: Array[EnemyView] = []
	for i in _n:
		var o := Enemy.new()
		o.setup(_kind, c, Vector2.ZERO)
		o.id = i + 1
		var ov := EnemyView.new()
		stage.add_child(ov)
		ov.setup(o, c, fx)
		foes.append(o)
		views.append(ov)
	var e := foes[0]
	var v := views[0]
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 32.0
	var h := maxf(float(c.get("height", 1.8)), 0.6)
	var d := maxf(h * 2.6 + 1.2, 3.2)
	var st := Enemy.State.CHASE if _state == "chase" else Enemy.State.IDLE
	var dir := Vector2(1, 0)
	var dt := 1.0 / 60.0
	var settle := int(0.9 / dt)
	var step := maxi(int(round(_gap / dt)), 1)
	var total := settle + step * (_frames - 1) + 1
	var shot := 0
	if _path:
		await _walk_path(foes, views, cam, d, h)
		quit()
		return
	e.teleport(Vector2.ZERO)
	for i in total:
		e.save_prev()
		e.pos += dir * _speed * dt
		e.speed_now = _speed
		e.state = st
		e.facing = 0.0
		e.prev_facing = 0.0
		EnemyView.world_time += dt
		var body := Vector3(e.pos.x, 0.0, e.pos.y)
		cam.position = body + Vector3(-d * 0.18, d * 0.5, d)
		cam.look_at(body + Vector3(0, h * 0.42, 0))
		v.render(1.0, dt, 5.0, cam.global_basis)
		await process_frame
		if i >= settle and (i - settle) % step == 0:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("%s/%s_%s_%d.png" % [_out, _kind, _state, shot])
			shot += 1
	print("FRAMES ", _kind, " ", _state, " ", shot, " anim=", v.model.current, " rate=", snappedf(v.model.anim.speed_scale, 0.01))
	quit()


## [언제까지, 빠르기(걷기·뛰기 몫), 보는 각] — 규칙의 몸처럼 빠르기는 바로 바뀌고 몸은 turn_rate로 돈다.
const PATH := [[0.5, 0.0, 0.0], [1.5, 1.0, 0.0], [2.6, 2.0, 0.0], [3.6, 2.0, PI * 0.5], [4.2, 0.0, PI * 0.5], [5.4, 0.0, -PI * 0.5]]


func _walk_path(foes: Array[Enemy], views: Array[EnemyView], cam: Camera3D, d: float, h: float) -> void:
	var dt := 1.0 / 60.0
	var lead := foes[0]
	for k in foes.size():
		foes[k].teleport(Vector2(0.0, (float(k) - float(foes.size() - 1) * 0.5) * 1.5))
	var look := Vector3.ZERO
	for i in int(5.4 / dt):
		var t := float(i) * dt
		var p: Array = PATH[0]
		for q: Array in PATH:
			p = q
			if t < float(q[0]):
				break
		var sp := 0.0 if float(p[1]) == 0.0 else lead.walk_speed if float(p[1]) == 1.0 else lead.run_speed
		for k in foes.size():
			var e := foes[k]
			e.save_prev()
			e.state = Enemy.State.CHASE
			e.facing = rotate_toward(e.facing, float(p[2]), 9.0 * dt if sp > 0.0 else 4.0 * dt)
			e.pos += Vector2.from_angle(e.facing) * sp * dt
			e.speed_now = sp
		look = look.lerp(Vector3(lead.pos.x, h * 0.42, lead.pos.y + (1.5 if _n > 1 else 0.0)), 0.12)
		var far := d * (1.25 if _n > 1 else 1.0)
		cam.position = look + Vector3(-far * 0.18, far * 0.6, far)
		cam.look_at(look)
		for v in views:
			v.render(1.0, dt, 5.0, cam.global_basis)
		await process_frame
		if i % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [_out, i / 2], 0.9)
	print("PATH ", _kind, " ", views[0].model.current)
