extends SceneTree
## 행상인 물건 보기·두르간 보관함(금고) 손 조작 점검(12-22 장비 점검): 그린 줄·칸에 실제 누르기·휠을 보내고 결과를 잰다.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 -s res://tests/shop_input.gd [-- --h=900]
## 마지막 줄 「상점·보관함 조작 n개 중 실패 m」.

var _main: Node
var _world: World
var _hud: Hud
var _t: Control
var _ok := 0
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _check(c: bool, what: String) -> void:
	if c:
		_ok += 1
		print("  ✓ ", what)
	else:
		_bad += 1
		print("  ✗ ", what)


func _send(p: Vector2, btn: MouseButton) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	_t._gui_input(m)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = btn
		e.pressed = down
		_t._gui_input(e)
	await _frames(2)


## 보이는 줄 가운데(창 안 자리). 안 보이면 Vector2(-1,-1).
func _row_pos(pred: Callable) -> Vector2:
	var rows: Array = _t.get("_rows")
	var top := int(_t.get("_top"))
	var fit: int = _t.call("_rows_fit")
	for i in range(top, mini(top + fit, rows.size())):
		if pred.call(rows[i]):
			return (_t.call("_row_rect", i) as Rect2).get_center()
	return Vector2(-1, -1)


## 짐 창 i번째 칸을 누름(그린 자리).
func _bag_click(w: InfoWindow, i: int) -> void:
	await _frames(2)
	var wp := Vector2(-1, -1)
	for c: Array in w._bag_cells:
		if int(c[1]) == i:
			wp = (c[0] as Rect2).get_center()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = wp
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		w._gui_input(e)
	await _frames(3)


func _said() -> String:
	var s: String = _hud._about.text
	_hud._about.text = ""
	return s


var _out := ""   ## --out=폴더: 상점·보관함 화면을 찍어 둠


func _shot(name: String) -> void:
	if _out == "":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name], 0.9)


func _run() -> void:
	var h := 1080
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--h="):
			h = int(a.substr(4))
		elif a.begins_with("--out="):
			_out = a.substr(6)
	root.size = Vector2i(h * 16 / 9, h)
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _frames(20)
	_world = _main.get("world")
	_hud = _main.get("hud")
	_world.enemies.clear()
	_world.spawn_enabled = false
	var g := _world.player.growth
	_world.player.set_level(30, 0.0)
	g.flags["sera_gift"] = true
	g.add_shards(100000)
	_t = _hud.talk
	print("— 행상인 (화면 높이 %d)" % h)
	_world.start_talk("masked", _world.player.pos)
	await _frames(3)
	_t.call("choose_label", "shop")
	await _frames(3)
	var rows: Array = _t.get("_rows")
	var fit: int = _t.call("_rows_fit")
	print("    줄 %d · 보이는 줄 %d" % [rows.size(), fit])
	# 맨 아래 줄(돌아가기)까지 휠로 내려가 보이고 눌리는가
	await _shot("1-상점-처음")
	var back := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "back")
	if rows.size() > fit:
		_check(back.x < 0, "줄이 넘칠 땐 끝 줄이 처음엔 가려짐(▼ 표시)")
		for k in rows.size():
			await _send(Vector2(200, (_t as Control).size.y - 60.0), MOUSE_BUTTON_WHEEL_DOWN)
		back = _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "back")
	_check(back.x > 0 and back.y < (_t as Control).size.y - 12.0, "휠로 굴려 「돌아가기」 줄이 창 안에 보임")
	await _shot("2-상점-굴림")
	for k in rows.size():
		await _send(Vector2(200, 300), MOUSE_BUTTON_WHEEL_UP)
	_check(int(_t.get("_top")) == 0, "휠을 올리면 맨 위로")
	# 봉인된 장비 사기: 줄 누름 → 「사기」 줄 누름
	var nb := g.bag.size()
	var sh := g.shards
	var it_p := _row_pos(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("gear:"))
	if it_p.x < 0:
		it_p = _row_pos(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("sealed:"))
	await _send(it_p, MOUSE_BUTTON_LEFT)
	var buy_p := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "buy")
	_check(buy_p.x > 0, "물건을 누르면 「사기」 줄이 보임")
	await _send(buy_p, MOUSE_BUTTON_LEFT)
	_check(g.bag.size() == nb + 1 and g.shards < sh, "사기 = 짐 +1, 빛 조각 줄어듦 (%d → %d)" % [sh, g.shards])
	# 팔기: 짐 창이 같이 열리고 짐 칸 누름 = 팔기 → 되사기 줄
	var w0: InfoWindow = _hud.window
	_check(w0.visible and w0.mode == "bag" and w0.sell_open, "물건 보기를 열면 짐 창이 같이 열림")
	nb = g.bag.size()
	sh = g.shards
	var sold_name := str(g.bag[0]["name"])
	await _bag_click(w0, 0)
	_check(g.bag.size() == nb - 1 and g.shards > sh, "짐 칸 누름 = 팔기 (빛 조각 %d → %d)" % [sh, g.shards])
	_check(_said().contains("팔았다"), "판 뒤 알림")
	var bb_p := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "bback")
	if bb_p.x < 0:
		for k in 30:
			await _send(Vector2(200, 300), MOUSE_BUTTON_WHEEL_DOWN)
		bb_p = _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "bback")
	_check(bb_p.x > 0, "목록에 「되사기」 줄이 생김")
	await _send(bb_p, MOUSE_BUTTON_LEFT)
	_check(g.bag.size() == nb and str(g.bag[g.bag.size() - 1]["name"]) == sold_name and g.shards == sh, "되사기 = 같은 장비가 짐으로, 조각은 그대로 돌아감")
	g.bag[0]["locked"] = true
	nb = g.bag.size()
	await _bag_click(w0, 0)
	_check(g.bag.size() == nb and _said().contains("잠근"), "잠근 장비는 안 팔리고 까닭을 말함")
	g.bag[0].erase("locked")
	for k in 30:
		await _send(Vector2(200, 300), MOUSE_BUTTON_WHEEL_UP)
	# 짐이 가득일 때 장비 줄: 까닭이 「짐」이어야(예전엔 「빛이 -N 모자라」)
	while g.bag.size() < g.bag_size():
		g.bag_add(Gear.roll_item(_world.data.balance["gear"], 20, "named", _world.rng, _world.player.class_id, _world.data.balance["classes"], g.next_uid, 1, "boots", 1))
		g.next_uid += 1
	_t.call("_rebuild")
	await _frames(2)
	it_p = _row_pos(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("sealed:"))
	if it_p.x < 0:
		for k in 30:
			await _send(Vector2(200, 300), MOUSE_BUTTON_WHEEL_DOWN)
		it_p = _row_pos(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("sealed:"))
	await _send(it_p, MOUSE_BUTTON_LEFT)
	var body := str(_t.get("_body"))
	_check(body.contains("짐") and not body.contains("-"), "짐이 가득이면 까닭 = 짐 (말: %s)" % body.replace("\n", " / "))
	_world.end_talk("done")
	await _frames(3)

	print("— 룬 금고 상자")
	for k in 20:
		g.bag.pop_back()
	# 두르간에겐 이제 보관함이 없음(12-23 성훈 님 「왜 대장장이를 눌렀는데 금고가 있어」)
	_world.start_talk("durgan", _world.player.pos)
	await _frames(3)
	_check(not (_t.get("_rows") as Array).any(func(r: Dictionary) -> bool: return str(r["id"]) == "stash"), "두르간 말 목록에 보관함 없음")
	_world.end_talk("done")
	await _frames(2)
	# 야영지 금고 상자로 걸어가 열기(실제 상호작용 길)
	var vi := _world.inter.index_of("camp_vault")
	_check(vi >= 0, "야영지에 금고 상자가 있음")
	var vpos: Vector2 = _world.inter.items[vi]["pos"]
	_world.player.pos = vpos + Vector2(3.0, 2.0)
	_world.inter._request(_world, vi)
	var n := 0
	while _world.talking != "vault" and n < 600:
		await process_frame
		n += 1
	await _frames(4)
	_check(_world.talking == "vault" and str(_t.call("mode")) == "stash", "상자에 다가가면 금고가 열림 (%d프레임)" % n)
	await _shot("0-금고상자")
	var w: InfoWindow = _hud.window
	_check(w.visible and w.mode == "bag" and w.stash_open, "보관함을 열면 짐 창이 같이 열림")
	var tabs := 0
	for r: Dictionary in _t.get("_rows"):
		if str(r["kind"]) == "vtab":
			tabs += 1
	_check(tabs == _world.vault.tabs.size(), "금고 탭 줄 %d개" % tabs)
	# 짐 칸 누름 = 맡기기
	var v := _world.vault
	var n0 := v.count()
	nb = g.bag.size()
	await _bag_click(w, 0)
	_check(v.count() == n0 + 1 and g.bag.size() == nb - 1, "짐 칸 누름 = 보관함에 맡김")
	# 둘째 탭으로 바꾸고 꺼낼 수 있나(예전엔 첫 탭만 보였음)
	v.tabs[1]["items"].append(Gear.roll_item(_world.data.balance["gear"], 20, "named", _world.rng, _world.player.class_id, _world.data.balance["classes"], g.next_uid, 3, "ring", 3))
	g.next_uid += 1
	_t.call("_rebuild")
	await _frames(2)
	var t2 := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vtab" and str(r["id"]) == "1")
	_check(t2.x > 0, "둘째 탭 줄이 창 안에 보임")
	await _send(t2, MOUSE_BUTTON_LEFT)
	_check(v.cur == 1, "탭 줄 누름 = 그 탭 보기")
	await _shot("3-보관함-둘째탭")
	nb = g.bag.size()
	await _send((_t.call("_stash_rect", 0) as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	_check(g.bag.size() == nb + 1 and (v.tabs[1]["items"] as Array).is_empty(), "둘째 탭 칸 누름 = 짐으로 꺼냄")
	# 이 탭 정리 · 탭 늘리기
	var vs := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vsort")
	if vs.x < 0:
		for k in 10:
			await _send(Vector2(200, (_t as Control).size.y - 60.0), MOUSE_BUTTON_WHEEL_DOWN)
		vs = _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vsort")
	_check(vs.x > 0, "「이 탭 정리」 줄이 보임")
	await _send(vs, MOUSE_BUTTON_LEFT)
	var nt := v.tabs.size()
	sh = g.shards
	var vb := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vbuy")
	if vb.x < 0:
		for k in 10:
			await _send(Vector2(200, (_t as Control).size.y - 60.0), MOUSE_BUTTON_WHEEL_DOWN)
		vb = _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vbuy")
	await _send(vb, MOUSE_BUTTON_LEFT)
	_check(v.tabs.size() == nt + 1 and g.shards < sh, "탭 늘리기 = 탭 +1, 빛 조각 줄어듦 (%d → %d)" % [sh, g.shards])
	await _shot("4-보관함-탭늘림")
	var t1 := _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vtab" and str(r["id"]) == "1")
	if t1.x < 0:
		for k in 10:
			await _send(Vector2(200, 300), MOUSE_BUTTON_WHEEL_UP)
		t1 = _row_pos(func(r: Dictionary) -> bool: return str(r["kind"]) == "vtab" and str(r["id"]) == "1")
	await _send(t1, MOUSE_BUTTON_LEFT)
	# 짐이 가득일 때 꺼내기 → 까닭 알림
	await _frames(2)
	_said()
	v.tabs[1]["items"].append(g.bag.pop_back())
	while g.bag.size() < g.bag_size():
		g.bag_add(Gear.roll_item(_world.data.balance["gear"], 20, "named", _world.rng, _world.player.class_id, _world.data.balance["classes"], g.next_uid, 1, "boots", 1))
		g.next_uid += 1
	_t.call("_rebuild")
	await _frames(2)
	await _send((_t.call("_stash_rect", 0) as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _frames(3)
	_check(_said().contains("가득"), "짐이 가득이면 꺼낼 때 「짐이 가득 찼다」")
	_world.end_talk("done")
	await _frames(2)
	print("상점·보관함 조작 %d개 중 실패 %d" % [_ok + _bad, _bad])
	quit(1 if _bad > 0 else 0)
