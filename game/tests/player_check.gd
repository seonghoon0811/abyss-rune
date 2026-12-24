extends SceneTree
## 새로 시작한 사람의 손으로 「된다」고 한 것을 확인한다(성훈 님 12-24 「아직 안된거 전부 수정」):
## 직업 고르기에서 점등사를 눌러 새 캐릭터 → 짐 창에서 장비를 눌러 12칸 끼기 → 등불 창에서 룬 켜고 걸기 → 스킬 창에서 배워 칸에 끌어 끼우고 키로 쓰기
## → 보스 앞에 가만히 서서 맞고 비틀거림·넘어짐·일어남. 모든 누름은 진짜 마우스·키 이벤트(Input.parse_input_event)다. 레벨·떨어진 장비·주운 룬만 손으로 준다.
##   ABYSS_SKIP_WARM=1 xvfb-run … godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 -s res://tests/player_check.gd -- --out=/tmp/pc [--class=1] [--only=gear,lantern,skills,hurt] [--weapon=hx]
## 줄마다 ✓ / ✗, 끝에 「확인 n · 안 됨 m」.

var _out := "/tmp/pc"
var _ci := 1            # 직업 패 차례(0 파수꾼 · 1 점등사 · 2 길잡이)
var _only: PackedStringArray = []
var _ids: PackedStringArray = []
var _shooting := false
var _weapon := ""   ## 손에 쥐어 볼 새 무기(--weapon=hx)
var _main: Node
var _w: World
var _hud: Hud
var _ok := 0
var _bad := 0
var _n := 0
var _cur := Vector2(640, 360)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--pick="):
			_ci = int(a.substr(7))
		elif a.begins_with("--ids="):   # 이 기술만(--only=skills --ids=sareoreum,haetgwi)
			_ids = a.substr(6).split(",")
		elif a.begins_with("--weapon="):
			_weapon = a.substr(9)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _wait(sec: float) -> void:
	for i in int(ceilf(sec * 30.0)):
		await _f()


func _check(c: bool, what: String) -> bool:
	if c:
		_ok += 1
	else:
		_bad += 1
	print("  ", "✓ " if c else "✗ ", what)
	return c


## 한 장. 안 찍는 장은 3D를 그리지 않는다(불러오기가 끝나면 게임이 다시 켜므로 장마다 끔).
func _f() -> void:
	if not _shooting:   # 키를 떼는 손(_key)이 기다리지 않고 따로 돌아, 찍는 중에 3D를 끄면 회색 화면이 찍혔다
		root.disable_3d = true
	if root.get_mouse_position().distance_to(_cur) > 2.0:   # 가상 화면의 진짜 커서가 끼어들어 가운데로 튄 것 → 손 자리로
		var e := InputEventMouseMotion.new()
		e.position = _win(_cur)
		e.global_position = e.position
		Input.parse_input_event(e)
	await process_frame


func _shot(name: String) -> void:
	_shooting = true
	root.disable_3d = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [_out, _n, name], 0.9)
	_shooting = false
	root.disable_3d = true   # 안 찍는 장은 3D를 그리지 않아 빨리 감(창·규칙은 그대로)


## 화면 자리(뷰포트 좌표)를 창 좌표로.
func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


## 손이 그 자리로 간다(몇 장에 걸쳐).
func _to(p: Vector2, held := 0) -> void:
	var from := _cur
	for i in 5:
		var q := from.lerp(p, float(i + 1) / 5.0)
		var e := InputEventMouseMotion.new()
		e.position = _win(q)
		e.global_position = e.position
		e.relative = _win(q) - _win(_cur)
		e.button_mask = held
		Input.parse_input_event(e)
		_cur = q
		await _f()
	Input.warp_mouse(_win(p))   # 가상 화면의 진짜 커서도 손 자리로(안 그러면 다음 창 크기 소식에 가운데로 튄다)


func _btn(b: MouseButton, down: bool, twice := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = _win(_cur)
	e.global_position = e.position
	e.button_index = b
	e.pressed = down
	e.double_click = twice
	e.button_mask = (1 << (int(b) - 1)) if down else 0
	Input.parse_input_event(e)


func _click(p: Vector2, b := MOUSE_BUTTON_LEFT, twice := false) -> void:
	await _to(p)
	for k in (2 if twice else 1):
		_btn(b, true, k == 1)
		await _wait(0.07)
		_btn(b, false)
		await _wait(0.07)
	await _wait(0.1)


func _drag(a: Vector2, b: Vector2) -> void:
	await _to(a)
	_btn(MOUSE_BUTTON_LEFT, true)
	await _wait(0.1)
	await _to(b, MOUSE_BUTTON_MASK_LEFT)
	await _wait(0.1)
	_btn(MOUSE_BUTTON_LEFT, false)
	await _wait(0.15)


func _key(action: StringName) -> void:
	var code := KEY_NONE
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			code = (ev as InputEventKey).physical_keycode
	await _raw(code)


func _raw(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.1)


## 창 안 칸(그 창의 좌표) → 화면 좌표.
func _on(c: Control, r: Rect2) -> Vector2:
	return c.get_global_transform_with_canvas() * r.get_center()


func _do(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", true)   # 사람이 켠 것처럼: 불가(캐릭터 고르기)부터
	root.add_child(_main)
	root.disable_3d = true
	_hud = null
	while _hud == null or not _hud.slots.visible:
		await _f()
		_hud = _main.get("hud")
	_main.set("auto_graphics", false)
	_w = _main.get("world")
	print("— 새 캐릭터")
	var sl := _hud.slots
	await _wait(2.0)
	if not bool(sl.get("fresh")):
		await _click(_slot_btn(sl, "new"))
		await _wait(2.5)
	await _click(_slot_btn(sl, "cls:%d" % _ci))
	await _wait(1.5)
	await _shot("new_char")
	if _slot_btn(sl, "go").x < 0.0:
		_check(false, "직업을 누르면 시작 단추가 나온다")
		return _end()
	await _click(_slot_btn(sl, "go"))
	for i in 1500:
		await _f()
		if not sl.visible and bool(_main.get("playing")) and not bool(_main.get("paused")):
			break
	await _wait(2.0)
	_check(_w.player.level == 1 and not _w.player.growth.open_all, "새 캐릭터로 시작(%s, 레벨 %d, 지도 %s)" % [_w.player.class_id, _w.player.level, _w.map.id])
	await _shot("start")
	_w._pending_map = "ash_01"
	for i in 3000:
		await _f()
		if _w.map.id == "ash_01" and bool(_main.get("playing")):
			break
	await _wait(1.5)
	for e: Enemy in _w.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
	_w.spawn_enabled = false
	_w.player.set_level(50, 0.0)
	_w.player.rebuild_skills()
	if _do("gear"):
		await _gear()
	if _weapon != "":
		await _hold(_weapon)
	if _do("lantern"):
		await _lantern()
	if _do("skills"):
		await _skills()
	if _do("hurt"):
		await _hurt()
	_end()


func _end() -> void:
	print("확인 %d · 안 됨 %d" % [_ok, _bad])
	quit()


func _slot_btn(sl: Control, id: String) -> Vector2:
	for b: Array in sl.get("_buttons"):
		if str(b[1]) == id:
			return _on(sl, b[0])
	return Vector2(-1, -1)


# ---------------------------------------------------------------- 장비 12칸
func _gear() -> void:
	print("— 장비 12칸")
	var g := _w.player.growth
	g.bag.clear()
	g.equip.clear()
	var got := PackedStringArray()
	for s: String in Gear.SLOTS + ["ring"]:
		var it := Gear.roll_item(_w.data.balance["gear"], 20, "named", _w.rng, _w.player.class_id, _w.data.balance["classes"], g.next_uid, 2, s, 2)
		g.next_uid += 1
		if it.is_empty() or str(it.get("slot", "")) != s:
			got.append(s)
			continue
		g.bag_add(it)
	print("    굴려도 안 나오는 부위: ", got)
	g._recount_gear()
	var win := _hud.window
	await _key(&"bag")
	await _wait(0.4)
	if not _check(win.visible and win.mode == "bag", "I를 누르면 짐 창이 열린다"):
		return
	await _shot("bag_before")
	for turn in 40:
		var left := -1
		for i in g.bag.size():
			if (g.bag[i] as Dictionary).has("slot") and not (turn > 24):
				left = i
				break
		if left < 0:
			break
		var at := Vector2(-1, -1)
		for c: Array in win.get("_bag_cells"):
			if int(c[1]) == left:
				at = _on(win, c[0])
		var was := g.bag.size()
		await _click(at, MOUSE_BUTTON_RIGHT)
		if g.bag.size() == was:
			print("    안 끼워짐: ", (g.bag[left] as Dictionary).get("name"), " ", (g.bag[left] as Dictionary).get("slot"))
			g.bag.remove_at(left)
	await _shot("bag_after")
	for k: String in Gear.EQUIP_KEYS:
		if k == "offhand" and g.offhand_kind == "":
			print("  · 보조 칸: 두 손 무기라 잠김(한손 무기가 아직 꺼져 있음)")
			continue
		_check(g.equip.has(k), "%s 칸에 끼워짐" % k)
	await _key(&"bag")
	await _wait(0.3)


# ---------------------------------------------------------------- 등불
func _lantern() -> void:
	print("— 등불")
	var lan := _w.player.growth.lantern
	lan.lamps = 24
	var first := lan.gain("burst")
	lan.gain("chain")
	_w.events.push(&"lantern_rune", {"id": "burst", "name": "폭발", "how": "stele", "pos": _w.player.pos})
	await _wait(1.0)
	await _shot("rune_found")
	await _raw(KEY_ESCAPE)
	await _wait(0.6)
	var menu := _hud.menu
	if not menu.visible:   # 첫 Esc는 화면 위 알림 글을 닫는다(지적 8번)
		await _raw(KEY_ESCAPE)
		await _wait(0.6)
	if not _check(menu.visible and first, "Esc 메뉴가 열린다"):
		return
	var ring := -1
	for i in GameMenu.RING.size():
		if str(GameMenu.RING[i][0]) == "lantern":
			ring = i
	await _click(menu.get_global_transform_with_canvas() * (menu.call("_ring_pos", ring) as Vector2))
	await _wait(0.6)
	var book: MenuBook = menu.book
	var pg: LanternPage = book.get("_lantern")
	if not _check(book.visible, "고리에서 등불을 누르면 창이 열린다"):
		await _shot("lantern_no")
		return
	await _shot("lantern")
	await _click(_lan_btn(book, pg, "pick", "burst"))
	await _click(_lan_btn(book, pg, "light", ""))
	_check(lan.step_of("burst") >= 1, "켜기를 누르면 폭발 룬이 켜진다(%d단, 빛 %d/%d)" % [lan.step_of("burst"), lan.left(), lan.light()])
	await _click(_lan_btn(book, pg, "hang", ""))
	_check(str(lan.hung.get("burst", "")) != "", "기술을 누르면 룬이 걸린다(%s)" % str(lan.hung.get("burst", "")))
	await _shot("lantern_lit")
	for i in 3:
		if menu.visible or book.visible:
			await _raw(KEY_ESCAPE)
			await _wait(0.4)
	_check(not menu.visible and not bool(_main.get("paused")), "Esc로 닫고 놀이로 돌아온다")


func _lan_btn(book: MenuBook, pg: LanternPage, act: String, arg: String) -> Vector2:
	var body: Control = book.get("_body")
	for b: Array in pg.get("_btn"):
		if str(b[1]) == act and (arg == "" or str(b[2]) == arg):
			return body.get_global_transform_with_canvas() * (b[0] as Rect2).get_center()
	print("    단추 없음: ", act, " ", arg)
	return Vector2(5, 5)


# ---------------------------------------------------------------- 기술
## 새 무기: 소지품에 들어온 것을 오른쪽 클릭으로 끼고, 창을 닫고 가만히 서서 바뀌기를 기다린다(--weapon=hx).
func _hold(wid: String) -> void:
	print("— 새 무기 ", wid)
	var g := _w.player.growth
	var win := _hud.window
	for i in 600:
		if g.flags.has("kit_" + wid):
			break
		await _f()
	if not _check(g.flags.has("kit_" + wid), "레벨이 오르면 소지품에 들어온다"):
		return
	await _wait(6.0)   # 싸움 밖이 될 때까지
	await _key(&"bag")
	await _wait(0.4)
	var at := Vector2(-1, -1)
	for c: Array in win.get("_bag_cells"):
		var i := int(c[1])
		if i >= 0 and i < g.bag.size() and str((g.bag[i] as Dictionary).get("slot", "")) == "weapon" and _w.weapon_of(g.bag[i]) == wid:
			at = _on(win, c[0])
	await _shot("weapon_bag")
	await _click(at, MOUSE_BUTTON_RIGHT)
	await _key(&"bag")
	await _wait(4.0)
	_check(_w.data.weapon() == wid, "오른쪽 클릭으로 끼고 3초 서 있으면 손에 쥔다(지금 %s)" % _w.data.weapon())
	await _shot("weapon_held")


func _skills() -> void:
	print("— 기술")
	var pl := _w.player
	var g := pl.growth
	var pool := _w.data.skill_pool(pl.class_id)
	for id: String in pool:   # 룬 글자는 찾아야 배움 → 찾은 것으로 침
		var lt := str((pool[id] as Dictionary).get("letter", ""))
		if str((pool[id] as Dictionary).get("kind", "")) == "letter" and lt != "" and not g.glyphs.has(lt):
			g.glyphs.append(lt)
	print("    단련 점 ", g.train_pts(), " · 목록 ", pool.size(), " · 켜질 때 가진 것 ", g.learned)
	var win := _hud.window
	for kind: String in ["art", "letter"]:
		for id: String in pool:
			var def: Dictionary = pool[id]
			if str(def.get("kind", "")) != kind or not (_ids.is_empty() or id in _ids):
				continue
			await _one(win, id, def, kind)
	await _shot("skills_done")


func _one(win: InfoWindow, id: String, def: Dictionary, kind: String) -> void:
	var pl := _w.player
	var g := pl.growth
	if not win.visible:
		await _key(&"skill_panel")
		await _wait(0.3)
	win.book_top = "active"
	win.book_tab = kind
	win.call("_scroll_to", id)
	win.queue_redraw()
	await _wait(0.1)
	var row := _find(win, "_rows", id)
	if row.x < 0.0:
		_check(false, "%s: 스킬 창에 줄이 없다" % def.get("name", id))
		return
	var pth := str(def.get("path", ""))
	if pth != "" and g.path != pth:   # 갈래 바꾸기(야영지에서 무료) + 대표 기술 먼저
		g.reset_training()
		pl.rebuild_skills()
		var a1 := str((_w.data.section("growth")["paths"][pth] as Dictionary)["adv1"])
		win.call("_scroll_to", a1)
		win.queue_redraw()
		await _wait(0.1)
		await _click(_find(win, "_rows", a1), MOUSE_BUTTON_LEFT, true)   # 대표 기술 줄 → 「전직」 탭으로 넘어감
		await _wait(0.2)
		await _shot("path_" + pth.replace(".", "_"))
		for k in 2:   # 한 번 = 고름, 한 번 더 = 전직
			await _click(_btn_of(win, "path_pick", pth))
			await _wait(0.2)
		await _shot("path_%s_done" % pth.replace(".", "_"))
		_check(g.path == pth, "「전직」 탭에서 두 번 눌러 전직(%s)" % str(g.path_def(pth).get("name", pth)))
		win.book_tab = kind
		win.call("_scroll_to", id)
		win.queue_redraw()
		await _wait(0.1)
		row = _find(win, "_rows", id)
	if g.rank(StringName(id), def) == 0:
		if g.train_pts() < 1 or g.item_blocked(def).contains("전직"):
			g.learned.clear()   # 점이 모자라면 되돌리기로 침(야영지에서 하는 일)
			pl.rebuild_skills()
		await _click(row, MOUSE_BUTTON_LEFT, true)
	if g.rank(StringName(id), def) == 0:
		await _shot("nolearn_" + id)
		_check(false, "%s: 두 번 눌러도 안 배워짐(%s)" % [def.get("name", id), g.item_blocked(def)])
		return
	var slot := "skill_w" if kind == "art" else "skill_e"
	await _wait(0.1)
	await _drag(_find(win, "_rows", id), _find(win, "_strip_rects", slot))
	var on := str((pl.skills.get(StringName(slot), {}) as Dictionary).get("id", "")) == id
	if not on:
		_check(false, "%s: 칸으로 끌어도 안 끼워짐" % def.get("name", id))
		return
	await _shot("book_" + id)
	await _key(&"skill_panel")
	await _wait(0.2)
	var e: Array[Enemy] = []
	var ahead := _open_dir()
	for k in 5:
		var h := _w.add_enemy("husk", pl.pos + ahead.rotated((k - 2) * 0.28) * 4.5)
		h.aggro = 0.0
		h.hp_max = 1.0e7
		h.hp = 1.0e7
		e.append(h)
	pl.rune = pl.rune_max
	pl.hp = pl.hp_max
	for k: Variant in pl.skill_cd:
		pl.skill_cd[k] = 0.0
	await _to(_main.get("rig").get("camera").unproject_position(_flat(pl.pos + ahead * 4.5)))
	var acted := false
	_key(StringName(slot))
	var shot := false
	for i in 105:
		await _f()
		acted = acted or pl.act == Player.Act.SKILL
		if not shot and e.any(func(h: Enemy) -> bool: return h.hp < h.hp_max):
			shot = true
			await _shot("cast_" + id)
	var hurt := 0.0
	for h in e:
		hurt += h.hp_max - h.hp
		h.state = Enemy.State.DEAD
		h.respawn = -1.0
	_check(acted, "%s: 배워 끼우고 %s로 나간다 · 다섯에게 피해 %d" % [def.get("name", id), "W" if kind == "art" else "E", roundi(hurt)])
	if hurt <= 0.0:
		print("    나간 쪽 ", pl.skill_dir, " · 적이 있는 쪽 ", ahead, " · 마우스 ", root.get_mouse_position(), " · 손 ", _cur)
		print("    (피해 없음 — 설치·버티기 기술인지 볼 것)")
		await _shot("nohit_" + id)
	await _wait(0.4)


func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x, _w.map.height_at(p) if _w.map.has_method("height_at") else 0.0, p.y)


func _open_dir() -> Vector2:
	var pl := _w.player
	for k in 16:
		var d := Vector2.from_angle(TAU * k / 16.0)
		if _w.nav.line_clear(pl.pos, pl.pos + d * 6.0) if _w.nav.has_method("line_clear") else true:
			return d
	return Vector2.RIGHT


func _btn_of(win: InfoWindow, act: String, arg: String) -> Vector2:
	for b: Array in win.get("_buttons"):
		if str(b[1]) == act and str(b[2]) == arg:
			return _on(win, b[0])
	print("    단추 없음: ", act, " ", arg)
	return Vector2(5, 5)


func _find(win: InfoWindow, list: String, id: String) -> Vector2:
	for r: Array in win.get(list):
		if str(r[1]) == id:
			return _on(win, r[0])
	return Vector2(-1, -1)


# ---------------------------------------------------------------- 보스에게 맞기
func _hurt() -> void:
	print("— 보스에게 맞기")
	_w.spawn_enabled = true   # 앞 단계에서 꺼 둔 것
	_w.load_map("dungeon_01_f2")
	for i in 50:
		await _f()
	while not bool(_main.get("playing")):
		await _f()
	await _wait(0.5)
	var pl := _w.player
	pl.set_level(25, 0.0)   # 한 방에 쓰러지지 않게
	var boss: Enemy = null
	for e in _w.enemies:
		if e.rank == "boss":
			boss = e
	if boss == null:
		print("    지도 ", _w.map.id, " 적 ", _w.enemies.map(func(e: Enemy) -> String: return "%s/%s" % [e.kind, e.rank]))
	if not _check(boss != null, "보스가 있다"):
		return
	pl.place(_w.nav.nearest_walkable(boss.pos + Vector2(3, 3), 5.0))
	var seen := {}
	var hits := 0
	var last := pl.hp
	for i in 30 * 60:
		await _f()
		if pl.hp < last - 1.0:
			hits += 1
			print("    %.1f초 맞음 %d · 하는 짓 %s · 보스 %s %s · 거리 %.1f" % [i / 30.0, roundi(last - pl.hp), pl.held_kind, Enemy.State.keys()[boss.state], boss.move.get("id", ""), boss.pos.distance_to(pl.pos)])
		if pl.act != Player.Act.DOWN and pl.hp < pl.hp_max * 0.9:
			pl.hp = pl.hp_max
		last = pl.hp
		if pl.held_kind != "" and not seen.has(pl.held_kind):
			seen[pl.held_kind] = i / 30.0
			await _wait(0.25)
			await _shot("hurt_" + pl.held_kind)
			last = pl.hp
		if seen.has("rise") and seen.has("stagger"):
			break
	print("    맞은 수 ", hits, " · 처음 본 때(초) ", seen)
	_check(seen.has("stagger"), "보스에게 맞으면 비틀거린다")
	_check(seen.has("knock"), "보스 찍기에 넘어진다")
	_check(seen.has("rise"), "넘어진 뒤 일어난다")
