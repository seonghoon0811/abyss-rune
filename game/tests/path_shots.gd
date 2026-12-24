extends SceneTree
## 전직 탭(g1.3.560) 캡처: 사람이 켤 때처럼(모두 열기 끔, 받는 판) 레벨 15로 올려 K 스킬 창 「전직」 탭을 연다 →
## 단추를 한 번(고름) · 한 번 더(전직) 누른 모습까지. 직업 셋(파수꾼은 갈래 기술이 아직 꺼져 「준비 중」).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/path_shots.gd -- --out=/tmp/path
var _out := "/tmp/path"
var _main: Node
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	GameData.wip_force = false
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	var p := "%s/%02d-%s.png" % [_out, _n, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _btn(win: InfoWindow, action: String, arg: String) -> Vector2:
	for b: Array in win.get("_buttons"):
		if str(b[1]) == action and str(b[2]) == arg:
			return (b[0] as Rect2).get_center()
	return Vector2(-1, -1)


func _click(win: InfoWindow, p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	win._gui_input(m)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		win._gui_input(e)
	await _wait(3)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)   # 기술·적 미리 그리기(소프트웨어 그리기에서 6분+)를 건너뜀 — 창만 찍음
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(20)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	var win := hud.window
	for spec: Array in [["hunter", "bow.byeoljapi"], ["mage", "staff.deungdaejigi"], ["berserker", ""]]:
		var cid := str(spec[0])
		if world.player.class_id != cid:
			world.set_class(cid)
			await _wait(10)
		var pl := world.player
		var g := pl.growth
		g.set_open_all(false)
		g.learned.clear()
		g.path = ""
		g.call("_grant_free_art")
		pl.set_level(15, 0.0)
		pl.rebuild_skills()
		if win.visible:
			win.close()
		win.open("skills")
		win.book_top = "active"
		win.book_tab = "path"
		win.set("_mouse", Vector2(-1, -1))
		win.queue_redraw()
		await _shot("%s-path" % cid)
		var pid := str(spec[1])
		if pid == "":
			continue
		var at := _btn(win, "path_pick", pid)
		print("단추 ", at)
		await _click(win, at)
		print("고름 ", win.get("_path_arm"))
		# 소프트웨어 그리기는 한 장에 1초 넘게 걸려 「4초 안에 한 번 더」가 찍는 사이에 지나감 — 사람이 바로 다시 누른 것처럼 때를 새로 잡음
		win.set("_path_arm_ms", Time.get_ticks_msec() + 60000)   # 찍는 동안(장마다 1초+) 「한 번 더」 글이 꺼지지 않게
		win.queue_redraw()
		await _shot("%s-armed" % cid)
		win.set("_path_arm_ms", Time.get_ticks_msec())
		await _click(win, at)
		print("전직 ", g.path, " 배움 ", g.learned.keys())
		win.queue_redraw()
		await _shot("%s-chosen" % cid)
		win.close()
		await _wait(30)
		await _shot("%s-after" % cid)
	quit()
