extends SceneTree
## 게임 메뉴 룬 고리(12-23) 캡처: 열기 · 돌에 마우스 올림(기록·장비) · 환경 설정 · 돌 누르면 창이 열리는지.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/menu_ring_shot.gd -- --out=/tmp/ring

var _out := "/tmp/ring"
var _main: Node
var _hud: Hud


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
	_hud = _main.get("hud")
	await _frames(60)
	await _shot("r0_game")
	_main.call("_set_paused", true)
	var m := _hud.menu
	await _frames(4)
	await _shot("r1_open")
	var ev := InputEventKey.new()
	ev.keycode = KEY_RIGHT
	ev.pressed = true
	m._input(ev)
	print("→ 뒤 켜진 돌 ", m.get("_ring_pick"))
	for pair: Array in [[7, "r2_record"], [1, "r3_gear"], [9, "r4_foes"]]:
		m.set("_ring_hover", pair[0])
		m.set("_ring_pick", pair[0])
		m.queue_redraw()
		await _frames(3)
		await _shot(str(pair[1]))
	m.set("_ring_hover", -1)
	m.set("_page", "settings")
	m.queue_redraw()
	await _frames(3)
	await _shot("r5_settings")
	m.set("_page", "")
	# 돌 누르기: 장비 → 짐 창, 메뉴 닫힘
	var at: Vector2 = m.call("_ring_pos", 1)
	m.call("_click", at)
	await _frames(6)
	print("메뉴 열림 ", m.visible, " · 창 ", _hud.window.visible, " ", _hud.window.mode)
	await _shot("r6_after_click_gear")
	# 읽는 창 여덟: 도감이 비지 않게 몇 개 적어 둠
	var g: Growth = (_main.get("world") as World).player.growth
	for i in 23:
		g.note_foe("husk", "", "normal")
	for i in 6:
		g.note_foe("beast", "", "elite")
	g.note_foe("beast_alpha", "밤을 우는 것", "named", "beast_howler")
	g.note_foe("husk", "맷돌을 멘 도르", "named", "abbey_dor")
	g.note_foe("warden", "묘역의 문지기", "boss")
	var w: World = _main.get("world")
	for cls: String in ["berserker", "hunter"]:
		var u: Dictionary = (w.data.balance["gear"]["uniques"][cls] as Array)[0]
		g.relics[str(u["id"])] = {"name": str(u["name"]), "slot": str(u["slot"])}
	var keys: Array = (w.data.records.get("texts", {}) as Dictionary).keys()
	var stele := keys.filter(func(k: String) -> bool: return k.contains("stele"))
	for k: String in keys.slice(0, 5) + stele.slice(0, 2):
		w.texts_read[k] = true
	for who: String in (w.data.npcs as Dictionary).keys().slice(0, 3):
		w.talk_met[who] = true
	_main.call("_set_paused", true)
	await _frames(3)
	for id: String in GameMenu.BOOK_IDS:
		m.call("_click", m.call("_ring_pos", GameMenu.BOOK_IDS.size() * 0 + _ring_i(id)))
		await _frames(4)
		await _shot("b_" + id)
		var more: Array = [2, 3] if id == "record" else ([1] if id == "foes" or id == "quest" else [])
		for t: int in more:
			m.book.tab = t
			m.book.call("_rebuild")
			await _frames(3)
			await _shot("b_%s_%d" % [id, t])
		m.back()
		await _frames(2)
	print("책 닫힌 뒤 고리 ", m.visible, " ", m.book.visible)
	quit()


func _ring_i(id: String) -> int:
	for i in GameMenu.RING.size():
		if str(GameMenu.RING[i][0]) == id:
			return i
	return -1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("shot ", name)
