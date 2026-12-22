extends SceneTree
## 대심연 모래의 왕국 시험 구간 캡처(기획서 20). 실제 게임 장면(main)을 띄우고 주인공을 자리마다 세워 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-method forward_plus --rendering-driver vulkan \
##     --fixed-fps 60 --resolution 1600x900 -s res://tests/abyss_shots.gd -- --map=abyss_01 --out=/tmp/abyss [--only=gate,vista] [--foes]
## 창 끄기는 실제 규칙(Interacts 손 쓰기)으로 한다.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/abyss"
var _only: PackedStringArray = []
var _foes := false
var _hud_on := false
var _main: Node
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
		elif arg == "--foes":
			_foes = true
		elif arg == "--hud":
			_hud_on = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = _foes
	World.auto_default = false   # 몸 둘레를 도는 자동 칼은 배경 그림에서 뺀다
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	(_main.get("hud") as CanvasLayer).visible = _hud_on
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	print("적 ", _world.enemies.size())
	if _want("gate"):
		await _at(Vector2(43.5, 39.0), 40)
		await _shot("1_gate")
	if _want("stair"):
		await _at(Vector2(52, 29), 30)
		await _shot("2_stair")
	if _want("still"):
		await _at(Vector2(50.5, 15), 60)
		await _shot("3_still")
	if _want("alley"):
		await _at(Vector2(33.6, 13.2), 40)
		await _shot("4_alley_lit")
	if _want("night"):
		_world.player.place(Vector2(34.0, 12.6))
		await _frames(10)
		var i := _world.inter.index_of("w_first")
		var cmd := PlayerCmd.new()
		cmd.presses[&"interact"] = true
		cmd.use_id = i
		_world.step(cmd)
		await _frames(400)
		_world.player.place(Vector2(33.6, 13.2))
		await _frames(20)
		var n := 0
		for e in _world.enemies:
			n += 1 if e.asleep else 0
		print("잠든 적 ", n, " 창 ", _world.inter.is_done(_world.inter.items[i]))
		await _shot("5_alley_night")
	if _want("walkers"):   # --foes: 창을 끄기 전, 거리를 서성이는 백성
		await _at(Vector2(33.6, 13.2), 5)
		for e in _world.enemies:
			if e.pos.y < 20.0 and e.pos.y > 5.0:
				print(e.kind, " ", e.pos, " ", e.asleep)
		await _shot("9_walkers")
	if _want("sleepers"):
		AbyssRule.window_off(_world, "alley")
		_main.get("view").map_view.abyss.window_off("alley", Vector2(34, 11), true)
		var out := _world.player.pos
		await _frames(120)
		for e in _world.enemies:   # 깨어 있는 적은 치워 두고 잠든 몸만 본다
			if e.asleep:
				out = e.pos
			else:
				e.pos = Vector2(50, 14)
		await _at(out + Vector2(1.6, 2.2), 4)
		await _shot("9b_sleepers")
	if _want("well"):
		await _at(Vector2(9.5, 17.5), 40)
		await _shot("6_well")
	if _want("tunnel"):
		await _at(Vector2(6, -9), 40)
		await _shot("7_tunnel")
	if _want("vista"):
		await _at(Vector2(4.5, -26.0), 12)
		await _shot("8a_vista_0s")
		await _at(Vector2(3.0, -30.5), 100)
		await _shot("8b_vista_2s")
		await _frames(420)
		await _shot("8c_vista_9s")
	quit()


func _want(n: String) -> bool:
	return _only.is_empty() or n in _only


func _at(p: Vector2, frames: int) -> void:
	_world.player.place(_world.nav.nearest_walkable(p, 3.0))
	await _frames(frames)


func _frames(n: int) -> void:
	# 그리지 않고 규칙·연출만 돌린다(소프트웨어 그리기라 한 장이 느리다)
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true


func _shot(n: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	print("그리기 호출 ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " · 삼각형 ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	root.get_texture().get_image().save_png(_out.path_join(n + ".png"))
	print("캡처 ", n)
