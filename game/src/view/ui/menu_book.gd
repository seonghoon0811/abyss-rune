class_name MenuBook
extends Control
## 룬 고리 메뉴에서 여는 읽는 창(12-23): 기록 · 퀘스트 일지 · 맹세 · 등불 · 대심연 깊이 · 적·보스 · 유물·장비 · 탁본 모음.
## 룬 고리와 같은 결: 바탕은 GameMenu의 흐린 장면 그대로, 검은 네모 판·1px 테를 쓰지 않는다. 왼쪽 위 = 그 돌판과 이름,
## 왼쪽 = 갈래(글 + 마름모), 가운데 = 글 줄(제목 은빛 · 본문 밝은 뼛빛). 휠·Page Up/Down으로 넘김. Esc = 룬 고리로.
## 게임 자료만 읽는다(못 찾은 글의 제목은 알리지 않고 수만). 기록 내용 = src/sim/record_book.gd(이야기 스레드 g1.3.434~),
## 그 파일이 없는 판에서는 「아직 남긴 기록이 없다」만.

const RECORD_BOOK := "res://src/sim/record_book.gd"
const TABS := {
	"record": ["지나온 길", "그날의 조각", "찾은 글", "만난 사람"],
	"quest": ["지금 할 일", "부탁", "끝낸 일"],
	"oath": ["맹세"],
	"lantern": ["등불"],
	"depth": ["가 본 곳"],
	"foes": ["보스 · 네임드", "무리"],
	"relic": ["유물"],
	"rubbing": ["탁본"],
}
const SLOT_NAME := {"weapon": "무기", "offhand": "보조", "helm": "투구", "shoulder": "견갑", "chest": "상의", "gloves": "장갑",
	"pants": "하의", "boots": "장화", "amulet": "목걸이", "belt": "허리띠", "ring": "반지"}
const TITLE := Color(0.95, 0.93, 0.89)
const BODY := Color(0.93, 0.90, 0.84)
const META := Color(0.98, 0.80, 0.52)
const DIM := Color(0.74, 0.70, 0.64)

var id := ""
var tab := 0
var _world: World
var _menu: GameMenu
var _rows: Array[Dictionary] = []     ## {title, body, meta, head(곳 머리), dim}
var _scroll := 0.0
var _content_h := 0.0
var _tab_rects: Array[Rect2] = []
var _tab_hover := -1
var _body := Control.new()
var _k := 1.0
var _wash: GradientTexture2D


func setup(world: World, menu: GameMenu) -> void:
	_world = world
	_menu = menu
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_body.clip_contents = true
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.draw.connect(_draw_body)
	add_child(_body)


func open(what: String) -> void:
	id = what
	tab = 0
	visible = true
	_rebuild()


func close() -> void:
	visible = false
	id = ""


func _rebuild() -> void:
	_scroll = 0.0
	_rows = _rows_of(id, tab)
	queue_redraw()
	_body.queue_redraw()


# ---------------------------------------------------------------- 자료

func _rows_of(what: String, t: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _world == null:
		return out
	match what:
		"record":
			out = _record_rows(t)
		"quest":
			out = _quest_rows(t)
		"oath":
			out = _oath_rows()
		"lantern":
			out = _lantern_rows()
		"depth":
			out = _depth_rows()
		"foes":
			out = _foe_rows(t)
		"relic":
			out = _relic_rows()
		"rubbing":
			out = _rubbing_rows()
	return out


func _book() -> Script:
	return load(RECORD_BOOK) as Script if ResourceLoader.exists(RECORD_BOOK) else null


func _record_rows(t: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rb := _book()
	if rb == null:
		out.append({"title": "아직 남긴 기록이 없다", "dim": true})
		return out
	match t:
		0:
			for e: Dictionary in rb.call("journal", _world):
				out.append({"title": str(e["title"]), "body": str(e["text"]), "meta": "지금 하는 일" if bool(e["now"]) else ""})
			if out.is_empty():
				out.append({"title": "아직 걸어온 길이 없다", "dim": true})
		1:
			var ps: Array = rb.call("pieces", _world)
			var got := 0
			for p: Dictionary in ps:
				got += 1 if bool(p["got"]) else 0
			if ps.is_empty():
				out.append({"title": "아직 찾을 조각이 없다", "dim": true})
			else:
				out.append({"title": "그날의 조각", "meta": "%d / %d" % [got, ps.size()], "head": true})
			for p: Dictionary in ps:
				if bool(p["got"]):
					var body := str(p["text"]) + ("\n" + str(p["side"]) if str(p["side"]) != "" else "")
					out.append({"title": str(p["title"]), "body": body})
				else:
					out.append({"title": "찾지 못한 조각", "dim": true})
		2:
			var places: Array = rb.call("places", _world)
			if places.is_empty():
				out.append({"title": "아직 찾은 글이 없다", "dim": true})
			for g: Dictionary in places:
				out.append({"title": str(g["name"]), "meta": "%d / %d" % [int(g["got"]), int(g["total"])], "head": true})
				for x: Dictionary in g["texts"]:
					out.append({"title": str(x["title"]), "body": str(x["text"])})
		3:
			for p: Dictionary in rb.call("people", _world):
				out.append({"title": str(p["name"]), "body": str(p["title"])})
			if out.is_empty():
				out.append({"title": "아직 말을 나눈 사람이 없다", "dim": true})
	return out


func _quest_rows(t: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var q := _world.quests
	var qs: Dictionary = q.cfg.get("quests", {})
	match t:
		0:
			if q.cur != "" and qs.has(q.cur):
				out.append({"title": str(qs[q.cur].get("title", "")), "body": q.todo(), "meta": "지금 하는 일"})
			else:
				out.append({"title": "지금 맡은 일이 없다", "dim": true})
		1:
			for f: Dictionary in q.favor_list():
				out.append({"title": str(f["title"]), "body": str(f["text"]), "meta": "돌아가 알리기" if bool(f["ready"]) else ""})
			if out.is_empty():
				out.append({"title": "맡은 부탁이 없다", "dim": true})
		2:
			var order: Array = q.cfg.get("order", [])
			for i in range(order.size() - 1, -1, -1):
				var qid := str(order[i])
				if q.done.has(qid) and qs.has(qid):
					out.append({"title": str(qs[qid].get("title", "")), "meta": "끝냄"})
			if out.is_empty():
				out.append({"title": "아직 끝낸 일이 없다", "dim": true})
	return out


func _oath_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := _world.player.growth
	var all: Dictionary = g.cfg.get("oaths", {})
	out.append({"title": "켠 맹세", "meta": "%d / %d" % [g.oaths.size(), g.oath_slots()], "head": true,
		"body": "맹세는 잿불 야영지의 세라에게서 켜고 끈다."})
	for oid: String in all:
		if oid.begins_with("_"):
			continue
		var o: Dictionary = all[oid]
		var on := g.oaths.has(oid)
		out.append({"title": str(o.get("name", oid)), "body": str(o.get("desc", "")), "meta": "켜짐" if on else "", "dim": not on})
	return out


## 등불 = 룬 열두 개 × 세 단(12-23 17:51 성훈 님 확정 「룬 하나로 합치기」). 단마다 효과는 지금 게임의 패시브 큰 칸(balance passive.nodes)을
## 그대로 쓰고, 켜졌는지는 Growth.tree_on. 룬 얻기·빛 붓기 규칙이 들어오면 켜짐 판정만 바꾼다.
const LANTERN_RUNES := [
	["폭발", ["str.burst1", "str.burst2", "str.burst3"]],
	["휩쓸기", ["str.wide_last", "str.crowd", "int.variety"]],
	["질풍", ["agi.after_dodge", "agi.kill_dodge", "str.spree"]],
	["연쇄", ["agi.arc1", "agi.arc2", "agi.free_recast"]],
	["버팀", ["vit.thick_skin", "vit.last_stand", "vit.cheat_death"]],
	["사냥", ["str.broken", "str.big_game", "agi.far_crit"]],
	["되받기", ["vit.push_back", "vit.steady", "vit.life_power"]],
	["숨등", ["vit.lamp_heal", "vit.lamp_fire", "vit.lamp_power"]],
	["메아리", ["str.aftershock", "str.echo_last", "int.third_twice"]],
	["깨움", ["int.auto_jump", "int.auto_color", ""]],
	["칼바람", ["agi.dodge_cut", "agi.dodge2", "agi.dodge_storm"]],
	["룬빛", ["int.refill", "int.full_light", "int.empty_burst"]],
]


func _lantern_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := _world.player.growth
	var nodes: Dictionary = g.tree_cfg.get("nodes", {})
	var lit_all := 0
	var rows: Array[Dictionary] = []
	for rn: Array in LANTERN_RUNES:
		var lit := 0
		var lines: PackedStringArray = []
		for i in 3:
			var nid: String = rn[1][i]
			var nd: Dictionary = nodes.get(nid, {})
			var on := nid != "" and g.tree_on(nid)
			lit += 1 if on else 0
			var nm := str(nd.get("name", "")) if not nd.is_empty() else "아직 새겨지지 않음"
			var tx := str(nd.get("text", ""))
			lines.append("%s %d단  %s%s" % ["◆" if on else "◇", i + 1, nm, ("  —  " + tx) if tx != "" else ""])
		lit_all += lit
		rows.append({"title": "%s의 룬" % rn[0], "meta": "%d / 3" % lit, "body": "\n".join(lines), "dim": lit == 0})
	out.append({"title": "켜진 빛", "meta": "%d / %d" % [lit_all, LANTERN_RUNES.size() * 3], "head": true,
		"body": "룬을 얻어 등불에 걸고, 모은 빛을 부어 한 단씩 켠다. 야영지에서는 거저 다시 건다."})
	out.append_array(rows)
	return out


func _depth_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := FileAccess.open("res://data/world.json", FileAccess.READ)
	var wd: Dictionary = JSON.parse_string(f.get_as_text()) if f != null else {}
	for ly: Dictionary in wd.get("layers", []):
		var lid := str(ly["id"])
		var seen: Array[String] = []
		var total := 0
		for n: Dictionary in wd.get("nodes", []):
			if str(n.get("layer", "")) != lid or str(n.get("kind", "")) == "entrance" or bool(n.get("hidden", false)):
				continue
			total += 1
			var maps: Array = [n.get("map", "")] + (n.get("sheets", []) as Array)
			for m: Variant in maps:
				if str(m) != "" and _world.visited.has(str(m)):
					seen.append(str(n["name"]) + ("  Lv " + str(n["lv"]) if n.has("lv") else ""))
					break
		if bool(ly.get("locked", false)) or seen.is_empty():
			out.append({"title": str(ly["name"]) if not bool(ly.get("locked", false)) else "대심연", "meta": "아직 닿지 않음", "head": true, "dim": true})
			continue
		out.append({"title": str(ly["name"]), "meta": "%d / %d" % [seen.size(), total], "head": true})
		for s: String in seen:
			out.append({"title": s})
	return out


func _foe_rows(t: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := _world.player.growth
	var kinds: Dictionary = _world.data.balance.get("enemies", {})
	for key: String in g.foes:
		var r: Dictionary = g.foes[key]
		var big := str(r["rank"]) in ["named", "boss"]
		if big != (t == 0):
			continue
		var kn := str((kinds.get(str(r["kind"]), {}) as Dictionary).get("name", r["kind"]))
		var title := str(r["name"]) if big and str(r["name"]) != "" else kn
		out.append({"title": title, "body": (("보스" if str(r["rank"]) == "boss" else "네임드") + " · " + kn) if big else "",
			"meta": "쓰러뜨림 %d" % int(r["n"])})
	if out.is_empty():
		out.append({"title": "아직 쓰러뜨린 %s 없다" % ("보스나 네임드가" if t == 0 else "적이"), "dim": true})
	return out


func _relic_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := _world.player.growth
	var total := 0
	for cls: Variant in (_world.data.balance.get("gear", {}) as Dictionary).get("uniques", {}).values():
		total += (cls as Array).size() if cls is Array else 0
	out.append({"title": "손에 넣은 유물", "meta": "%d / %d" % [g.relics.size(), total] if total > 0 else "%d" % g.relics.size(), "head": true})
	for rid: String in g.relics:
		var r: Dictionary = g.relics[rid]
		out.append({"title": str(r["name"]), "meta": str(SLOT_NAME.get(str(r["slot"]), r["slot"]))})
	if g.relics.is_empty():
		out.append({"title": "아직 손에 넣은 유물이 없다", "dim": true})
	return out


func _rubbing_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rb := _book()
	var total := 0
	for key: String in ((_world.data.get("records") as Dictionary).get("texts", {}) as Dictionary) if rb != null and _world.data.get("records") is Dictionary else {}:
		total += 1 if key.contains("stele") else 0
	var got: Array[Dictionary] = []
	if rb != null:
		for x: Dictionary in rb.call("newest", _world):
			if str(x["key"]).contains("stele"):
				got.append(x)
	out.append({"title": "뜬 탁본", "meta": "%d / %d" % [got.size(), total], "head": true})
	for x: Dictionary in got:
		out.append({"title": str(x["title"]), "body": str(x["text"]), "meta": str(x.get("place", ""))})
	if got.is_empty():
		out.append({"title": "아직 뜬 탁본이 없다", "dim": true})
	return out


# ---------------------------------------------------------------- 그리기

func _ring_item() -> Array:
	for it: Array in GameMenu.RING:
		if str(it[0]) == id:
			return it
	return ["", "", "", 0, ""]


func _body_rect() -> Rect2:
	return Rect2(Vector2(470, 200) * _k, Vector2(960, 620) * _k)


func _draw() -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
	_k = minf(vs.x / 1600.0, vs.y / 900.0)
	var it := _ring_item()
	var gcol: Color = GameMenu.GROUPS[int(it[3])][2]
	# 머리: 돌판 + 이름 + 묶음
	var tex: Texture2D = load("res://assets/ui/menu_rune/%s_on.png" % id) if id != "" else null
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2(110, 52) * _k, Vector2(150, 150) * _k), false)
	var f := UiKit.serif()
	_text(f, Vector2(270, 112) * _k, "  ".join(str(GameMenu.GROUPS[int(it[3])][0]).split("")), int(14 * _k), META)
	_text(f, Vector2(268, 160) * _k, str(it[1]), int(46 * _k), TITLE, true)
	# 갈래
	_tab_rects.clear()
	var tabs: Array = TABS.get(id, [])
	for i in tabs.size():
		var r := Rect2(Vector2(150, 260 + i * 56) * _k, Vector2(260, 44) * _k)
		_tab_rects.append(r)
		var on := i == tab
		var c := TITLE if on else (BODY if i == _tab_hover else DIM)
		if on:
			var d := 5.0 * _k
			var m := Vector2(r.position.x - 18 * _k, r.get_center().y - 4 * _k)
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0), m + Vector2(0, d), m + Vector2(-d, 0)]), gcol)
		_text(f, Vector2(r.position.x, r.get_center().y + 4 * _k), str(tabs[i]), int((24 if on else 21) * _k), c, on)
	# 글 자리 뒤 밝은 잿빛 번짐(12-23 「너무 어두워」: 검은 그늘 대신 바탕을 밝혀 읽히게, 테 없음)
	var br := _body_rect()
	if _wash == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0.86, 0.78, 0.66, 0.22))
		gr.set_color(1, Color(0.86, 0.78, 0.66, 0.0))
		_wash = GradientTexture2D.new()
		_wash.gradient = gr
		_wash.fill = GradientTexture2D.FILL_RADIAL
		_wash.fill_from = Vector2(0.5, 0.5)
		_wash.fill_to = Vector2(1.0, 0.5)
		_wash.width = 256
		_wash.height = 256
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.78, 0.70, 0.60, 0.10))
	draw_texture_rect(_wash, br.grow_individual(br.size.x * 0.25, br.size.y * 0.30, br.size.x * 0.25, br.size.y * 0.30), false)
	var tw := Rect2(Vector2(40, 40) * _k, Vector2(480, 760) * _k)
	draw_texture_rect(_wash, tw.grow(60 * _k), false, Color(gcol.lerp(Color.WHITE, 0.6), 0.7))
	_body.position = br.position
	_body.size = br.size
	_body.queue_redraw()
	# 아래 안내
	UiKit.draw_keycap(self, Vector2(br.position.x + 14 * _k, vs.y - 52 * _k), "Esc", int(11 * _k), true)
	_text(UiKit.SANS_R, Vector2(br.position.x + 38 * _k, vs.y - 46 * _k), "메뉴로   ·   휠로 넘기기", int(15 * _k), DIM)
	if _content_h > br.size.y:
		var k := clampf(_scroll / (_content_h - br.size.y), 0.0, 1.0)
		var bar := Rect2(Vector2(br.end.x + 22 * _k, br.position.y), Vector2(3 * _k, br.size.y))
		draw_rect(bar, Color(1, 1, 1, 0.08))
		var hh := bar.size.y * br.size.y / _content_h
		draw_rect(Rect2(bar.position + Vector2(0, (bar.size.y - hh) * k), Vector2(bar.size.x, hh)), Color(gcol, 0.8))


func _text(f: Font, at: Vector2, t: String, px: int, c: Color, shadow := false, ci: CanvasItem = null) -> void:
	var on: CanvasItem = ci if ci != null else self
	if shadow:
		on.draw_string(f, at + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.85))
	UiProbe.ds(on, f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _draw_body() -> void:
	var w := _body.size.x
	var f := UiKit.serif()
	var y := -_scroll
	var gcol: Color = GameMenu.GROUPS[int(_ring_item()[3])][2]
	for r: Dictionary in _rows:
		var head := bool(r.get("head", false))
		var dim := bool(r.get("dim", false))
		var tp := int((28 if head else 24) * _k)
		y += tp + 4 * _k
		_text(f, Vector2(0, y), str(r.get("title", "")), tp, (DIM if dim else (TITLE if not head else Color(gcol.lerp(TITLE, 0.55)))), true, _body)
		var meta := str(r.get("meta", ""))
		if meta != "":
			var mw := UiKit.SANS.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * _k)).x
			_text(UiKit.SANS, Vector2(w - mw - 4 * _k, y - 2 * _k), meta, int(17 * _k), META, false, _body)
		var body := str(r.get("body", ""))
		if body != "":
			y += 10 * _k
			for para: String in body.split("\n"):
				if para == "":
					y += 10 * _k
					continue
				for line: String in UiKit.wrap_words(para, UiKit.SANS_R, int(19 * _k), w - 40 * _k):
					y += 30 * _k
					_text(UiKit.SANS_R, Vector2(2 * _k, y), line, int(19 * _k), DIM if dim else BODY, false, _body)
		y += (22 if head else 18) * _k
		if head:
			_body.draw_line(Vector2(0, y - 10 * _k), Vector2(w, y - 10 * _k), Color(META, 0.35), 1.0)
	_content_h = y + _scroll + 20 * _k


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p := (event as InputEventMouseMotion).position
		var h := -1
		for i in _tab_rects.size():
			if _tab_rects[i].has_point(p):
				h = i
		if h != _tab_hover:
			_tab_hover = h
			queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		accept_event()
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_by(-80.0 * _k)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_by(80.0 * _k)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			for i in _tab_rects.size():
				if _tab_rects[i].has_point(mb.position) and i != tab:
					tab = i
					_rebuild()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not (event as InputEventKey).pressed:
		return
	var kc := (event as InputEventKey).keycode
	if kc == KEY_PAGEDOWN or kc == KEY_DOWN:
		scroll_by(_body.size.y * (0.85 if kc == KEY_PAGEDOWN else 0.15))
	elif kc == KEY_PAGEUP or kc == KEY_UP:
		scroll_by(-_body.size.y * (0.85 if kc == KEY_PAGEUP else 0.15))
	elif kc == KEY_TAB:
		var n: int = (TABS.get(id, []) as Array).size()
		if n > 1:
			tab = (tab + 1) % n
			_rebuild()
	else:
		return
	get_viewport().set_input_as_handled()


func scroll_by(d: float) -> void:
	_scroll = clampf(_scroll + d, 0.0, maxf(_content_h - _body.size.y, 0.0))
	_body.queue_redraw()
	queue_redraw()
