class_name ClassSelect
extends Control
## 직업 고르기(g1.3.114, 바이블 7-2 직업 카드 · 직업 기준서 v2): 처음 들어올 때 · Esc 메뉴 「직업 바꾸기」(야영지에서만).
## 카드 셋 = 그 작은 왕국에서 하던 일. 이름 · 온 곳 · 맡은 일 · 동사 · 한마디 · 카드 글 · 무기 그릇 · 스킬 그림 여섯.
## 디아블로4·로스트아크처럼 고르기 전에 직업의 결(무기·스킬 모양)이 한눈에 보이게 — 글은 개조식(UI 문구 원칙).
## 1·2·3 키 또는 카드를 눌러 고른다. 닫기(Esc)는 바꾸기로 열었을 때만.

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
var _ids: Array = []
var _hover := -1
var _t := 0.0


func setup(d: GameData) -> void:
	data = d
	_ids = d.class_ids()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open(cur: String, closable: bool) -> void:
	current = cur
	can_close = closable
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
		_hover = _card_at((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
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


func _card_at(p: Vector2) -> int:
	for i in _ids.size():
		if _card_rect(i).has_point(p):
			return i
	return -1


## 그 직업 칸의 그림 이름(ActionBar.icon_key와 같은 규칙 — 세계의 주인공을 바꾸지 않고 balance에서 바로).
func _icon(cid: String, slot: String) -> String:
	var ci: Dictionary = ActionBar.CLASS_ICON.get(cid, {})
	if ci.is_empty():
		return slot
	if ci.has(slot):
		return str(ci[slot])
	var cl: Dictionary = data.class_info(cid)
	var sk: Dictionary = (cl.get("skills", {}) as Dictionary).get(slot, {})
	var key := str(ci["pre"]) + str(sk.get("fx", ""))
	return key if UiKit.ICON_ORDER.has(key) else slot


func _skill_name(cid: String, slot: String) -> String:
	var cl: Dictionary = data.class_info(cid)
	var skills: Dictionary = cl.get("skills", data.balance.get("skills", {}))
	return str((skills.get(slot, {}) as Dictionary).get("name", ""))


func _draw() -> void:
	_fit_screen()
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.018, 0.016, 0.9 if not can_close else 0.78))
	# 가운데 아래로 번지는 잿불빛(등불 하나가 어둠을 밝히는 느낌)
	for k in 8:
		var r := vs.y * (0.25 + 0.1 * float(k))
		draw_circle(Vector2(vs.x * 0.5, vs.y * 1.05), r, Color(1.0, 0.55, 0.2, 0.018))
	UiKit.draw_title(self, vs.x * 0.5, _card_rect(0).position.y - 64.0, "누구의 빛으로 걷는가", 34, UiKit.GOLD)
	var sub := "직업 = 무기와 그릇 · 손 기술은 레벨로 배우고 그릇 룬은 탐험에서 찾는다 · 1 · 2 · 3" + ("  ·  Esc 닫기" if can_close else "")
	var sw := UiKit.SANS_R.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(UiKit.SANS_R, Vector2(vs.x * 0.5 - sw * 0.5, _card_rect(0).position.y - 30.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.BONE_DIM)
	for i in _ids.size():
		_draw_card(i)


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
	_center(cx, y, str(info.get("verb", "")), int(20 * k), AMBER, UiKit.serif())
	y += 30.0 * k
	_center(cx, y, "「%s」" % str(info.get("quote", "")), int(15 * k), UiKit.BONE)
	y += 20.0 * k
	draw_line(Vector2(r.position.x + 30.0 * k, y), Vector2(r.end.x - 30.0 * k, y), Color(0.5, 0.38, 0.22, 0.7), 1.0)
	y += 26.0 * k
	for line in UiKit.wrap_words(str(info.get("card", "")), UiKit.SANS_R, int(14 * k), r.size.x - 56.0 * k):
		draw_string(UiKit.SANS_R, Vector2(r.position.x + 28.0 * k, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UiKit.BONE)
		y += 21.0 * k
	y += 8.0 * k
	_row(r, y, k, "무기", "%s · 그릇: %s" % [WEAPON_NAME.get(str(info.get("weapon", "")), "-"), str(info.get("vessel", ""))])
	y += 30.0 * k
	# 스킬 이름(Q W E R F) + 자동 룬 — 직업의 결을 글로도
	for j in range(1, SKILL_KEYS.size()):
		draw_string(UiKit.SANS, Vector2(r.position.x + 34.0 * k, y), str(KEY_LABEL[j]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), AMBER)
		draw_string(UiKit.SANS_R, Vector2(r.position.x + 62.0 * k, y), _skill_name(cid, str(SKILL_KEYS[j])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UiKit.BONE)
		y += 21.0 * k
	y += 6.0 * k
	var autos := PackedStringArray()
	var cl: Dictionary = data.class_info(cid)
	var au: Dictionary = cl.get("auto", data.balance.get("auto", {}))
	for key: String in au.keys():
		if au[key] is Dictionary and (au[key] as Dictionary).has("name"):
			autos.append(str(au[key]["name"]))
	for line in UiKit.wrap_words("자동 룬 · " + " · ".join(autos), UiKit.SANS_R, int(12 * k), r.size.x - 60.0 * k):
		draw_string(UiKit.SANS_R, Vector2(r.position.x + 34.0 * k, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UiKit.BONE_DIM)
		y += 17.0 * k
	# 스킬 그림 여섯(좌클릭 평타 + Q W E R F)
	var n := SKILL_KEYS.size()
	var s := 40.0 * k
	var gap := (r.size.x - 56.0 * k - s * float(n)) / float(n - 1)
	var x := r.position.x + 28.0 * k
	var iy := r.end.y - 112.0 * k
	for j in n:
		var ir := Rect2(x, iy, s, s)
		draw_rect(ir.grow(2.0), Color(0.02, 0.02, 0.02, 0.92))
		draw_texture_rect_region(UiKit.ICONS, ir, UiKit.icon_region(_icon(cid, str(SKILL_KEYS[j]))))
		draw_rect(ir.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
		var kl := str(KEY_LABEL[j])
		var kw := UiKit.SANS.get_string_size(kl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x
		draw_string(UiKit.SANS, Vector2(ir.get_center().x - kw * 0.5, ir.end.y + 16.0 * k), kl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UiKit.BONE_DIM)
		x += s + gap
	var tag := "지금 직업" if cur else ("%d" % (i + 1))
	_center(cx, r.end.y - 14.0 * k, tag, int(13 * k), AMBER if cur else UiKit.BONE_DIM)


func _row(r: Rect2, y: float, k: float, head: String, val: String) -> void:
	draw_string(UiKit.SANS, Vector2(r.position.x + 28.0 * k, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UiKit.BONE_DIM)
	draw_string(UiKit.SANS_R, Vector2(r.position.x + 66.0 * k, y), val, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 90.0 * k, int(13 * k), UiKit.BONE)


func _center(cx: float, y: float, t: String, px: int, c: Color, font: Font = null) -> void:
	var f := font if font != null else UiKit.SANS_R
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(f, Vector2(cx - w * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
