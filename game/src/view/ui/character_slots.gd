class_name CharacterSlots
extends Control
## 캐릭터 고르기·만들기(5단계 성장 v2 9-13 · 옛 웹판 v0.10.59 로비 = 슬롯 4 · 디아블로4·로스트아크 캐릭터 선택 화면).
## 게임을 켜면 불러오기 뒤 처음 뜬다. 슬롯 넷: 찬 슬롯 = 이름 · 직업 · 레벨 · 마지막 장소 · 논 시간, 누르면 그 저장 지점에서 이어 함.
## 빈 슬롯 = 새 캐릭터 → 직업 고르기(ClassSelect) → 이름 짓기 → 잿불 야영지 안뜰에서 시작.
## 지우기는 두 번 눌러야 지워짐(되돌릴 수 없음을 단추 글로 밝힘). 1~4 키로도 고른다.

signal play(slot: int)                 ## 찬 슬롯 이어 하기
signal create(slot: int)               ## 빈 슬롯 → 직업 고르기로
signal named(slot: int, name: String)  ## 이름 짓기 끝 → 시작
signal back_to_class(slot: int)        ## 이름 짓기에서 뒤로

const CARD_W := 300.0
const CARD_H := 360.0
const GAP := 26.0
const AMBER := Color(1.0, 0.74, 0.38)
const NAME_MAX := 12
const DEFAULT_NAMES := ["잿빛 방랑자", "이름 없는 파수", "바람길의 아이", "꺼진 등불지기", "북문의 생존자", "성채의 마지막"]

var data: GameData
var _metas: Array[Dictionary] = []
var _hover := -1
var _hover_btn := ""
var _confirm := -1          ## 지우기를 한 번 누른 슬롯(한 번 더 누르면 지움)
var _t := 0.0
var _mode := "list"         ## list · name
var _slot := -1
var _cid := ""
var _edit: LineEdit
var _buttons: Array = []    ## [Rect2, 이름, 슬롯]


func setup(d: GameData) -> void:
	data = d
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_edit = LineEdit.new()
	_edit.max_length = NAME_MAX
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.add_theme_font_override("font", UiKit.serif())
	_edit.add_theme_font_size_override("font_size", 28)
	_edit.add_theme_color_override("font_color", UiKit.GOLD)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.025, 0.02, 0.95)
	box.border_color = Color(0.8, 0.6, 0.32)
	box.set_border_width_all(2)
	box.set_content_margin_all(8)
	_edit.add_theme_stylebox_override("normal", box)
	_edit.add_theme_stylebox_override("focus", box)
	_edit.add_theme_color_override("selection_color", Color(0.55, 0.35, 0.12, 0.8))
	_edit.visible = false
	_edit.text_submitted.connect(func(_t2: String) -> void: _submit_name())
	add_child(_edit)


func open() -> void:
	_metas = SaveStore.list()
	_mode = "list"
	_confirm = -1
	_edit.visible = false
	visible = true
	_t = 0.0
	_fit_screen()
	queue_redraw()


## 이름 짓기(직업을 고른 뒤).
func ask_name(slot: int, cid: String) -> void:
	_slot = slot
	_cid = cid
	_mode = "name"
	visible = true
	_edit.text = str(DEFAULT_NAMES[(slot + Time.get_ticks_msec() / 1000) % DEFAULT_NAMES.size()])
	_edit.visible = true
	_fit_screen()
	_edit.grab_focus()
	_edit.select_all()
	queue_redraw()


func close() -> void:
	visible = false
	_edit.visible = false
	_edit.release_focus()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _submit_name() -> void:
	var n := _edit.text.strip_edges()
	if n == "":
		n = str(DEFAULT_NAMES[0])
	named.emit(_slot, n.substr(0, NAME_MAX))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mp := (event as InputEventMouseMotion).position
		_hover = _card_at(mp) if _mode == "list" else -1
		_hover_btn = _btn_at(mp)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var mp := (event as InputEventMouseButton).position
		var b := _btn_at(mp)
		if b != "":
			_on_button(b)
			return
		if _mode == "list":
			var i := _card_at(mp)
			if i >= 0:
				_pick(i)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _mode != "list" or not event.is_pressed() or event.is_echo():
		return
	var k := (event as InputEventKey).keycode
	if k >= KEY_1 and k < KEY_1 + SaveStore.SLOTS:
		get_viewport().set_input_as_handled()
		_pick(k - KEY_1)


func _pick(i: int) -> void:
	_confirm = -1
	if _metas[i].is_empty():
		create.emit(i)
	elif not bool(_metas[i].get("broken", false)):
		play.emit(i)


func _on_button(b: String) -> void:
	var parts := b.split(":")
	match parts[0]:
		"del":
			var i := int(parts[1])
			if _confirm == i:
				SaveStore.erase(i)
				_confirm = -1
				_metas = SaveStore.list()
			else:
				_confirm = i
		"start":
			_submit_name()
		"back":
			_edit.visible = false
			_edit.release_focus()
			back_to_class.emit(_slot)
	queue_redraw()


func _btn_at(p: Vector2) -> String:
	for b: Array in _buttons:
		if (b[0] as Rect2).has_point(p):
			return str(b[1])
	return ""


func _card_rect(i: int) -> Rect2:
	var vs := size
	var n := float(SaveStore.SLOTS)
	var total := n * CARD_W + (n - 1.0) * GAP
	var k := minf(1.0, (vs.x - 80.0) / total)
	var x0 := vs.x * 0.5 - total * k * 0.5
	return Rect2(x0 + float(i) * (CARD_W + GAP) * k, vs.y * 0.5 - CARD_H * k * 0.5 + 20.0, CARD_W * k, CARD_H * k)


func _card_at(p: Vector2) -> int:
	for i in SaveStore.SLOTS:
		if _card_rect(i).has_point(p):
			return i
	return -1


func _draw() -> void:
	_fit_screen()
	_buttons.clear()
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.018, 0.016, 0.985))
	for k in 8:   # 아래에서 번지는 잿불빛(직업 고르기와 같은 바탕)
		draw_circle(Vector2(vs.x * 0.5, vs.y * 1.05), vs.y * (0.25 + 0.1 * float(k)), Color(1.0, 0.55, 0.2, 0.018))
	if _mode == "name":
		_draw_name()
		return
	var top := _card_rect(0).position.y
	UiKit.draw_title(self, vs.x * 0.5, top - 70.0, "잿불이 기억하는 이름", 34, UiKit.GOLD)
	_center(vs.x * 0.5, top - 34.0, "이어 할 캐릭터를 고르거나 빈 자리에서 새로 만듭니다 · 1 · 2 · 3 · 4", 15, UiKit.BONE_DIM)
	for i in SaveStore.SLOTS:
		_draw_card(i)
	_center(vs.x * 0.5, _card_rect(0).end.y + 44.0, "저장 지점 = 잿불 야영지 · 밝힌 귀환 등불 · 레벨이 오르거나 지도를 옮길 때 저절로 저장", 13, Color(UiKit.BONE_DIM, 0.8))


func _draw_card(i: int) -> void:
	var r := _card_rect(i)
	var k := r.size.x / CARD_W
	var m: Dictionary = _metas[i] if i < _metas.size() else {}
	var on := i == _hover
	UiKit.draw_panel(self, r)
	if on:
		draw_rect(r.grow(-10.0 * k), Color(1.0, 0.62, 0.25, 0.1 + 0.05 * sin(_t * 4.0)))
		draw_rect(r.grow(2.0), AMBER, false, 2.0)
	var cx := r.get_center().x
	var y := r.position.y + 52.0 * k
	_center(cx, y - 18.0 * k, "%d" % (i + 1), int(13 * k), UiKit.BONE_DIM)
	if m.is_empty():
		UiKit.draw_title(self, cx, y + 70.0 * k, "빈 자리", int(28 * k), Color(UiKit.BONE, 0.7))
		_center(cx, y + 116.0 * k, "새 캐릭터 만들기", int(16 * k), AMBER if on else UiKit.BONE_DIM, UiKit.serif())
		var c := Vector2(cx, y + 170.0 * k)   # 꺼진 등불 표(빈 자리)
		draw_arc(c, 22.0 * k, 0.0, TAU, 32, Color(0.6, 0.46, 0.26, 0.8), 2.0, true)
		draw_line(c + Vector2(-9, 0) * k, c + Vector2(9, 0) * k, AMBER if on else Color(0.6, 0.46, 0.26), 2.0)
		draw_line(c + Vector2(0, -9) * k, c + Vector2(0, 9) * k, AMBER if on else Color(0.6, 0.46, 0.26), 2.0)
		return
	if bool(m.get("broken", false)):
		UiKit.draw_title(self, cx, y + 70.0 * k, "읽을 수 없는 기록", int(22 * k), Color(UiKit.BONE, 0.7))
		_del_button(r, i, k)
		return
	var info: Dictionary = data.class_info(str(m.get("class", "")))
	UiKit.draw_title(self, cx, y + 10.0 * k, str(m.get("name", "")), int(28 * k), UiKit.GOLD)
	y += 52.0 * k
	_center(cx, y, "%s · 레벨 %d" % [str(info.get("name", m.get("class", ""))), int(m.get("level", 1))], int(17 * k), AMBER, UiKit.serif())
	y += 26.0 * k
	_center(cx, y, "%s · %s" % [str(info.get("origin", "")), str(info.get("role", ""))], int(13 * k), UiKit.BONE_DIM)
	y += 18.0 * k
	draw_line(Vector2(r.position.x + 30.0 * k, y), Vector2(r.end.x - 30.0 * k, y), Color(0.5, 0.38, 0.22, 0.7), 1.0)
	y += 30.0 * k
	_row(r, y, k, "마지막 자리", str(m.get("place", "")))
	y += 26.0 * k
	var pt := int(m.get("play_time", 0.0))
	_row(r, y, k, "걸어온 시간", "%d시간 %d분" % [pt / 3600, (pt / 60) % 60])
	y += 26.0 * k
	var dt := Time.get_datetime_dict_from_unix_time(int(m.get("saved_at", 0)) + _tz_bias())
	_row(r, y, k, "마지막 저장", "%d. %d. %d. %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]])
	_center(cx, r.end.y - 70.0 * k, "눌러서 이어 하기", int(15 * k), AMBER if on else UiKit.BONE_DIM, UiKit.serif())
	_del_button(r, i, k)


func _del_button(r: Rect2, i: int, k: float) -> void:
	var br := Rect2(r.get_center().x - 92.0 * k, r.end.y - 50.0 * k, 184.0 * k, 26.0 * k)
	var key := "del:%d" % i
	var hov := _hover_btn == key
	var confirm := _confirm == i
	draw_rect(br, Color(0.12, 0.03, 0.02, 0.95) if confirm else Color(0.05, 0.04, 0.03, 0.9))
	draw_rect(br, Color(0.9, 0.35, 0.25) if (confirm or hov) else Color(0.36, 0.28, 0.18, 0.8), false, 1.0)
	_center(br.get_center().x, br.get_center().y + 5.0 * k, "한 번 더 누르면 지움 · 되돌릴 수 없음" if confirm else "지우기", int(12 * k),
		Color(1.0, 0.6, 0.5) if confirm else UiKit.BONE_DIM)
	_buttons.append([br, key])


func _draw_name() -> void:
	var vs := size
	var info: Dictionary = data.class_info(_cid)
	var cy := vs.y * 0.42
	UiKit.draw_title(self, vs.x * 0.5, cy - 120.0, "이름을 새긴다", 34, UiKit.GOLD)
	_center(vs.x * 0.5, cy - 84.0, "%s · %s — 「%s」" % [str(info.get("name", _cid)), str(info.get("origin", "")), str(info.get("quote", ""))], 15, UiKit.BONE_DIM)
	_edit.position = Vector2(vs.x * 0.5 - 220.0, cy - 40.0)
	_edit.size = Vector2(440.0, 60.0)
	_center(vs.x * 0.5, cy + 54.0, "%d자까지 · Enter로 시작" % NAME_MAX, 13, Color(UiKit.BONE_DIM, 0.8))
	var sr := Rect2(vs.x * 0.5 + 10.0, cy + 80.0, 180.0, 40.0)
	var br := Rect2(vs.x * 0.5 - 190.0, cy + 80.0, 180.0, 40.0)
	for b: Array in [[sr, "start", "잿불 야영지로"], [br, "back", "직업 다시 고르기"]]:
		var rr: Rect2 = b[0]
		var hov := _hover_btn == str(b[1])
		draw_rect(rr, Color(0.09, 0.065, 0.04, 0.95))
		draw_rect(rr, AMBER if hov else Color(0.8, 0.6, 0.32), false, 2.0 if hov else 1.0)
		_center(rr.get_center().x, rr.get_center().y + 6.0, str(b[2]), 16, UiKit.GOLD if str(b[1]) == "start" else UiKit.BONE, UiKit.serif())
		_buttons.append([rr, str(b[1])])
	_center(vs.x * 0.5, cy + 170.0, "레벨 1은 평타만 · 손 기술은 레벨이 오를 때 받는 단련 점으로 배우고 · 룬은 탐험에서 찾는다", 14, UiKit.BONE_DIM)


func _row(r: Rect2, y: float, k: float, head: String, val: String) -> void:
	UiProbe.ds(self, UiKit.SANS, Vector2(r.position.x + 30.0 * k, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UiKit.BONE_DIM)
	var w := UiKit.SANS_R.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
	UiProbe.ds(self, UiKit.SANS_R, Vector2(r.end.x - 30.0 * k - w, y), val, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UiKit.BONE)


func _center(cx: float, y: float, t: String, px: int, c: Color, font: Font = null) -> void:
	var f := font if font != null else UiKit.SANS_R
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	UiProbe.ds(self, f, Vector2(cx - w * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


## 저장 시각은 UTC 초 → 이 컴퓨터 시간대로 보여 준다.
func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
