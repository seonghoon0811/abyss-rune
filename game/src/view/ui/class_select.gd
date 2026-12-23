class_name ClassSelect
extends Control
## 직업 고르기(g1.3.114, 바이블 7-2 직업 카드 · 직업 기준서 v2): 처음 들어올 때 · Esc 메뉴 「직업 변경」(야영지에서만).
## 카드 셋 = 그 작은 왕국에서 하던 일. 이름 · 온 곳 · 맡은 일 · 동사 · 한마디 · 카드 글 · 무기 그릇 · 스킬 그림 여섯.
## 디아블로4·로스트아크처럼 고르기 전에 직업의 결(무기·스킬 모양)이 한눈에 보이게 — 글은 개조식(UI 문구 원칙).
## 1·2·3 키 또는 카드를 눌러 고른다. 닫기(Esc)는 바꾸기로 열었을 때만.
## g1.3.172(QA 15): 변경으로 열었을 때 카드 밑에 「뒤로」 단추(누르거나 Esc → 일시 정지 메뉴로 돌아감, 직업은 그대로).

signal chosen(cid: String)
signal closed

const AMBER := Color(1.0, 0.74, 0.38)
const CARD_W := 330.0
const CARD_H := 560.0
const GAP := 34.0
const SKILL_KEYS := ["slash", "skill_q", "skill_w", "skill_e", "skill_r", "ult"]
const KEY_LABEL := ["좌", "Q", "W", "E", "R", "F"]
const WEAPON_NAME := {"greatsword": "룬 새긴 대검", "bow": "유리 그릇 장궁", "staff": "등불 지팡이"}

var data: GameData
var current := ""      ## 지금 직업(바꾸기로 열었을 때 표시)
var can_close := false
var can_skip := false     ## 새 캐릭터인데 이미 만든 캐릭터가 있음 → 시작 자리를 고를 수 있다(g1.3.361)
var from_west := true     ## 새 캐릭터가 서쪽 고갯길에서 시작하나(거짓 = 잿불 야영지에서 바로)
var _hover_from := false
var _ids: Array = []
var _hover := -1
var _hover_back := false
var _t := 0.0
var _skill_hot: Array = []          ## 그린 스킬 자리 [Rect2, 카드 번호, 칸] — 올리면 설명(QA 12-21 #14)
var _hover_skill := Vector2i(-1, -1)
var _mouse := Vector2.ZERO


func setup(d: GameData) -> void:
	data = d
	_ids = d.class_ids()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open(cur: String, closable: bool) -> void:
	current = cur
	can_close = closable
	can_skip = false
	from_west = true
	visible = true
	_t = 0.0
	_fit_screen()
	queue_redraw()


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		_hover = _card_at(_mouse)
		_hover_skill = Vector2i(-1, -1)
		for h: Array in _skill_hot:
			if (h[0] as Rect2).has_point(_mouse):
				_hover_skill = Vector2i(int(h[1]), int(h[2]))
		_hover_back = can_close and _back_rect().has_point(_mouse)
		_hover_from = can_skip and _from_rect().has_point(_mouse)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and can_close:
		accept_event()
		closed.emit()   # 우클릭 = 뒤로(창 닫기 관례)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if can_close and _back_rect().has_point((event as InputEventMouseButton).position):
			closed.emit()
			return
		if can_skip and _from_rect().has_point((event as InputEventMouseButton).position):
			from_west = not from_west
			return
		var i := _card_at((event as InputEventMouseButton).position)
		if i >= 0:
			chosen.emit(str(_ids[i]))


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var k := (event as InputEventKey).keycode
	if k >= KEY_1 and k < KEY_1 + _ids.size():
		get_viewport().set_input_as_handled()
		chosen.emit(str(_ids[k - KEY_1]))


func _card_rect(i: int) -> Rect2:
	var vs := size
	var total := float(_ids.size()) * CARD_W + float(_ids.size() - 1) * GAP
	var k := minf(1.0, (vs.x - 80.0) / total)
	var w := CARD_W * k
	var h := CARD_H * k
	var x0 := vs.x * 0.5 - total * k * 0.5
	return Rect2(x0 + float(i) * (w + GAP * k), vs.y * 0.5 - h * 0.5 + 30.0, w, h)


## 「뒤로」 단추 자리: 왼쪽 위(창 크기와 상관없이 늘 보이게 — 카드 밑은 768 높이 창에서 잘림). 맨 위 줄은 프레임 표시 글자 자리라 그 밑.
func _back_rect() -> Rect2:
	return Rect2(24.0, 60.0, 170.0, 44.0)


## 시작 자리 단추(오른쪽 위). 처음 만드는 캐릭터에는 없다.
func _from_rect() -> Rect2:
	return Rect2(size.x - 24.0 - 300.0, 60.0, 300.0, 44.0)


func _card_at(p: Vector2) -> int:
	for i in _ids.size():
		if _card_rect(i).has_point(p):
			return i
	return -1


## 그 직업 칸의 그림 이름(ActionBar.icon_key와 같은 규칙 — 세계의 주인공을 바꾸지 않고 balance에서 바로).
## g1.3.179: 칸 정의는 직업 기본 칸(loadout)에서, 그림은 기술마다(ActionBar.def_icon).
func _icon(cid: String, slot: String) -> String:
	var ci: Dictionary = ActionBar.CLASS_ICON.get(cid, {})
	if ci.has(slot):
		return str(ci[slot])
	var ic := ActionBar.def_icon(_slot_def(cid, slot))
	if ic != "":
		return ic
	if ci.is_empty():
		return slot
	var key := str(ci["pre"]) + str(_slot_def(cid, slot).get("fx", ""))
	return key if UiKit.ICON_ORDER.has(key) else slot


## 그 직업 기본 칸의 기술 정의(g1.3.178 기술 목록 — classes.<직업>.loadout → arts·letters·words).
func _slot_def(cid: String, slot: String) -> Dictionary:
	return data.loadout_skills(cid).get(slot, {})


## 다른 직업의 스킬 설명(ActionBar 툴팁과 같은 내용 — 주인공을 바꾸지 않고 balance에서 바로).
func skill_info(cid: String, slot: String) -> Dictionary:
	var cl: Dictionary = data.class_info(cid)
	if slot == "slash":
		return ActionBar.combo_tip(cl.get("combo", data.balance.get("combo", {})), cid)
	return ActionBar.skill_tip(_slot_def(cid, slot), slot)


func _skill_rune(cid: String, slot: String) -> String:
	return str(_slot_def(cid, slot).get("rune", ""))


func _skill_name(cid: String, slot: String) -> String:
	return str(_slot_def(cid, slot).get("name", ""))


func _draw() -> void:
	_fit_screen()
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.018, 0.016, 0.9 if not can_close else 0.78))
	# 가운데 아래로 번지는 잿불빛(등불 하나가 어둠을 밝히는 느낌)
	for k in 8:
		var r := vs.y * (0.25 + 0.1 * float(k))
		draw_circle(Vector2(vs.x * 0.5, vs.y * 1.05), r, Color(1.0, 0.55, 0.2, 0.018))
	UiKit.draw_title(self, vs.x * 0.5, _card_rect(0).position.y - 64.0, "누구의 빛으로 걷는가", 34, UiKit.GOLD)
	var sub := "손 기술은 레벨로, 그릇 룬은 탐험으로 얻는다"
	var sw := UiKit.SANS_R.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	UiProbe.ds(self, UiKit.SANS_R, Vector2(vs.x * 0.5 - sw * 0.5, minf(_card_rect(0).end.y + 34.0, vs.y - 12.0)), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE_DIM)
	_skill_hot.clear()
	for i in _ids.size():
		_draw_card(i)
	if _hover_skill.x >= 0:
		var hcid := str(_ids[_hover_skill.x])
		var slot := str(SKILL_KEYS[_hover_skill.y])
		var info := skill_info(hcid, slot)
		if not info.is_empty():
			var key := "LMB" if slot == "slash" else str(KEY_LABEL[_hover_skill.y])
			ActionBar.draw_info_panel(self, info, key, _mouse.x, _mouse.y - 18.0, 12.0, vs.x - 12.0, 1.0)
	if can_close:
		_draw_back()
	if can_skip:
		_draw_from()


## 뒤로 단추(직업을 바꾸지 않고 일시 정지 메뉴로).
func _draw_back() -> void:
	var br := _back_rect()
	draw_rect(br, Color(0.06, 0.054, 0.048, 0.95))
	if _hover_back:
		draw_rect(br, Color(1.0, 0.62, 0.25, 0.14))
	draw_rect(br, Color(AMBER, 1.0 if _hover_back else 0.55), false, 2.0)
	var t := "뒤로"
	var f := UiKit.serif()
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var cx := br.get_center().x - 22.0
	draw_colored_polygon(PackedVector2Array([Vector2(cx - tw * 0.5 - 18, br.get_center().y), Vector2(cx - tw * 0.5 - 9, br.get_center().y - 6),
		Vector2(cx - tw * 0.5 - 9, br.get_center().y + 6)]), AMBER if _hover_back else UiKit.BONE_DIM)
	UiProbe.ds(self, f, Vector2(cx - tw * 0.5, br.position.y + 31), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER if _hover_back else UiKit.BONE)
	UiKit.draw_keycap(self, Vector2(br.end.x - 34, br.get_center().y), "Esc", 11)


func _draw_from() -> void:
	var br := _from_rect()
	draw_rect(br, Color(0.06, 0.054, 0.048, 0.95))
	if _hover_from:
		draw_rect(br, Color(1.0, 0.62, 0.25, 0.14))
	draw_rect(br, Color(AMBER, 1.0 if _hover_from else 0.55), false, 2.0)
	_center(br.get_center().x, br.position.y + 29.0, "시작 자리 · %s" % ("무너진 고갯길" if from_west else "잿불 야영지"), 17, AMBER if _hover_from else UiKit.BONE, UiKit.serif())


func _draw_card(i: int) -> void:
	var cid := str(_ids[i])
	var info: Dictionary = data.class_info(cid)
	var r := _card_rect(i)
	var k := r.size.x / CARD_W
	var on := i == _hover
	var cur := cid == current
	UiKit.draw_panel(self, r)
	if on or cur:
		var a := 0.1 + (0.05 * sin(_t * 4.0) if on else 0.0)
		draw_rect(r.grow(-10.0 * k), Color(1.0, 0.62, 0.25, a))
		draw_rect(r.grow(2.0), AMBER if on else Color(AMBER, 0.5), false, 2.0)
	var cx := r.get_center().x
	var y := r.position.y + 62.0 * k
	UiKit.draw_title(self, cx, y, str(info.get("name", cid)), int(36 * k), UiKit.GOLD)
	y += 40.0 * k   # 제목 장식 줄 아래로
	_center(cx, y, "%s · %s" % [str(info.get("origin", "")), str(info.get("role", ""))], int(15 * k), UiKit.BONE_DIM)
	y += 30.0 * k
	# g1.3.177: 한 줄 소개(동사)·한마디는 카드 폭 안에서 줄을 나눈다 — 문장이 길어지자(g1.3.155) 옆 카드까지 넘쳤다
	var tw := r.size.x - 44.0 * k
	y = _center_wrap(cx, y, str(info.get("verb", "")), int(18 * k), AMBER, UiKit.serif(), tw, 23.0 * k) + 7.0 * k
	y = _center_wrap(cx, y, "「%s」" % str(info.get("quote", "")), int(15 * k), UiKit.BONE, UiKit.SANS_R, tw, 20.0 * k) - 2.0 * k
	draw_line(Vector2(r.position.x + 30.0 * k, y), Vector2(r.end.x - 30.0 * k, y), Color(0.5, 0.38, 0.22, 0.7), 1.0)
	y += 26.0 * k
	for line in UiKit.wrap_words(str(info.get("card", "")), UiKit.SANS_R, int(14 * k), r.size.x - 56.0 * k):
		UiProbe.ds(self, UiKit.SANS_R, Vector2(r.position.x + 28.0 * k, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UiKit.BONE)
		y += 21.0 * k
	y += 8.0 * k
	_row(r, y, k, "무기", "%s · 그릇: %s" % [WEAPON_NAME.get(str(info.get("weapon", "")), "-"), str(info.get("vessel", ""))])
	y += 30.0 * k
	# 스킬 이름(Q W E R F) + 자동 룬 — 직업의 결을 글로도
	for j in range(1, SKILL_KEYS.size()):
		var row := Rect2(r.position.x + 26.0 * k, y - 16.0 * k, r.size.x - 52.0 * k, 21.0 * k)
		_skill_hot.append([row, i, j])
		var hot := _hover_skill == Vector2i(i, j)
		if hot:
			draw_rect(row, Color(1.0, 0.62, 0.25, 0.16))
		UiProbe.ds(self, UiKit.SANS, Vector2(r.position.x + 34.0 * k, y), str(KEY_LABEL[j]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), AMBER)
		UiProbe.ds(self, UiKit.SANS_R, Vector2(r.position.x + 62.0 * k, y), _skill_name(cid, str(SKILL_KEYS[j])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UiKit.GOLD if hot else UiKit.BONE)
		var rn := _skill_rune(cid, str(SKILL_KEYS[j]))
		if rn != "":   # 새기는 룬 글자를 이름 옆에 작게
			var nw := UiKit.SANS_R.get_string_size(_skill_name(cid, str(SKILL_KEYS[j])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
			UiProbe.ds(self, UiKit.SANS_R, Vector2(r.position.x + 70.0 * k + nw, y), "「%s」" % rn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UiKit.BONE_DIM)
		y += 21.0 * k
	y += 6.0 * k
	var autos := PackedStringArray()
	var cl: Dictionary = data.class_info(cid)
	var au: Dictionary = cl.get("auto", data.balance.get("auto", {}))
	for key: String in au.keys():
		if au[key] is Dictionary and (au[key] as Dictionary).has("name"):
			autos.append(str(au[key]["name"]))
	for line in UiKit.wrap_words("자동 룬 · " + " · ".join(autos), UiKit.SANS_R, int(12 * k), r.size.x - 60.0 * k):
		UiProbe.ds(self, UiKit.SANS_R, Vector2(r.position.x + 34.0 * k, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UiKit.BONE_DIM)
		y += 17.0 * k
	# 스킬 그림 여섯(좌클릭 평타 + Q W E R F)
	var n := SKILL_KEYS.size()
	var s := 40.0 * k
	var gap := (r.size.x - 56.0 * k - s * float(n)) / float(n - 1)
	var x := r.position.x + 28.0 * k
	var iy := r.end.y - 112.0 * k
	for j in n:
		var ir := Rect2(x, iy, s, s)
		_skill_hot.append([ir.grow(3.0), i, j])
		draw_rect(ir.grow(2.0), Color(0.02, 0.02, 0.02, 0.92))
		draw_texture_rect_region(UiKit.ICONS, ir, UiKit.icon_region(_icon(cid, str(SKILL_KEYS[j]))))
		draw_rect(ir.grow(2.0), AMBER if _hover_skill == Vector2i(i, j) else UiKit.KEY_EDGE, false, 1.0 if _hover_skill != Vector2i(i, j) else 2.0)
		var kl := str(KEY_LABEL[j])
		var kw := UiKit.SANS.get_string_size(kl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x
		UiProbe.ds(self, UiKit.SANS, Vector2(ir.get_center().x - kw * 0.5, ir.end.y + 16.0 * k), kl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UiKit.BONE_DIM)
		x += s + gap
	var tag := "지금 직업" if cur else ("%d" % (i + 1))
	_center(cx, r.end.y - 14.0 * k, tag, int(13 * k), AMBER if cur else UiKit.BONE_DIM)


func _row(r: Rect2, y: float, k: float, head: String, val: String) -> void:
	UiProbe.ds(self, UiKit.SANS, Vector2(r.position.x + 28.0 * k, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UiKit.BONE_DIM)
	UiProbe.ds(self, UiKit.SANS_R, Vector2(r.position.x + 66.0 * k, y), val, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 90.0 * k, int(13 * k), UiKit.BONE)


## 가운데 맞춤 + 폭 넘으면 줄 나눔(한 줄에 안 들어가면 문장 끝(. )에서 먼저 나눠 「아직 서 / 있다」처럼 끊기지 않게).
## 다음 줄 자리(y)를 돌려준다.
func _center_wrap(cx: float, y: float, t: String, px: int, c: Color, font: Font, width: float, line_h: float) -> float:
	var parts := PackedStringArray([t])
	if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width and t.contains(". "):
		parts = t.replace(". ", ".\n").split("\n", false)
	for part in parts:
		for line in UiKit.wrap_words(part, font, px, width):
			_center(cx, y, line, px, c, font)
			y += line_h
	return y


func _center(cx: float, y: float, t: String, px: int, c: Color, font: Font = null) -> void:
	var f := font if font != null else UiKit.SANS_R
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	UiProbe.ds(self, f, Vector2(cx - w * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
