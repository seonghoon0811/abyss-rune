extends SceneTree
## 등불 창 캡처(12-23): 빈 창 · 룬 여섯 가진 창 · 켜고 · 걸고 · 못 얻은 룬. 실제 누름 자리로 눌러서 되는지도 본다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://tests/lantern_shot.gd -- --out=/tmp/lan
var _out := "/tmp/lan"
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var hud: Hud = _main.get("hud")
	var w: World = _main.get("world")
	await _frames(30)
	var g := w.player.growth
	g.open_all = false
	g.level = 1
	print("야영지 ", w.in_camp(), " 칸 ", g.skill_slots)
	_main.call("_set_paused", true)
	await _frames(3)
	var book: MenuBook = hud.menu.book
	hud.menu.call("_click", hud.menu.call("_ring_pos", _ring_i("lantern")))
	await _frames(4)
	await _shot("a_empty")
	g.level = 30
	g.lantern.lamps = 29
	for id: String in ["burst", "sweep", "gust", "chain", "hunt", "echo"]:
		g.lantern.gain(id)
	w.player.rebuild_skills()
	book.queue_redraw()
	var pg: LanternPage = book.get("_lantern")
	await _press(book, pg, "light", "")
	await _press(book, pg, "light", "")
	await _press(book, pg, "hang", "")
	await _shot("b_burst_lit_hung")
	await _press(book, pg, "pick", "chain")
	await _press(book, pg, "light", "")
	await _shot("c_chain")
	await _press(book, pg, "pick", "awaken")
	await _shot("d_not_found")
	await _press(book, pg, "pick", "burst")
	await _press(book, pg, "dim", "")
	await _shot("e_dim")
	print("켠 ", g.lantern.lit, " 건 ", g.lantern.hung, " 빛 ", g.lantern.left(), "/", g.lantern.light())
	hud.menu.back()
	_main.call("_set_paused", false)
	await _frames(5)
	w.events.push(&"lantern_rune", {"id": "gust", "name": "질풍", "how": "stele", "pos": w.player.pos})
	await _frames(20)
	await _shot("f_gain")
	quit()


func _press(book: MenuBook, pg: LanternPage, act: String, val: String) -> void:
	var body: Control = book.get("_body")
	(book.get("_body") as Control).queue_redraw()
	await _frames(2)
	for b: Array in pg.get("_btn"):
		if str(b[1]) == act and (val == "" or str(b[2]) == val):
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = true
			mb.position = body.position + (b[0] as Rect2).get_center()
			book._gui_input(mb)
			await _frames(3)
			print("누름 ", act, " ", b[2])
			return
	print("!! 단추 없음 ", act, " ", val)


func _ring_i(id: String) -> int:
	for i in GameMenu.RING.size():
		if str(GameMenu.RING[i][0]) == id:
			return i
	return -1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, n])
	print("shot ", n)
