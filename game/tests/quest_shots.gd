extends SceneTree
## 퀘스트 표시·말풍선·할 일·빛길·지도 찍기(g1.3.275). 1막 첫 이야기를 차례로 지나가며 찍는다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     --rendering-driver vulkan -s res://tests/quest_shots.gd -- --out=/tmp/quest [--only=start,meet]

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/quest"
var _only: PackedStringArray = []
var _main: Node
var w: World
var view: WorldView
var hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


## 규칙만 빨리 돌리고(그리지 않음) 소식은 화면에 그대로 넘긴다 — 소프트웨어 그리기에서도 몇 분 안에 끝나게.
func _wait(sec: float) -> void:
	var cmd := PlayerCmd.new()
	for i in int(sec / w.dt):
		w.step(cmd)
		if i % 4 == 0:
			_give()
	_give()
	view.map_view.call("_tick_walks", view.player_view.position, sec)


func _give() -> void:
	var evs := w.events.drain()
	view.on_events(evs)
	hud.on_events(evs)


func _settle() -> void:
	for i in 3:
		await process_frame
	(_main.get("rig") as CameraRig).follow(view.focus_point(), 5.0)
	hud.speech.tick(1.0)
	hud.call("_dodge_marks", 1.0)


func _shot(name: String) -> void:
	if not _only.is_empty() and not name.get_slice("_", 1) in _only:
		return
	await _settle()
	RenderingServer.render_loop_enabled = true   # 기다리는 동안은 그리지 않는다(소프트웨어 그리기가 느림)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false
	print(Time.get_ticks_msec() / 1000, "초 캡처 ", name, " 할 일=", w.quests.todo(), " 장면=", w.quests.scene)


func _put(at: Vector2, face := Vector2.INF) -> void:
	w.player.place(w.nav.nearest_walkable(at, 5.0))
	if face != Vector2.INF:
		w.player.face_to(face)


func _until(ok: Callable) -> void:
	for i in 400:
		if bool(ok.call()):
			break
		await _wait(0.5)


func _line(id: String, n: int) -> void:
	await _until(func() -> bool: return w.quests.scene == id and w.quests.line_i >= n)
	await _wait(0.4)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	w = _main.get("world")
	view = _main.get("view")
	hud = _main.get("hud")
	w.spawn_enabled = false
	w.enemies.clear()
	view.call("_clear_enemy_views")
	(_main.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var q := w.quests
	RenderingServer.render_loop_enabled = false
	q.set("_map_id", w.map.id)
	q.set("_map_t", -30.0)   # 첫 말을 미뤄 느낌표를 먼저 찍는다
	_put(q.spot("sera") + Vector2(3.6, 2.6), q.spot("sera"))
	await _settle()
	await _shot("01_new")
	q.set("_map_t", 2.0)
	await _line("m01_start", 0)
	await _shot("02_talk")
	await _until(func() -> bool: return q.scene == "")
	await _wait(1.6)
	await _shot("03_trail")
	_put(q.spot("lamp_post") + Vector2(-3.4, 0.6), q.spot("lamp_post"))
	await _line("m01_meet", 0)
	await _shot("04_meet")
	_put(q.spot("lamp_post") + Vector2(-0.6, 1.0), q.spot("lamp_post"))
	await _until(func() -> bool: return w.flags.has("q_m01.1"))
	await _line("m01_lit", 0)
	await _shot("05_lit")
	await _line("m01_lit", 3)
	await _shot("06_kinan")
	await _until(func() -> bool: return w.flags.has("m01_go"))
	await _wait(1.8)
	await _shot("07_walk")
	await _wait(20.0)
	q.set("_map_t", -60.0)
	_put(q.spot("sera") + Vector2(3.6, 2.6), q.spot("sera"))
	await _settle()
	await _shot("08_ready")
	q.set("_map_t", 2.0)
	_put(q.spot("gatekeeper") + Vector2(1.5, 2.6), q.spot("gatekeeper"))
	await _line("m01_gate", 0)
	await _shot("09_gate")
	await _until(func() -> bool: return q.scene == "")
	_put(q.spot("sera") + Vector2(2.4, 1.4), q.spot("sera"))
	await _line("m01_fire", 5)
	await _shot("10_fire")
	await _until(func() -> bool: return w.flags.has("q_m01"))
	q.set("_map_t", -30.0)
	_put(q.spot("gatekeeper") + Vector2(-0.6, 3.6), q.spot("gatekeeper"))
	await _settle()
	await _shot("11_next")
	_put(q.spot("arin") + Vector2(2.6, 1.6), q.spot("arin"))
	await _wait(0.3)
	await _shot("12_favor")
	_put(Vector2(-6.0, -13.0))
	await _settle()
	hud.world_map.toggle()
	await _shot("13_map")
	quit(0)
