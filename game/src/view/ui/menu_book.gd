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
const SLOT_NAME := {"weapon": "무기", "armor": "상의", "greatsword": "무기", "bow": "무기", "staff": "무기", "lamp": "숨등 심지", "offhand": "보조", "helm": "투구", "shoulder": "견갑", "chest": "상의", "gloves": "장갑",
	"pants": "하의", "boots": "장화", "amulet": "목걸이", "belt": "허리띠", "ring": "반지"}
const RELIC_ART := {"helm": "helm", "chest": "armor", "armor": "armor", "shoulder": "armor", "pants": "boots", "belt": "amulet", "offhand": "greatsword", "greatsword": "greatsword", "bow": "bow", "staff": "staff", "gloves": "gloves", "boots": "boots", "amulet": "amulet", "ring": "ring", "weapon": "greatsword"}
const PANE: Texture2D = preload("res://assets/ui/pane/book.png")   ## 읽는 창 판 1480×840(tools/ui/bake_panel_v2.py panel:1480:840:72)
const TITLE := Color(0.95, 0.93, 0.89)
const BODY := Color(0.96, 0.94, 0.89)
const META := Color(0.98, 0.80, 0.52)
const DIM := Color(0.82, 0.79, 0.74)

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
var _cards: Array = []        ## [Rect2(화면 좌표), 고름 번호] — 카드 줄(적 생김새·등불 룬 돌)
var _mouse_body := Vector2(-1e6, -1e6)
var _pick := 0                ## 등불: 고른 룬
var _tex_cache := {}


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
	_pick = 0
	visible = true
	if what == "record":   # 첫 갈래가 비었으면 글이 있는 갈래부터(빈 첫 화면이 고장처럼 보임 — 12-23)
		for t in (TABS["record"] as Array).size():
			var rs := _rows_of(what, t)
			if not (rs.size() == 1 and bool(rs[0].get("dim", false))):
				tab = t
				break
	_rebuild()


func close() -> void:
	visible = false
	id = ""


func _rebuild() -> void:
	_pick = 0
	_scroll = 0.0
	_content_h = 0.0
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
		0:   # 지금 일 = 왼쪽 큰 카드(할 일 차례·보상·맡긴 사람) + 오른쪽 이야기 줄기 길(12-23 3판: 넓게 빈 가운데·「아직 모르는 일」 여섯 줄 없앰)
			out.append({"quest_page": true})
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
	var g := _world.player.growth
	var all: Dictionary = g.cfg.get("oaths", {})
	var grid: Array = []
	var ids: Array[String] = []
	for oid: String in all:
		if not oid.begins_with("_"):
			ids.append(oid)
	var p := clampi(_pick, 0, maxi(ids.size() - 1, 0))
	var fe := {}
	for i in ids.size():
		var o: Dictionary = all[ids[i]]
		var on := g.oaths.has(ids[i])
		var tex := "res://assets/ui/oath_rune/%s_%s.png" % [ids[i], "on" if on else "off"]
		grid.append({"pick": i, "tex": tex, "title": str(o.get("name", ids[i])).trim_suffix("의 맹세"), "dim": not on})
		if i == p:
			fe = {"tex": tex, "title": str(o.get("name", ids[i])), "sub": "켜 둔 맹세" if on else "꺼짐",
				"body": str(o.get("desc", "")) + "\n맹세는 잿불 야영지의 세라에게서 켜고 끈다.", "img_h": 300}
	return [{"feature": fe, "grid": grid, "count_label": "켠 맹세", "count": "%d / %d" % [g.oaths.size(), g.oath_slots()],
		"cw": 130, "ch": 168, "img": 110}] as Array[Dictionary]


## 등불 = 룬 열두 개 × 세 단(12-23 17:51 성훈 님 확정 「룬 하나로 합치기」). 단마다 효과는 지금 게임의 패시브 큰 칸(balance passive.nodes)을
## 그대로 쓰고, 켜졌는지는 Growth.tree_on. 룬 얻기·빛 붓기 규칙이 들어오면 켜짐 판정만 바꾼다.
## g1.3.491: 아직 없는 규칙(룬 걸기·빛 붓기)을 되는 것처럼 적어 둔 글을 뺌(패시브 점을 쓰는 창도 없어 지금은 켤 수 없음). 규칙이 들어올 때 다시 쓴다.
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


const LANTERN_ART := ["burst", "sweep", "gust", "chain", "endure", "hunt", "riposte", "lamp", "echo", "awaken", "bladewind", "runelight"]


func _lantern_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := _world.player.growth
	var nodes: Dictionary = g.tree_cfg.get("nodes", {})
	var lit_all := 0
	var cards: Array = []
	var detail: Array[Dictionary] = []
	for ri in LANTERN_RUNES.size():
		var rn: Array = LANTERN_RUNES[ri]
		var lit := 0
		var tiers: Array[Dictionary] = []
		for i in 3:
			var nid: String = rn[1][i]
			var nd: Dictionary = nodes.get(nid, {})
			var on := nid != "" and g.tree_on(nid)
			lit += 1 if on else 0
			tiers.append({"title": "%d단  %s" % [i + 1, str(nd.get("name", "미획득"))], "body": str(nd.get("text", "")),
				"meta": "켜짐" if on else "", "dim": not on})
		lit_all += lit
		cards.append({"tex": "res://assets/ui/lantern_rune/%s_%s.png" % [LANTERN_ART[ri], "on" if lit > 0 else "off"],
			"title": str(rn[0]), "pips": lit, "dim": lit == 0, "pick": ri})
		if ri == _pick:
			detail.append({"title": "%s의 룬" % rn[0], "meta": "%d / 3" % lit, "head": true})
			detail.append_array(tiers)
	out.append({"title": "켜진 빛", "meta": "%d / %d" % [lit_all, LANTERN_RUNES.size() * 3], "head": true,
		"body": "룬을 켜는 방법은 아직 준비 중이다."})
	out.append({"cards": cards, "cw": 124, "ch": 160, "img": 104, "side_w": 400, "side": detail})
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
			out.append({"title": str(ly["name"]) if not bool(ly.get("locked", false)) else "대심연", "meta": "미발견", "head": true, "dim": true})
			continue
		out.append({"title": str(ly["name"]), "meta": "%d / %d" % [seen.size(), total], "head": true})
		for s: String in seen:
			out.append({"title": s})
	return out


func _foe_rows(t: int) -> Array[Dictionary]:
	var g := _world.player.growth
	var kinds: Dictionary = _world.data.balance.get("enemies", {})
	var named: Dictionary = (_world.data.balance.get("named", {}) as Dictionary).get("foes", {})
	var list: Array[Dictionary] = []   ## {tex, title, sub, body, seen, n}
	var seen_named := {}
	var seen_kind := {}
	for key: String in g.foes:
		var r: Dictionary = g.foes[key]
		var big := str(r["rank"]) in ["named", "boss"]
		if big != (t == 0):
			continue
		var kc: Dictionary = kinds.get(str(r["kind"]), {})
		var nid := str(r.get("nid", ""))
		if nid == "":   # 옛 저장(이름만): 이름으로 찾음
			for k2: String in named:
				if str(named[k2]["name"]) == str(r["name"]):
					nid = k2
		var title := str(r["name"]) if big and str(r["name"]) != "" else str(kc.get("name", r["kind"]))
		var rank := str({"boss": "보스", "named": "네임드", "elite": "정예"}.get(str(r["rank"]), ""))
		var quote := ""
		if nid != "":
			seen_named[nid] = true
			quote = str((named[nid].get("lines", {}) as Dictionary).get("spot", ""))
		seen_kind[str(r["kind"])] = true
		list.append({"tex": "res://assets/ui/foes/%s.png" % (("n_" + nid) if nid != "" else str(r["kind"])), "title": title,
			"sub": ((rank + "  ·  ") if rank != "" else "") + "쓰러뜨림 %d" % int(r["n"]), "body": ("「%s」" % quote) if quote != "" else "",
			"seen": true})
	# 아직 못 만난 것 = 그림자 자리
	if t == 0:
		for nid: String in named:
			if not seen_named.has(nid):
				list.append({"tex": "res://assets/ui/foes/n_%s.png" % nid, "seen": false})
		for k: String in kinds:
			if not k.begins_with("_") and bool((kinds[k] as Dictionary).get("boss_body", false)) and not seen_kind.has(k):
				list.append({"tex": "res://assets/ui/foes/%s.png" % k, "seen": false})
	else:
		for k: String in kinds:
			if k.begins_with("_") or k == "dummy" or bool((kinds[k] as Dictionary).get("boss_body", false)) or seen_kind.has(k):
				continue
			list.append({"tex": "res://assets/ui/foes/%s.png" % k, "seen": false})
	return _codex(list, "쓰러뜨린 " + ("보스 · 네임드" if t == 0 else "적"), "아직 만나지 못했다")


## 도감 모음(적·유물 공용): 고른 것 크게 + 모두(못 만난 것 그림자).
func _codex(list: Array[Dictionary], label: String, unseen: String) -> Array[Dictionary]:
	var n_seen := 0
	var grid: Array = []
	for i in list.size():
		var e: Dictionary = list[i]
		var c := {"pick": i}
		if e.has("tex"):
			c["tex"] = e["tex"]
		if e.has("item"):
			c["item"] = e["item"]
		if bool(e["seen"]):
			n_seen += 1
			c["title"] = e["title"]
		else:
			c["title"] = "?"
			c["shadow"] = true
			c["dim"] = true
		grid.append(c)
	var p := clampi(_pick, 0, maxi(list.size() - 1, 0))
	var fe := {}
	if not list.is_empty():
		var e: Dictionary = list[p]
		fe = e.duplicate()
		if not bool(e["seen"]):
			fe["shadow"] = true
			fe["title"] = "?"
			fe["sub"] = unseen
			fe["body"] = ""
	return [{"feature": fe, "grid": grid, "count_label": label, "count": "%d / %d" % [n_seen, list.size()]}] as Array[Dictionary]


func _relic_rows() -> Array[Dictionary]:
	var g := _world.player.growth
	var list: Array[Dictionary] = []
	var seen: Array[Dictionary] = []
	for cls: String in (_world.data.balance.get("gear", {}) as Dictionary).get("uniques", {}):
		var arr: Variant = _world.data.balance["gear"]["uniques"][cls]
		if not (arr is Array):
			continue
		for u: Dictionary in arr:
			var got := g.relics.has(str(u["id"]))
			var e := {"item": str(RELIC_ART.get(str(u.get("slot", "")), "ring")), "seen": got, "title": str(u["name"]),
				"sub": str(SLOT_NAME.get(str(u.get("slot", "")), u.get("slot", ""))),
				"body": str(u.get("text", "")) + ("\n" + str(u["lore"]) if u.has("lore") else "")}
			(seen if got else list).append(e)
	seen.append_array(list)
	return _codex(seen, "손에 넣은 유물", "아직 손에 넣지 못했다")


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
	return Rect2(Vector2(392, 112) * _k, Vector2(1092, 708) * _k)


## 12-23 밤 2판(성훈 님 「모바일 중국산 양산겜 UI」): 화면 전체 민무늬 그라데이션·반투명 카드 버림 →
## 멈춘 게임 위 어둡게 + 구운 큰 판 한 장(돌 + 합금 테, assets/ui/pane/book.png) — 머리 띠에 문장 돌·이름,
## 왼쪽 파인 띠에 갈래, 오른쪽 본문. 카드는 돌 패(Pane.tip), 큰 그림은 판에 판 자리(Pane.well). 글 크기는 PC 창 결로 줄임.
func _draw() -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
	_k = minf(vs.x / 1600.0, vs.y / 900.0)
	if _wash == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		_wash = GradientTexture2D.new()
		_wash.gradient = gr
		_wash.fill = GradientTexture2D.FILL_RADIAL
		_wash.fill_from = Vector2(0.5, 0.5)
		_wash.fill_to = Vector2(1.0, 0.5)
		_wash.width = 256
		_wash.height = 256
	var it := _ring_item()
	var gcol: Color = GameMenu.GROUPS[int(it[3])][2]
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.015, 0.013, 0.012, 0.78))
	var o := Vector2((vs.x - 1600.0 * _k) * 0.5, (vs.y - 900.0 * _k) * 0.5)
	draw_texture_rect(PANE, Rect2(o + Vector2(60, 30) * _k, Vector2(1480, 840) * _k), false)
	# 머리 띠: 문장 돌 + 묶음 + 이름 · 오른쪽 안내
	var tex: Texture2D = load("res://assets/ui/menu_rune/%s_on.png" % id) if id != "" else null
	if tex != null:
		draw_texture_rect(tex, Rect2(o + Vector2(96, 44) * _k, Vector2(52, 52) * _k), false)
	var f := UiKit.serif()
	_text(f, o + Vector2(160, 80) * _k, str(GameMenu.GROUPS[int(it[3])][0]), int(14 * _k), gcol.lerp(TITLE, 0.4))
	var gw := f.get_string_size(str(GameMenu.GROUPS[int(it[3])][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * _k)).x
	_text(f, o + Vector2(160, 80) * _k + Vector2(gw + 12 * _k, 0), str(it[1]), int(28 * _k), Pane.GOLD, true)
	UiKit.draw_keycap(self, o + Vector2(1300, 70) * _k, "Esc", int(11 * _k), true)
	_text(UiKit.body(), o + Vector2(1324, 76) * _k, "메뉴로  ·  휠로 넘기기", int(14 * _k), DIM)
	# 왼쪽 갈래 띠(판에 파인 띠)
	var side := Rect2(o + Vector2(92, 116) * _k, Vector2(266, 700) * _k)
	draw_rect(side, Color(0, 0, 0, 0.22))
	draw_line(Vector2(side.end.x, side.position.y), side.end, Color(0, 0, 0, 0.5), 1.0)
	draw_line(Vector2(side.end.x + 1, side.position.y), side.end + Vector2(1, 0), Color(Pane.LINE, 0.3), 1.0)
	_tab_rects.clear()
	var tabs: Array = TABS.get(id, [])
	for i in tabs.size():
		var r := Rect2(o + Vector2(100, 126 + i * 48) * _k, Vector2(250, 42) * _k)
		_tab_rects.append(r)
		var on := i == tab
		var hov := i == _tab_hover
		if on:
			draw_rect(r, Color(1.0, 0.86, 0.6, 0.08))
			draw_rect(Rect2(r.position, Vector2(3 * _k, r.size.y)), gcol.lerp(Pane.GOLD, 0.5))
		elif hov:
			draw_rect(r, Color(1.0, 0.86, 0.6, 0.04))
		_text(f, Vector2(r.position.x + 18 * _k, r.get_center().y + 7 * _k), str(tabs[i]), int(19 * _k), Pane.GOLD if on else (BODY if hov else DIM), on)
		Pane.rule(self, Vector2(r.position.x + 8 * _k, r.end.y + 3 * _k), Vector2(r.end.x - 8 * _k, r.end.y + 3 * _k), false)
	var br := _body_rect()
	br.position += o
	_body.position = br.position
	_body.size = br.size
	_body.queue_redraw()
	if _content_h > br.size.y:
		var k := clampf(_scroll / (_content_h - br.size.y), 0.0, 1.0)
		var bar := Rect2(Vector2(br.end.x + 14 * _k, br.position.y), Vector2(6 * _k, br.size.y))
		draw_rect(bar, Color(0, 0, 0, 0.4))
		var hh := bar.size.y * br.size.y / _content_h
		draw_rect(Rect2(bar.position + Vector2(1, (bar.size.y - hh) * k), Vector2(bar.size.x - 2, hh)), Color(Pane.LINE, 0.9))


func _text(f: Font, at: Vector2, t: String, px: int, c: Color, shadow := false, ci: CanvasItem = null) -> void:
	var on: CanvasItem = ci if ci != null else self
	if shadow:
		on.draw_string(f, at + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.85))
	UiProbe.ds(on, f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _draw_body() -> void:
	var gcol: Color = GameMenu.GROUPS[int(_ring_item()[3])][2]
	_cards.clear()
	var y := _draw_rows(_rows, 0.0, -_scroll, _body.size.x, gcol)
	_content_h = y + _scroll + 20 * _k


## 글 줄들을 x에서 폭 w로. 돌려주는 값 = 다음 y.
func _draw_rows(rows: Array, x: float, y: float, w: float, gcol: Color) -> float:
	var f := UiKit.serif()
	for r: Dictionary in rows:
		if r.has("feature"):
			y = _draw_feature(r, x, y, w, gcol)
			continue
		if r.has("quest_page"):
			y = _draw_quest_page(x, y, w, gcol)
			continue
		if r.has("cards"):
			var sw := float(r.get("side_w", 0.0)) * _k
			var y0 := y + 14 * _k
			y = _draw_cards(r, y0, w - sw, gcol) + 18 * _k
			if sw > 0.0:   # 옆 칸(등불: 고른 룬의 세 단)
				y = maxf(y, _draw_rows(r.get("side", []), x + w - sw + 28 * _k, y0 - 6 * _k, sw - 28 * _k, gcol))
			continue
		var head := bool(r.get("head", false))
		var dim := bool(r.get("dim", false))
		var tp := int((22 if head else 20) * _k)
		y += tp + 4 * _k
		_text(f, Vector2(x, y), str(r.get("title", "")), tp, (DIM if dim else (TITLE if not head else Color(gcol.lerp(TITLE, 0.55)))), true, _body)
		var meta := str(r.get("meta", ""))
		if meta != "":
			var mw := UiKit.body_b().get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k)).x
			_text(UiKit.body_b(), Vector2(x + w - mw - 4 * _k, y - 2 * _k), meta, int(15 * _k), META, false, _body)
		var body := str(r.get("body", ""))
		if body != "":
			y += 10 * _k
			for para: String in body.split("\n"):
				if para == "":
					y += 10 * _k
					continue
				for line: String in UiKit.wrap_words(para, UiKit.body(), int(16 * _k), w - 40 * _k):
					y += 25 * _k
					_text(UiKit.body(), Vector2(x + 2 * _k, y), line, int(16 * _k), DIM if dim else BODY, false, _body)
		y += (22 if head else 18) * _k
		if head:
			Pane.rule(_body, Vector2(x, y - 10 * _k), Vector2(x + w, y - 10 * _k), false)
	return y


## 퀘스트 일지 첫 탭: 왼쪽 = 지금 일 카드(돌판), 오른쪽 = 이야기 줄기(지난 일 · 지금 · 남은 수).
func _draw_quest_page(x: float, y: float, w: float, gcol: Color) -> float:
	var q := _world.quests
	var qs: Dictionary = q.cfg.get("quests", {})
	var order: Array = q.cfg.get("order", [])
	var names: Dictionary = q.cfg.get("names", {})
	var k := _k
	var f := UiKit.serif()
	var lw := w * 0.6
	var y0 := y + 8 * k
	# ---- 왼쪽 카드
	var card := Rect2(x, y0, lw, 0)
	var cy := y0 + 34 * k
	if q.cur != "" and qs.has(q.cur):
		var cq: Dictionary = qs[q.cur]
		var who := str(names.get(str(cq.get("end", (cq.get("offer", {}) as Dictionary).get("who", ""))), ""))
		var steps: Array = cq.get("steps", [])
		var h := 34 * k + 30 * k + 36 * k + (26 * k if who != "" else 0.0) + 24 * k + float(steps.size()) * 40 * k + 30 * k + 56 * k + 20 * k
		card.size.y = h
		Pane.tip(_body, card)
		_text(UiKit.body_b(), Vector2(x + 30 * k, cy), "이야기  %d / %d" % [order.find(q.cur) + 1, order.size()], int(15 * k), gcol.lerp(TITLE, 0.35), false, _body)
		cy += 36 * k
		_text(f, Vector2(x + 30 * k, cy), str(cq.get("title", "")), int(30 * k), TITLE, true, _body)
		cy += 32 * k
		if who != "":
			_text(UiKit.body(), Vector2(x + 30 * k, cy), "알릴 사람 · " + who, int(15 * k), DIM, false, _body)
			cy += 26 * k
		Pane.rule(_body, Vector2(x + 30 * k, cy), Vector2(card.end.x - 30 * k, cy), false)
		cy += 34 * k
		for si in steps.size():
			var st: Dictionary = steps[si]
			var now := si == q.step
			var done := si < q.step
			var dc := Vector2(x + 40 * k, cy - 6 * k)
			var dr := 7.0 * k if now else 5.0 * k
			var dpts := PackedVector2Array([dc + Vector2(0, -dr), dc + Vector2(dr, 0), dc + Vector2(0, dr), dc + Vector2(-dr, 0)])
			if now:
				_body.draw_colored_polygon(dpts, gcol.lerp(Color.WHITE, 0.3))
			elif done:
				_body.draw_colored_polygon(dpts, Color(DIM, 0.6))
			else:
				dpts.append(dpts[0])
				_body.draw_polyline(dpts, Color(DIM, 0.6), 1.5, true)
			_text(UiKit.body_b() if now else UiKit.body(), Vector2(x + 60 * k, cy), str(st.get("text", "")), int((19 if now else 17) * k), TITLE if now else Color(DIM, 0.75 if done else 0.9), false, _body)
			var tag := "끝냄" if done else ("지금" if now else "")
			if tag != "":
				var tw := UiKit.body_b().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
				_text(UiKit.body_b(), Vector2(card.end.x - 30 * k - tw, cy - 1 * k), tag, int(14 * k), META if now else DIM, false, _body)
			cy += 40 * k
		cy += 6 * k
		Pane.rule(_body, Vector2(x + 30 * k, cy), Vector2(card.end.x - 30 * k, cy), false)
		cy += 40 * k
		_text(f, Vector2(x + 30 * k, cy), "보상", int(18 * k), DIM, false, _body)
		var px := x + 100 * k
		if int(cq.get("shards", 0)) > 0:
			Ash.mat(_body, Vector2(px + 16 * k, cy - 7 * k), 40 * k, "light")
			_text(UiKit.body_b(), Vector2(px + 38 * k, cy), "빛 조각 %d" % int(cq["shards"]), int(17 * k), TITLE, false, _body)
			px += 170 * k
		if int(cq.get("xp", 0)) > 0:
			_text(UiKit.body_b(), Vector2(px, cy), "경험치 %d" % int(cq["xp"]), int(17 * k), TITLE, false, _body)
	else:
		card.size.y = 120 * k
		Pane.tip(_body, card)
		_text(f, Vector2(x + 30 * k, y0 + 70 * k), "지금 맡은 일이 없다", int(22 * k), DIM, false, _body)
	var ly := card.end.y + 40 * k
	# 왼쪽 아래: 맡은 부탁(짧게) — 자세한 건 「부탁」 탭
	var favs := q.favor_list()
	_text(f, Vector2(x + 4 * k, ly), "맡은 부탁", int(20 * k), gcol.lerp(TITLE, 0.55), true, _body)
	_text(UiKit.body_b(), Vector2(x + lw - 40 * k, ly), "%d" % favs.size(), int(15 * k), META, false, _body)
	ly += 12 * k
	Pane.rule(_body, Vector2(x, ly), Vector2(x + lw, ly), false)
	ly += 34 * k
	if favs.is_empty():
		_text(UiKit.body(), Vector2(x + 4 * k, ly), "아직 맡은 부탁이 없다 · 마을 사람 머리 위 표시를 찾아 말을 걸면 생긴다", int(16 * k), DIM, false, _body)
		ly += 30 * k
	for fv: Dictionary in favs.slice(0, 4):
		_text(UiKit.body_b(), Vector2(x + 4 * k, ly), str(fv["title"]), int(17 * k), TITLE, false, _body)
		var tt := "돌아가 알리기" if bool(fv["ready"]) else str(fv["text"])
		var tw2 := UiKit.body().get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k)).x
		_text(UiKit.body(), Vector2(x + lw - tw2, ly), tt, int(15 * k), META if bool(fv["ready"]) else DIM, false, _body)
		ly += 32 * k
	# 왼쪽 맨 아래(12-23 3차 — 아래가 비어 있었음): 최근에 알게 된 것 = 새로 읽은 글 셋(자세한 건 「기록」)
	var news := RecordBook.newest(_world)
	ly += 34 * k
	_text(f, Vector2(x + 4 * k, ly), "최근에 알게 된 것", int(20 * k), gcol.lerp(TITLE, 0.55), true, _body)
	_text(UiKit.body_b(), Vector2(x + lw - 40 * k, ly), "%d" % news.size(), int(15 * k), META, false, _body)
	ly += 12 * k
	Pane.rule(_body, Vector2(x, ly), Vector2(x + lw, ly), false)
	ly += 34 * k
	if news.is_empty():
		_text(UiKit.body(), Vector2(x + 4 * k, ly), "비석 탁본·주검의 쪽지 같은 글을 읽으면 여기 남는다", int(16 * k), DIM, false, _body)
		ly += 30 * k
	for t: Dictionary in news.slice(0, 3):
		var ttl := str(t.get("title", ""))
		_text(UiKit.body_b(), Vector2(x + 4 * k, ly), ttl, int(17 * k), TITLE, false, _body)
		var pl := str(t.get("place", ""))
		if pl != "":
			var pw := UiKit.body().get_string_size(pl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k)).x
			_text(UiKit.body(), Vector2(x + lw - pw, ly), pl, int(15 * k), DIM, false, _body)
		var ex := UiKit.wrap_words(str(t.get("text", "")).replace("\n", " "), UiKit.body(), int(15 * k), lw - 30 * k)
		if ex.size() > 0:
			_text(UiKit.body(), Vector2(x + 4 * k, ly + 24 * k), ex[0] + ("…" if ex.size() > 1 else ""), int(15 * k), Color(DIM, 0.85), false, _body)
		ly += 58 * k
	# ---- 오른쪽: 이야기 줄기(세로 길)
	var rx := x + lw + 60 * k
	var ry := y0 + 30 * k
	_text(f, Vector2(rx, ry), "이야기 줄기", int(22 * k), gcol.lerp(TITLE, 0.55), true, _body)
	_text(UiKit.body_b(), Vector2(x + w - 50 * k, ry), "%d / %d" % [q.done.size(), order.size()], int(15 * k), META, false, _body)
	ry += 14 * k
	Pane.rule(_body, Vector2(rx, ry), Vector2(x + w, ry), false)
	ry += 40 * k
	var lx := rx + 14 * k
	var top := ry - 8 * k
	var n_seen := 0
	var n_hid := 0
	for qid: Variant in order:
		if qs.has(str(qid)):
			if q.done.has(str(qid)) or str(qid) == q.cur:
				n_seen += 1
			else:
				n_hid += 1
	var bot := ry + float(n_seen) * 46 * k + (22 * k if q.cur != "" else 0.0) + float(mini(n_hid, 6)) * 18 * k - 30 * k
	_body.draw_line(Vector2(lx, top), Vector2(lx, bot), Color(0.52, 0.5, 0.47, 0.45), 2.0 * k)   # 길 선(마디 밑에 먼저)
	var hidden := 0
	for qid: Variant in order:
		var id2 := str(qid)
		if not qs.has(id2):
			continue
		var done2 := q.done.has(id2)
		var now2 := id2 == q.cur
		if not done2 and not now2:
			hidden += 1
			continue
		var c := Vector2(lx, ry - 6 * k)
		var rr := 9.0 * k if now2 else 6.0 * k
		if now2:
			_body.draw_circle(c, rr + 5 * k, Color(gcol, 0.25))
		_body.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr, 0), c + Vector2(0, rr), c + Vector2(-rr, 0)]), gcol.lerp(Color.WHITE, 0.3) if now2 else Color(DIM, 0.7))
		_text(f if now2 else UiKit.body(), Vector2(lx + 26 * k, ry), str(qs[id2].get("title", "")), int((20 if now2 else 17) * k), TITLE if now2 else Color(DIM, 0.85), false, _body)
		if now2:
			_text(UiKit.body(), Vector2(lx + 26 * k, ry + 24 * k), q.todo(), int(15 * k), META, false, _body)
			ry += 22 * k
		ry += 46 * k
	if hidden > 0:   # 아직 모르는 일: 이름 없이 작은 마디들 + 수 한 줄
		for h2 in mini(hidden, 6):
			var c2 := Vector2(lx, ry - 6 * k + float(h2) * 18 * k)
			var pts := PackedVector2Array([c2 + Vector2(0, -4 * k), c2 + Vector2(4 * k, 0), c2 + Vector2(0, 4 * k), c2 + Vector2(-4 * k, 0), c2 + Vector2(0, -4 * k)])
			_body.draw_polyline(pts, Color(DIM, 0.4), 1.2, true)
		_text(UiKit.body(), Vector2(lx + 26 * k, ry), "아직 모르는 이야기 %d" % hidden, int(16 * k), Color(DIM, 0.7), false, _body)
		ry += float(mini(hidden, 6)) * 18 * k + 10 * k
	# 오른쪽 아래(12-23 3차 — 줄기 밑이 비어 있었음): 이야기에 얽힌 사람 = 만난 사람(누구에게 무엇을 알려야 하는지 찾기 쉽게)
	var ppl := RecordBook.people(_world)
	ry += 40 * k
	_text(f, Vector2(rx, ry), "만난 사람", int(20 * k), gcol.lerp(TITLE, 0.55), true, _body)
	_text(UiKit.body_b(), Vector2(x + w - 50 * k, ry), "%d" % ppl.size(), int(15 * k), META, false, _body)
	ry += 12 * k
	Pane.rule(_body, Vector2(rx, ry), Vector2(x + w, ry), false)
	ry += 34 * k
	if ppl.is_empty():
		_text(UiKit.body(), Vector2(rx + 4 * k, ry), "아직 말을 나눈 사람이 없다", int(16 * k), DIM, false, _body)
		ry += 30 * k
	var cur_who := ""
	if q.cur != "" and qs.has(q.cur):
		var cq2: Dictionary = qs[q.cur]
		cur_who = str(cq2.get("end", (cq2.get("offer", {}) as Dictionary).get("who", "")))
	for pp: Dictionary in ppl.slice(0, 8):
		var mine := str(pp["id"]) == cur_who
		if mine:   # 지금 이야기를 알릴 사람 = 잿불 마름모
			var dc2 := Vector2(rx + 8 * k, ry - 6 * k)
			_body.draw_colored_polygon(PackedVector2Array([dc2 + Vector2(0, -5 * k), dc2 + Vector2(5 * k, 0), dc2 + Vector2(0, 5 * k), dc2 + Vector2(-5 * k, 0)]), gcol.lerp(Color.WHITE, 0.3))
		_text(UiKit.body_b() if mine else UiKit.body(), Vector2(rx + 24 * k, ry), str(pp["name"]), int(17 * k), TITLE if mine else BODY, false, _body)
		var ttl2 := str(pp["title"])
		if ttl2 != "":
			var tw3 := UiKit.body().get_string_size(ttl2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k)).x
			_text(UiKit.body(), Vector2(x + w - tw3, ry), ttl2, int(15 * k), DIM, false, _body)
		ry += 32 * k
	return maxf(ly, ry) + 10 * k


## 크게 보기 + 모음판(도감·맹세): 왼쪽 = 고른 것 큰 그림과 글(넘겨도 제자리), 오른쪽 = 모두(못 만난 것은 그림자 자리).
func _draw_feature(r: Dictionary, x: float, y: float, w: float, gcol: Color) -> float:
	var fw := 380.0 * _k
	var fe: Dictionary = r["feature"]
	var fy := 0.0   # 왼쪽은 넘기지 않음
	var f := UiKit.serif()
	var ir := Rect2(Vector2(x, fy + 4 * _k), Vector2(fw - 30 * _k, float(fe.get("img_h", 400)) * _k))
	Pane.well(_body, ir.grow(8 * _k), 0)
	_body.draw_rect(ir.grow(2 * _k), Color(0.045, 0.042, 0.04, 0.9))
	_body.draw_texture_rect(_wash, ir.grow(-ir.size.x * 0.05), false, Color(gcol.lerp(Color.WHITE, 0.4), 0.16))
	if fe.has("tex"):
		var t := _tex(str(fe["tex"]))
		if t != null:
			var ts := t.get_size()
			var k := minf(ir.size.x / ts.x, ir.size.y / ts.y)
			var ds := ts * k
			_body.draw_texture_rect(t, Rect2(ir.position + Vector2((ir.size.x - ds.x) * 0.5, ir.size.y - ds.y), ds), false,
				Color(0.06, 0.055, 0.05, 0.9) if bool(fe.get("shadow", false)) else Color.WHITE)
	elif str(fe.get("item", "")) != "":
		Ash.item(_body, ir.grow(-ir.size.x * 0.12), str(fe["item"]), Color(0.06, 0.055, 0.05, 0.9) if bool(fe.get("shadow", false)) else Color.WHITE)
	var ty := ir.end.y + 44 * _k
	_text(f, Vector2(x, ty), str(fe.get("title", "")), int(25 * _k), Pane.GOLD, true, _body)
	if str(fe.get("sub", "")) != "":
		ty += 26 * _k
		_text(UiKit.body_b(), Vector2(x, ty), str(fe["sub"]), int(15 * _k), gcol.lerp(TITLE, 0.45), false, _body)
	for para: String in str(fe.get("body", "")).split("\n"):
		if para == "":
			continue
		ty += 8 * _k
		for line: String in UiKit.wrap_words(para, UiKit.body(), int(16 * _k), fw - 30 * _k):
			ty += 25 * _k
			_text(UiKit.body(), Vector2(x, ty), line, int(16 * _k), BODY, false, _body)
	# 오른쪽 모음판(넘김)
	var gx := x + fw + 10 * _k
	var gw := w - fw - 10 * _k
	var yy := y
	if str(r.get("count", "")) != "":
		yy += 30 * _k
		_text(f, Vector2(gx, yy), str(r.get("count_label", "")), int(19 * _k), Pane.GOLD, true, _body)
		var cw2 := UiKit.body_b().get_string_size(str(r["count"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k)).x
		_text(UiKit.body_b(), Vector2(gx + gw - cw2, yy), str(r["count"]), int(15 * _k), META, false, _body)
		Pane.rule(_body, Vector2(gx, yy + 9 * _k), Vector2(gx + gw, yy + 9 * _k), false)
		yy += 6 * _k
	var cr: Dictionary = {"cards": r["grid"], "cw": r.get("cw", 118), "ch": r.get("ch", 150), "img": r.get("img", 100)}
	var end := _draw_cards_at(cr, gx, yy + 8 * _k, gw, gcol)
	return maxf(end, ty + 30 * _k - _scroll * 0.0)


## 카드 줄: 그림(적 생김새·룬 돌·장비) + 이름 + 한 줄. 돌려주는 값 = 다음 y.
func _draw_cards(r: Dictionary, y0: float, w: float, gcol: Color) -> float:
	return _draw_cards_at(r, 0.0, y0, w, gcol)


func _draw_cards_at(r: Dictionary, x0b: float, y0: float, w: float, gcol: Color) -> float:
	var cards: Array = r["cards"]
	var cw := float(r.get("cw", 220)) * _k
	var ch := float(r.get("ch", 300)) * _k
	var im := float(r.get("img", 200)) * _k
	var gap := 10.0 * _k
	var cols := maxi(1, int((w + gap) / (cw + gap)))
	var x0 := x0b + (w - (cols * cw + (cols - 1) * gap)) * 0.5
	var f := UiKit.serif()
	for i in cards.size():
		var c: Dictionary = cards[i]
		var pos := Vector2(x0 + (i % cols) * (cw + gap), y0 + (i / cols) * (ch + gap))
		var cr := Rect2(pos, Vector2(cw, ch))
		var picked := c.has("pick") and int(c["pick"]) == _pick
		var hov := cr.has_point(_mouse_body)
		var dim := bool(c.get("dim", false))
		# 돌 패(얇은 합금 테) — 고른 것은 제 묶음 빛 테 + 안쪽 번짐, 올린 것은 밝은 테
		Pane.tip(_body, cr)
		if picked or hov:
			var gl := cr.grow(-cw * 0.12)
			_body.draw_texture_rect(_wash, gl, false, Color(gcol.lerp(Color.WHITE, 0.3), 0.45 if picked else 0.22))
			_body.draw_polyline(Ash.closed(Ash.chamfer(cr.grow(-2.0), 7.0)), gcol.lerp(Pane.GOLD, 0.4) if picked else Color(Pane.HOVER, 0.7), 1.6 if picked else 1.2, true)
		var ir := Rect2(pos + Vector2((cw - im) * 0.5, 10 * _k), Vector2(im, im * (1.25 if str(c.get("tex", "")).contains("/foes/") else 1.0)))
		ir.size.y = minf(ir.size.y, ch - 76 * _k)
		var mod := Color(1, 1, 1, 1) if not dim else Color(0.92, 0.9, 0.87, 1.0)
		if bool(c.get("shadow", false)):
			mod = Color(0.06, 0.055, 0.05, 0.85)
		if c.has("tex"):
			var t := _tex(str(c["tex"]))
			if t != null:
				var ts := t.get_size()
				var k := minf(ir.size.x / ts.x, ir.size.y / ts.y)
				var ds := ts * k
				_body.draw_texture_rect(t, Rect2(ir.position + Vector2((ir.size.x - ds.x) * 0.5, ir.size.y - ds.y), ds), false, mod)
		elif str(c.get("item", "")) != "":
			Ash.item(_body, ir, str(c["item"]), mod)
		var ty := pos.y + ch - (40 if c.has("pips") else 34) * _k
		var tp := int(17 * _k)
		var tw := f.get_string_size(str(c["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, tp).x
		var title := str(c["title"])
		if tw > cw - 8 * _k:   # 긴 이름은 조금 줄이고, 그래도 넘으면 끝을 「…」로
			tp = maxi(int(tp * (cw - 8 * _k) / tw), int(16 * _k))
			while title.length() > 2 and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tp).x > cw - 8 * _k:
				title = title.substr(0, title.length() - 2) + "…"
			tw = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tp).x
		_text(f, Vector2(pos.x + (cw - tw) * 0.5, ty), title, tp, DIM if dim else (Pane.GOLD if picked else TITLE), true, _body)
		if c.has("pips"):
			for k2 in 3:
				var m := Vector2(pos.x + cw * 0.5 + (k2 - 1) * 18 * _k, ty + 20 * _k)
				var d := 6.0 * _k
				var poly := PackedVector2Array([m + Vector2(0, -d), m + Vector2(d * 0.7, 0), m + Vector2(0, d), m + Vector2(-d * 0.7, 0)])
				if k2 < int(c["pips"]):
					_body.draw_colored_polygon(poly, gcol.lerp(Color.WHITE, 0.25))
				else:
					poly.append(poly[0])
					_body.draw_polyline(poly, Color(DIM, 0.8), 1.4, true)
		elif str(c.get("sub", "")) != "":
			var sp := int(13 * _k)
			var sw := UiKit.body().get_string_size(str(c["sub"]), HORIZONTAL_ALIGNMENT_LEFT, -1, sp).x
			_text(UiKit.body(), Vector2(pos.x + (cw - sw) * 0.5, ty + 20 * _k), str(c["sub"]), sp, META, false, _body)
		if c.has("pick"):
			_cards.append([cr, int(c["pick"])])
	var rows := int(ceil(float(cards.size()) / cols))
	return y0 + rows * (ch + gap)


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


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
		_mouse_body = p - _body.position
		for c: Array in _cards:
			if (c[0] as Rect2).has_point(_mouse_body) and int(c[1]) != _pick:
				_pick = int(c[1])
				var sc := _scroll
				_rows = _rows_of(id, tab)
				_scroll = sc
		_body.queue_redraw()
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
