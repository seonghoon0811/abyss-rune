extends SceneTree
## 무기 바꾸기(12-24) 캡처: 받는 판 그대로(연출 전 기술 뺌) 길잡이를 레벨 5로 → 새 무기를 받은 알림 → 소지품 → 스킬 창 「무기」 탭 →
## 「무기 교체」를 눌러 3초 기다림 → 바뀐 몸·스킬 칸. 창은 사람이 누르듯 마우스 누름으로만.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/weapon_tab_shots.gd -- --out=/tmp/weapon_tab
var _out := "/tmp/weapon_tab"
var _cls := "hunter"   ## --class=berserker: 파수꾼의 새 무기 셋
var _main: Node
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--class="):
			_cls = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	GameData.wip_force = false
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	var p := "%s/%02d-%s.png" % [_out, _n, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _btn(win: InfoWindow, action: String) -> Vector2:
	for b: Array in win.get("_buttons"):
		if str(b[1]) == action:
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


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	var win := hud.window
	if world.player.class_id != _cls:
		world.set_class(_cls)
	await _wait(10)
	var g := world.player.growth
	g.set_open_all(false)
	g.learned.clear()
	g.call("_grant_free_art")
	world.player.set_level(5, 0.0)
	world.player.rebuild_skills()
	var guard := 0
	var gifts := (world.data.kits() as Dictionary).keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_") and str(k) != world.data.default_weapon())
	while not gifts.all(func(k: Variant) -> bool: return g.flags.has("kit_" + str(k))) and guard < 900:
		guard += 1
		await process_frame
	print("받음 ", g.flags.keys(), " 소지품 ", g.bag.map(func(it: Dictionary) -> String: return str(it["name"])))
	await _shot("받음")
	win.open("bag")
	await _shot("소지품")
	win.close()
	win.open("skills")
	win.book_top = "active"
	win.book_tab = "weapon"
	win.queue_redraw()
	await _shot("무기탭")
	var at := _btn(win, "weapon_hold")
	print("단추 ", at, " 싸움 밖 ", world.player.is_calm())
	_click(win, at)
	print("바꾸는 중 ", world.swap_to, " ", world.swap_t)
	await _shot("교체중")
	guard = 0
	while world.swap_to != "" and guard < 600:
		guard += 1
		await process_frame
	print("쥔 무기 ", world.data.weapon(), " 낀 장비 ", (g.equip.get("weapon", {}) as Dictionary).get("name", "없음"), " Q=", world.player.skills.get(&"skill_q", {}).get("name", "?"),
		" 배움 ", g.learned.keys(), " 점 ", world.player.growth.train_pts())
	await _shot("교체됨")
	win.close()
	await _wait(25)
	await _shot("게임화면")
	quit()
