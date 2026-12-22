extends SceneTree
## 스킬 창(g1.3.179) 캡처: 사람이 켤 때처럼(모두 열기 끔) 레벨·단련 점·글자를 넣고 탭마다 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/skill_book_shots.gd -- --out=/tmp/book
var _out := "/tmp/book"
var _level := 13
var _main: Node
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--level="):   # g1.3.191: 낮은 레벨(첫 기술만 배운 채) 화면도 찍기
			_level = arg.substr(8).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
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


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(20)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	var win := hud.window
	for cid: String in ["berserker", "hunter", "mage"]:
		if world.player.class_id != cid:
			world.set_class(cid)
			await _wait(10)
		var pl := world.player
		var g := pl.growth
		g.set_open_all(false)
		pl.set_level(_level, 0.0)
		var pool := world.data.skill_pool(cid)
		var lo := world.data.loadout(cid)
		g.learned.clear()
		g.call("_grant_free_art")
		if _level >= 5:
			g.learned[str(lo["skill_q"])] = 3
			g.learned[str(lo["skill_w"])] = 1
			var e_def: Dictionary = pool[str(lo["skill_e"])]
			g.glyphs = [str(e_def["letter"])]
			g.learned[str(lo["skill_e"])] = 2
		else:
			g.glyphs = []
		pl.rebuild_skills()
		win.set("_sel", {})
		win.set("_mouse", Vector2(-1, -1))
		if win.visible:
			win.close()
		win.open("skills")
		for tab: String in ["art", "letter", "word", "vessel"]:
			if cid != "berserker" and tab != "art" and tab != "letter":
				continue
			win.book_tab = tab
			win.queue_redraw()
			await _shot("%s-%s" % [cid, tab])
		if cid == "berserker":
			# 잠긴 글자(옭매) 고름 · 끌어 놓기(단죄를 Q 칸 위로)
			win.book_tab = "letter"
			(win.get("_sel") as Dictionary)["letter"] = "okmae"
			win.queue_redraw()
			await _shot("berserker-letter-locked")
			win.book_tab = "art"
			win.set("_drag_id", str(lo["skill_w"]))
			await _wait(2)
			var strip: Array = win.get("_strip_rects")
			win.set("_mouse", (strip[0][0] as Rect2).get_center())
			win.queue_redraw()
			await _shot("berserker-drag-to-q")
			win.set("_drag_id", "")
	quit()
