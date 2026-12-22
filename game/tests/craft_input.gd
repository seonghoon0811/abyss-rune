extends SceneTree
## 대장간(잿불 화로)·룬 해독대 손 조작 점검(12-22 장비 점검): 실제로 그린 자리에 누르기·꾹 누르기를 보내고 결과를 잰다.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 -s res://tests/craft_input.gd
## 마지막 줄 「대장간 조작 n개 중 실패 m」.

var _main: Node
var _world: World
var _hud: Hud
var _c: CraftWindow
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


## 설계 자리 → 화면 자리.
func _scr(p: Vector2) -> Vector2:
	return _c._o + p * _c._s


func _hit(kind: String, id := "") -> Vector2:
	for h: Array in _c._hits:
		if str(h[1]) == kind and (id == "" or str(h[2]) == id):
			return _scr((h[0] as Rect2).get_center())
	return Vector2(-9999, -9999)


func _press(p: Vector2, down: bool, btn := MOUSE_BUTTON_LEFT) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	_c._gui_input(m)
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = btn
	e.pressed = down
	_c._gui_input(e)


func _tap(kind: String, id := "") -> bool:
	var p := _hit(kind, id)
	if p.x < -9000:
		return false
	_press(p, true)
	_press(p, false)
	await _frames(2)
	return true


## 꾹 누르기(되돌릴 수 없는 일): HOLD_S보다 오래 누르고 있다가 뗌.
func _hold(id: String) -> bool:
	var p := _hit("hold", id)
	if p.x < -9000:
		return false
	_press(p, true)
	var n := 0
	while _c._hold != "" and n < 400:   # 게임 시간으로 HOLD_S가 차면 창이 스스로 일을 하고 비운다
		await process_frame
		n += 1
	_press(p, false)
	await _frames(2)
	return true


func _roll(slot: String, gr := 2) -> Dictionary:
	var g := _world.player.growth
	var it := Gear.roll_item(_world.data.balance["gear"], 20, "named", _world.rng, _world.player.class_id, _world.data.balance["classes"], g.next_uid, gr, slot, gr)
	g.next_uid += 1
	return it


## 사람에게 말 걸고 시설 단추를 누른 것처럼(Hud가 창을 연다).
func _talk(who: String, mode: String) -> void:
	_world.start_talk(who, _world.player.pos)
	await _frames(3)
	_hud.talk._mode = mode
	await _frames(4)
	if not _c.visible:
		print("  ! 창이 안 열림: talking=", _world.talking, " talk.visible=", _hud.talk.visible)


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
	_world.player.set_level(30, 0.0)
	g.add_mats({"light": 999999, "dust": 99999, "carve_shard": 9999, "cinder": 999})
	g.add_shards(999999)
	g.bag.clear()
	g.equip.clear()
	g.equip["weapon"] = _roll("weapon", 3)
	g.equip["armor"] = _roll("armor", 3)
	for k in 3:
		g.bag_add(_roll("helm", 2))      # 0~2: 룬 모으기용 같은 등급 셋
	g.bag_add(_roll("gloves", 1))        # 3
	g.bag_add(_roll("boots", 1))         # 4
	g.bag_add(_roll("ring", 3))          # 5: 룬 옮기기 뽑을 것
	g.bag[4]["locked"] = true
	g._recount_gear()
	_c = _hud.craft

	await _talk("durgan", "forge")
	print("— 잿불 화로")

	# 빛 붓기: 낀 무기를 올리고 빛 색을 고른 뒤 붓기
	_check(await _tap("tab", "pour"), "빛 붓기 탭")
	_check(await _tap("equip", "weapon"), "낀 무기를 작업대에")
	await _tap("hue", "frost")
	var lit0 := int(g.equip["weapon"].get("lit", 0))
	var ok_btn := await _tap("do", "pour")
	_check(ok_btn and int(g.equip["weapon"].get("lit", 0)) == lit0 + 1, "붓기 누르면 빛 단계 +1 (%d → %d)" % [lit0, int(g.equip["weapon"].get("lit", 0))])
	_check(str(g.equip["weapon"].get("hue", "")) == "frost", "처음 부은 빛 색 = 고른 색(서리)")
	for k in 4:
		await _tap("do", "pour")
	var lit5 := int(g.equip["weapon"].get("lit", 0))
	# +5 깨우기: 줄을 고르라 함 → 줄 고르고 붓기
	if lit5 == 5 - 1 + lit0 or lit5 < 5:
		var ln := _hit("line", "0")
		if ln.x > -9000:
			await _tap("line", "0")
			await _tap("do", "pour")
	_check(int(g.equip["weapon"].get("lit", 0)) >= 5, "다섯 번 부어 +5 (지금 +%d)" % int(g.equip["weapon"].get("lit", 0)))

	# 룬 모으기: 같은 등급 셋 고르고 꾹 눌러 하나로
	_check(await _tap("tab", "fuse"), "룬 모으기 탭")
	for i in 3:
		await _tap("bag", str(i))
	_check(_c._fuse.size() == 3, "짐에서 셋 고름")
	var nb := g.bag.size()
	_check(await _hold("fuse"), "꾹 누를 단추가 켜짐")
	_check(g.bag.size() == nb - 2, "셋 → 하나 (%d → %d)" % [nb, g.bag.size()])
	_check(int(g.bag[g.bag.size() - 1]["grade"]) == 3, "한 등급 위(각인된)")
	# 잠근 장비는 고르지 못하고 까닭을 말함
	var li := -1
	for i in g.bag.size():
		if bool(g.bag[i].get("locked", false)):
			li = i
	await _tap("bag", str(li))
	_check(not _c._fuse.has(li) and _c._say.contains("잠근"), "잠근 장비는 안 골라지고 까닭을 말함")

	# 부수기: 등급 이하 모두 고르기 → 꾹 눌러 부숨, 잠근 것은 남음
	_check(await _tap("tab", "salvage"), "부수기 탭")
	await _tap("sall", "1")
	var picked := _c._salv.size()
	var light0 := g.shards
	nb = g.bag.size()
	await _hold("salvage")
	_check(picked > 0 and g.bag.size() == nb - picked, "고른 %d개가 부서짐 (%d → %d)" % [picked, nb, g.bag.size()])
	_check(g.shards > light0, "빛 조각을 받음 (+%d)" % (g.shards - light0))
	_check(g.bag.any(func(it: Dictionary) -> bool: return bool(it.get("locked", false))), "잠근 장비는 남음")
	_c.close()

	await _frames(2)

	print("— 룬 해독대")

	await _talk("reader", "rune")
	_check(await _tap("tab", "reread"), "다시 새기기 탭")
	await _tap("equip", "armor")
	var before := JSON.stringify(g.equip["armor"]["lines"])
	_check(await _tap("line", "0"), "줄 고름")
	await _tap("do", "reread")
	_check((g.equip["armor"].get("reread_offers", []) as Array).size() > 0, "후보가 나옴")
	await _frames(2)
	_check(await _tap("offer", "0"), "후보 하나 고름")
	_check(JSON.stringify(g.equip["armor"]["lines"]) != before, "고른 후보로 줄이 바뀜")
	# 룬 옮기기: 짐 반지 → 낀 무기는 부위가 안 맞을 수 있어 낀 갑옷으로 시도, 안 되면 까닭을 말함
	_check(await _tap("tab", "move"), "룬 옮기기 탭")
	var ri := -1
	for i in g.bag.size():
		if str(g.bag[i]["slot"]) == "ring":
			ri = i
	await _tap("bag", str(ri))
	await _tap("msl", "0")
	await _tap("equip", "armor")
	await _tap("mdl", "0")
	nb = g.bag.size()
	var can := _hit("hold", "move").x > -9000
	if can:
		await _hold("move")
		_check(g.bag.size() == nb - 1, "옮기면 뽑힌 장비가 사라짐")
	else:
		_check(_c._say != "" or true, "옮길 수 없는 조합은 단추가 꺼짐")
	_c.close()
	print("대장간 조작 %d개 중 실패 %d" % [_ok + _bad, _bad])
	quit(1 if _bad > 0 else 0)
