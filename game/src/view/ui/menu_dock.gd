class_name MenuDock
extends Control
## 오른쪽 아래 메뉴 단추 줄(디아블로4·로스트아크 오른쪽 아래 메뉴): 캐릭터(C) · 가방(I) · 스킬(K) · 지도(M) · 메뉴(Esc).
## 단추 = 스킬 칸과 같은 깎은 쇠 틀 + 바탕 없는 뼈빛 그림(menu_icons.png). 올리면 이름·키, 열린 창은 호박빛 테.

signal pressed(kind: String)

const BTN := 42.0
const GAP := 6.0
const ITEMS := [["char", "캐릭터", "C"], ["bag", "짐", "I"], ["skills", "스킬", "K"], ["map", "지도", "M"], ["menu", "메뉴", "Esc"]]

var active: Dictionary = {}     ## 종류 → 열려 있나(호박빛 테)
var _hover := -1


func setup() -> void:
	var w := ITEMS.size() * BTN + (ITEMS.size() - 1) * GAP
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -w - 20.0
	offset_right = -20.0
	offset_top = -BTN - 34.0
	offset_bottom = -34.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func button_rect(i: int) -> Rect2:
	return Rect2(float(i) * (BTN + GAP), 0.0, BTN, BTN)


func _at(p: Vector2) -> int:
	for i in ITEMS.size():
		if button_rect(i).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _at((event as InputEventMouseMotion).position)
		if h != _hover:
			_hover = h
			queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var i := _at(mb.position)
			if i >= 0:
				pressed.emit(str(ITEMS[i][0]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


## 시험 도구가 올려 둔 칸을 그리게(마우스 없이).
func set_hover(i: int) -> void:
	_hover = i
	queue_redraw()


func _draw() -> void:
	for i in ITEMS.size():
		var r := button_rect(i)
		var kind := str(ITEMS[i][0])
		draw_rect(r.grow(-4.0), Color(0.03, 0.026, 0.022, 0.95))
		var on := bool(active.get(kind, false))
		var lit := on or i == _hover
		if lit:
			draw_rect(r.grow(-4.0), Color(1.0, 0.68, 0.3, 0.16 if on else 0.1))
		draw_texture_rect_region(UiKit.MENU_ICONS, r.grow(-8.0), UiKit.menu_icon_region(kind),
			Color(1.12, 1.05, 0.95) if lit else Color(0.82, 0.78, 0.72))
	for i in ITEMS.size():
		draw_texture_rect(UiKit.SLOT, button_rect(i), false)
		if bool(active.get(str(ITEMS[i][0]), false)):
			draw_rect(button_rect(i).grow(-5.0), Color(1.0, 0.74, 0.38, 0.85), false, 2.0)
	if _hover >= 0:
		var s := "%s · %s" % [ITEMS[_hover][1], ITEMS[_hover][2]]
		var f := UiKit.body_b()
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22.0
		var br := button_rect(_hover)
		var x := clampf(br.get_center().x - w * 0.5, size.x - w - 2.0 - 400.0, size.x - w)
		var r := Rect2(x, -36.0, w, 27.0)
		draw_rect(r, Color(0.02, 0.018, 0.015, 0.94))
		draw_rect(r, UiKit.KEY_EDGE, false, 1.0)
		UiProbe.ds(self, f, r.position + Vector2(11, 19), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.BONE)
