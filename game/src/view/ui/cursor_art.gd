class_name CursorArt
extends RefCounted
## 마우스 커서: 떼어 낸 검은 룬석 조각(그림 = tools/ui/bake_cursor.py가 렌더링한 assets/ui/cursor.png).
## 운영체제가 직접 그리는 커서로 쓴다 — 게임이 느려져도 손을 바로 따라오고, 누르는 자리가 조각 끝과 정확히 맞는다.
## 상태마다 빌려 쓰는 커서 모양 칸이 다르다: 그림은 크기가 바뀔 때만 등록하고, 상태가 바뀔 때는 칸 번호만 바꾼다.

const SHEET: Texture2D = preload("res://assets/ui/cursor.png")
const CELL := 128
const TIP := Vector2(0.05, 0.05)      ## 그림 안에서 누르는 자리(칸 크기에 대한 비율, bake_cursor.py의 TIP)
const BASE := 50.0                     ## 1080p 화면에서 「보통」 크기(px)
const SIZES := [0.8, 1.0, 1.35, 1.8]   ## Settings.cursor_size: 작게 · 보통 · 크게 · 아주 크게
const STATES: Array[StringName] = [&"normal", &"enemy", &"talk", &"pickup", &"open", &"blocked"]
const SHAPES: Array[Input.CursorShape] = [Input.CURSOR_ARROW, Input.CURSOR_CROSS, Input.CURSOR_HELP,
	Input.CURSOR_CAN_DROP, Input.CURSOR_MOVE, Input.CURSOR_FORBIDDEN]

var state: StringName = &"normal"
var _px := 0


## 이 화면 높이·크기 설정에서 커서 한 칸의 px. 브라우저는 128px를 넘는 커서를 받지 않는다.
static func pixel_size(window_h: float, step: int) -> int:
	return clampi(roundi(BASE * float(SIZES[clampi(step, 0, SIZES.size() - 1)]) * clampf(window_h / 1080.0, 0.75, 2.2)), 24, 128)


static func image_of(index: int, px: int) -> Image:
	var img := SHEET.get_image().get_region(Rect2i(index * CELL, 0, CELL, CELL))
	img.convert(Image.FORMAT_RGBA8)
	if px != CELL:
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return img


## 크기가 달라졌으면 여섯 상태를 다시 등록한다(창 크기·설정이 바뀔 때).
func apply(window_h: float, step: int) -> void:
	var px := pixel_size(window_h, step)
	if px == _px:
		return
	_px = px
	for i in STATES.size():
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(image_of(i, px)), SHAPES[i], TIP * px)


func show_state(s: StringName) -> void:
	if s == state:
		return
	state = s
	Input.set_default_cursor_shape(SHAPES[STATES.find(s)])


## 커서 아래에 있는 것 → 상태. use_what = 상호작용 물건의 종류(없으면 빈 글자).
static func state_for(over_ui: bool, enemy: bool, loot: bool, use_what: String, reachable: bool) -> StringName:
	if over_ui:
		return &"normal"
	if enemy:
		return &"enemy"
	if loot:
		return &"pickup"
	match use_what:
		"":
			return &"normal" if reachable else &"blocked"
		"npc":
			return &"talk"
		"herb", "remains":
			return &"pickup"
	return &"open"
