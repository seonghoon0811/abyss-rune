class_name CraftWindow
extends Control
## 두르간 잿불 화로(g1.3.195, 설계안 「장비 손보기·상점·창고 v1」 — 강화 = 룬과 빛). 화면 가운데 큰 작업창.
## 왼쪽 세로 탭(빛 붓기 · 룬 모으기 · 부수기) · 가운데 작업대(고른 장비 · 빛 단계 · 룬 홈 · 결과 미리 보기 · 비용 · 큰 단추) ·
## 오른쪽 짐(낀 장비 줄 + 짐 칸). 짐 칸을 누르면 작업대에 올라간다. 되돌릴 수 없는 일(룬 모으기·부수기)은 꾹 눌러 채운다.
## 규칙은 World.craft_* · Gear.pour_* 이 갖고, 이 창은 그리고 고른 것을 World에 알리기만 한다.
## 모양 = 7단계 UI 기준서(검은 돌 + 흰빛 합금 실선, 쇠·청동 금지). 빛 색 = ActionBar.FAMILY(공명 계열 빛).

signal back_requested

const W := 1320.0
const H := 700.0
const TAB_W := 168.0
const BAG_W := 392.0
const CELL := 42.0
const GAP := 4.0
const BAG_COLS := 8
const HOLD_S := 0.7
## 작업대마다 이름·탭(두르간 잿불 화로 g1.3.195 · 해독가 룬 해독대 g1.3.196).
const STATIONS := {
	"forge": {"title": "잿불 화로", "intro": "forge_intro", "short": "craft_short",
		"tabs": [["pour", "빛 붓기", "강화 — 빛을 부어 룬을 깨운다"], ["fuse", "룬 모으기", "같은 등급 셋의 룬을 하나로"], ["salvage", "부수기", "룬만 걷어 재료로"]]},
	"rune": {"title": "룬 해독대", "intro": "rune_intro", "short": "rune_short",
		"tabs": [["reread", "다시 새기기", "한 줄을 다시 읽어 셋 중 고름"], ["move", "룬 옮기기", "한 장비의 룬을 다른 장비로"]]},
}
const EQ_SHORT := {"weapon": "무기", "helm": "투구", "armor": "갑옷", "gloves": "장갑", "boots": "장화", "amulet": "목걸이", "ring1": "반지", "ring2": "반지"}

var world: World
var _person: Dictionary = {}
var _station := "forge"
var _tab := "pour"
var _msrc := -1               ## 룬 옮기기: 뽑을 장비(짐 번호)
var _msi := -1                ## 뽑을 줄
var _mdst := ""               ## 받을 장비(where)
var _mdi := -1                ## 받을 자리(바꿀 줄)
var _sel := ""                 ## 빛 붓기: "equip:키" · "bag:번호"
var _line := -1                ## 깨울 룬 줄
var _hue := "ember"            ## 처음 부을 빛 색
var _fuse: Array[int] = []     ## 룬 모으기: 짐 번호 셋
var _fuse_slot := ""           ## "" = 넣은 것 중 하나
var _salv := {}                ## 부수기: 짐 번호 → true
var _say := ""                 ## 두르간 말
var _mouse := Vector2(-1, -1)
var _hits: Array = []          ## [Rect2, kind, id]
var _hold := ""                ## 꾹 누르는 단추
var _hold_t := 0.0
var _flash := 0.0              ## 빛 부은 직후 번쩍(1 → 0)
var _flash_line := -1


func setup(w: World) -> void:
	world = w
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func open(who: String, station := "forge") -> void:
	_person = world.data.person(who)
	_station = station if STATIONS.has(station) else "forge"
	_tab = str(STATIONS[_station]["tabs"][0][0])
	_move_clear()
	_sel = ""
	_fuse.clear()
	_salv.clear()
	_hue = _common_hue()
	_say = _speak(str(STATIONS[_station]["intro"]))
	visible = true
	_layout()
	queue_redraw()


func close() -> void:
	visible = false
	_hold = ""


func _layout() -> void:
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	size = Vector2(W, H)
	position = Vector2(floorf((vs.x - W) * 0.5), clampf((vs.y - H) * 0.5 - 50.0, 20.0, 80.0))


func tick(delta: float) -> void:
	if not visible:
		return
	_layout()
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 1.4, 0.0)
	if _hold != "":
		_hold_t += delta
		if _hold_t >= HOLD_S:
			var what := _hold
			_hold = ""
			_do(what)
	queue_redraw()


func _speak(key: String, vals: Dictionary = {}) -> String:
	return str((_person.get("lines", {}) as Dictionary).get(key, "")).format(vals)


func _cfg() -> Dictionary:
	return world.data.balance.get("gear", {})


## 낀 장비에서 가장 많은 빛 색(처음 붓는 빛 색 기본값 — 공명을 쌓기 쉽게).
func _common_hue() -> String:
	var hc := Gear.hue_counts(world.player.growth.equip)
	var best := "ember"
	var n := 0
	for h: String in hc:
		if int(hc[h]) > n:
			best = h
			n = int(hc[h])
	return best


func _hue_col(h: String) -> Color:
	var pair: Array = ActionBar.FAMILY.get(h, ActionBar.FAMILY["ember"])
	return (pair[0] as Color).lerp(pair[1] as Color, 0.35)


# ------------------------------------------------------------------ 입력

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	if not mb.pressed:
		_hold = ""
		accept_event()
		return
	for h: Array in _hits:
		if (h[0] as Rect2).has_point(mb.position):
			_click(str(h[1]), str(h[2]), mb.button_index == MOUSE_BUTTON_RIGHT)
			accept_event()
			return
	accept_event()


func _click(kind: String, id: String, right: bool) -> void:
	match kind:
		"tab":
			_tab = id
			_say = _speak(str(STATIONS[_station]["intro"]))
		"back":
			back_requested.emit()
		"equip":
			if _tab in ["pour", "reread"]:
				_pick("equip:" + id)
			elif _tab == "move":
				_mdst = "equip:" + id
				_mdi = -1
		"bag":
			var i := int(id)
			match _tab:
				"pour", "reread":
					_pick("bag:%d" % i)
				"move":
					if _msrc == i:
						_msrc = -1
						_msi = -1
					elif _mdst == "bag:%d" % i:
						_mdst = ""
						_mdi = -1
					elif _msrc < 0:
						_msrc = i
						_msi = -1
					else:
						_mdst = "bag:%d" % i
						_mdi = -1
				"fuse":
					if _fuse.has(i):
						_fuse.erase(i)
					elif _fuse.size() < _fuse_n():
						_fuse.append(i)
				"salvage":
					if _salv.has(i):
						_salv.erase(i)
					else:
						_salv[i] = true
			if right and _tab == "pour":
				_pick("bag:%d" % i)
		"line":
			_line = int(id)
		"offer":
			var k := int(id)
			var err := world.craft_reread_pick(_sel, k)
			if err != "":
				_say = err
			else:
				var it := world.gear_at(_sel)
				_flash_line = int(it.get("reread_line", -1))
				_say = _speak("reread_keep") if k < 0 else _speak("reread_done", {"line": _line_text(it, _flash_line)})
				_flash = 1.0
		"msl":
			_msi = int(id)
		"mdl":
			_mdi = int(id)
		"mclear":
			_move_clear()
		"hue":
			_hue = id
			var it := world.gear_at(_sel)
			if not it.is_empty() and it.has("hue") and str(it["hue"]) != id:
				var err := world.craft_rehue(_sel, id)
				_say = _speak("rehue_done", {"hue": Gear.HUE_NAMES.get(id, id)}) if err == "" else _short_say(Gear.rehue_cost(_cfg(), it))
		"fslot":
			_fuse_slot = id
		"fclear":
			_fuse.clear()
		"sall":
			_salv.clear()
			var g := world.player.growth
			for i in g.bag.size():
				if int((g.bag[i] as Dictionary).get("grade", 1)) <= int(id) and int((g.bag[i] as Dictionary).get("lit", 0)) == 0 and not (g.bag[i] as Dictionary).has("locked"):
					_salv[i] = true
		"sclear":
			_salv.clear()
		"do":
			_do(id)
		"hold":
			_hold = id
			_hold_t = 0.0
	queue_redraw()


func _pick(where: String) -> void:
	_sel = where
	_line = -1
	var it := world.gear_at(where)
	if _station == "forge" and not it.is_empty() and not it.has("hue"):
		_say = _speak("hue_pick")
	if _station == "rune" and it.has("reread_offers"):
		_say = _speak("reread_pick")
	if _station == "rune" and it.has("reread_line"):
		_line = int(it["reread_line"])


func _move_clear() -> void:
	_msrc = -1
	_msi = -1
	_mdst = ""
	_mdi = -1


func _fuse_n() -> int:
	return int((Gear.craft_cfg(_cfg()).get("fuse", {}) as Dictionary).get("n", 3))


func _short_say(cost: Dictionary) -> String:
	var short := world.player.growth.short_mats(cost)
	var parts := PackedStringArray()
	for m: String in short:
		parts.append("%s %d" % [Gear.MAT_NAMES.get(m, m), int(short[m])])
	return _speak(str(STATIONS[_station]["short"]), {"short": ", ".join(parts)})


func _do(what: String) -> void:
	var g := world.player.growth
	match what:
		"pour":
			var it := world.gear_at(_sel)
			if it.is_empty():
				return
			var cost := Gear.pour_cost(_cfg(), it)
			if cost.is_empty():
				_say = _speak("pour_full")
				return
			var awk := Gear.pour_awakens(_cfg(), it) > 0 and not Gear.awaken_lines(it).is_empty()
			if not g.has_mats(cost):
				_say = _short_say(cost)
				return
			var err := world.craft_pour(_sel, _line, _hue)
			if err != "":
				_say = err
				return
			_flash = 1.0
			_flash_line = _line if awk else -1
			if awk:
				_say = _speak("awaken_done", {"line": _line_text(world.gear_at(_sel), _line)})
				_line = -1
			else:
				_say = _speak("pour_done", {"lit": int(world.gear_at(_sel).get("lit", 0))})
		"fuse":
			var items := []
			for i in _fuse:
				items.append(g.bag[i])
			var cost := Gear.fuse_cost(_cfg(), items, _fuse_slot != "")
			if not cost.is_empty() and not g.has_mats(cost):
				_say = _short_say(cost)
				return
			var err := world.craft_fuse(Array(_fuse), _fuse_slot)
			if err != "":
				_say = err
				return
			_fuse.clear()
			_salv.clear()
			_sel = ""
			var made: Dictionary = g.bag[g.bag.size() - 1]
			_say = _speak("fuse_done", {"name": str(made.get("name", ""))})
			_flash = 1.0
		"reread":
			var it := world.gear_at(_sel)
			var cost := Gear.reread_cost(_cfg(), it, _line)
			if cost.is_empty():
				return
			if not g.has_mats(cost):
				_say = _short_say(cost)
				return
			var err := world.craft_reread(_sel, _line)
			if err != "":
				_say = err
				return
			_say = _speak("reread_pick")
		"move":
			var err := world.craft_move(_msrc, _msi, _mdst, _mdi)
			if err != "":
				_say = _speak("rune_cant", {"why": err}) if not err.begins_with("재료") else _short_say(Gear.move_check(_cfg(), g.bag[_msrc], _msi, world.gear_at(_mdst), _mdi).get("cost", {}))
				return
			var d := _mdst
			if d.begins_with("bag:") and int(d.get_slice(":", 1)) > _msrc:
				d = "bag:%d" % (int(d.get_slice(":", 1)) - 1)
			_say = _speak("move_done", {"name": str(world.gear_at(d).get("name", ""))})
			_flash = 1.0
			_flash_line = _mdi
			_move_clear()
			_mdst = d
			_sel = ""
		"salvage":
			if _salv.is_empty():
				return
			var got := world.craft_salvage(_salv.keys())
			_salv.clear()
			_fuse.clear()
			_sel = ""
			_say = _speak("salvage_done", {"got": _mats_text(got)})
	queue_redraw()


func _mats_text(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for m: String in Gear.MATS:
		if int(d.get(m, 0)) > 0:
			parts.append("%s %d" % [Gear.MAT_NAMES[m], int(d[m])])
	return ", ".join(parts)


func _line_text(it: Dictionary, i: int) -> String:
	if it.is_empty() or i < 0 or i >= (it.get("lines", []) as Array).size():
		return ""
	var sk := {}
	for k: StringName in world.player.skills:
		sk[str(k)] = str(world.player.skills[k].get("name", str(k)))
	return Gear.line_text(_cfg(), it["lines"][i], sk)


# ------------------------------------------------------------------ 그리기

func _draw() -> void:
	if world == null:
		return
	_hits.clear()
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.018, 0.018, 0.022, 1.0))
	_frame(r, UiKit.ALLOY)
	# 머리: 이름 · 칭호 · 두르간 말 · 재료
	var serif := UiKit.serif()
	draw_string(serif, Vector2(28, 48), "%s · %s" % [str(_person.get("name", "")), str(STATIONS[_station]["title"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.GOLD)
	draw_string(UiKit.SANS_R, Vector2(30, 72), "「%s」" % _say, HORIZONTAL_ALIGNMENT_LEFT, W - 560.0, 15, Color(0.86, 0.82, 0.74))
	_draw_mats(Vector2(W - 28.0, 40.0))
	draw_line(Vector2(20, 90), Vector2(W - 20, 90), Color(UiKit.ALLOY_DIM, 0.8), 1.0)
	_draw_tabs(Rect2(20, 104, TAB_W - 12.0, H - 124.0))
	var work := Rect2(TAB_W + 20.0, 104, W - TAB_W - BAG_W - 50.0, H - 124.0)
	var bag := Rect2(W - BAG_W - 20.0, 104, BAG_W, H - 124.0)
	match _tab:
		"pour":
			_draw_pour(work)
		"fuse":
			_draw_fuse(work)
		"salvage":
			_draw_salvage(work)
		"reread":
			_draw_reread(work)
		"move":
			_draw_move(work)
	_draw_bag(bag)
	_draw_hover_card()


## 검은 돌 판 + 흰빛 합금 실선 + 45° 깎은 모서리 표시(기준서 2장).
func _frame(r: Rect2, col: Color) -> void:
	draw_rect(r, Color(col, 0.55), false, 1.0)
	draw_rect(r.grow(-4.0), Color(UiKit.ALLOY_DIM, 0.5), false, 1.0)
	var c := 14.0
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if p.x <= r.position.x + 1.0 else -1.0
		var sy := 1.0 if p.y <= r.position.y + 1.0 else -1.0
		draw_line(p + Vector2(c * sx, 0), p + Vector2(0, c * sy), Color(UiKit.LIGHT, 0.7), 1.5)


func _draw_mats(right_top: Vector2) -> void:
	var g := world.player.growth
	var x := right_top.x
	for k in range(Gear.MATS.size() - 1, -1, -1):
		var m: String = Gear.MATS[k]
		var t := "%s %d" % [Gear.MAT_NAMES[m], g.mat(m)]
		var tw := UiKit.SANS.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		x -= tw
		draw_string(UiKit.SANS, Vector2(x, right_top.y + 12.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _mat_col(m))
		x -= 12.0
		draw_circle(Vector2(x, right_top.y + 7.0), 4.0, _mat_col(m))
		x -= 22.0
	var axis := "빛 축 · 룬 축"
	draw_string(UiKit.SANS_R, Vector2(right_top.x - UiKit.SANS_R.get_string_size(axis, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, right_top.y + 34.0), axis,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)


func _mat_col(m: String) -> Color:
	match m:
		"light":
			return UiKit.AMBER
		"cinder":
			return Color(1.0, 0.55, 0.3)
		"dust":
			return Color(0.72, 0.8, 0.95)
		"carve_shard":
			return Color(0.6, 0.75, 1.0)
	return UiKit.BONE


func _draw_tabs(r: Rect2) -> void:
	var y := r.position.y
	for t: Array in STATIONS[_station]["tabs"]:
		var tr := Rect2(r.position.x, y, r.size.x, 64.0)
		var on := _tab == str(t[0])
		var hov := tr.has_point(_mouse)
		draw_rect(tr, Color(0.04, 0.04, 0.046, 0.95) if not on else Color(0.09, 0.075, 0.05, 0.95))
		draw_rect(tr, Color(UiKit.LIGHT if on else (UiKit.ALLOY if hov else UiKit.ALLOY_DIM), 0.8), false, 1.0)
		if on:
			draw_rect(Rect2(tr.position, Vector2(3.0, tr.size.y)), UiKit.AMBER)
		draw_string(UiKit.serif(), tr.position + Vector2(16, 28), str(t[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.GOLD if on else UiKit.BONE)
		draw_string(UiKit.SANS_R, tr.position + Vector2(16, 50), str(t[2]), HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 22.0, 11, UiKit.BONE_DIM)
		_hits.append([tr, "tab", str(t[0])])
		y += 72.0
	var br := Rect2(r.position.x, r.end.y - 40.0, r.size.x, 40.0)
	draw_rect(br, Color(UiKit.ALLOY_DIM, 0.6 if br.has_point(_mouse) else 0.3), false, 1.0)
	draw_string(UiKit.SANS_R, br.position + Vector2(16, 26), "← 돌아가기", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE_DIM)
	_hits.append([br, "back", ""])


func _cell_glyph(it: Dictionary) -> String:
	var glyph := str(it.get("kind", it.get("slot", "")))
	if not InfoWindow.GLYPH_ORDER.has(glyph):
		glyph = str(it.get("slot", "helm"))
	return glyph


func _glyph(r: Rect2, glyph: String, col: Color) -> void:
	var gi := maxi(InfoWindow.GLYPH_ORDER.find(glyph), 0)
	var gs := minf(r.size.x, r.size.y) * 0.8
	draw_texture_rect_region(InfoWindow.GLYPHS, Rect2(r.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)),
		Rect2(float(gi % 4) * 128.0, floorf(float(gi) / 4.0) * 128.0, 128.0, 128.0), col)


## 장비 칸 하나(짐·낀 장비·작업대 공용). mark = 0 없음 · 1 고름 · 2 부수기 표시.
func _cell(r: Rect2, it: Dictionary, mark := 0, empty_glyph := "") -> void:
	draw_rect(r, Color(0.025, 0.025, 0.03, 0.96))
	if it.is_empty():
		draw_rect(r, Color(UiKit.ALLOY_DIM, 0.45), false, 1.0)
		if empty_glyph != "":
			_glyph(r, empty_glyph, Color(1, 1, 1, 0.18))
		return
	var grade := int(it.get("grade", 1))
	var col := Gear.grade_color(grade)
	for k in 4:
		var hh := r.size.y * (1.0 - float(k) / 4.0)
		draw_rect(Rect2(r.position.x + 2.0, r.end.y - hh, r.size.x - 4.0, hh - 2.0), Color(col, 0.04 + 0.01 * float(grade)))
	if it.has("hue"):   # 빛을 부은 장비: 아래에서 빛 색이 차오름(빛 단계만큼)
		var k := float(it.get("lit", 0)) / float(Gear.pour_max(_cfg()))
		draw_rect(Rect2(r.position.x + 2.0, r.end.y - 4.0 - (r.size.y - 6.0) * k, r.size.x - 4.0, (r.size.y - 6.0) * k), Color(_hue_col(str(it["hue"])), 0.18))
	_glyph(r, _cell_glyph(it), Color(col.lightened(0.25), 0.95))
	draw_rect(r.grow(-1.0), Color(col, 0.9), false, 1.0 if grade < 4 else 2.0)
	var lit := int(it.get("lit", 0))
	if lit > 0:
		var t := "+%d" % lit
		draw_string(UiKit.SANS, r.position + Vector2(r.size.x - 4.0 - UiKit.SANS.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, 14), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _hue_col(str(it.get("hue", "ember"))).lightened(0.3))
	if mark == 1:
		draw_rect(r.grow(1.0), UiKit.LIGHT, false, 2.0)
	elif mark == 3:   # 룬을 뽑을 장비(사라짐): 붉은 테 + 아래로 빠지는 화살
		draw_rect(r.grow(1.0), UiKit.DANGER_EDGE, false, 2.0)
		draw_string(UiKit.SANS, r.position + Vector2(3, r.size.y - 4.0), "뽑음", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UiKit.DANGER_EDGE.lightened(0.3))
	elif mark == 2:
		draw_rect(r.grow(-2.0), Color(0, 0, 0, 0.55))
		draw_line(r.position + Vector2(8, 8), r.end - Vector2(8, 8), Color(UiKit.DANGER_EDGE, 0.9), 2.0)
		draw_line(Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.position.x + 8, r.end.y - 8), Color(UiKit.DANGER_EDGE, 0.9), 2.0)
	if r.has_point(_mouse):
		draw_rect(r, Color(1.0, 0.86, 0.6, 0.85), false, 1.5)


func _draw_bag(r: Rect2) -> void:
	var g := world.player.growth
	draw_rect(r, Color(0.03, 0.03, 0.036, 0.9))
	draw_rect(r, Color(UiKit.ALLOY_DIM, 0.6), false, 1.0)
	draw_string(UiKit.serif(), r.position + Vector2(16, 28), "낀 장비", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	var x0 := r.position.x + 16.0
	var y := r.position.y + 40.0
	for k in Gear.EQUIP_KEYS.size():
		var key: String = Gear.EQUIP_KEYS[k]
		var cr := Rect2(x0 + float(k) * (CELL + GAP), y, CELL, CELL)
		var it: Dictionary = g.equip.get(key, {})
		var emark := 1 if (_sel == "equip:" + key and _tab in ["pour", "reread"]) or (_tab == "move" and _mdst == "equip:" + key) else 0
		_cell(cr, it, emark, "ring" if key.begins_with("ring") else (Gear.slot_of_key(key) if key != "weapon" else "greatsword"))
		if not it.is_empty():
			_hits.append([cr, "equip", key])
	y += CELL + 26.0
	var title := "짐 %d / %d" % [g.bag.size(), g.bag_size()]
	draw_string(UiKit.serif(), Vector2(x0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	var hint: String = {"pour": "누르면 작업대에 올림", "fuse": "같은 등급 셋을 고름", "salvage": "누르면 부술 것으로 표시", "reread": "누르면 해독대에 올림",
		"move": "먼저 뽑을 것, 다음 받을 것" if _msrc < 0 or _mdst != "" else "받을 장비를 누르세요"}[_tab]
	draw_string(UiKit.SANS_R, Vector2(r.end.x - 16.0 - UiKit.SANS_R.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y), hint,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	y += 12.0
	for i in g.bag_size():
		var cr := Rect2(x0 + float(i % BAG_COLS) * (CELL + GAP), y + floorf(float(i) / BAG_COLS) * (CELL + GAP), CELL, CELL)
		if cr.end.y > r.end.y - 8.0:
			break
		var it: Dictionary = g.bag[i] if i < g.bag.size() else {}
		var mark := 0
		if _tab in ["pour", "reread"] and _sel == "bag:%d" % i:
			mark = 1
		elif _tab == "move" and _msrc == i:
			mark = 3
		elif _tab == "move" and _mdst == "bag:%d" % i:
			mark = 1
		elif _tab == "fuse" and _fuse.has(i):
			mark = 1
		elif _tab == "salvage" and _salv.has(i):
			mark = 2
		_cell(cr, it, mark)
		if not it.is_empty():
			_hits.append([cr, "bag", str(i)])


## 마우스 올린 칸의 장비 카드(디아블로4 풍선 — 창 안 작업대를 덮지 않게 창 밖 왼쪽에, 자리 없으면 오른쪽).
func _draw_hover_card() -> void:
	for h: Array in _hits:
		var r: Rect2 = h[0]
		if not r.has_point(_mouse) or not (str(h[1]) in ["bag", "equip"]):
			continue
		var it := world.gear_at(("bag:" if str(h[1]) == "bag" else "equip:") + str(h[2]))
		if it.is_empty():
			return
		var screen := Rect2(-position, get_viewport_rect().size) if is_inside_tree() else Rect2(0, 0, 1600, 900)
		var rows := ItemCard.rows(world, it, null)
		var hh := ItemCard.height(rows)
		# 칸 바로 왼쪽(작업대 위)에 띄운다 — 창 밖으로 나가면 화면에서 잘림
		var x := r.position.x - ItemCard.W - 12.0
		if x < screen.position.x + 4.0:
			x = r.end.x + 12.0
		var y := clampf(r.position.y - 20.0, screen.position.y + 6.0, screen.end.y - hh - 6.0)
		ItemCard.draw(self, Vector2(x, y), rows, int(it.get("grade", 1)))
		return


## 큰 단추. hold = 꾹 눌러 채우는 단추(되돌릴 수 없는 일 — 테가 붉음).
func _button(r: Rect2, label: String, id: String, ok: bool, hold: bool) -> void:
	var hov := r.has_point(_mouse) and ok
	draw_rect(r, Color(0.1, 0.08, 0.05, 0.95) if ok else Color(0.04, 0.04, 0.045, 0.9))
	if hold and _hold == id:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(_hold_t / HOLD_S, 0.0, 1.0), r.size.y)), Color(UiKit.DANGER_EDGE, 0.35))
	var edge := UiKit.DANGER_EDGE if hold else UiKit.LIGHT
	draw_rect(r, Color(edge, 0.95 if hov else (0.65 if ok else 0.2)), false, 1.5 if hov else 1.0)
	var fs := 19
	var tw := UiKit.serif().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(UiKit.serif(), Vector2(r.get_center().x - tw * 0.5, r.get_center().y + 7.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		(UiKit.GOLD if ok else UiKit.BONE_DIM.darkened(0.3)).lightened(0.2 if hov else 0.0))
	if hold and ok:
		var t := "꾹 눌러 채우기"
		draw_string(UiKit.SANS_R, Vector2(r.get_center().x - UiKit.SANS_R.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5, r.end.y + 16.0), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiKit.BONE_DIM)
	if ok:
		_hits.append([r, "hold" if hold else "do", id])


## 비용 줄: 재료마다 「가진 / 필요」. 모자라면 흐리게 + 「부족」.
func _cost_row(at: Vector2, cost: Dictionary) -> float:
	var g := world.player.growth
	var x := at.x
	for m: String in Gear.MATS:
		if not cost.has(m):
			continue
		var enough := g.mat(m) >= int(cost[m])
		var t := "%s  %d / %d" % [Gear.MAT_NAMES[m], g.mat(m), int(cost[m])]
		draw_circle(Vector2(x + 5.0, at.y - 5.0), 4.0, _mat_col(m) if enough else Color(_mat_col(m), 0.3))
		draw_string(UiKit.SANS, Vector2(x + 16.0, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE if enough else UiKit.BONE_DIM.darkened(0.2))
		x += 16.0 + UiKit.SANS.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8.0
		if not enough:
			draw_string(UiKit.SANS_R, Vector2(x, at.y), "부족", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiKit.DANGER_EDGE, 0.9))
			x += 34.0
		x += 18.0
	return x


# --- 빛 붓기

func _draw_pour(r: Rect2) -> void:
	var it := world.gear_at(_sel)
	if it.is_empty():
		_empty_note(r, "오른쪽에서 빛을 부을 장비를 고르세요", "낀 장비도, 짐의 장비도 됩니다. 빛 단계가 오를수록 바탕 수치가 오르고, +5 · +10 · +15에서 룬 하나가 깨어납니다.")
		return
	var cfg := _cfg()
	var x0 := r.position.x + 18.0
	var y := r.position.y + 8.0
	# 고른 장비: 큰 칸 + 이름
	var big := Rect2(x0, y, 96.0, 96.0)
	_cell(big, it)
	var col := Gear.grade_color(int(it.get("grade", 1)))
	var lit := int(it.get("lit", 0))
	var hue := str(it.get("hue", _hue))
	var hc := _hue_col(hue)
	var nm := ("+%d  " % lit if lit > 0 else "") + str(it.get("name", ""))
	draw_string(UiKit.serif(), Vector2(big.end.x + 16.0, y + 30.0), nm, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 140.0, 22, col.lightened(0.15))
	var slot := str(it.get("slot", ""))
	draw_string(UiKit.SANS_R, Vector2(big.end.x + 16.0, y + 54.0), "%s %s · 아이템 레벨 %d" % [Gear.GRADE_NAMES[clampi(int(it.get("grade", 1)), 1, 5)],
		ItemCard.SLOT_NAMES.get(slot, slot), int(it.get("ilvl", 1))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.85))
	# 빛 단계 막대: 15칸, 깨우기 단(+5·+10·+15)은 룬 홈 모양(◆)
	var pmax := Gear.pour_max(cfg)
	var aw: Array = (Gear.craft_cfg(cfg).get("pour", {}) as Dictionary).get("awaken", [5, 10, 15])
	var bx := big.end.x + 16.0
	var by := y + 72.0
	var bw := (r.end.x - 18.0 - bx) / float(pmax)
	draw_string(UiKit.SANS_R, Vector2(bx, by - 4.0), "빛 단계  %d / %d" % [lit, pmax], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	for k in pmax:
		var cr := Rect2(bx + float(k) * bw + 1.0, by + 4.0, bw - 3.0, 14.0)
		var is_aw := false
		for a: Variant in aw:
			if int(a) == k + 1:
				is_aw = true
		var on := k < lit
		var fl := _flash if k == lit - 1 else 0.0
		draw_rect(cr, Color(hc, 0.85 + 0.15 * fl) if on else Color(0.06, 0.06, 0.07, 0.95))
		if fl > 0.0:
			draw_rect(cr.grow(3.0 * fl), Color(hc.lightened(0.5), 0.5 * fl), false, 2.0)
		if is_aw:
			var c := cr.get_center() + Vector2(0, 16.0)
			var pts := PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(hc, 0.95) if on else Color(UiKit.ALLOY_DIM, 0.9))
		draw_rect(cr, Color(UiKit.ALLOY_DIM, 0.7), false, 1.0)
	y = big.end.y + 30.0
	# 빛 색: 다섯 공명 빛(처음이면 고름, 이미 부었으면 바꾸기)
	var has_hue := it.has("hue")
	draw_string(UiKit.serif(), Vector2(x0, y), "빛 색" if has_hue else "빛 색 고르기 — 처음 붓는 빛", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	var hcnt := Gear.hue_counts(world.player.growth.equip)
	var hx := x0 + 210.0
	for h: String in Gear.HUES:
		var cr := Rect2(hx, y - 20.0, 86.0, 28.0)
		var cur := (str(it["hue"]) == h) if has_hue else (_hue == h)
		var c := _hue_col(h)
		draw_rect(cr, Color(c, 0.22 if cur else 0.06))
		draw_rect(cr, Color(c, 0.95 if cur else (0.6 if cr.has_point(_mouse) else 0.3)), false, 1.5 if cur else 1.0)
		draw_circle(cr.position + Vector2(13, 14), 5.0, c)
		var lab := "%s %d" % [Gear.HUE_NAMES[h], int(hcnt.get(h, 0))]
		draw_string(UiKit.SANS, cr.position + Vector2(24, 19), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE if cur else UiKit.BONE_DIM)
		_hits.append([cr, "hue", h])
		hx += 92.0
	y += 18.0
	var rc := Gear.rehue_cost(cfg, it)
	var note := "같은 빛 색 장비를 2 · 4 · 6개 끼면 공명 — %s" % _res_text(hue)
	if has_hue:
		note += "   (빛 색 바꾸기: 빛 조각 %d)" % int(rc.get("light", 0))
	draw_string(UiKit.SANS_R, Vector2(x0, y + 4.0), note, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 12, UiKit.BONE_DIM)
	y += 30.0
	# 룬 홈: 룬 줄마다 한 줄(깨우기 단이면 고르는 줄)
	var cost := Gear.pour_cost(cfg, it)
	var awk := Gear.pour_awakens(cfg, it) > 0 and not Gear.awaken_lines(it).is_empty()
	draw_line(Vector2(x0, y), Vector2(r.end.x - 18.0, y), Color(UiKit.ALLOY_DIM, 0.6), 1.0)
	y += 26.0
	draw_string(UiKit.serif(), Vector2(x0, y), "룬 홈" + ("  — 깨울 룬을 고르세요" if awk else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.GOLD if awk else UiKit.BONE)
	y += 12.0
	var lines: Array = it.get("lines", [])
	if lines.is_empty():
		draw_string(UiKit.SANS_R, Vector2(x0, y + 22.0), "룬 줄이 없는 빈 장비 — 빛은 부을 수 있지만 깨울 룬이 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
		y += 34.0
	var awl := Gear.awaken_lines(it)
	for i in lines.size():
		var l: Dictionary = lines[i]
		var lr := Rect2(x0, y, r.size.x - 36.0, 32.0)
		var can := awk and awl.has(i)
		var pick := can and _line == i
		var glow := int(l.get("awake", 0))
		var fl := _flash if _flash_line == i else 0.0
		draw_rect(lr, Color(hc, 0.05 + 0.05 * float(glow) + 0.25 * fl) if glow > 0 or fl > 0.0 else Color(0.03, 0.03, 0.036, 0.9))
		if pick:
			draw_rect(lr, Color(hc, 0.2))
		draw_rect(lr, Color(hc if (pick or (can and lr.has_point(_mouse))) else UiKit.ALLOY_DIM, 0.9 if pick else 0.5), false, 1.5 if pick else 1.0)
		var gem := lr.position + Vector2(16, 16)
		var pts := PackedVector2Array([gem + Vector2(0, -7), gem + Vector2(7, 0), gem + Vector2(0, 7), gem + Vector2(-7, 0)])
		draw_colored_polygon(pts, Color(hc, 0.4 + 0.2 * float(glow)) if glow > 0 or lit > 0 else Color(UiKit.ALLOY_DIM, 0.8))
		draw_string(UiKit.SANS_R, lr.position + Vector2(34, 21), _line_text(it, i), HORIZONTAL_ALIGNMENT_LEFT, lr.size.x - 150.0, 14,
			Color(0.82, 0.88, 1.0) if not pick else hc.lightened(0.4))
		var t := int(l["tier"])
		var tt: String = "단계 " + Gear.TIER_NAMES[clampi(t, 1, 5)]
		if pick and t < 5:
			tt += " → " + Gear.TIER_NAMES[t + 1]
		if glow > 0:
			tt = "깨어남 ×%d · " % glow + tt
		draw_string(UiKit.SANS, Vector2(lr.end.x - 10.0 - UiKit.SANS.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, lr.position.y + 21.0), tt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, hc.lightened(0.3) if pick or glow > 0 else UiKit.BONE_DIM)
		if can:
			_hits.append([lr, "line", str(i)])
		y += 36.0
	# 결과 미리 보기: 바탕 수치 지금 → 다음
	y += 8.0
	if cost.is_empty():
		draw_string(UiKit.serif(), Vector2(x0, y + 20.0), "빛이 가득 찼습니다. 더 부을 수 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, hc)
		return
	var nb := Gear.lit_base(cfg, it, lit + 1)
	var px := x0
	for k: String in (it.get("base", {}) as Dictionary):
		var a := Gear.base_text(k, float(it["base"][k]))
		var b := Gear.base_text(k, float(nb[k]))
		var s := "%s  →  %s" % [a, b.get_slice(" ", b.get_slice_count(" ") - 1)]
		draw_string(UiKit.SANS, Vector2(px, y + 16.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE)
		px += UiKit.SANS.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0
	# 비용 + 단추
	var by2 := r.end.y - 62.0
	_cost_row(Vector2(x0, by2 - 18.0), cost)
	var ok := world.player.growth.has_mats(cost) and (not awk or _line >= 0)
	var label := ("빛 붓기  +%d" % (lit + 1)) if not awk else ("룬 깨우기  +%d" % (lit + 1))
	if awk and _line < 0:
		label = "깨울 룬을 먼저 고르세요"
	_button(Rect2(r.end.x - 18.0 - 300.0, by2, 300.0, 50.0), label, "pour", ok, false)


func _res_text(hue: String) -> String:
	var rc: Dictionary = (Gear.craft_cfg(_cfg()).get("resonance", {}) as Dictionary).get(hue, {})
	if rc.is_empty():
		return ""
	var vals: Array = rc.get("val", [])
	var parts := PackedStringArray()
	for v: Variant in vals:
		parts.append(ItemCard._num(float(v) * 100.0) + "%")
	return "%s %s" % [ItemCard.STAT_NAMES.get(str(rc["stat"]), str(rc["stat"])), " · ".join(parts)]


func _empty_note(r: Rect2, title: String, body: String) -> void:
	var c := r.get_center()
	var tw := UiKit.serif().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(UiKit.serif(), Vector2(c.x - tw * 0.5, c.y - 30.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.BONE)
	var ls := UiKit.wrap_words(body, UiKit.SANS_R, 14, r.size.x - 120.0)
	for i in ls.size():
		var lw := UiKit.SANS_R.get_string_size(ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(UiKit.SANS_R, Vector2(c.x - lw * 0.5, c.y + 4.0 + float(i) * 22.0), ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.BONE_DIM)


# --- 룬 모으기

func _draw_fuse(r: Rect2) -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var x0 := r.position.x + 18.0
	var y := r.position.y + 8.0
	draw_string(UiKit.serif(), Vector2(x0, y + 22.0), "같은 등급 장비 셋의 룬을 녹여 한 등급 위 장비 하나로 모읍니다", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 17, UiKit.BONE)
	draw_string(UiKit.SANS_R, Vector2(x0, y + 46.0), "아이템 레벨은 넣은 것 중 가장 높은 것을 따릅니다. 고대 유물은 더 모을 수 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 13, UiKit.BONE_DIM)
	# 셋 → 하나
	var cy := y + 150.0
	var cx := r.get_center().x
	var items := []
	var slots := [Vector2(cx - 170.0, cy - 40.0), Vector2(cx - 170.0, cy + 50.0), Vector2(cx - 80.0, cy + 5.0)]
	for i in _fuse_n():
		var it: Dictionary = g.bag[_fuse[i]] if i < _fuse.size() and _fuse[i] < g.bag.size() else {}
		if not it.is_empty():
			items.append(it)
		var p: Vector2 = slots[mini(i, slots.size() - 1)]
		_cell(Rect2(p - Vector2(32, 32), Vector2(64, 64)), it, 0, "")
	var res := Rect2(cx + 70.0, cy - 50.0, 110.0, 110.0)
	var cost := Gear.fuse_cost(cfg, items, _fuse_slot != "") if items.size() == _fuse_n() else {}
	var ng := int((items[0] as Dictionary).get("grade", 1)) + 1 if not items.is_empty() else 0
	draw_line(Vector2(cx - 30.0, cy + 5.0), Vector2(res.position.x - 12.0, cy + 5.0), Color(UiKit.LIGHT, 0.6 if not cost.is_empty() else 0.2), 2.0)
	draw_rect(res, Color(0.03, 0.03, 0.036, 0.95))
	draw_rect(res, Color(Gear.grade_color(ng) if ng > 0 and not cost.is_empty() else UiKit.ALLOY_DIM, 0.85), false, 1.5)
	var rl: String = "?" if cost.is_empty() else Gear.GRADE_NAMES[clampi(ng, 1, 5)]
	var rw := UiKit.serif().get_string_size(rl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(UiKit.serif(), Vector2(res.get_center().x - rw * 0.5, res.get_center().y + 6.0), rl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
		Gear.grade_color(ng) if not cost.is_empty() else UiKit.BONE_DIM)
	var why := ""
	if items.size() < _fuse_n():
		why = "오른쪽 짐에서 같은 등급 장비 %d개를 고르세요 (%d / %d)" % [_fuse_n(), items.size(), _fuse_n()]
	elif cost.is_empty():
		why = "등급이 같아야 하고, 고대 유물은 모을 수 없습니다"
	if why != "":
		draw_string(UiKit.SANS_R, Vector2(x0, cy + 120.0), why, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.BONE_DIM)
	# 부위 고르기: 무작위 · 일곱 부위
	var sy := cy + 150.0
	draw_string(UiKit.serif(), Vector2(x0, sy), "나올 부위", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	var sx := x0 + 100.0
	for s: String in [""] + Gear.SLOTS:
		var sr := Rect2(sx, sy - 22.0, 58.0 if s != "" else 92.0, 32.0)
		var on := _fuse_slot == s
		draw_rect(sr, Color(0.09, 0.075, 0.05, 0.95) if on else Color(0.04, 0.04, 0.046, 0.9))
		draw_rect(sr, Color(UiKit.LIGHT if on else UiKit.ALLOY_DIM, 0.85 if on or sr.has_point(_mouse) else 0.45), false, 1.0)
		var lab := "넣은 것 중" if s == "" else str(ItemCard.SLOT_NAMES.get(s, s))
		draw_string(UiKit.SANS_R, sr.position + Vector2(8, 21), lab, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 10.0, 13, UiKit.BONE if on else UiKit.BONE_DIM)
		_hits.append([sr, "fslot", s])
		sx += sr.size.x + 6.0
	var by2 := r.end.y - 62.0
	if not cost.is_empty():
		_cost_row(Vector2(x0, by2 - 18.0), cost)
	if not _fuse.is_empty():
		var cr := Rect2(x0, by2 + 10.0, 110.0, 32.0)
		draw_rect(cr, Color(UiKit.ALLOY_DIM, 0.5), false, 1.0)
		draw_string(UiKit.SANS_R, cr.position + Vector2(14, 21), "고른 것 비우기", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
		_hits.append([cr, "fclear", ""])
	_button(Rect2(r.end.x - 18.0 - 300.0, by2, 300.0, 50.0), "룬 모으기", "fuse", not cost.is_empty() and g.has_mats(cost), true)


# --- 부수기

func _draw_salvage(r: Rect2) -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var x0 := r.position.x + 18.0
	var y := r.position.y + 8.0
	draw_string(UiKit.serif(), Vector2(x0, y + 22.0), "장비를 부숴 룬만 걷어 냅니다", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.BONE)
	draw_string(UiKit.SANS_R, Vector2(x0, y + 46.0), "룬 먼지 · 각인 파편은 룬을 깨우고 모으는 데, 빛 조각 · 불씨는 빛을 붓는 데 씁니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
	draw_string(UiKit.SANS_R, Vector2(x0, y + 66.0), "빛을 부은 장비를 부수면 부은 빛의 절반이 돌아옵니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
	# 한 번에 고르기
	var qy := y + 92.0
	var qx := x0
	for q: Array in [["1", "빈 것 모두"], ["2", "룬 스민 이하 모두"], ["3", "각인된 이하 모두"]]:
		var qr := Rect2(qx, qy, 150.0, 34.0)
		draw_rect(qr, Color(0.04, 0.04, 0.046, 0.9))
		draw_rect(qr, Color(Gear.grade_color(int(q[0])), 0.85 if qr.has_point(_mouse) else 0.45), false, 1.0)
		draw_string(UiKit.SANS, qr.position + Vector2(12, 23), str(q[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gear.grade_color(int(q[0])).lightened(0.2))
		_hits.append([qr, "sall", str(q[0])])
		qx += 158.0
	var cr := Rect2(qx, qy, 110.0, 34.0)
	draw_rect(cr, Color(UiKit.ALLOY_DIM, 0.5), false, 1.0)
	draw_string(UiKit.SANS_R, cr.position + Vector2(14, 23), "고른 것 비우기", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
	_hits.append([cr, "sclear", ""])
	draw_string(UiKit.SANS_R, Vector2(x0, qy + 56.0), "빛을 부은 장비는 한 번에 고르기에서 빠집니다. 낀 장비는 부술 수 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	# 받을 것 합
	var total := {}
	var byg := {}
	for i: Variant in _salv:
		if int(i) >= g.bag.size():
			continue
		var it: Dictionary = g.bag[int(i)]
		var got := Gear.salvage_yield(cfg, it)
		for m: String in got:
			total[m] = int(total.get(m, 0)) + int(got[m])
		var gr := int(it.get("grade", 1))
		byg[gr] = int(byg.get(gr, 0)) + 1
	var ty := qy + 110.0
	draw_string(UiKit.serif(), Vector2(x0, ty), "부술 것 %d개" % _salv.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.BONE)
	var gx := x0 + 130.0
	for gr in range(1, 6):
		if byg.has(gr):
			var t := "%s %d" % [Gear.GRADE_NAMES[gr], int(byg[gr])]
			draw_string(UiKit.SANS_R, Vector2(gx, ty), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gear.grade_color(gr))
			gx += UiKit.SANS_R.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
	ty += 40.0
	draw_string(UiKit.SANS_R, Vector2(x0, ty), "받을 재료", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
	ty += 34.0
	var mx := x0
	for m: String in Gear.MATS:
		var n := int(total.get(m, 0))
		var box := Rect2(mx, ty - 24.0, 150.0, 60.0)
		draw_rect(box, Color(0.03, 0.03, 0.036, 0.95))
		draw_rect(box, Color(_mat_col(m), 0.6 if n > 0 else 0.15), false, 1.0)
		draw_string(UiKit.SANS_R, box.position + Vector2(12, 22), str(Gear.MAT_NAMES[m]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
		draw_string(UiKit.SANS, box.position + Vector2(12, 48), "+%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, _mat_col(m) if n > 0 else UiKit.BONE_DIM.darkened(0.3))
		mx += 158.0
	_button(Rect2(r.end.x - 18.0 - 300.0, r.end.y - 62.0, 300.0, 50.0), "고른 %d개 부수기" % _salv.size(), "salvage", not _salv.is_empty(), true)


# --- 해독가: 다시 새기기 · 룬 옮기기(g1.3.196)

## 작업대 위 장비 머리(큰 칸 + 이름 + 등급·부위·아이템 레벨). 돌려줌 = 아래 y.
func _item_head(at: Vector2, w: float, it: Dictionary, cell := 96.0) -> float:
	var big := Rect2(at, Vector2(cell, cell))
	_cell(big, it)
	var col := Gear.grade_color(int(it.get("grade", 1)))
	var lit := int(it.get("lit", 0))
	var fs := 22 if cell >= 90.0 else 17
	draw_string(UiKit.serif(), Vector2(big.end.x + 14.0, at.y + fs + 6.0), ("+%d  " % lit if lit > 0 else "") + str(it.get("name", "")),
		HORIZONTAL_ALIGNMENT_LEFT, w - cell - 18.0, fs, col.lightened(0.15))
	var slot := str(it.get("slot", ""))
	draw_string(UiKit.SANS_R, Vector2(big.end.x + 14.0, at.y + fs + 30.0), "%s %s · 아이템 레벨 %d" % [Gear.GRADE_NAMES[clampi(int(it.get("grade", 1)), 1, 5)],
		ItemCard.SLOT_NAMES.get(slot, slot), int(it.get("ilvl", 1))], HORIZONTAL_ALIGNMENT_LEFT, w - cell - 18.0, 13, Color(col, 0.85))
	return big.end.y


## 룬 줄 한 칸(고를 수 있으면 kind로 누름). state: 0 보통 · 1 고름 · 2 흐림(못 고름) · 3 붉음(사라질 줄).
func _line_row(lr: Rect2, it: Dictionary, i: int, state: int, kind: String, right_note := "") -> void:
	var l: Dictionary = it["lines"][i]
	var hov := kind != "" and lr.has_point(_mouse)
	var c := UiKit.LIGHT if state == 1 else (UiKit.DANGER_EDGE if state == 3 else UiKit.ALLOY_DIM)
	var fl := _flash if _flash_line == i and (_sel == "" or world.gear_at(_sel) == it) else 0.0
	draw_rect(lr, Color(0.09, 0.075, 0.05, 0.95) if state == 1 else Color(0.03, 0.03, 0.036, 0.9))
	if fl > 0.0:
		draw_rect(lr, Color(UiKit.LIGHT, 0.3 * fl))
	draw_rect(lr, Color(c if state != 0 or not hov else UiKit.ALLOY, 0.9 if state == 1 or state == 3 or hov else 0.5), false, 1.5 if state == 1 else 1.0)
	var gem := lr.position + Vector2(14, lr.size.y * 0.5)
	draw_colored_polygon(PackedVector2Array([gem + Vector2(0, -6), gem + Vector2(6, 0), gem + Vector2(0, 6), gem + Vector2(-6, 0)]),
		Color(0.6, 0.75, 1.0, 0.9) if state != 2 else Color(UiKit.ALLOY_DIM, 0.6))
	var tcol := Color(0.82, 0.88, 1.0) if state != 2 else UiKit.BONE_DIM.darkened(0.25)
	var tt: String = "단계 " + Gear.TIER_NAMES[clampi(int(l["tier"]), 1, 5)]
	if int(l.get("awake", 0)) > 0:
		tt = "깨어남 · " + tt
	if right_note != "":
		tt = right_note + " · " + tt
	var tw := UiKit.SANS.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(UiKit.SANS_R, lr.position + Vector2(30, lr.size.y * 0.5 + 5.0), _line_text(it, i), HORIZONTAL_ALIGNMENT_LEFT, lr.size.x - tw - 44.0, 14, tcol)
	draw_string(UiKit.SANS, Vector2(lr.end.x - 10.0 - tw, lr.position.y + lr.size.y * 0.5 + 5.0), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		c.lightened(0.3) if state == 1 or state == 3 else UiKit.BONE_DIM)
	if kind != "":
		_hits.append([lr, kind, str(i)])


func _draw_reread(r: Rect2) -> void:
	var it := world.gear_at(_sel)
	if it.is_empty():
		_empty_note(r, "오른쪽에서 다시 읽을 장비를 고르세요", "룬 줄 하나를 렌즈로 다시 읽어 새 결 셋 중 하나를 고르거나 그대로 둡니다. 장비마다 처음 고른 줄만 다시 새길 수 있고, 깨어난 단계는 새 줄에도 남습니다.")
		return
	var cfg := _cfg()
	var x0 := r.position.x + 18.0
	var w := r.size.x - 36.0
	var y := _item_head(Vector2(x0, r.position.y + 8.0), w, it) + 26.0
	var lines: Array = it.get("lines", [])
	var locked := int(it.get("reread_line", -1))
	var pending := it.has("reread_offers")
	draw_string(UiKit.serif(), Vector2(x0, y), "룬 줄" + ("  — 다시 읽을 줄을 고르세요" if locked < 0 and not pending else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	if locked >= 0:
		var t := "이 장비는 %d번째 줄만 다시 새길 수 있습니다 · %d번 새김" % [locked + 1, int(it.get("rereads", 0))]
		draw_string(UiKit.SANS_R, Vector2(r.end.x - 18.0 - UiKit.SANS_R.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	y += 12.0
	if lines.is_empty():
		draw_string(UiKit.SANS_R, Vector2(x0, y + 22.0), "룬 줄이 없는 빈 장비는 다시 읽을 것이 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
		return
	for i in lines.size():
		var can := not pending and (locked < 0 or locked == i)
		var st := 1 if (_line == i) else (2 if not can and not (pending and locked == i) else 0)
		_line_row(Rect2(x0, y, w, 32.0), it, i, st, "line" if can else "", "굳은 줄" if locked == i else "")
		y += 36.0
	y += 10.0
	if pending:
		# 후보 셋 + 그대로 두기: 카드 넷을 나란히
		draw_string(UiKit.serif(), Vector2(x0, y + 14.0), "렌즈에 비친 결 — 하나를 고르세요", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.GOLD)
		y += 28.0
		var offers: Array = it["reread_offers"]
		var n := offers.size() + 1
		var cw := (w - float(n - 1) * 10.0) / float(n)
		for k in n:
			var cr := Rect2(x0 + float(k) * (cw + 10.0), y, cw, 92.0)
			var hov := cr.has_point(_mouse)
			var keep := k == 0
			draw_rect(cr, Color(0.06, 0.05, 0.035, 0.95) if hov else Color(0.03, 0.03, 0.036, 0.95))
			draw_rect(cr, Color(UiKit.LIGHT if hov else (UiKit.ALLOY if keep else Color(0.6, 0.75, 1.0)), 0.9 if hov else 0.5), false, 1.5 if hov else 1.0)
			var l: Dictionary = (it["lines"] as Array)[locked] if keep else offers[k - 1]
			var head := "그대로 두기" if keep else "새 결 %d" % k
			draw_string(UiKit.SANS, cr.position + Vector2(12, 22), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM if keep else Color(0.6, 0.75, 1.0))
			var sk := {}
			for kk: StringName in world.player.skills:
				sk[str(kk)] = str(world.player.skills[kk].get("name", str(kk)))
			var ls := UiKit.wrap_words(Gear.line_text(cfg, l, sk), UiKit.SANS, 15, cw - 24.0)
			for li in mini(ls.size(), 2):
				draw_string(UiKit.SANS, cr.position + Vector2(12, 48 + li * 20), ls[li], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE if keep else Color(0.85, 0.9, 1.0))
			_hits.append([cr, "offer", str(k - 1)])
		return
	var cost := Gear.reread_cost(cfg, it, _line)
	var by2 := r.end.y - 62.0
	if not cost.is_empty():
		_cost_row(Vector2(x0, by2 - 18.0), cost)
		draw_string(UiKit.SANS_R, Vector2(x0, by2 + 22.0), "값은 다시 새길 때마다 %s배로 오릅니다." % ItemCard._num(float((Gear.craft_cfg(cfg).get("reread", {}) as Dictionary).get("grow", 1.5))),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.BONE_DIM)
	_button(Rect2(r.end.x - 18.0 - 300.0, by2, 300.0, 50.0), "다시 새기기" if _line >= 0 else "다시 읽을 줄을 고르세요", "reread",
		not cost.is_empty() and world.player.growth.has_mats(cost), false)


func _draw_move(r: Rect2) -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var x0 := r.position.x + 18.0
	var y := r.position.y + 8.0
	draw_string(UiKit.serif(), Vector2(x0, y + 22.0), "한 장비의 룬 줄을 뽑아 다른 장비의 줄 자리에 옮겨 새깁니다", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 17, UiKit.BONE)
	draw_string(UiKit.SANS_R, Vector2(x0, y + 46.0), "단계 · 수치 · 깨어남이 그대로 옮겨집니다. 룬을 뽑힌 장비는 부서져 사라집니다. 받는 장비마다 옮겨 받는 줄은 하나입니다.",
		HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 12, UiKit.BONE_DIM)
	var src: Dictionary = g.bag[_msrc] if _msrc >= 0 and _msrc < g.bag.size() else {}
	var dst := world.gear_at(_mdst)
	var cw := (r.size.x - 36.0 - 40.0) * 0.5
	var top := y + 70.0
	for side in 2:
		var cx := x0 + float(side) * (cw + 40.0)
		var it: Dictionary = src if side == 0 else dst
		var head := "뽑을 장비 — 사라짐" if side == 0 else "받을 장비"
		draw_string(UiKit.SANS, Vector2(cx, top + 14.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.DANGER_EDGE.lightened(0.3) if side == 0 else UiKit.LIGHT)
		var yy := top + 26.0
		if it.is_empty():
			var er := Rect2(cx, yy, cw, 64.0)
			draw_rect(er, Color(UiKit.ALLOY_DIM, 0.4), false, 1.0)
			var t := "짐에서 장비를 누르세요" if side == 0 else "낀 장비나 짐의 장비를 누르세요"
			draw_string(UiKit.SANS_R, er.position + Vector2(14, 38), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
			continue
		yy = _item_head(Vector2(cx, yy), cw, it, 56.0) + 10.0
		var lines: Array = it.get("lines", [])
		for i in lines.size():
			var pick := (_msi == i) if side == 0 else (_mdi == i)
			var st := (3 if side == 0 else 1) if pick else 0
			var note := ""
			if side == 1 and int(it.get("moved_line", -1)) == i:
				note = "옮겨 받은 줄"
			_line_row(Rect2(cx, yy, cw, 30.0), it, i, st, "msl" if side == 0 else "mdl", note)
			yy += 34.0
		if lines.is_empty():
			draw_string(UiKit.SANS_R, Vector2(cx, yy + 16.0), "룬 줄이 없습니다", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
	# 가운데 화살
	var ay := top + 60.0
	var ax := x0 + cw + 8.0
	draw_line(Vector2(ax, ay), Vector2(ax + 24.0, ay), Color(UiKit.LIGHT, 0.7), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + 24.0, ay - 6.0), Vector2(ax + 32.0, ay), Vector2(ax + 24.0, ay + 6.0)]), Color(UiKit.LIGHT, 0.7))
	# 결과 · 비용
	var chk := Gear.move_check(cfg, src, _msi, dst, _mdi)
	var by2 := r.end.y - 62.0
	if chk.has("cost"):
		var t := "받을 장비의 「%s」 → 「%s」" % [_line_text(dst, _mdi), _line_text(src, _msi)]
		draw_string(UiKit.SANS, Vector2(x0, by2 - 52.0), t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 15, UiKit.GOLD)
		_cost_row(Vector2(x0, by2 - 18.0), chk["cost"])
	else:
		draw_string(UiKit.SANS_R, Vector2(x0, by2 - 18.0), str(chk.get("why", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0, 14, UiKit.BONE_DIM)
	if _msrc >= 0 or _mdst != "":
		var cr := Rect2(x0, by2 + 10.0, 110.0, 32.0)
		draw_rect(cr, Color(UiKit.ALLOY_DIM, 0.5), false, 1.0)
		draw_string(UiKit.SANS_R, cr.position + Vector2(14, 21), "고른 것 비우기", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)
		_hits.append([cr, "mclear", ""])
	_button(Rect2(r.end.x - 18.0 - 300.0, by2, 300.0, 50.0), "룬 옮기기", "move", chk.has("cost") and g.has_mats(chk["cost"]), true)
