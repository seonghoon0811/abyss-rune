class_name GameMenu
extends Control
## Esc 메뉴(멈춤): 계속 · 그래픽 단계 · 프레임 표시 · 조작 안내 · 처음부터. 열려 있는 동안 규칙 세계가 멈춘다(main).
## 글은 개조식 태그(서술 안내 금지 — UI 문구 원칙). 검은 쇠·잿빛 돌 틀, 고른 줄은 호박빛.

signal chosen(action: String)

const FONT: Font = preload("res://assets/fonts/NotoSansKR-Bold.ttf")
const FONT_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const AMBER := Color(1.0, 0.74, 0.38)
const ITEMS := [["resume", "계속"], ["graphics", "그래픽 단계"], ["fps", "프레임 표시"], ["keys", "조작"], ["restart", "처음부터"]]
const KEYS := [
	["좌클릭", "베기 · 적 누르면 다가가 베기 · 누르고 있으면 3타"],
	["우클릭", "이동 · 누르고 있으면 따라 걷기"],
	["Space", "대시 · 무적 0.25초 · 대기 2.5초"],
	["1", "물약 · 3개 · 4마리 처치마다 1개"],
	["Shift", "제자리 베기"],
	["Tab · M", "큰 지도"],
	["F3 · F4", "프레임 표시 · 그래픽 단계"],
]

var graphics_label := ""
var _hover := -1
var _show_keys := false
var _panel := Rect2()


func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	visible = true
	_fit_screen()
	_show_keys = false
	queue_redraw()


func close() -> void:
	visible = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _item_at((event as InputEventMouseMotion).position)
		if h != _hover:
			_hover = h
			queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var i := _item_at((event as InputEventMouseButton).position)
		if i < 0:
			return
		var action := str(ITEMS[i][0])
		if action == "keys":
			_show_keys = not _show_keys
			queue_redraw()
			return
		chosen.emit(action)
		queue_redraw()


func _item_rect(i: int) -> Rect2:
	return Rect2(_panel.position.x + 24, _panel.position.y + 78 + i * 52, _panel.size.x - 48, 44)


func _item_at(p: Vector2) -> int:
	for i in ITEMS.size():
		if _item_rect(i).has_point(p):
			return i
	return -1


func _draw() -> void:
	_fit_screen()
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
	var w := 380.0
	var h := 78.0 + ITEMS.size() * 52.0 + 20.0
	_panel = Rect2(vs.x * 0.5 - w * 0.5 - (220.0 if _show_keys else 0.0), vs.y * 0.5 - h * 0.5, w, h)
	_frame(_panel)
	var title := "멈춤"
	var tw := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(FONT, Vector2(_panel.get_center().x - tw * 0.5, _panel.position.y + 50), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BONE)
	for i in ITEMS.size():
		var r := _item_rect(i)
		var on := i == _hover
		draw_rect(r, Color(0.09, 0.08, 0.07, 0.95) if on else Color(0.05, 0.045, 0.04, 0.9))
		draw_rect(r, AMBER if on else Color(0.3, 0.27, 0.22), false, 1.5 if on else 1.0)
		var label := str(ITEMS[i][1])
		var value := ""
		match str(ITEMS[i][0]):
			"graphics":
				value = graphics_label
			"fps":
				value = "F3"
			"keys":
				value = "닫기" if _show_keys else "보기"
		draw_string(FONT, r.position + Vector2(18, 29), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AMBER if on else BONE)
		if value != "":
			var vw := FONT_R.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(FONT_R, r.position + Vector2(r.size.x - vw - 16, 28), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.62, 0.58, 0.52))
	if _show_keys:
		var kr := Rect2(_panel.end.x + 20, _panel.position.y, 440, _panel.size.y)
		_frame(kr)
		draw_string(FONT, kr.position + Vector2(24, 50), "조작", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, BONE)
		for i in KEYS.size():
			var y := kr.position.y + 92 + i * 38
			draw_string(FONT, Vector2(kr.position.x + 24, y), str(KEYS[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AMBER)
			draw_string(FONT_R, Vector2(kr.position.x + 120, y), str(KEYS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 300, 15, BONE)


## 검은 쇠 틀: 바탕 + 이중 테 + 네 모서리 쇠 장식.
func _frame(r: Rect2) -> void:
	draw_rect(r, Color(0.035, 0.032, 0.03, 0.97))
	draw_rect(r, Color(0.42, 0.37, 0.3), false, 2.0)
	draw_rect(r.grow(-6.0), Color(0.2, 0.18, 0.15), false, 1.0)
	for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), Color(0.55, 0.47, 0.36))


## 화면 전체를 덮는다(부모가 CanvasLayer라 앵커만으로는 크기가 늦게 맞는 경우가 있어 직접 맞춘다).
func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
