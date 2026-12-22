class_name UiProbe
## 글자 자리 기록(12-22 성훈 님 「여긴 왜 잘려?」): 창이 그리는 글마다 화면 위 네모를 적어 두고,
## tests/ui_fit.gd가 잘림(화면·칸 밖)과 겹침을 찾는다. 평소(on = false)엔 그리기만 한다.

static var on := false
static var xform := Transform2D.IDENTITY   ## 창이 draw_set_transform으로 바꾼 그리기 틀(대장간처럼)
static var texts: Array = []               ## [CanvasItem, 화면 네모 Rect2, 글]
static var boxes: Array = []               ## [CanvasItem, 화면 네모 Rect2, 이름] — 글이 이 안에 들어가야 하는 칸


static func ds(ci: CanvasItem, font: Font, pos: Vector2, text: String, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0,
		size := 16, col := Color.WHITE, jst := 3, dir := 0, orient := 0) -> void:
	ci.draw_string(font, pos, text, align, width, size, col, jst, dir, orient)
	if not on or text.strip_edges() == "" or col.a < 0.05:
		return
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var x := pos.x
	if width > 0.0:
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x += (width - sz.x) * 0.5
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			x += width - sz.x
	var r := Rect2(Vector2(x, pos.y - font.get_ascent(size)), Vector2(sz.x, font.get_ascent(size) + font.get_descent(size) * 0.6))
	texts.append([ci, _to_screen(ci, r), text])


## 글이 넘치면 안 되는 칸(줄·카드·설명판)을 적는다.
static func box(ci: CanvasItem, r: Rect2, name := "") -> void:
	if on:
		boxes.append([ci, _to_screen(ci, r), name])


static func clear() -> void:
	texts.clear()
	boxes.clear()


static func _to_screen(ci: CanvasItem, r: Rect2) -> Rect2:
	var t := ci.get_global_transform() * xform
	var a := t * r.position
	var b := t * r.end
	return Rect2(a, b - a).abs()
