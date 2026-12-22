extends SceneTree
## 마우스 커서·누른 자리 표시 찍기(g1.3.218). 운영체제가 그리는 커서는 게임 화면 그림에 안 담기므로 화면(X)을 ffmpeg로 찍는다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-method forward_plus --fixed-fps 30 --resolution 1280x720 -s res://tests/cursor_shots.gd -- --out=/tmp/cur/shots [--map=field_01]

var _out := "/tmp/cur/shots"
var _map := ""
var _main: Node
var _world: World
var _view: WorldView


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var s := root.size
	OS.execute("ffmpeg", ["-loglevel", "error", "-y", "-f", "x11grab", "-draw_mouse", "1", "-video_size", "%dx%d" % [s.x, s.y],
		"-i", OS.get_environment("DISPLAY"), "-frames:v", "1", "%s/%s.png" % [_out, name]])
	print("캡처 ", name, " 커서=", (_main.get("cursor") as CursorArt).state)


## 진짜 마우스를 옮긴다(커서 모양이 바뀌는 것까지 실제 길로 확인).
func _mouse(p: Vector2) -> void:
	Input.warp_mouse(root.get_final_transform() * p)
	await _wait(6)


func _click(button: MouseButton, down: bool, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = root.get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)


func _on_ground(p: Vector2, h := 0.0) -> Vector2:
	return _view.camera.unproject_position(Vector3(p.x, h, p.y))


## 이 상호작용 옆에 선다. 커서 자리를 돌려준다.
func _beside(id: String) -> Vector2:
	var i := _world.inter.index_of(id)
	var at: Vector2 = _world.inter.items[i]["pos"]
	var stand := _world.nav.nearest_walkable(at + Vector2(2.2, 1.6), 4.0)
	_world.player.place(stand)
	await _wait(30)
	return _on_ground(at, 0.8)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	_view = _main.get("view")
	_world.spawn_enabled = false
	if _map != "":
		_world.load_map(_map)
		await _wait(3)
		while not bool(_main.get("playing")):
			await process_frame
	_world.enemies.clear()
	await _wait(20)
	print("물건 ", _world.inter.items.map(func(x: Dictionary) -> String: return "%s:%s" % [x["what"], x["id"]]))
	var me := _world.player.pos
	# 1 이동 표시: 0.03초마다 한 장
	var to := _world.nav.nearest_walkable(me + Vector2(2.5, 2.5), 3.0)
	var sp := _on_ground(to)
	await _mouse(sp)
	await _shot("평소")
	_click(MOUSE_BUTTON_RIGHT, true, sp)
	for i in 20:
		await process_frame
		if i == 2:
			_click(MOUSE_BUTTON_RIGHT, false, sp)
		await _shot("이동-%02d" % i)
	# 2 못 가는 곳: 둘레에서 첫 막힌 자리
	me = _world.player.pos
	var done := false
	for r: float in [4.0, 6.0, 8.0, 10.0]:
		for a in 16:
			var q := me + Vector2.from_angle(a * TAU / 16.0) * r
			var s := _on_ground(q)
			if done or bool(_main.call("_reachable", q)) or not Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size)).grow_individual(-120, -160, -120, -260).has_point(s) or _view.pick_interact(s) >= 0:
				continue
			done = true
			await _mouse(s)
			await _shot("막힘-커서")
			_click(MOUSE_BUTTON_RIGHT, true, s)
			for i in 14:
				await process_frame
				if i == 2:
					_click(MOUSE_BUTTON_RIGHT, false, s)
				await _shot("막힘-%02d" % i)
	# 3 적: 커서만 올림 → 눌러서 치러 감
	_world.player.path.clear()
	var foe := _world.add_enemy("husk", _world.nav.nearest_walkable(_world.player.pos + Vector2(4.5, -1.5), 4.0))
	foe.hp = 9999.0
	foe.hp_max = 9999.0
	await _wait(12)
	var fs := _on_ground(foe.pos, 0.9)
	await _mouse(fs)
	await _shot("적-올림")
	_click(MOUSE_BUTTON_LEFT, true, fs)
	await _wait(5)
	await _shot("적-누름")
	_click(MOUSE_BUTTON_LEFT, false, fs)
	_world.enemies.clear()
	await _wait(5)
	# 4 사람·물건·문
	var got := {}
	for it: Dictionary in _world.inter.items:
		var what := str(it["what"])
		if got.has(what) or str(it.get("hidden_by", "")) != "" or bool(it.get("away", false)):
			continue
		await _mouse(await _beside(str(it["id"])))
		if _view.hovered_use < 0:
			continue
		got[what] = true
		await _shot("물건-" + what)
	# 5 바닥 장비
	var e := _world.add_enemy("husk", _world.player.pos + Vector2(2.0, 1.0))
	e.rank = "named"
	_world.loot.on_kill(_world, e)
	_world.enemies.clear()
	await _wait(45)
	if not _view.loot_view._rects.is_empty():
		await _mouse((_view.loot_view._rects.values()[0] as Rect2).get_center())
		await _shot("줍기")
	# 6 설정 창 · 가장 큰 커서
	_main.call("_set_paused", true)
	var hud: Hud = _main.get("hud")
	hud.menu.set("_page", "settings")
	Settings.cursor_size = 3
	_main.call("_fit_cursor")
	hud.menu.queue_redraw()
	await _mouse(Vector2(900, 330))
	await _shot("설정")
	quit(0)
