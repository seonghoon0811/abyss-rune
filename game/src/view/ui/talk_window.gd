class_name TalkWindow
extends Control
## 야영지 사람과 말 걸기 창(NPC 상호작용 기준서 v1 5장). POE2식 화면 왼쪽 창 — 게임은 멈추지 않는다(디아블로4·POE2 모두 같음).
## 위에서부터: 이름(워헤이븐 금빛) · 칭호 · 말(인사말 → 고른 화제의 답) · 시설 단추(호박빛) · 이야기 화제(새 것은 ◆) · 작별.
## 규칙(누구와 말하나·읽은 화제·조건)은 World·NpcTalk가 갖고, 이 창은 그리고 고른 것을 World에 알리기만 한다.
## 닫힘: 작별·Esc(main)·이동/공격/스킬 누름·6m 넘게 멀어짐(Interacts) → World.end_talk → 소식 npc_talk_end → Hud가 close.
##
## 시설: 규칙이 있는 것만 단추를 단다(보여주기용 빈 단추 금지). 해독가 「읽은 기록」(g1.3.131) · 세라 「잿불 바치기」·「맹세」 ·
## 행상인 「물건 보기」(g1.3.176 — 규칙 = Growth·Vendor, 숫자 = balance growth·vendor). 두르간 장비·보관함은 3번 장비 작업 뒤.
## 시설 창은 같은 창 안에서 바뀐다(모드): 위 머리 오른쪽에 가진 빛 조각, 말 칸 = 그 사람이 지금 상태를 말로, 줄 = 할 수 있는 일.

const W := 470.0
const PAD := 30.0
const ROW_H := 34.0
const BODY_SIZE := 18
const ROW_SIZE := 16
const BODY_LINES_MAX := 8
const LIST_ROW_H := 29.0    ## 맹세 12줄처럼 긴 목록 모드의 줄 높이
const SERVICE_NAMES := {"offer": "잿불 바치기", "oath": "맹세", "shop": "물건 보기", "records": "읽은 기록 다시 보기",
	"forge": "장비 손보기", "stash": "보관함 열기"}
const FORGE_PAGE := 11       ## 대장간 장비 목록 한 쪽 줄 수
const STASH_COLS := 10       ## 보관함 칸(80 = 10 × 8)
const STASH_CELL := 39.0
const STASH_GAP := 2.0
const SLOT_SHORT := {"weapon": "무기", "helm": "투구", "armor": "갑옷", "gloves": "장갑", "boots": "장화", "amulet": "목걸이", "ring1": "반지", "ring2": "반지", "ring": "반지"}

var world: World
var who := ""
var _person: Dictionary = {}
var _body := ""            ## 지금 말 칸 글
var _sel := ""             ## 고른 화제 id(강조)
var _mode := "talk"        ## talk = 화제 목록 · records = 읽은 기록 · offer = 잿불 바치기 · oath = 맹세 · shop = 물건 보기
var _rows: Array[Dictionary] = []   ## {kind: service|topic|record|offer|oath|item|buy|back|bye, id, label, seen, right?, off?, on?}
var _hover := -1
var _page := 0             ## 대장간 장비 목록 쪽
var _mouse := Vector2(-1, -1)
var _grid_top := 0.0       ## 보관함 칸 맨 위(창 안)
var _body_lines := PackedStringArray()
var _rows_top := 0.0


func setup(w: World) -> void:
	world = w
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## 소식 npc_talk을 받았을 때.
func open(e: Dictionary) -> void:
	who = str(e["who"])
	_person = world.data.person(who)
	_body = str(e.get("greet", ""))
	_sel = ""
	_mode = "talk"
	_hover = -1
	visible = true
	_rebuild()


func close() -> void:
	visible = false
	who = ""
	_person = {}


## 이 시설의 규칙이 지금 게임에 있나(없으면 단추를 달지 않는다).
func available(service: String) -> bool:
	match service:
		"records":
			return true
		"offer", "oath", "shop", "forge", "stash":
			return world.player.growth != null
	return false


func _rebuild() -> void:
	_rows.clear()
	if _mode == "records":
		for r in _records():
			_rows.append({"kind": "record", "id": r["key"], "label": r["title"], "seen": r["key"] == _sel, "place": r["place"]})
		_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})
	elif _mode == "offer":
		_offer_rows()
	elif _mode == "oath":
		_oath_rows()
	elif _mode == "shop":
		_shop_rows()
	elif _mode == "forge":
		_forge_rows()
	elif _mode == "stash":
		_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})
	else:
		for s: Variant in _person.get("services", []):
			if available(str(s)):
				_rows.append({"kind": "service", "id": str(s), "label": str(SERVICE_NAMES.get(str(s), str(s))), "seen": false})
		for t in NpcTalk.topics(_person, world, who):
			_rows.append({"kind": "topic", "id": str(t["id"]), "label": str(t["title"]), "seen": bool(t["seen"])})
		_rows.append({"kind": "bye", "id": "", "label": "작별한다", "seen": false})
	_body_lines = PackedStringArray()
	for para in _body.split("\n"):
		_body_lines.append_array(UiKit.wrap_words(para, UiKit.serif(), BODY_SIZE, W - PAD * 2.0))
	if _body_lines.size() > BODY_LINES_MAX:
		_body_lines = _body_lines.slice(0, BODY_LINES_MAX)
	_layout()
	queue_redraw()


## 세라 「잿불 바치기」: 한 번 · 다음 빛 단계까지 · 가진 것 모두. 마지막 단계면 줄 없이 말만(쓸모없이 조각을 태우지 않게).
func _offer_rows() -> void:
	var g := world.player.growth
	var left := Vendor.to_next_light(g)
	if left > 0:
		var step := int(world.data.section("vendor").get("offer_step", 10))
		var amounts: Array[int] = [step]
		if left != step:
			amounts.append(left)
		if g.shards > 0 and not amounts.has(g.shards):
			amounts.append(g.shards)
		for n in amounts:
			var label := "잿불 %d 바치기" % n
			if n == left and n != step:
				label = "다음 빛 단계까지 %d 바치기" % n
			elif n == g.shards and n != step:
				label = "가진 잿불 모두 바치기 (%d)" % n
			_rows.append({"kind": "offer", "id": str(n), "label": label, "seen": false, "off": g.shards < n})
	_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})


## 세라 「맹세」: 12줄, 켠 것 ●. 칸이 다 찼으면 꺼진 줄은 흐리게(눌러도 말로 알려 줌).
func _oath_rows() -> void:
	var g := world.player.growth
	var defs: Dictionary = g.cfg.get("oaths", {})
	var full := g.oaths.size() >= g.oath_slots()
	for id: Variant in defs:
		var d: Dictionary = defs[id]
		var on := g.oaths.has(str(id))
		_rows.append({"kind": "oath", "id": str(id), "label": str(d.get("name", id)), "right": str(d.get("desc", "")),
			"seen": false, "on": on, "off": full and not on})
	_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})


## 행상인 「물건 보기」: 물건 줄 → 고르면 말 칸에 설명·값 + 「사기」 줄(두 번 눌러야 사서 잘못 누름에 조각이 안 나감).
func _shop_rows() -> void:
	for it in Vendor.stock(world):
		_rows.append({"kind": "item", "id": str(it["id"]), "label": str(it["name"]), "right": "%d 조각" % int(it["price"]),
			"seen": false, "off": not bool(it["ok"])})
		if str(it["id"]) == _sel and bool(it["ok"]):
			_rows.append({"kind": "buy", "id": str(it["id"]), "label": "「%s」 사기 · 빛 조각 %d" % [it["name"], it["price"]], "seen": false})
	_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})


## 두르간 「장비 손보기」: 장비 고르기(낀 것 → 짐 중 룬 스민 이상, 쪽 나눔) → 고른 장비의 룬 줄마다 다시 새기기·한 단 깊게 + 부수기.
func _forge_rows() -> void:
	var cfg: Dictionary = world.data.balance.get("gear", {})
	if _sel == "":
		var all := _forge_items()
		var from := _page * FORGE_PAGE
		for k in range(from, mini(from + FORGE_PAGE, all.size())):
			var e: Dictionary = all[k]
			_rows.append({"kind": "fitem", "id": e["where"], "label": str(e["it"]["name"]), "right": e["place"], "seen": false,
				"grade": int(e["it"]["grade"])})
		if all.size() > from + FORGE_PAGE:
			_rows.append({"kind": "page", "id": "1", "label": "다음 쪽 (%d/%d)" % [_page + 1, ceili(float(all.size()) / FORGE_PAGE)], "seen": false})
		elif _page > 0:
			_rows.append({"kind": "page", "id": "0", "label": "처음 쪽으로", "seen": false})
	else:
		var it := world.gear_at(_sel)
		if it.is_empty():
			_sel = ""
			_forge_rows()
			return
		var sk := {}
		for k: StringName in world.player.skills:
			sk[str(k)] = str(world.player.skills[k].get("name", str(k)))
		var g := world.player.growth
		var lines: Array = it.get("lines", [])
		for i in lines.size():
			var l: Dictionary = lines[i]
			var short := Gear.line_text(cfg, l, sk)
			var rc := Gear.reroll_cost(cfg, it, i)
			if rc >= 0:
				_rows.append({"kind": "reroll", "id": str(i), "label": "다시 새기기 · " + short, "right": "%d 조각" % rc, "seen": false, "off": g.shards < rc})
			var uc := Gear.upgrade_cost(cfg, it, i)
			if uc >= 0:
				var t := int(l["tier"])
				_rows.append({"kind": "upgrade", "id": str(i), "label": "한 단 깊게 · %s %s→%s" % [short, Gear.TIER_NAMES[t], Gear.TIER_NAMES[t + 1]],
					"right": "%d 조각" % uc, "seen": false, "off": g.shards < uc})
		if _sel.begins_with("bag:"):
			_rows.append({"kind": "salvage", "id": _sel, "label": "부수기 (빛 조각 %d)" % Gear.salvage_value(cfg, it), "seen": false})
	_rows.append({"kind": "back", "id": "", "label": "돌아가기", "seen": false})


## 손볼 수 있는 장비(룬 줄이 있는 것): 낀 것 먼저, 그다음 짐.
func _forge_items() -> Array[Dictionary]:
	var g := world.player.growth
	var out: Array[Dictionary] = []
	for k: String in Gear.EQUIP_KEYS:
		var it: Dictionary = g.equip.get(k, {})
		if not it.is_empty() and not (it.get("lines", []) as Array).is_empty():
			out.append({"where": "equip:" + k, "it": it, "place": "낀 " + str(SLOT_SHORT.get(k, k))})
	for i in g.bag.size():
		var it: Dictionary = g.bag[i]
		if str(it.get("slot", "")) != "" and not (it.get("lines", []) as Array).is_empty():
			out.append({"where": "bag:%d" % i, "it": it, "place": "짐 · " + str(SLOT_SHORT.get(str(it["slot"]), ""))})
	return out


func _line_short(it: Dictionary, i: int) -> String:
	var sk := {}
	for k: StringName in world.player.skills:
		sk[str(k)] = str(world.player.skills[k].get("name", str(k)))
	var l: Dictionary = it["lines"][i]
	return "%s %s" % [Gear.line_text(world.data.balance.get("gear", {}), l, sk), Gear.TIER_NAMES[int(l["tier"])]]


## 보관함 칸 자리(창 안, j번째).
func _stash_rect(j: int) -> Rect2:
	var cx := j % STASH_COLS
	var cy := j / STASH_COLS
	return Rect2(PAD + cx * (STASH_CELL + STASH_GAP), _grid_top + cy * (STASH_CELL + STASH_GAP), STASH_CELL, STASH_CELL)


func _stash_rows_n() -> int:
	return ceili(float(int((world.data.balance.get("gear", {}) as Dictionary).get("stash_size", 80))) / STASH_COLS)


## 지금 시설 모드(Hud가 보관함일 때 짐 창을 함께 연다).
func mode() -> String:
	return _mode


## 그 사람의 시설 말(npcs.json lines)에 값을 채운다.
func _line(key: String, vals: Dictionary = {}) -> String:
	var t := str((_person.get("lines", {}) as Dictionary).get(key, ""))
	return t.format(vals)


func _offer_vals() -> Dictionary:
	var g := world.player.growth
	return {"offered": g.offered, "stage": g.camp_light(), "left": Vendor.to_next_light(g), "slots": g.oath_slots(),
		"shards": g.shards, "count": g.oaths.size()}


func _offer_intro() -> String:
	return _line("offer_intro" if Vendor.to_next_light(world.player.growth) > 0 else "offer_full", _offer_vals())


func _shop_intro() -> String:
	var g := world.player.growth
	if not g.open_all and not g.flags.has("sera_gift"):
		return _line("shop_wait")
	return _line("shop_intro") if not Vendor.stock(world).is_empty() else _line("shop_empty")


## 해독가 「읽은 기록」: 이 판에서 읽은 기록 조각(지도마다 표식 title·text). 읽은 순서는 남지 않으므로 지도·id 순.
func _records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keys: Array = world.records_read.keys()
	keys.sort()
	for k: Variant in keys:
		var key := str(k)
		var map_id := key.get_slice("/", 0)
		var rid := key.substr(map_id.length() + 1)
		var m := world.data.map(map_id)
		for mk in m.markers_of("record"):
			if str(mk["id"]) == rid:
				out.append({"key": key, "title": str(mk.get("title", "")), "text": str(mk.get("text", "")), "place": m.name})
	return out


func _layout() -> void:
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)   # 시험은 트리 밖에서 창 흐름만 본다
	var body_h := float(maxi(_body_lines.size(), 2)) * (BODY_SIZE + 9.0)
	_rows_top = 112.0 + body_h + 26.0
	if _mode == "stash":
		_grid_top = _rows_top
		_rows_top += _stash_rows_n() * (STASH_CELL + STASH_GAP) + 14.0
	var h := _rows_top + _rows.size() * _row_h() + 26.0
	position = Vector2(22.0, 58.0)
	size = Vector2(W, minf(h, vs.y - 58.0 - 190.0))


func tick() -> void:
	if visible:
		_layout()


func _row_h() -> float:
	return LIST_ROW_H if _mode == "oath" else ROW_H


func _row_rect(i: int) -> Rect2:
	return Rect2(PAD - 8.0, _rows_top + i * _row_h(), W - PAD * 2.0 + 16.0, _row_h() - 2.0)


func _row_at(p: Vector2) -> int:
	for i in _rows.size():
		if _row_rect(i).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		var h := _row_at(_mouse)
		if h != _hover or _mode in ["stash", "forge"]:
			_hover = h
			queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()   # 창 위 누르기·휠은 게임으로 넘기지 않는다(뒤 땅으로 걸어가지 않게)
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _mode == "stash":
				for j in world.stash.size():
					if _stash_rect(j).has_point(mb.position):
						world.stash_take(j)
						_rebuild()
						return
			choose(_row_at(mb.position))


## 줄 하나 고르기(마우스·시험이 같이 쓴다).
func choose(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	var r := _rows[i]
	match str(r["kind"]):
		"topic":
			var text := world.read_topic(str(r["id"]))
			if text != "":
				_body = text
				_sel = str(r["id"])
		"service" when str(r["id"]) in ["offer", "oath", "shop", "forge", "stash"]:
			_mode = str(r["id"])
			_sel = ""
			_page = 0
			match _mode:
				"forge":
					_body = _line("forge_intro") if not _forge_items().is_empty() else _line("forge_empty")
				"stash":
					_body = _line("stash_intro")
				"offer":
					_body = _offer_intro()
				"oath":
					_body = _line("oath_intro", _offer_vals())
				"shop":
					_body = _shop_intro()
		"offer":
			var n := int(r["id"])
			var up := world.offer_embers(n)
			if up < 0:
				_body = _line("offer_short")
			else:
				var v := _offer_vals()
				v["n"] = n
				_body = _line("offer_up", v) if up > 0 else _line("offer_done", v)
				if Vendor.to_next_light(world.player.growth) == 0:
					_body += "\n" + _line("offer_full")
		"oath":
			var id := str(r["id"])
			var d: Dictionary = (world.player.growth.cfg.get("oaths", {}) as Dictionary).get(id, {})
			var on := not bool(r["on"])
			if world.set_oath(id, on):
				_body = _line("oath_on" if on else "oath_off", {"name": d.get("name", id), "desc": d.get("desc", "")})
			else:
				_body = _line("oath_full")
		"item":
			for it in Vendor.stock(world):
				if str(it["id"]) == str(r["id"]):
					_sel = str(it["id"])
					_body = _line("shop_item", it)
					if not bool(it["ok"]):
						_body += "\n" + _line("shop_short", {"short": int(it["price"]) - world.player.growth.shards})
		"buy":
			var name := ""
			for it in Vendor.stock(world):
				if str(it["id"]) == str(r["id"]):
					name = str(it["name"])
			var err := world.buy(str(r["id"]))
			_sel = ""
			if err == "":
				_body = _line("shop_bought", {"name": name})
			else:
				_body = _line("shop_short", {"short": "조금"}) if err.contains("모자") else err
		"service":
			if str(r["id"]) == "records":
				_mode = "records"
				_sel = ""
				var n := world.records_read.size()
				_body = "아직 읽어 온 글귀가 없어요. 지하에서 글이 새겨진 돌을 보면 가까이 가 봐요." if n == 0 \
					else "지금까지 외워 온 글귀가 %d장이에요. 어느 것을 다시 볼래요?" % n
		"record":
			for rec in _records():
				if rec["key"] == r["id"]:
					_body = "「%s」 — %s\n%s" % [rec["title"], rec["place"], rec["text"]]
					_sel = str(r["id"])
		"back" when _mode == "forge" and _sel != "":
			_sel = ""
			_body = _line("forge_intro") if not _forge_items().is_empty() else _line("forge_empty")
		"back":
			_mode = "talk"
			_sel = ""
			_body = NpcTalk.greet(_person, world, who)
		"page":
			_page = 0 if str(r["id"]) == "0" else _page + 1
		"fitem":
			_sel = str(r["id"])
			_body = _line("forge_pick", {"name": world.gear_at(_sel).get("name", "")})
		"reroll", "upgrade":
			var li := int(r["id"])
			var it := world.gear_at(_sel)
			var left_before := int((world.data.balance.get("gear", {}) as Dictionary).get("forge", {}).get("upgrade_max", 3)) - int(it.get("upgrades", 0))
			var err := world.forge(_sel, str(r["kind"]), li)
			if err == "":
				it = world.gear_at(_sel)
				_body = _line("forge_done" if str(r["kind"]) == "reroll" else "forge_up", {"line": _line_short(it, li), "left": left_before - 1})
			elif err.contains("모자람"):
				_body = _line("forge_short", {"short": err.to_int()})
			else:
				_body = _line("forge_no")
		"salvage":
			var n := world.forge_salvage(int(str(r["id"]).get_slice(":", 1)))
			_sel = ""
			if n >= 0:
				_body = _line("forge_salvage", {"n": n})
		"bye":
			world.end_talk("bye")
			return
	_rebuild()


## 시험용: 줄 이름으로 고르기.
func choose_label(label: String) -> bool:
	for i in _rows.size():
		if str(_rows[i]["label"]) == label or str(_rows[i]["id"]) == label:
			choose(i)
			return true
	return false


func row_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for r in _rows:
		out.append(str(r["label"]))
	return out


func body_text() -> String:
	return _body


func _draw() -> void:
	if who == "":
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r.grow(-8.0), Color(0.02, 0.018, 0.016, 0.95))
	UiKit.draw_panel(self, r)
	var serif := UiKit.serif()
	# 이름 · 칭호
	var name_s := str(_person.get("name", ""))
	draw_string_outline(serif, Vector2(PAD, 62.0), name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.85))
	draw_string(serif, Vector2(PAD, 62.0), name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.GOLD)
	draw_string(UiKit.SANS_R, Vector2(PAD, 86.0), str(_person.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.BONE_DIM)
	if _mode in ["offer", "oath", "shop", "forge", "stash"]:
		_draw_purse()
	_rule(96.0)
	# 말
	var y := 112.0 + BODY_SIZE
	for line in _body_lines:
		draw_string(serif, Vector2(PAD, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, BODY_SIZE, Color(0.88, 0.84, 0.76))
		y += BODY_SIZE + 9.0
	_rule(_rows_top - 14.0)
	# 줄들
	for i in _rows.size():
		var row := _rows[i]
		var rr := _row_rect(i)
		if rr.end.y > size.y - 12.0:
			break
		var kind := str(row["kind"])
		var hot := i == _hover
		var picked := kind in ["topic", "record", "item", "fitem"] and str(row["id"]) == _sel
		if hot or picked:
			draw_rect(rr, Color(0.55, 0.36, 0.14, 0.28 if hot else 0.18))
			draw_rect(Rect2(rr.position, Vector2(2.0, rr.size.y)), UiKit.AMBER)
		var col := UiKit.BONE
		var mark := ""
		match kind:
			"service":
				col = UiKit.AMBER
				mark = "◈"
			"topic":
				if bool(row["seen"]) and not picked:
					col = UiKit.BONE_DIM
				else:
					mark = "◆" if not bool(row["seen"]) else ""
			"record":
				mark = "·"
			"offer", "buy":
				col = UiKit.AMBER
				mark = "◈"
			"oath":
				mark = "●" if bool(row["on"]) else "○"
				col = UiKit.GOLD if bool(row["on"]) else UiKit.BONE
			"item":
				mark = "◆"
			"fitem":
				mark = "◆"
				col = Gear.grade_color(int(row["grade"]))
			"reroll", "upgrade", "salvage":
				col = UiKit.AMBER
				mark = "◈"
			"back", "bye", "page":
				col = UiKit.BONE_DIM
		if bool(row.get("off", false)):
			col = UiKit.BONE_DIM.darkened(0.25)
		if hot:
			col = col.lightened(0.25)
		var base_y := rr.position.y + _row_h() * 0.5 + ROW_SIZE * 0.36
		if mark != "":
			draw_string(UiKit.SANS, Vector2(rr.position.x + 10.0, base_y), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				col if kind in ["record", "fitem"] else UiKit.AMBER)
		var right := str(row.get("right", ""))
		var lw := rr.size.x - 40.0
		if right != "":
			lw -= UiKit.SANS_R.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0
		var label := str(row["label"])
		var fs := ROW_SIZE
		while fs > 12 and UiKit.SANS_R.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lw:
			fs -= 1
		draw_string(UiKit.SANS if kind == "service" else UiKit.SANS_R, Vector2(rr.position.x + 30.0, base_y), label,
			HORIZONTAL_ALIGNMENT_LEFT, lw, fs, col)
		if right != "":
			var rw := UiKit.SANS_R.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(UiKit.SANS_R, Vector2(rr.end.x - rw - 8.0, base_y), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				UiKit.BONE_DIM if kind == "oath" else (UiKit.AMBER if not bool(row.get("off", false)) else UiKit.BONE_DIM))
		if kind == "record":
			var place := str(row.get("place", ""))
			var pw := UiKit.SANS_R.get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(UiKit.SANS_R, Vector2(rr.end.x - pw - 8.0, base_y), place, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	_draw_gear_extra()


## 보관함 칸(10 × 8) + 마우스 올린 장비 카드. 대장간에선 올린(또는 고른) 장비 카드를 창 오른쪽에.
func _draw_gear_extra() -> void:
	var screen := Rect2(-position, get_viewport_rect().size) if is_inside_tree() else Rect2(0, 0, 1600, 900)
	if _mode == "stash":
		var n := int((world.data.balance.get("gear", {}) as Dictionary).get("stash_size", 80))
		var hov_j := -1
		for j in n:
			var r := _stash_rect(j)
			draw_rect(r, Color(0.05, 0.05, 0.055, 0.95))
			draw_rect(r, Color(UiKit.ALLOY_DIM, 0.6), false, 1.0)
			if j < world.stash.size():
				var it: Dictionary = world.stash[j]
				var col := Gear.grade_color(int(it.get("grade", 1)))
				draw_rect(r.grow(-2.0), Color(col, 0.12 + 0.04 * float(it.get("grade", 1))))
				var glyph := str(it.get("kind", it.get("slot", "")))
				if not InfoWindow.GLYPH_ORDER.has(glyph):
					glyph = str(it.get("slot", "helm"))
				var gi := maxi(InfoWindow.GLYPH_ORDER.find(glyph), 0)
				draw_texture_rect_region(InfoWindow.GLYPHS, r.grow(-4.0), Rect2(float(gi % 4) * 128.0, floorf(float(gi) / 4.0) * 128.0, 128.0, 128.0),
					Color(col.lightened(0.25), 0.95))
				draw_rect(r.grow(-1.0), Color(col, 0.9), false, 1.0)
				if r.has_point(_mouse):
					hov_j = j
					draw_rect(r, Color(1.0, 0.85, 0.55, 0.8), false, 1.5)
		var cnt := "%d / %d" % [world.stash.size(), n]
		var cw := UiKit.SANS_R.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(UiKit.SANS_R, Vector2(W - PAD - cw, _rows_top - 18.0), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
		if hov_j >= 0:
			var it: Dictionary = world.stash[hov_j]
			var g := world.player.growth
			var cmp: Variant = g.equip.get(g.equip_key_for(it), {}) if g.can_equip(it) else null
			ItemCard.draw_pair(self, _stash_rect(hov_j), screen, world, it, cmp, "왼쪽 누름 · 짐으로 꺼내기", Rect2(Vector2.ZERO, size))
	elif _mode == "forge":
		var where := ""
		if _hover >= 0 and _hover < _rows.size() and str(_rows[_hover]["kind"]) == "fitem":
			where = str(_rows[_hover]["id"])
		elif _sel != "":
			where = _sel
		if where != "":
			var it := world.gear_at(where)
			if not it.is_empty():
				var rs := ItemCard.rows(world, it, null)
				ItemCard.draw(self, Vector2(W + 10.0, 0.0), rs, int(it.get("grade", 1)))


## 머리 오른쪽: 가진 빛 조각(시설 모드에서만) + 세라 창은 야영지 빛 단계 · 맹세 칸.
func _draw_purse() -> void:
	var g := world.player.growth
	var s1 := "빛 조각 %d" % g.shards
	var w1 := UiKit.SANS.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(UiKit.SANS, Vector2(W - PAD - w1, 60.0), s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.AMBER)
	var s2 := ""
	if _mode == "offer":
		s2 = "야영지 빛 %d / %d" % [g.camp_light(), (g.cfg.get("camp_light", []) as Array).size()]
	elif _mode == "oath":
		s2 = "맹세 불씨 %d / %d" % [g.oaths.size(), g.oath_slots()]
	if s2 != "":
		var w2 := UiKit.SANS_R.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(UiKit.SANS_R, Vector2(W - PAD - w2, 84.0), s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)


func _rule(y: float) -> void:
	var rw := W - PAD * 2.0
	var rh := float(UiKit.RULE.get_height()) / UiKit.ART_SCALE
	draw_texture_rect(UiKit.RULE, Rect2(PAD, y, rw, rh), false)
