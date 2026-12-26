extends SceneTree
## 사람들이 살아가는 모습 찍기: 켜진 게임에서 한 자리에 서서 둘레 사람을 이어 찍거나(--at), 빈 무대에서 길동무 걸음을 찍는다(--walk).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 \
##     -s res://tests/life_film.gd -- --out=/tmp/life --at=144,-8 --secs=12 [--near=0.6]
##     … -- --out=/tmp/walk --walk                 여섯 사람이 멈춤 → 걷기 → 뛰기 → 멈춤(길동무와 같은 셈)
##     … --cue="2:go:142,-4;6:hit:140,-2;9:foe:147,-6"  그 초에 주인공이 거기를 눌러 걷거나(go), 그쪽으로 무기를 휘두르거나(hit), 적이 나타나 쫓는다(foe). clear = 적이 사라짐
## 장마다 000.jpg(--at은 초당 15장, --walk는 30장). 이어 붙이기: ffmpeg -framerate 30 -i /tmp/life/%03d.jpg out.mp4

const WHO := [["npc_coat_m", "gran"], ["npc_m4", "holen"], ["npc_coat_f", "yura"], ["npc_m2", "pale"], ["npc_f", "gatekeeper"], ["npc_elder", "old"]]
const PLAN := [[0.0, 0.0], [1.0, 1.7], [4.0, 3.0], [6.5, 4.6], [9.0, 6.4], [11.5, 1.7], [13.0, 0.0], [14.5, 0.0]]   ## [초, m/s] 규칙이 길동무에게 주는 속도

var _out := "/tmp/life"
var _at := Vector2.INF
var _secs := 10.0
var _near := 0.6
var _gfx := 0       ## --gfx=2 그래픽 상(가장자리 다듬기 켬). --rendering-method forward_plus와 함께 켜면 윈도우판과 같은 그림(한 장에 몇 초)
var _walk := false
var _map := ""
var _tale := false    ## --tale 프롤로그를 처음부터: 주인공이 갈 곳을 눌러 걷고 길동무가 따른다(--from= 이 초부터 찍음)
var _bright := false   ## --bright 몸짓이 보이게 밝힌다(게임 밝기가 아님)
var _cues: Array = []   ## --cue= [[초, 할 일, 자리]]
var _foes: Array[Enemy] = []
var _from := 0.0   ## --from= --to= 이 사이만 찍는다(초, --walk)
var _to := 99.0
var _look := Vector2.INF   ## --look=x,y 화면 가운데를 이 자리에(주인공이 찍을 사람을 가리지 않게 비켜 세울 때)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--out": _out = v
			"--gfx": _gfx = int(v)
			"--at": _at = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			"--secs": _secs = float(v)
			"--map": _map = v
			"--tale": _tale = true
			"--bright": _bright = true
			"--near": _near = float(v)
			"--look": _look = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			"--from": _from = float(v)
			"--to": _to = float(v)
			"--walk": _walk = true
			"--cue":
				for c in v.split(";"):
					var q := c.split(":")
					var xy := q[2].split(",") if q.size() > 2 else PackedStringArray(["0", "0"])
					_cues.append([float(q[0]), q[1], Vector2(float(xy[0]), float(xy[1]))])
	DirAccess.make_dir_recursive_absolute(_out)
	(_stage if _walk else _game).call_deferred()


func _shot(k: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join("%03d.jpg" % k), 0.88)


func _game() -> void:
	var main := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	main.set("auto_graphics", false)
	main.set("skip_warm", true)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	var world: World = main.get("world")
	var view: WorldView = main.get("view")
	view.graphics.level = _gfx   # 저장하지 않음
	view.apply_graphics()
	world.spawn_enabled = false
	world.enemies.clear()
	view.call("_clear_enemy_views")
	var cmd := PlayerCmd.new()
	(main.get("router") as InputRouter).override_cmd = cmd
	var g := Growth.new(world.data.balance["growth"], world.data.class_id)
	g.set_open_all(false)   # 저절로 나가는 기술(도는 칼)이 사람을 가리지 않게
	world.player.set_growth(g)
	if _tale:
		Prologue.begin(world)
	if _map != "":
		world.load_map(_map)
	var rig: CameraRig = main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	(main.get("hud") as CanvasLayer).visible = false
	if _at != Vector2.INF:
		world.player.place(_at)
	if _bright:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 20, 0)
		sun.light_energy = 1.3
		root.add_child(sun)
	RenderingServer.render_loop_enabled = false   # 두 장에 한 장만 그린다(소프트웨어 그리기는 한 장에 1초 넘게 걸린다)
	for i in 150:
		await process_frame
	if _look != Vector2.INF:
		var cam := rig.camera.duplicate() as Camera3D
		root.add_child(cam)
		var mid := Vector3(_look.x, 0.9, _look.y)
		cam.look_at_from_position(mid + (rig.get("_offset") as Vector3), mid, Vector3.UP)
		cam.make_current()
		for i in 60:
			await process_frame
	var k := 0
	for i in int((_secs + _from) * 30.0):
		if _tale:
			world.enemies.clear()
			world.player.hp = world.player.hp_max
			cmd.move_pressed = i % 30 == 15 and i % 270 > 40 and i % 270 < 190   # 사람처럼 앞쪽을 1초에 한 번 딸깍, 5초 가다 4초쯤 선다
			if cmd.move_pressed:
				cmd.cursor = world.player.pos + (world.tale.target_pos() - world.player.pos).normalized() * 8.0
		_cue(world, cmd, i)
		await process_frame
		if i % 2 == 0 and i >= int(_from * 30.0):
			RenderingServer.force_draw(false, 2.0 / 30.0)   # 시간도 두 장만큼 흐르게(없으면 불·물이 멈춰 찍힌다)
			root.get_texture().get_image().save_jpg(_out.path_join("%03d.jpg" % k), 0.88)
			k += 1
	quit()


func _cue(world: World, cmd: PlayerCmd, i: int) -> void:
	if _cues.is_empty():
		return
	world.player.hp = world.player.hp_max
	cmd.move_pressed = false
	cmd.attack_pressed = false
	cmd.attack_held = false
	for c: Array in _cues:
		var t := float(i) / 30.0 - float(c[0])
		match str(c[1]):
			"go":
				if absf(t) < 0.02:
					cmd.move_pressed = true
					cmd.cursor = c[2]
			"hit":
				if t >= 0.0 and t < 1.6:
					cmd.cursor = c[2]
					cmd.attack_pressed = absf(t) < 0.02
					cmd.attack_held = true
			"foe":
				if absf(t) < 0.02:
					_foes.append(world.add_enemy("husk", c[2]))
			"clear":
				if absf(t) < 0.02:
					world.enemies.clear()
					_foes.clear()
	for e in _foes:
		if e.state == Enemy.State.IDLE:
			e.wake()


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.21, 0.23)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.65, 0.72)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -40, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	root.add_child(sun)
	for i in 90:   # 1m 칸 바닥(발이 미끄러지는지 보인다)
		var tile := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.98, 9.0)
		tile.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.39, 0.37) if i % 2 == 0 else Color(0.33, 0.32, 0.31)
		tile.material_override = mat
		tile.position = Vector3(float(i) - 8.0, 0, 0)
		root.add_child(tile)
	var crew := CrewView.new()
	root.add_child(crew)
	var men: Array[Dictionary] = []
	for i in WHO.size():
		var cm := MapView.dress({"body": WHO[i][0], "at": [0.0, 0.0], "face": 0.0}, crew)
		men.append(_man(cm, WHO[i][1]))
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	var x := 0.0
	var v := 0.0
	for k in int(PLAN[-1][0] * 30.0):
		for q: Array in PLAN:
			if k / 30.0 >= float(q[0]):
				v = float(q[1])
		x += v / 30.0
		for i in men.size():
			crew._pose(men[i], {"pos": Vector2(x - float(i % 3) * 1.5, (float(i) - 2.5) * 1.15), "face": 0.0, "act": "follow", "speed": v}, 1.0 / 30.0)
		cam.position = Vector3(x - 1.5, 5.2, 11.5)
		cam.look_at(Vector3(x - 1.5, 0.75, 0))
		if k / 30.0 < _from:
			await process_frame
			continue
		if k / 30.0 > _to:
			break
		await _shot(k)
	quit()


func _man(cm: CharacterModel, who: String) -> Dictionary:
	var way: Array = CrewView.WAY.get(who, ["old", 0, "l_wait_old"])
	return {"cm": cm, "act": "", "v": 0.0, "kind": way[0], "pick": way[1], "stand": way[2]}
