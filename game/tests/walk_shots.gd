extends SceneTree
## 들판 장 넘기를 진짜 게임 화면에서 재기: 첫 장 끝에서 다음 장이 뒤에서 다 지어질 때까지 기다렸다가 걸어서 넘고, 되돌아온다.
## 넘기 앞뒤 화면을 찍고, 짓는 동안·넘는 순간 가장 긴 프레임(화면 그리기는 끈 채 = 규칙·화면 준비만)을 적는다.
##   godot --path game -s res://tests/walk_shots.gd -- --out=/tmp/walk

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "user://walk_shots"
var _main: Node
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	World.auto_default = false
	World.spawn_default = false
	_run.call_deferred()


func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false


func _walk(dir: Vector2, to: String) -> void:
	var worst := 0
	var at_cross := 0
	var was := _world.map.id
	var loading := false
	for i in 400:
		var t := Time.get_ticks_usec()
		_world.player.pos += dir * 0.11
		await process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000
		worst = maxi(worst, ms)
		loading = loading or not bool(_main.get("playing"))
		if _world.map.id != was:
			at_cross = maxi(at_cross, ms)
			for j in 20:
				t = Time.get_ticks_usec()
				await process_frame
				at_cross = maxi(at_cross, (Time.get_ticks_usec() - t) / 1000)
				loading = loading or not bool(_main.get("playing"))
			break
	print("넘기 ", was, " → ", _world.map.id, "(바라는 곳 ", to, ") · 넘기 전 가장 긴 프레임 ", worst, " ms · 넘는 순간 ", at_cross, " ms · 불러오는 화면 ", loading, " · 자리 ", _world.player.pos)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	_world.load_map("ash_01")
	await process_frame
	while not bool(_main.get("playing")) or not (_main.get("view") as WorldView).has_map("ash_01"):
		await process_frame
	RenderingServer.render_loop_enabled = false
	_world.player.place(_world.nav.nearest_walkable(Vector2(748, -115), 6.0))
	var view: Node = _main.get("view")
	var ahead: SheetAhead = view.get("ahead")
	var t0 := Time.get_ticks_msec()
	var worst := 0
	var began := false
	while Time.get_ticks_msec() - t0 < 60000:
		var t := Time.get_ticks_usec()
		await process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000
		worst = maxi(worst, ms)
		if ms > 420:
			print("  긴 프레임 ", ms, " ms · ", Time.get_ticks_msec() - t0, " ms · 짓는 중 ", ahead.id, " · 남은 사람 ", ahead.left())
		began = began or ahead.busy()
		if began and not ahead.busy():
			break
	print("뒤에서 짓기 ", Time.get_ticks_msec() - t0, " ms · 그동안 가장 긴 프레임 ", worst, " ms")
	await _shot("1_before")
	await _walk(Vector2(1, 0), "ash_02")
	await _shot("2_after")
	await _walk(Vector2(-1, 0), "ash_01")
	await _shot("3_back")
	quit(0)
