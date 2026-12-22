class_name CraftWindow
extends Control
## 두르간 잿불 화로(g1.3.195, 설계안 「장비 손보기·상점·창고 v1」 — 강화 = 룬과 빛). 화면 가운데 큰 작업창.
## 왼쪽 세로 탭(빛 붓기 · 룬 모으기 · 부수기) · 가운데 작업대(고른 장비 · 빛 단계 · 룬 홈 · 결과 미리 보기 · 비용 · 큰 단추) ·
## 오른쪽 짐(낀 장비 줄 + 짐 칸). 짐 칸을 누르면 작업대에 올라간다. 되돌릴 수 없는 일(룬 모으기·부수기)은 꾹 눌러 채운다.
## 규칙은 World.craft_* · Gear.pour_* 이 갖고, 이 창은 그리고 고른 것을 World에 알리기만 한다.
## 모양 = UI·UX 기준서 v2 「잿빛 판화, 룬의 빛」(Ash 부품, 시안 C + 짐은 A 깨진 돌판): 창 틀 없이 세상이 잿빛 판화로 가라앉고,
## 가운데 바닥 빛 고리에 장비가 떠 있다. 빛을 부으면 고리 단계 홈이 켜진다. 색은 빛(고른 것·빛 색·단추)에만. 빛 색 = ActionBar.FAMILY.
## 시안 = g1-shots/UI-디자인-방향-시안-12-22/C-forge.jpg. 화면은 1600×900 설계 좌표로 그리고 창 크기에 맞춰 늘인다.

signal back_requested

const DW := 1600.0             ## 설계 화면(그리기 좌표)
const DH := 900.0
const CELL := 40.0
const GAP := 4.0
const RING := Vector2(585, 520)   ## 바닥 빛 고리 가운데
const COL_X := 905.0             ## 오른쪽 작업 글 줄
const COL_W := 272.0
const SLAB := Rect2(1196, 36, 376, 772)   ## 짐 돌판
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
var _veil: ColorRect             ## 창 뒤 잿빛 장막
var _s := 1.0                    ## 설계 → 화면 배율
var _o := Vector2.ZERO           ## 설계 (0,0)의 화면 자리


func setup(w: World) -> void:
	world = w
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_veil = Ash.veil()
	add_child(_veil)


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
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(DW, DH)
	position = Vector2.ZERO
	size = vs
	_s = minf(vs.x / DW, vs.y / DH)
	_o = (vs - Vector2(DW, DH) * _s) * 0.5


## 화면 자리 → 설계 자리.
func _d(p: Vector2) -> Vector2:
	return (p - _o) / _s


func tick(delta: float) -> void:
	if not visible:
		return
	_layout()
	Ash.tick(delta)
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
		_mouse = _d((event as InputEventMouseMotion).position)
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
		if (h[0] as Rect2).has_point(_d(mb.position)):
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
			var g0 := world.player.growth
			if _tab in ["fuse", "salvage"] or (_tab == "move" and _msrc < 0):
				if i >= 0 and i < g0.bag.size() and bool((g0.bag[i] as Dictionary).get("locked", false)) and not _fuse.has(i) and not _salv.has(i):
					_say = "잠근 장비다. 짐에서 Ctrl로 풀어야 쓸 수 있다."   # 12-22 점검: 골라지는 듯하다가 안 되던 것
					queue_redraw()
					return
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
			if got.is_empty():
				return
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
	_pool()
	draw_set_transform(_o, 0.0, Vector2(_s, _s))
	UiProbe.xform = Transform2D(0.0, Vector2(_s, _s), 0.0, _o)
	# 머리: 작업대 이름(띄운 글) + 큰 이름 + 작은 설명
	Ash.spaced(self, Vector2(84, 70), "%s의 %s" % [str(_person.get("name", "")), str(STATIONS[_station]["title"])], 16, Color(0.74, 0.7, 0.64), 0.32)
	_draw_head()
	_draw_tabs()
	match _tab:
		"pour":
			_draw_pour()
		"fuse":
			_draw_fuse()
		"salvage":
			_draw_salvage()
		"reread":
			_draw_reread()
		"move":
			_draw_move()
	_draw_bag()
	_draw_hover_card()
	draw_set_transform(Vector2.ZERO)
	UiProbe.xform = Transform2D.IDENTITY


## 작업대 빛 색: 화로 = 잿불, 해독대 = 룬 청록. 빛 붓기는 고른 빛 색.
func _accent() -> Color:
	if _station != "forge":
		return Ash.TEAL
	if _tab == "pour":
		var it := world.gear_at(_sel)
		return _hue_col(str(it.get("hue", _hue))) if not it.is_empty() else Ash.EMBER
	return Ash.EMBER


## 장막의 빛 웅덩이 = 바닥 고리 자리.
func _pool() -> void:
	if _veil == null:
		return
	_veil.size = size
	var k := 0.3
	var it := world.gear_at(_sel)
	if _tab == "pour" and not it.is_empty():
		k = 0.3 + 0.25 * float(it.get("lit", 0)) / float(Gear.pour_max(_cfg())) + 0.3 * _flash
	Ash.veil_pool(_veil, _o + (RING + Vector2(0, -150)) * _s, Vector2(420, 330) * _s, _accent(), k)


func _mat_col(m: String) -> Color:
	return Ash.EMBER if m in ["light", "cinder"] else Ash.TEAL


## 큰 이름 줄: 고른 장비가 있으면 장비 이름, 없으면 탭 이름.
func _draw_head() -> void:
	var it := world.gear_at(_sel) if _tab in ["pour", "reread"] else {}
	if it.is_empty():
		var tdef: Array = []
		for t: Array in STATIONS[_station]["tabs"]:
			if str(t[0]) == _tab:
				tdef = t
		Ash.text(self, Vector2(84, 122), str(tdef[1]), 38, Color(0.86, 0.83, 0.78), UiKit.serif())
		Ash.text(self, Vector2(84, 152), str(tdef[2]), Ash.BODY, Ash.TEXT_DIM)
		return
	var lit := int(it.get("lit", 0))
	var col := Gear.grade_color(int(it.get("grade", 1)))
	Ash.text(self, Vector2(84, 122), ("+%d  " % lit if lit > 0 else "") + str(it.get("name", "")), 38, col.lerp(Color(0.92, 0.89, 0.84), 0.45), UiKit.serif(), 0, 760.0)
	var slot := str(it.get("slot", ""))
	var sub := "%s %s · 아이템 레벨 %d" % [Gear.GRADE_NAMES[clampi(int(it.get("grade", 1)), 1, 5)], ItemCard.SLOT_NAMES.get(slot, slot), int(it.get("ilvl", 1))]
	if it.has("hue"):
		sub += " · 빛 색 " + str(Gear.HUE_NAMES.get(str(it["hue"]), ""))
	Ash.text(self, Vector2(84, 152), sub, Ash.BODY, Ash.TEXT_DIM)
	Ash.ornament(self, Vector2(84 + 230, 176), 460, 0.9)


## 왼쪽 탭(틀 없음) + 사람 말 + 돌아가기.
func _draw_tabs() -> void:
	var y := 262.0
	for t: Array in STATIONS[_station]["tabs"]:
		var on := _tab == str(t[0])
		var r := Rect2(Vector2(54, y - 28), Vector2(320, 64))
		Ash.tab(self, Vector2(84, y), str(t[1]), str(t[2]), on, r.has_point(_mouse), _accent())
		_hits.append([r, "tab", str(t[0])])
		y += 84.0
	if _say != "":
		Ash.para(self, Vector2(84, 836), "「%s」 — %s" % [_say, str(_person.get("name", ""))], 760.0, Ash.BODY, Color(0.8, 0.75, 0.67), 1.45, 2)
	var br := Ash.link(self, Vector2(84, 548), "돌아가기  ·  Esc", false, Rect2(Vector2(76, 528), Vector2(170, 30)).has_point(_mouse), _accent())
	_hits.append([br, "back", ""])


func _cell_glyph(it: Dictionary) -> String:
	var glyph := str(it.get("kind", it.get("slot", "")))
	if not InfoWindow.GLYPH_ORDER.has(glyph):
		glyph = str(it.get("slot", "helm"))
	return glyph


func _glyph(r: Rect2, glyph: String, col: Color, k := 0.8) -> void:
	if Ash.item(self, Rect2(r.get_center() - r.size * k * 0.62, r.size * k * 1.24), glyph, Color(1, 1, 1, col.a).lerp(col.lerp(Color.WHITE, 0.6), 0.0)):
		return
	var gi := maxi(InfoWindow.GLYPH_ORDER.find(glyph), 0)
	var gs := minf(r.size.x, r.size.y) * k
	draw_texture_rect_region(InfoWindow.GLYPHS, Rect2(r.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)),
		Rect2(float(gi % 4) * 128.0, floorf(float(gi) / 4.0) * 128.0, 128.0, 128.0), col)


## 장비 색: 잿빛 세상 — 등급 색을 눌러 두고, 고른 것만 제 빛.
func _item_col(it: Dictionary, lit_up: bool) -> Color:
	var col := Gear.grade_color(int(it.get("grade", 1)))
	return col.lightened(0.3) if lit_up else col.lerp(Color(0.62, 0.6, 0.57), 0.45)


## 돌판 칸(짐·낀 장비): 깎은 홈 + 부위 새김 + 빛 단계. mark = 0 없음 · 1 고름 · 2 부술 것 · 3 뽑힐 것.
func _cell(r: Rect2, it: Dictionary, mark := 0, empty_glyph := "") -> void:
	var hov := r.has_point(_mouse)
	if it.is_empty():
		Ash.cell(self, r, 1 if hov else 0)
		if empty_glyph != "":
			_glyph(r, empty_glyph, Color(Ash.ETCH, 0.3), 0.7)
		return
	var grade := int(it.get("grade", 1))
	var st := 2 if mark == 1 else (1 if hov else (4 if grade >= 3 else 0))
	Ash.cell(self, r, st, _accent() if mark == 1 else Gear.grade_color(grade))
	if grade >= 2:   # 등급 빛이 홈 바닥에서 올라옴(로아·라엪 칸 원리)
		var gc := Gear.grade_color(grade)
		for k in 4:
			var hh := r.size.y * (0.5 - 0.1 * k)
			draw_rect(Rect2(Vector2(r.position.x + 3, r.end.y - 3 - hh), Vector2(r.size.x - 6, hh)), Color(gc, 0.05))
	if it.has("hue"):   # 빛 부은 장비: 홈 아래에 빛 색 줄(빛 단계만큼)
		var k := float(it.get("lit", 0)) / float(Gear.pour_max(_cfg()))
		var hc := _hue_col(str(it["hue"]))
		draw_line(Vector2(r.position.x + 5.0, r.end.y - 3.0), Vector2(r.position.x + 5.0 + (r.size.x - 10.0) * k, r.end.y - 3.0), hc, 2.0)
	_glyph(r, _cell_glyph(it), _item_col(it, mark == 1 or hov), 0.86)
	var lit := int(it.get("lit", 0))
	if lit > 0:
		var t := "+%d" % lit
		UiProbe.ds(self, UiKit.SANS, r.position + Vector2(r.size.x - 4.0 - UiKit.SANS.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 14), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, _hue_col(str(it.get("hue", "ember"))).lightened(0.4))
	if mark == 3:   # 룬을 뽑을 장비(사라짐)
		draw_polyline(Ash.closed(Ash.chamfer(r.grow(2.0), 8.0)), Ash.DANGER, 2.0, true)
	elif mark == 2:   # 부술 것: 금 간 표시
		draw_colored_polygon(Ash.chamfer(r.grow(-3.0), 6.0), Color(0, 0, 0, 0.45))
		var c := r.get_center()
		var cc := Ash.DANGER.lerp(Color.WHITE, 0.25)
		draw_polyline(PackedVector2Array([c + Vector2(-r.size.x * 0.32, -r.size.y * 0.3), c + Vector2(-4, -3), c + Vector2(3, 4), c + Vector2(r.size.x * 0.3, r.size.y * 0.32)]), cc, 2.0, true)
		draw_line(c + Vector2(-4, -3), c + Vector2(r.size.x * 0.22, -r.size.y * 0.26), cc, 1.5, true)


## 둥근 홈 위에 장비(작업 자리 — 시안 C). on = 빛을 받음.
func _socket_item(c: Vector2, rad: float, it: Dictionary, on: bool, col: Color, state := -1) -> void:
	Ash.socket(self, c, rad, state if state >= 0 else (2 if on else 0), col)
	if not it.is_empty():
		_glyph(Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), _cell_glyph(it), _item_col(it, on), 0.78)


## 오른쪽 깨진 돌판: 재료 넷(늘 보임) · 낀 장비 · 짐.
func _draw_bag() -> void:
	var g := world.player.growth
	Ash.slab_tex(self, SLAB)
	var x0 := SLAB.position.x + 14.0
	var w := SLAB.size.x - 28.0
	var y := SLAB.position.y + 42.0
	Ash.heading(self, Vector2(x0, y), w, "재료")
	y += 30.0
	var mw := w / 4.0
	for k in Gear.MATS.size():
		var m: String = Gear.MATS[k]
		var cx := x0 + float(k) * mw + mw * 0.5
		Ash.mat(self, Vector2(cx, y + 16.0), 52.0, m)
		Ash.text(self, Vector2(cx, y + 54.0), str(g.mat(m)), Ash.BODY, Ash.TEXT, UiKit.SANS, 1)
		Ash.text(self, Vector2(cx, y + 74.0), str(Gear.MAT_NAMES[m]), Ash.SMALL, Ash.TEXT_DIM, null, 1)
	y += 112.0
	Ash.heading(self, Vector2(x0, y), w, "낀 장비")
	y += 28.0
	for k in Gear.EQUIP_KEYS.size():
		var key: String = Gear.EQUIP_KEYS[k]
		var cr := Rect2(x0 + float(k) * (CELL + GAP), y, CELL, CELL)
		var it: Dictionary = g.equip.get(key, {})
		var emark := 1 if (_sel == "equip:" + key and _tab in ["pour", "reread"]) or (_tab == "move" and _mdst == "equip:" + key) else 0
		_cell(cr, it, emark, "ring" if key.begins_with("ring") else (Gear.slot_of_key(key) if key != "weapon" else "greatsword"))
		if not it.is_empty():
			_hits.append([cr, "equip", key])
	y += CELL + 42.0
	Ash.heading(self, Vector2(x0, y), w, "짐  %d / %d" % [g.bag.size(), g.bag_size()])
	if _tab == "move":   # 두 번 고르는 탭만 지금 고를 차례를 알림
		Ash.text(self, Vector2(x0, y + 36.0), "먼저 뽑을 것, 다음 받을 것" if _msrc < 0 or _mdst != "" else "받을 장비를 누르세요", Ash.SMALL, Ash.TEXT_DIM)
	y += 50.0
	for i in g.bag_size():
		var cr := Rect2(x0 + float(i % BAG_COLS) * (CELL + GAP), y + floorf(float(i) / BAG_COLS) * (CELL + GAP), CELL, CELL)
		if cr.end.y > SLAB.end.y - 14.0:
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


## 마우스 올린 칸의 장비 카드(돌판 왼쪽에 띄움).
func _draw_hover_card() -> void:
	for h: Array in _hits:
		var r: Rect2 = h[0]
		if not r.has_point(_mouse) or not (str(h[1]) in ["bag", "equip"]):
			continue
		var it := world.gear_at(("bag:" if str(h[1]) == "bag" else "equip:") + str(h[2]))
		if it.is_empty():
			return
		var rows := ItemCard.rows(world, it, null)
		var hh := ItemCard.height(rows)
		var x := r.position.x - ItemCard.W - 14.0
		var y := clampf(r.position.y - 20.0, 8.0, DH - hh - 8.0)
		ItemCard.draw(self, Vector2(x, y), rows, int(it.get("grade", 1)))
		return


## 큰 빛 단추. hold = 꾹 눌러 채우는 단추(되돌릴 수 없는 일 — 붉은 밑줄).
func _button(at: Vector2, label: String, id: String, ok: bool, hold: bool, sub := "") -> void:
	var r := Rect2(at + Vector2(0, -40), Vector2(272, 64))
	var st := 2 if not ok else (1 if r.has_point(_mouse) else 0)
	var hk := clampf(_hold_t / HOLD_S, 0.0, 1.0) if hold and _hold == id else 0.0
	if hold and ok and sub == "":
		sub = "꾹 눌러 채운다 · 되돌릴 수 없음"
	Ash.plaque(self, r, label, st, _accent(), hold, hk, 24)
	if sub != "":
		Ash.text(self, Vector2(r.get_center().x, r.end.y + 24.0), sub, Ash.SMALL, Color(0.72, 0.66, 0.58) if st != 2 else Ash.TEXT_OFF, null, 1)
	if ok:
		_hits.append([r, "hold" if hold else "do", id])


## 비용: 재료 그림 + 필요 / 가진 것(시안 C — 상자 없음). 모자라면 흐리게 + 「부족」.
func _cost_row(at: Vector2, cost: Dictionary) -> void:
	var g := world.player.growth
	var x := at.x
	for m: String in Gear.MATS:
		if not cost.has(m):
			continue
		var enough := g.mat(m) >= int(cost[m])
		Ash.mat(self, Vector2(x + 18.0, at.y - 4.0), 46.0, m)
		var w := Ash.text(self, Vector2(x + 40.0, at.y - 2.0), str(int(cost[m])), 18, Ash.TEXT if enough else Ash.TEXT_OFF, UiKit.SANS)
		w = maxf(w, Ash.text(self, Vector2(x + 40.0, at.y + 18.0), "/ %d" % g.mat(m), Ash.SMALL, Ash.TEXT_DIM))
		if not enough:
			Ash.text(self, Vector2(x + 40.0, at.y + 38.0), "부족", Ash.SMALL, Ash.DANGER.lerp(Color.WHITE, 0.3), UiKit.SANS)
		x += 52.0 + w


## 룬 줄 한 줄(시안 C: ◆ 글 · 오른쪽 단계). state: 0 보통 · 1 고름 · 2 흐림 · 3 붉음(사라질 줄). 돌려줌 = 쓴 높이.
func _line_row(at: Vector2, w: float, it: Dictionary, i: int, state: int, kind: String, note := "", tier_to := false) -> float:
	var l: Dictionary = it["lines"][i]
	var hr := Rect2(at + Vector2(-10, -24), Vector2(w + 20.0, 36))
	var hov := kind != "" and hr.has_point(_mouse)
	var c := _accent() if state == 1 else (Ash.DANGER if state == 3 else Ash.TEXT)
	if state == 1 or state == 3:
		Ash.glow(self, at + Vector2(w * 0.4, -6), Vector2(w * 0.6, 20), c, 0.22)
	elif hov:
		Ash.rule(self, at + Vector2(0, 9), at + Vector2(w, 9), 0.8)
	var fl := _flash if _flash_line == i else 0.0
	if fl > 0.0:
		Ash.glow(self, at + Vector2(w * 0.4, -6), Vector2(w * 0.6, 22), _accent(), 0.5 * fl)
	var gem := at + Vector2(6, -6)
	Ash.diamond(self, gem, 6.0, c.lerp(Color.WHITE, 0.3) if state in [1, 3] else Color(Ash.ETCH, 0.9), not (state in [1, 3] or int(l.get("awake", 0)) > 0))
	var t := int(l["tier"])
	var tt: String = Gear.TIER_NAMES[clampi(t, 1, 5)]
	if tier_to and t < 5:
		tt += " → " + Gear.TIER_NAMES[t + 1]
	if int(l.get("awake", 0)) > 0:
		tt = "깨어남 ×%d · " % int(l["awake"]) + tt
	if note != "":
		tt = note + " · " + tt
	var tw := UiKit.serif().get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var tc := Ash.TEXT_OFF if state == 2 else (c.lerp(Color.WHITE, 0.6) if state in [1, 3] else (Color.WHITE if hov else Ash.TEXT))
	var ls := UiKit.wrap_words(_line_text(it, i), UiKit.SANS_R, Ash.BODY, w - tw - 34.0)
	for k in mini(ls.size(), 2):
		Ash.text(self, at + Vector2(22, float(k) * 21.0), ls[k], Ash.BODY, tc)
	Ash.text(self, Vector2(at.x + w, at.y), tt, 15, c.lerp(Color.WHITE, 0.3) if state in [1, 3] else Ash.TEXT_DIM, UiKit.serif(), 2)
	if kind != "":
		_hits.append([hr.grow_individual(0, 0, 0, 21.0 * float(mini(ls.size(), 2) - 1)), kind, str(i)])
	return 36.0 + 21.0 * float(mini(ls.size(), 2) - 1)


# --- 빛 붓기

func _draw_pour() -> void:
	var cfg := _cfg()
	var it := world.gear_at(_sel)
	var pmax := Gear.pour_max(cfg)
	var aw: Array = (Gear.craft_cfg(cfg).get("pour", {}) as Dictionary).get("awaken", [5, 10, 15])
	var x := COL_X
	if it.is_empty():
		Ash.ring(self, RING, 205, 78, pmax, 0, aw, Ash.EMBER, 0.0, false)
		Ash.text(self, RING + Vector2(0, -190), "빛을 부을 장비를 고르세요", 24, Ash.TEXT, UiKit.serif(), 1)
		Ash.heading(self, Vector2(x, 240), COL_W, "빛 붓기")
		Ash.para(self, Vector2(x, 276), "빛 조각을 녹여 장비의 룬 홈에 붓습니다. 한 단마다 바탕 수치가 오르고, +5 · +10 · +15 단에서 룬 줄 하나가 깨어나 한 단계 오릅니다. 실패하지 않습니다.", COL_W, Ash.BODY, Ash.TEXT_DIM, 1.55)
		return
	var lit := int(it.get("lit", 0))
	var hue := str(it.get("hue", _hue))
	var hc := _hue_col(hue)
	var cost := Gear.pour_cost(cfg, it)
	var awk := Gear.pour_awakens(cfg, it) > 0 and not Gear.awaken_lines(it).is_empty()
	# 가운데: 바닥 빛 고리 + 그 위에 뜬 장비
	var kk := 0.35 + 0.65 * float(lit) / float(pmax) + 0.5 * _flash
	Ash.ring(self, RING, 205, 78, pmax, lit, aw, hc, minf(kk, 1.2), not cost.is_empty())
	var fc := RING + Vector2(0, -190 + sin(Ash.t * 1.4) * 5.0)
	Ash.embers(self, RING, 300, 330, hc, 10 + lit * 2, 0.4 + 0.6 * kk)
	Ash.glow(self, fc, Vector2(190, 200), hc, 0.16 + 0.3 * kk)
	_glyph(Rect2(fc - Vector2(170, 170), Vector2(340, 340)), _cell_glyph(it), Gear.grade_color(int(it.get("grade", 1))).lerp(Color.WHITE, 0.35).lerp(hc, 0.25 * kk), 1.0)
	Ash.spaced(self, RING + Vector2(-78, 196), "빛 단계 %d / %d" % [lit, pmax], 16, hc.lerp(Color(0.85, 0.8, 0.72), 0.5), 0.25)
	# 빛 색 다섯(고리 아래)
	var has_hue := it.has("hue")
	var hcnt := Gear.hue_counts(world.player.growth.equip)
	var hy := RING.y + 246.0
	var hx := RING.x - 2.5 * 100.0
	for h: String in Gear.HUES:
		var cur := (str(it["hue"]) == h) if has_hue else (_hue == h)
		var c := _hue_col(h)
		var p := Vector2(hx + 50.0, hy)
		var hr := Rect2(p - Vector2(46, 22), Vector2(92, 56))
		var hov := hr.has_point(_mouse)
		Ash.crystal(self, p, 58.0 if cur else 50.0, c, cur or hov)
		Ash.text(self, p + Vector2(0, 36), "%s · %d" % [Gear.HUE_NAMES[h], int(hcnt.get(h, 0))], Ash.SMALL, c.lerp(Color.WHITE, 0.45) if cur else Ash.TEXT_DIM, null, 1)
		_hits.append([hr, "hue", h])
		hx += 100.0
	# 오른쪽: 룬 줄 · 미리 보기 · 비용 · 단추
	var y := 236.0
	var lines: Array = it.get("lines", [])
	var nxt := lit + 1
	while nxt <= pmax and not aw.has(nxt):
		nxt += 1
	var head := ("+%d 단 — 깨울 룬 줄을 고르세요" % (lit + 1)) if awk else ("새겨진 룬 · 다음 깨우기 +%d" % nxt if nxt <= pmax else "새겨진 룬")
	Ash.heading(self, Vector2(x, y), COL_W, head, 14)
	y += 38.0
	if lines.is_empty():
		Ash.para(self, Vector2(x, y), "룬 줄이 없는 빈 장비 — 빛은 부을 수 있지만 깨울 룬이 없습니다.", COL_W)
		y += 52.0
	var awl := Gear.awaken_lines(it)
	for i in lines.size():
		var can := awk and awl.has(i)
		var st := 1 if (can and _line == i) else (0 if (can or not awk) else 2)
		y += _line_row(Vector2(x, y), COL_W, it, i, st, "line" if can else "", "", can and _line == i)
	if cost.is_empty():
		Ash.glow_text(self, Vector2(x, y + 30.0), "빛이 가득 찼습니다", 22, hc)
		return
	y += 10.0
	var nb := Gear.lit_base(cfg, it, lit + 1)
	for k: String in (it.get("base", {}) as Dictionary):
		var a := Gear.base_text(k, float(it["base"][k]))
		var b := Gear.base_text(k, float(nb[k]))
		var w := Ash.text(self, Vector2(x, y), a, Ash.BODY, Ash.TEXT)
		Ash.text(self, Vector2(x + w + 8.0, y), "→  " + b.get_slice(" ", b.get_slice_count(" ") - 1), Ash.BODY, hc.lerp(Color.WHITE, 0.5), UiKit.SANS)
		y += 24.0
	var rs := _res_text(hue)
	if rs != "":
		Ash.para(self, Vector2(x, y + 8.0), "같은 빛 색 2 · 4 · 6개 = 공명  " + rs, COL_W, Ash.SMALL, Ash.TEXT_DIM, 1.45, 2)
	if has_hue:
		Ash.text(self, Vector2(x, y + 54.0), "빛 색 바꾸기 = 빛 조각 %d" % int(Gear.rehue_cost(cfg, it).get("light", 0)), Ash.SMALL, Ash.TEXT_DIM)
	_cost_row(Vector2(x, 650), cost)
	var ok := world.player.growth.has_mats(cost) and (not awk or _line >= 0)
	var label := ("빛 붓기  +%d" % (lit + 1)) if not awk else ("룬 깨우기  +%d" % (lit + 1))
	var sub := "확정 — 실패하지 않는다"
	if awk and _line < 0:
		label = "깨울 룬을 고르세요"
		sub = ""
	_button(Vector2(x, 744), label, "pour", ok, false, sub)


func _res_text(hue: String) -> String:
	var rc: Dictionary = (Gear.craft_cfg(_cfg()).get("resonance", {}) as Dictionary).get(hue, {})
	if rc.is_empty():
		return ""
	var parts := PackedStringArray()
	for v: Variant in rc.get("val", []):
		parts.append(ItemCard._num(float(v) * 100.0) + "%")
	return "%s %s" % [ItemCard.STAT_NAMES.get(str(rc["stat"]), str(rc["stat"])), " · ".join(parts)]


# --- 룬 모으기: 홈 셋 → 도관 → 빛 고리 가운데 하나

func _draw_fuse() -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var items := []
	for i in _fuse_n():
		var it: Dictionary = g.bag[_fuse[i]] if i < _fuse.size() and _fuse[i] < g.bag.size() else {}
		if not it.is_empty():
			items.append(it)
	var cost := Gear.fuse_cost(cfg, items, _fuse_slot != "") if items.size() == _fuse_n() else {}
	var ready := not cost.is_empty()
	var ng := int((items[0] as Dictionary).get("grade", 1)) + 1 if not items.is_empty() else 0
	var ncol := Gear.grade_color(ng) if ng > 0 else Ash.EMBER
	Ash.ring(self, RING, 205, 78, 0, 0, [], ncol if ready else Ash.EMBER, 1.0 if ready else 0.25, false, 23)
	var spots := [RING + Vector2(-220, -250), RING + Vector2(0, -330), RING + Vector2(220, -250)]
	for i in _fuse_n():
		var p: Vector2 = spots[mini(i, spots.size() - 1)]
		var filled := i < items.size()
		Ash.conduit(self, PackedVector2Array([p + Vector2(0, 48), p.lerp(RING, 0.55) + Vector2(0, 10), RING + Vector2(0, -24)]), ncol if ready else Ash.EMBER, filled, 0.8)
	for i in _fuse_n():
		var p: Vector2 = spots[mini(i, spots.size() - 1)]
		var it: Dictionary = items[i] if i < items.size() else {}
		_socket_item(p, 46.0, it, not it.is_empty(), Ash.EMBER)
	Ash.node(self, RING + Vector2(0, -24), 10.0, 1.0 if ready else 0.0, ncol)
	var rl: String = "같은 등급 셋" if not ready else Gear.GRADE_NAMES[clampi(ng, 1, 5)]
	if ready:
		Ash.glow_text(self, RING + Vector2(0, 176), rl, 26, ncol, 1)
	else:
		Ash.text(self, RING + Vector2(0, 176), rl, 22, Ash.TEXT_DIM, UiKit.serif(), 1)
	# 오른쪽
	var x := COL_X
	var y := 236.0
	Ash.heading(self, Vector2(x, y), COL_W, "같은 등급 셋 → 한 등급 위 하나", 14)
	y += 34.0
	y += 24.0 * float(Ash.para(self, Vector2(x, y), "아이템 레벨은 넣은 것 중 가장 높은 것을 따릅니다. 나올 룬은 무작위, 등급만 정해집니다. 고대 유물은 더 모을 수 없습니다.", COL_W, Ash.BODY, Ash.TEXT_DIM, 1.5))
	y += 18.0
	Ash.heading(self, Vector2(x, y), COL_W, "나올 부위", 14)
	y += 34.0
	var sx := x
	for s: String in [""] + Gear.SLOTS:
		var lab := "넣은 것 중 하나" if s == "" else str(ItemCard.SLOT_NAMES.get(s, s))
		var lw := UiKit.SANS.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, Ash.BODY).x
		if sx + lw > x + COL_W:
			sx = x
			y += 32.0
		var probe := Rect2(Vector2(sx - 8, y - 20), Vector2(lw + 16, 30))
		var r := Ash.link(self, Vector2(sx, y), lab, _fuse_slot == s, probe.has_point(_mouse), Ash.EMBER)
		_hits.append([r, "fslot", s])
		sx += lw + 20.0
	y += 44.0
	var why := ""
	if items.size() < _fuse_n():
		why = "오른쪽 짐에서 같은 등급 장비 %d개를 고르세요  (%d / %d)" % [_fuse_n(), items.size(), _fuse_n()]
	elif not ready:
		why = "등급이 같아야 하고, 고대 유물은 모을 수 없습니다"
	if why != "":
		Ash.para(self, Vector2(x, y), why, COL_W, Ash.BODY, Ash.TEXT)
	if ready:
		_cost_row(Vector2(x, 650), cost)
	if not _fuse.is_empty():
		var probe := Rect2(Vector2(x + 172, 790), Vector2(130, 30))
		_hits.append([Ash.link(self, Vector2(x + 180, 846), "고른 것 비우기", false, probe.has_point(_mouse)), "fclear", ""])
	_button(Vector2(x, 744), "룬 모으기", "fuse", ready and g.has_mats(cost), true)


# --- 부수기

func _draw_salvage() -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var total := {}
	var byg := {}
	var picked: Array = []
	for i: Variant in _salv:
		if int(i) >= g.bag.size():
			continue
		var it: Dictionary = g.bag[int(i)]
		picked.append(it)
		var got := Gear.salvage_yield(cfg, it)
		for m: String in got:
			total[m] = int(total.get(m, 0)) + int(got[m])
		var gr := int(it.get("grade", 1))
		byg[gr] = int(byg.get(gr, 0)) + 1
	# 가운데: 고른 장비가 고리 위에 부채꼴로 — 금 간 채
	var on := not picked.is_empty()
	Ash.ring(self, RING, 205, 78, 0, 0, [], Ash.EMBER, 0.8 if on else 0.2, false, 37)
	var n := mini(picked.size(), 14)
	for k in n:
		var a := PI + PI * (float(k) + 0.5) / float(n)
		var p := RING + Vector2(cos(a) * 230.0, -150.0 + sin(a) * 150.0)
		_socket_item(p, 28.0, picked[k], false, Ash.EMBER)
		draw_line(p + Vector2(-12, -14), p + Vector2(10, 12), Ash.DANGER.lerp(Color.WHITE, 0.2), 1.6, true)
	if picked.size() > n:
		Ash.text(self, RING + Vector2(0, -330), "외 %d개" % (picked.size() - n), Ash.SMALL, Ash.TEXT_DIM, null, 1)
	if on:
		Ash.glow_text(self, RING + Vector2(0, -130), "부술 것 %d개" % picked.size(), 28, Ash.EMBER, 1)
		var parts := PackedStringArray()
		for gr in range(1, 6):
			if byg.has(gr):
				parts.append("%s %d" % [Gear.GRADE_NAMES[gr], int(byg[gr])])
		Ash.text(self, RING + Vector2(0, -96), " · ".join(parts), Ash.BODY, Ash.TEXT, null, 1)
	else:
		Ash.text(self, RING + Vector2(0, -150), "부술 장비를 고르세요", 24, Ash.TEXT, UiKit.serif(), 1)
		Ash.text(self, RING + Vector2(0, -118), "짐에서 누르거나, 오른쪽에서 한 번에 고릅니다", Ash.BODY, Ash.TEXT_DIM, null, 1)
	# 받을 재료: 고리 안 네 자리
	for k in Gear.MATS.size():
		var m: String = Gear.MATS[k]
		var cnt := int(total.get(m, 0))
		var p := RING + Vector2(-180.0 + 120.0 * k, 8)
		Ash.mat(self, p + Vector2(0, -12), 62.0, m, Color.WHITE if cnt > 0 else Color(0.5, 0.5, 0.5, 0.7))
		Ash.text(self, p + Vector2(0, 30), "+%d" % cnt, 18, _mat_col(m).lerp(Color.WHITE, 0.45) if cnt > 0 else Ash.TEXT_OFF, UiKit.SANS, 1)
	# 오른쪽
	var x := COL_X
	var y := 236.0
	Ash.heading(self, Vector2(x, y), COL_W, "장비를 부숴 룬만 걷어 낸다", 14)
	y += 34.0
	y += 24.0 * float(Ash.para(self, Vector2(x, y), "룬 먼지 · 각인 파편은 룬을 깨우고 모으는 데, 빛 조각 · 불씨는 빛을 붓는 데 씁니다. 빛을 부은 장비는 부은 빛의 절반이 돌아옵니다. 낀 장비는 부술 수 없습니다.", COL_W, Ash.BODY, Ash.TEXT_DIM, 1.5))
	y += 20.0
	Ash.heading(self, Vector2(x, y), COL_W, "한 번에 고르기 — 빛 부은 장비는 빠짐", 14)
	y += 36.0
	for q: Array in [["1", "빈 것 모두"], ["2", "룬 스민 이하 모두"], ["3", "각인된 이하 모두"]]:
		var probe := Rect2(Vector2(x - 8, y - 20), Vector2(220, 30))
		var r := Ash.link(self, Vector2(x, y), str(q[1]), false, probe.has_point(_mouse), Gear.grade_color(int(q[0])))
		Ash.diamond(self, Vector2(x - 14, y - 6), 4.0, Gear.grade_color(int(q[0])))
		_hits.append([r, "sall", str(q[0])])
		y += 32.0
	var probe2 := Rect2(Vector2(x - 8, y - 20), Vector2(160, 30))
	_hits.append([Ash.link(self, Vector2(x, y), "고른 것 비우기", false, probe2.has_point(_mouse)), "sclear", ""])
	_button(Vector2(x, 744), "고른 %d개 부수기" % picked.size(), "salvage", on, true)


# --- 해독가: 다시 새기기 · 룬 옮기기(g1.3.196)

func _draw_reread() -> void:
	var cfg := _cfg()
	var it := world.gear_at(_sel)
	var x := COL_X
	if it.is_empty():
		Ash.ring(self, RING, 205, 78, 0, 0, [], Ash.TEAL, 0.2, false, 47)
		Ash.text(self, RING + Vector2(0, -190), "다시 읽을 장비를 고르세요", 24, Ash.TEXT, UiKit.serif(), 1)
		Ash.heading(self, Vector2(x, 240), COL_W, "다시 새기기")
		Ash.para(self, Vector2(x, 276), "룬 줄 하나를 렌즈로 다시 읽어 새 결 셋 중 하나를 고르거나 그대로 둡니다. 장비마다 처음 고른 줄만 다시 새길 수 있고, 깨어난 단계는 새 줄에도 남습니다.", COL_W, Ash.BODY, Ash.TEXT_DIM, 1.55)
		return
	var locked := int(it.get("reread_line", -1))
	var pending := it.has("reread_offers")
	Ash.ring(self, RING, 205, 78, 0, 0, [], Ash.TEAL, 0.6 + 0.4 * _flash, false, 47)
	var fc := RING + Vector2(0, -200 + sin(Ash.t * 1.4) * 5.0)
	Ash.glow(self, fc, Vector2(160, 180), Ash.TEAL, 0.25)
	_glyph(Rect2(fc - Vector2(140, 140), Vector2(280, 280)), _cell_glyph(it), Gear.grade_color(int(it.get("grade", 1))).lerp(Color.WHITE, 0.35), 1.0)
	var y := 236.0
	var lines: Array = it.get("lines", [])
	Ash.heading(self, Vector2(x, y), COL_W, "새겨진 룬" + (" — 다시 읽을 줄을 고르세요" if locked < 0 and not pending else ""), 14)
	y += 30.0
	if locked >= 0:
		Ash.text(self, Vector2(x, y), "%d번째 줄만 다시 새길 수 있음 · %d번 새김" % [locked + 1, int(it.get("rereads", 0))], Ash.SMALL, Ash.TEXT_DIM)
		y += 30.0
	else:
		y += 8.0
	if lines.is_empty():
		Ash.para(self, Vector2(x, y), "룬 줄이 없는 빈 장비는 다시 읽을 것이 없습니다.", COL_W)
		return
	for i in lines.size():
		var can := not pending and (locked < 0 or locked == i)
		var st := 1 if _line == i else (2 if not can and not (pending and locked == i) else 0)
		y += _line_row(Vector2(x, y), COL_W, it, i, st, "line" if can else "", "굳은 줄" if locked == i else "")
	if pending:
		y += 14.0
		Ash.heading(self, Vector2(x, y), COL_W, "렌즈에 비친 결 — 하나를 고르세요", 14)
		y += 34.0
		var offers: Array = it["reread_offers"]
		var sk := {}
		for kk: StringName in world.player.skills:
			sk[str(kk)] = str(world.player.skills[kk].get("name", str(kk)))
		for k in offers.size() + 1:
			var keep := k == 0
			var l: Dictionary = (it["lines"] as Array)[locked] if keep else offers[k - 1]
			var label := ("그대로 두기 — " if keep else "") + Gear.line_text(cfg, l, sk)
			var ls := UiKit.wrap_words(label, UiKit.SANS, Ash.BODY, COL_W - 24.0)
			var hr := Rect2(Vector2(x - 10, y - 24), Vector2(COL_W + 20, 14.0 + 22.0 * ls.size()))
			var hov := hr.has_point(_mouse)
			if hov:
				Ash.glow(self, hr.get_center(), hr.size * 0.6, Ash.TEAL, 0.25)
			Ash.diamond(self, Vector2(x + 6, y - 6), 5.0, Ash.TEAL if not keep else Ash.ETCH, keep)
			for li in ls.size():
				Ash.text(self, Vector2(x + 22, y + 22.0 * li), ls[li], Ash.BODY, Color.WHITE if hov else (Ash.TEXT if not keep else Ash.TEXT_DIM), UiKit.SANS)
			_hits.append([hr, "offer", str(k - 1)])
			y += 22.0 * ls.size() + 16.0
		return
	var cost := Gear.reread_cost(cfg, it, _line)
	if not cost.is_empty():
		_cost_row(Vector2(x, 650), cost)
		Ash.text(self, Vector2(x, 616), "값은 다시 새길 때마다 %s배로 오릅니다" % ItemCard._num(float((Gear.craft_cfg(cfg).get("reread", {}) as Dictionary).get("grow", 1.5))),
			Ash.SMALL, Ash.TEXT_DIM)
	_button(Vector2(x, 744), "다시 새기기" if _line >= 0 else "줄을 고르세요", "reread", not cost.is_empty() and world.player.growth.has_mats(cost), false)


func _draw_move() -> void:
	var g := world.player.growth
	var cfg := _cfg()
	var src: Dictionary = g.bag[_msrc] if _msrc >= 0 and _msrc < g.bag.size() else {}
	var dst := world.gear_at(_mdst)
	var both := _msi >= 0 and _mdi >= 0
	# 가운데: 왼쪽 뽑을 장비(붉은 홈) → 도관 → 오른쪽 받을 장비
	Ash.ring(self, RING, 205, 78, 0, 0, [], Ash.TEAL, 0.6 if both else 0.2, false, 59)
	var ps := RING + Vector2(-190, -210)
	var pd := RING + Vector2(190, -210)
	Ash.conduit(self, PackedVector2Array([ps + Vector2(64, 0), RING + Vector2(0, -260), pd - Vector2(64, 0)]), Ash.TEAL, both)
	_socket_item(ps, 60.0, src, not src.is_empty(), Ash.DANGER, 2 if not src.is_empty() else 0)
	_socket_item(pd, 60.0, dst, not dst.is_empty(), Ash.TEAL)
	Ash.text(self, ps + Vector2(0, 92), "뽑을 장비 — 사라짐", Ash.BODY, Ash.DANGER.lerp(Color.WHITE, 0.4), UiKit.serif(), 1)
	Ash.text(self, pd + Vector2(0, 92), "받을 장비", Ash.BODY, Ash.TEAL.lerp(Color.WHITE, 0.4), UiKit.serif(), 1)
	if not src.is_empty():
		Ash.text(self, ps + Vector2(0, 116), str(src.get("name", "")), Ash.SMALL, _item_col(src, true), null, 1, 260.0)
	else:
		Ash.text(self, ps + Vector2(0, 116), "짐에서 누르세요", Ash.SMALL, Ash.TEXT_DIM, null, 1)
	if not dst.is_empty():
		Ash.text(self, pd + Vector2(0, 116), str(dst.get("name", "")), Ash.SMALL, _item_col(dst, true), null, 1, 260.0)
	else:
		Ash.text(self, pd + Vector2(0, 116), "낀 장비나 짐에서 누르세요", Ash.SMALL, Ash.TEXT_DIM, null, 1)
	Ash.para(self, RING + Vector2(-250, 140), "단계 · 수치 · 깨어남이 그대로 옮겨집니다. 받는 장비마다 옮겨 받는 줄은 하나입니다.", 500.0, Ash.SMALL, Ash.TEXT_DIM, 1.45, 2)
	# 오른쪽: 뽑을 줄 · 받을 자리
	var x := COL_X
	var y := 216.0
	for side in 2:
		var it: Dictionary = src if side == 0 else dst
		Ash.heading(self, Vector2(x, y), COL_W, "뽑을 줄" if side == 0 else "바꿀 자리", 14)
		y += 34.0
		if it.is_empty():
			Ash.text(self, Vector2(x, y), "장비를 먼저 고르세요", Ash.BODY, Ash.TEXT_DIM)
			y += 40.0
			continue
		var lines: Array = it.get("lines", [])
		if lines.is_empty():
			Ash.text(self, Vector2(x, y), "룬 줄이 없습니다", Ash.BODY, Ash.TEXT_DIM)
			y += 40.0
		for i in lines.size():
			var pick := (_msi == i) if side == 0 else (_mdi == i)
			var note := "옮겨 받은 줄" if side == 1 and int(it.get("moved_line", -1)) == i else ""
			y += _line_row(Vector2(x, y), COL_W, it, i, (3 if side == 0 else 1) if pick else 0, "msl" if side == 0 else "mdl", note)
		y += 10.0
	var chk := Gear.move_check(cfg, src, _msi, dst, _mdi)
	if chk.has("cost"):
		_cost_row(Vector2(x, 650), chk["cost"])
	else:
		Ash.para(self, Vector2(x, 626), str(chk.get("why", "")), COL_W, Ash.BODY, Ash.TEXT, 1.4, 2)
	if _msrc >= 0 or _mdst != "":
		var probe := Rect2(Vector2(x + 172, 790), Vector2(130, 30))
		_hits.append([Ash.link(self, Vector2(x + 180, 846), "고른 것 비우기", false, probe.has_point(_mouse)), "mclear", ""])
	_button(Vector2(x, 744), "룬 옮기기", "move", chk.has("cost") and g.has_mats(chk["cost"]), true)
