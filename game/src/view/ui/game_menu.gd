class_name GameMenu
extends Control
## Esc 메뉴(멈춤): 계속 · 그래픽 단계 · 프레임 표시 · 조작 안내 · 처음부터. 열려 있는 동안 규칙 세계가 멈춘다(main).
## 글은 개조식 태그(서술 안내 금지 — UI 문구 원칙). 검은 쇠·잿빛 돌 틀, 고른 줄은 호박빛.
## g1.3.45: 구운 쇠 틀(UiKit.draw_panel) + 명조 제목·장식 줄, 조작표에 Q·W·E·R·F 임시 스킬.

signal chosen(action: String)

const FONT_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const AMBER := Color(1.0, 0.74, 0.38)
const ITEMS := [["resume", "계속"], ["class", "직업 바꾸기"], ["graphics", "그래픽 단계"], ["fps", "프레임 표시"], ["sound", "소리 크기"], ["music", "배경음"], ["keys", "조작"],
	["restart", "처음부터"]]
const KEYS := [
	["LMB", "베기 · 적 누르면 다가가 베기 · 누르고 있으면 3타"],
	["RMB", "이동 · 누르고 있으면 따라 걷기"],
	["Q", "대지 가르기 · 앞으로 땅을 가름"],
	["W", "회전베기 · 둘레 두 번"],
	["E", "돌진 베기 · 지나온 길 벰 · 무적"],
	["R", "전쟁 함성 · 피해·속도 강화 · 룬빛 채움"],
	["F", "룬 폭발 · 큰 원 · 룬빛 60"],
	["Space", "대시 · 무적 0.25초 · 대기 2.5초"],
	["1", "물약 · 3개 · 4마리 처치마다 1개"],
	["Shift", "제자리 베기"],
	["Tab · M", "큰 지도"],
	["F3 · F4", "프레임 표시 · 그래픽 단계"],
]

var graphics_label := ""
var class_label := ""      ## 지금 직업 이름(「직업 바꾸기」 줄 오른쪽)
var sound_label := ""      ## 소리 크기(크게/보통/작게/끔)
var music_label := ""      ## 배경음 켬/끔
var key_rows: Array = []   ## 조작표(main이 지금 직업 스킬 이름으로 채움, g1.3.114) — 비면 KEYS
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
	_panel = Rect2(vs.x * 0.5 - w * 0.5 - (240.0 if _show_keys else 0.0), vs.y * 0.5 - h * 0.5, w, h)
	_frame(_panel)
	UiKit.draw_title(self, _panel.get_center().x, _panel.position.y + 52, "멈춤", 28)
	for i in ITEMS.size():
		var r := _item_rect(i)
		var on := i == _hover
		# 줄: 어두운 홈 + 고르면 호박빛 띠가 왼쪽에서 번짐
		draw_rect(r, Color(0.06, 0.054, 0.048, 0.92))
		if on:
			for k in 6:
				var a := 0.16 * (1.0 - float(k) / 6.0)
				draw_rect(Rect2(r.position + Vector2(r.size.x * float(k) / 6.0, 0), Vector2(r.size.x / 6.0, r.size.y)), Color(1.0, 0.62, 0.25, a))
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), AMBER)
		draw_line(r.position + Vector2(0, r.size.y), r.end, Color(0.36, 0.29, 0.2, 0.8), 1.0)
		var label := str(ITEMS[i][1])
		var value := ""
		match str(ITEMS[i][0]):
			"graphics":
				value = graphics_label
			"class":
				value = class_label
			"fps":
				value = "F3"
			"sound":
				value = sound_label
			"music":
				value = music_label
			"keys":
				value = "닫기" if _show_keys else "보기"
		draw_string(UiKit.serif(), r.position + Vector2(18, 29), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, AMBER if on else BONE)
		if value != "":
			var vw := FONT_R.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(FONT_R, r.position + Vector2(r.size.x - vw - 16, 28), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.62, 0.58, 0.52))
	if _show_keys:
		var rows: Array = key_rows if not key_rows.is_empty() else KEYS
		var kh := 96.0 + rows.size() * 31.0 + 18.0
		var kr := Rect2(_panel.end.x + 20, vs.y * 0.5 - kh * 0.5, 480, kh)
		_frame(kr)
		UiKit.draw_title(self, kr.get_center().x, kr.position.y + 50, "조작", 24)
		for i in rows.size():
			var y := kr.position.y + 96 + i * 31
			var key := str(rows[i][0])
			UiKit.draw_keycap(self, Vector2(kr.position.x + 70, y - 5), key, 12)
			draw_string(FONT_R, Vector2(kr.position.x + 128, y), str(rows[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 330, 15, BONE)


## 쇠 틀(구운 9조각 그림).
func _frame(r: Rect2) -> void:
	UiKit.draw_panel(self, r)


## 화면 전체를 덮는다(부모가 CanvasLayer라 앵커만으로는 크기가 늦게 맞는 경우가 있어 직접 맞춘다).
func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
