extends SceneTree
## 짐 창 손 조작 점검(12-22 장비 점검 — 성훈 님 「인벤 불편」): 실제로 그린 칸 자리에 마우스 누르기·끌기·휠을 보내고 결과를 잰다.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 -s res://tests/bag_input.gd
## 마지막 줄 「짐 조작 n개 중 실패 m」.

var _main: Node
var _world: World
var _hud: Hud
var _win: InfoWindow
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


func _ev_button(p: Vector2, down: bool, btn := MOUSE_BUTTON_LEFT, ctrl := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = btn
	e.pressed = down
	e.ctrl_pressed = ctrl
	_win._gui_input(e)


func _ev_move(p: Vector2, held := true) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_win._gui_input(e)


func _click(p: Vector2, btn := MOUSE_BUTTON_LEFT, ctrl := false) -> void:
	_ev_move(p, false)
	_ev_button(p, true, btn, ctrl)
	if btn == MOUSE_BUTTON_LEFT:
		_ev_button(p, false, btn, ctrl)
	await _frames(2)


func _drag(a: Vector2, b: Vector2) -> void:
	_ev_move(a, false)
	_ev_button(a, true)
	for k in 6:
		_ev_move(a.lerp(b, float(k + 1) / 6.0))
	_ev_button(b, false)
	await _frames(2)


func _cell(i: int) -> Vector2:
	for c: Array in _win._bag_cells:
		if int(c[1]) == i:
			return (c[0] as Rect2).get_center()
	return Vector2(-1, -1)


func _eq(key: String) -> Vector2:
	for e: Array in _win._bag_eq:
		if str(e[1]) == key:
			return (e[0] as Rect2).get_center()
	return Vector2(-1, -1)


func _btn(action: String, arg: Variant = null) -> Vector2:
	for b: Array in _win._buttons:
		if str(b[1]) == action and (arg == null or str(b[2]) == str(arg)):
			return (b[0] as Rect2).get_center()
	return Vector2(-1, -1)


func _roll(slot: String, gr := 2, cls := "") -> Dictionary:
	var g := _world.player.growth
	var it := Gear.roll_item(_world.data.balance["gear"], 20, "named", _world.rng, cls if cls != "" else _world.player.class_id, _world.data.balance["classes"], g.next_uid, gr, slot, gr)
	g.next_uid += 1
	return it


## 화면 알림 글(Hud._say) — 사건은 main이 매 프레임 꺼내 가므로 알림 글로 잰다.
func _said() -> String:
	var lab: Label = _hud.get("_about")
	var t := lab.text
	lab.text = ""
	return t


func _run() -> void:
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
	g.bag.clear()
	g.equip.clear()
	for s: String in ["helm", "armor", "gloves", "boots", "weapon", "ring", "amulet"]:
		g.bag_add(_roll(s))
	var ow := _roll("weapon", 2, "hunter" if _world.player.class_id != "hunter" else "berserker")
	ow["cls"] = "hunter" if _world.player.class_id != "hunter" else "berserker"   # 굴림이 20%로 제 직업 무기를 줄 수 있어 못 박음
	g.bag_add(ow)   # 다른 직업 무기(7)
	g._recount_gear()
	_win = _hud.window
	_win.open("bag")
	_win.bag_tab = "gear"
	await _frames(4)
	print("— 짐 조작 점검")

	# 1. 왼쪽 누름 = 끼기
	var helm_uid := int(g.bag[0]["uid"])
	await _click(_cell(0))
	_check(g.equip.has("helm") and int(g.equip["helm"]["uid"]) == helm_uid, "칸 누르면 그 장비를 낌(투구)")
	await _frames(2)
	# 2. 오른쪽 누름 = 끼기
	var armor_i := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "armor":
			armor_i = i
	await _click(_cell(armor_i), MOUSE_BUTTON_RIGHT)
	_check(g.equip.has("armor"), "오른쪽 누름으로 낌(갑옷)")
	# 3. 낀 칸 누르면 짐으로 뺌
	var n := g.bag.size()
	await _click(_eq("helm"))
	_check(not g.equip.has("helm") and g.bag.size() == n + 1, "낀 투구를 누르면 짐으로 뺌")
	# 4. 끌어서 다른 칸으로 옮김
	await _frames(2)
	var first := int(g.bag[0]["uid"])
	var last_i := g.bag.size() - 1
	await _drag(_cell(0), _cell(last_i))
	_check(int(g.bag[last_i]["uid"]) == first or int(g.bag[g.bag.size() - 1]["uid"]) == first, "끌어 놓으면 그 칸으로 옮김")
	# 5. 끌어서 맞는 낀 칸에 놓으면 낌, 다른 부위 칸이면 안 끼고 까닭을 알림
	await _frames(2)
	var boots_i := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "boots":
			boots_i = i
	_said()
	await _drag(_cell(boots_i), _eq("gloves"))
	await _frames(3)
	var ev := _said()
	_check(not g.equip.has("gloves") and ev.contains("자리가 아니다"), "장화를 장갑 칸에 놓으면 안 끼고 까닭을 알림")
	await _frames(2)
	await _drag(_cell(boots_i), _eq("boots"))
	_check(g.equip.has("boots"), "장화를 장화 칸에 놓으면 낌")
	# 6. 다른 직업 무기는 못 끼고 까닭을 알림
	await _frames(2)
	var other := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "weapon" and str(g.bag[i]["cls"]) != _world.player.class_id:
			other = i
	_said()
	await _click(_cell(other))
	await _frames(3)
	ev = _said()
	_check(ev.contains("직업"), "다른 직업 무기를 누르면 「다른 직업」 알림")
	# 7. Ctrl 누름 = 잠금 → 여럿 부수기에서 안 골라짐
	await _frames(2)
	await _click(_cell(0), MOUSE_BUTTON_LEFT, true)
	_check(bool(g.bag[0].get("locked", false)), "Ctrl 누르면 잠김")
	await _click(_btn("bag_salv"))
	await _click(_cell(0))
	await _click(_cell(1))
	_check(not _win._salv_pick.has(0) and _win._salv_pick.has(1), "부수기 고르기에서 잠근 장비는 안 골라짐")
	var nb := g.bag.size()
	await _click(_btn("bag_salv_do"))
	_check(g.bag.size() == nb - 1 and bool(g.bag[0].get("locked", false)), "고른 것만 부서지고 잠근 것은 남음")
	# 8. 거르기: 방어구만 → 무기 칸은 눌러도 반응 없음
	await _click(_btn("bag_filter", "armor"))
	await _frames(2)
	var wi := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "weapon" and str(g.bag[i]["cls"]) == _world.player.class_id:
			wi = i
	if wi >= 0:
		var had := g.equip.has("weapon")
		await _click(_cell(wi))
		_check(g.equip.has("weapon") == had, "거르기로 어둡게 된 칸은 눌러도 끼지 않음")
	await _click(_btn("bag_filter", "all"))
	# 9. 정리: 잠근 것 먼저
	for k in 6:
		g.bag_add(_roll(["ring", "helm", "weapon"][k % 3], 1 + k % 3))
	g.bag[g.bag.size() - 1]["locked"] = true
	await _frames(2)
	await _click(_btn("bag_sort"))
	_check(bool(g.bag[0].get("locked", false)) and bool(g.bag[1].get("locked", false)), "정리하면 잠근 것이 앞으로")
	# 10. 휠: 짐 칸 위에서 굴려도 화면(카메라)이 당겨지지 않음 — 창이 받아 먹음
	var cam_before: Variant = (_main.get("rig") as CameraRig).zoom
	var we := InputEventMouseButton.new()
	we.position = _cell(0)
	we.button_index = MOUSE_BUTTON_WHEEL_DOWN
	we.pressed = true
	_win._gui_input(we)
	await _frames(2)
	_win.set("_bag_top", 0)
	var cam_after: Variant = (_main.get("rig") as CameraRig).zoom
	_check(cam_before == cam_after, "짐 칸 위 휠은 게임 확대를 바꾸지 않음")
	# 11. 짐이 가득할 때 낀 것 빼기 → 알림
	while g.bag.size() < g.bag_size():
		g.bag_add(_roll("ring", 1))
	await _frames(2)
	_said()
	await _click(_eq("armor"))
	await _frames(3)
	ev = _said()
	_check(g.equip.has("armor") and ev.contains("가득"), "짐이 가득하면 빼지 않고 「짐이 가득」 알림")
	# 12. 비교 카드: 짐 반지에 올리면 낀 반지와 비교
	await _frames(2)
	var ri := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "ring":
			ri = i
			break
	g.equip["ring1"] = _roll("ring", 3)
	g.equip.erase("ring2")   # 반지 칸 하나가 비어도 비교가 떠야 함
	_ev_move(_cell(ri), false)
	await _frames(2)
	var found := false
	for h: Array in _win._hits:
		if (h[0] as Rect2).has_point(_cell(ri)) and h.size() > 6 and not (h[6] as Dictionary).is_empty():
			found = true
	_check(found, "짐 반지에 올리면 낀 반지와 비교 카드")
	print("짐 조작 %d개 중 실패 %d" % [_ok + _bad, _bad])
	quit(1 if _bad > 0 else 0)
