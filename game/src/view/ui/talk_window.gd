class_name TalkWindow
extends Control
## 야영지 사람과 말 걸기 창(NPC 상호작용 기준서 v1 5장). POE2식 화면 왼쪽 창 — 게임은 멈추지 않는다(디아블로4·POE2 모두 같음).
## 위에서부터: 이름(워헤이븐 금빛) · 칭호 · 말(인사말 → 고른 화제의 답) · 시설 단추(호박빛) · 이야기 화제(새 것은 ◆) · 작별.
## 규칙(누구와 말하나·읽은 화제·조건)은 World·NpcTalk가 갖고, 이 창은 그리고 고른 것을 World에 알리기만 한다.
## 닫힘: 작별·Esc(main)·이동/공격/스킬 누름·6m 넘게 멀어짐(Interacts) → World.end_talk → 소식 npc_talk_end → Hud가 close.
##
## 시설: 규칙이 있는 것만 단추를 단다(보여주기용 빈 단추 금지). 지금 = 해독가 「읽은 기록」. 잿불 바치기·맹세·물건 사기는
## 성장(Growth)이 들어오는 판에 단다 — available()이 그 규칙이 있는지 본다.

const W := 470.0
const PAD := 30.0
const ROW_H := 34.0
const BODY_SIZE := 18
const ROW_SIZE := 16
const BODY_LINES_MAX := 8
const SERVICE_NAMES := {"offer": "잿불 바치기", "oath": "맹세", "shop": "물건 보기", "records": "읽은 기록 다시 보기"}

var world: World
var who := ""
var _person: Dictionary = {}
var _body := ""            ## 지금 말 칸 글
var _sel := ""             ## 고른 화제 id(강조)
var _mode := "talk"        ## talk = 화제 목록 · records = 읽은 기록 목록
var _rows: Array[Dictionary] = []   ## {kind: service|topic|record|back|bye, id, label, seen}
var _hover := -1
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
		"offer", "oath", "shop":
			return "growth" in world.player   # 성장(Growth)이 들어오면 — 그 판에서 창을 같이 단다
	return false


func _rebuild() -> void:
	_rows.clear()
	if _mode == "records":
		for r in _records():
			_rows.append({"kind": "record", "id": r["key"], "label": r["title"], "seen": r["key"] == _sel, "place": r["place"]})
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
	var vs := get_viewport_rect().size
	var body_h := float(maxi(_body_lines.size(), 2)) * (BODY_SIZE + 9.0)
	_rows_top = 112.0 + body_h + 26.0
	var h := _rows_top + _rows.size() * ROW_H + 26.0
	position = Vector2(22.0, 58.0)
	size = Vector2(W, minf(h, vs.y - 58.0 - 190.0))


func tick() -> void:
	if visible:
		_layout()


func _row_rect(i: int) -> Rect2:
	return Rect2(PAD - 8.0, _rows_top + i * ROW_H, W - PAD * 2.0 + 16.0, ROW_H - 2.0)


func _row_at(p: Vector2) -> int:
	for i in _rows.size():
		if _row_rect(i).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _row_at((event as InputEventMouseMotion).position)
		if h != _hover:
			_hover = h
			queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()   # 창 위 누르기·휠은 게임으로 넘기지 않는다(뒤 땅으로 걸어가지 않게)
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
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
		"back":
			_mode = "talk"
			_sel = ""
			_body = NpcTalk.greet(_person, world, who)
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
		var picked := kind in ["topic", "record"] and str(row["id"]) == _sel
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
			"back", "bye":
				col = UiKit.BONE_DIM
		if hot:
			col = col.lightened(0.25)
		var base_y := rr.position.y + ROW_H * 0.5 + ROW_SIZE * 0.36
		if mark != "":
			draw_string(UiKit.SANS, Vector2(rr.position.x + 10.0, base_y), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				UiKit.AMBER if kind != "record" else col)
		draw_string(UiKit.SANS if kind == "service" else UiKit.SANS_R, Vector2(rr.position.x + 30.0, base_y), str(row["label"]),
			HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 40.0, ROW_SIZE, col)
		if kind == "record":
			var place := str(row.get("place", ""))
			var pw := UiKit.SANS_R.get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(UiKit.SANS_R, Vector2(rr.end.x - pw - 8.0, base_y), place, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)


func _rule(y: float) -> void:
	var rw := W - PAD * 2.0
	var rh := float(UiKit.RULE.get_height()) / UiKit.ART_SCALE
	draw_texture_rect(UiKit.RULE, Rect2(PAD, y, rw, rh), false)
