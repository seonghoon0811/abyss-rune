extends SceneTree
## 퀘스트 표시·말풍선·할 일·빛길·지도 찍기(g1.3.218). 1막 첫 이야기를 차례로 지나가며 찍는다.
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


func _wait(sec: float) -> void:
	var t0 := w.tick
	while float(w.tick - t0) * w.dt < sec:
		await process_frame


func _shot(name: String) -> void:
	if not _only.is_empty() and not name.get_slice("_", 1) in _only:
		return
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


func _until_line(n: int) -> void:
	for i in 6000:
		if w.quests.line_i >= n:
			break
		await process_frame
	await _wait(0.5)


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
	RenderingServer.render_loop_enabled = false
	var q := w.quests
	_put(Vector2(-6.0, 1.0))
	await _wait(1.0)
	_put(Vector2(-4.0, -6.0), q.spot("sera"))
	await _wait(0.6)
	await _shot("01_start")
	await _until_line(0)
	await _shot("02_sera")
	while q.scene != "":
		await process_frame
	await _wait(2.6)
	await _shot("03_trail")
	_put(Vector2(20.0, -7.0), q.spot("lamp_post"))
	await _until_line(0)
	await _shot("04_meet")
	_put(q.spot("lamp_post") + Vector2(-0.6, 1.0), q.spot("lamp_post"))
	await _wait(5.5)
	await _until_line(0)
	await _shot("05_lit")
	await _until_line(1)
	await _shot("06_kinan")
	for i in 20000:
		if w.flags.has("m01_go"):
			break
		await process_frame
	await _wait(2.0)
	await _shot("07_walk")
	_put(q.spot("gatekeeper") + Vector2(4.0, 3.0), q.spot("gatekeeper"))
	await _until_line(0)
	await _shot("08_gate")
	await _wait(12.0)
	q.said["m01_gate"] = true
	q.call("_stop_scene")
	_put(q.spot("sera") + Vector2(2.4, 0.8), q.spot("sera"))
	await _until_line(0)
	await _shot("09_fire")
	await _until_line(4)
	await _shot("10_sera2")
	for i in 20000:
		if w.flags.has("q_m01"):
			break
		await process_frame
	await _wait(1.5)
	await _shot("11_next")
	hud.world_map.toggle()
	await _wait(0.6)
	await _shot("12_map")
	quit(0)
