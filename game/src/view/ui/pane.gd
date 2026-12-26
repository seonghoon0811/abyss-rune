class_name Pane
extends RefCounted
## 창 2판 부품(12-23 밤, 성훈 님 「모바일 중국산 양산겜 UI 같다」 뒤).
## 참고작(라스트 에포크·POE·로아)의 PC 창 결: 재질 있는 판 + 두께 있는 테(구운 그림, tools/ui/bake_panel_v2.py),
## 판에 파인 칸(우물), 등급은 칸을 칠하지 않고 안쪽 테 한 줄 + 바닥의 옅은 빛으로만, 글은 작고 촘촘하게.
## 쓰지 않는 것: 둥근 반투명 카드 · 민무늬 그라데이션 판 · 등급 색으로 칸을 통째 칠하기 · 넓은 빈 곳 · 가는 주황 선만 두른 검은 판.

const WELL_TEX: Texture2D = preload("res://assets/ui/pane/well.png")
const GOLD := Color(0.93, 0.81, 0.58)       ## 제목·고른 탭(따뜻한 금빛 — 주황 아님)
const CREAM := Color(0.93, 0.9, 0.84)       ## 본문
const DIM := Color(0.7, 0.67, 0.62)         ## 덜 중요한 글(이보다 어둡게 쓰지 않음)
const NUM := Color(0.98, 0.86, 0.62)        ## 숫자
const HOVER := Color(1.0, 0.86, 0.6)
const LINE := Color(0.62, 0.55, 0.45)       ## 판에 새긴 나눔 줄

const TIP_TEX: Texture2D = preload("res://assets/ui/pane/tip.png")
static var _well_box: StyleBoxTexture
static var _tip_box: StyleBoxTexture
static var _btn_box: StyleBoxTexture
const BTN_PATH := "res://assets/ui/pane/btn.png"   ## 단추(구운 돌 + 합금 테, 120×36, 9칸 늘림 12)


## 단추: 도드라진 돌 판. on false = 못 누름(흐림), hover = 테가 밝아지고 판이 살짝 밝음. 글은 가운데.
static func button(ci: CanvasItem, r: Rect2, label: String, on: bool, hover: bool, size := UiKit.T_BODY) -> void:
	if _btn_box == null:
		_btn_box = StyleBoxTexture.new()
		_btn_box.texture = load(BTN_PATH)
		for s: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_btn_box.set_texture_margin(s, 9.0)
	_btn_box.modulate_color = Color(1, 1, 1) if on else Color(0.62, 0.6, 0.58)
	ci.draw_style_box(_btn_box, r)
	if on:   # 12-23 3차: 넓게 늘리면 검은 홈 + 가는 테만 남아 「선 두 줄」로 읽힘 → 안쪽을 돌빛으로 돋우고 위 밝은 턱·아래 그늘
		var face := r.grow(-4.0)
		ci.draw_rect(face, Color(0.46, 0.41, 0.35, 0.34))
		ci.draw_rect(Rect2(face.position, Vector2(face.size.x, face.size.y * 0.45)), Color(1.0, 0.95, 0.86, 0.06))
		ci.draw_line(face.position + Vector2(2, 0.5), Vector2(face.end.x - 2, face.position.y + 0.5), Color(1.0, 0.94, 0.84, 0.22), 1.0)
		ci.draw_line(Vector2(face.position.x + 2, face.end.y - 0.5), face.end - Vector2(2, 0.5), Color(0, 0, 0, 0.35), 1.0)
	if hover and on:
		ci.draw_rect(r.grow(-5.0), Color(1.0, 0.9, 0.7, 0.08))
		ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(-2.0), 5.0)), Color(HOVER, 0.7), 1.2, true)
	Ash.text(ci, Vector2(r.get_center().x, r.get_center().y + float(size) * 0.38), label, size,
		(GOLD if not hover else HOVER) if on else Color(DIM, 0.6), UiKit.body_b(), 1)


## 크기가 바뀌는 창 판(대화·상점·금고): 구운 돌 + 합금 테(assets/ui/pane/talk.png 480×720), 테는 늘리지 않고 이어 붙임.
static var _panel_box: StyleBoxTexture
static func panel(ci: CanvasItem, r: Rect2) -> void:
	if _panel_box == null:
		_panel_box = StyleBoxTexture.new()
		_panel_box.texture = load("res://assets/ui/pane/talk.png")
		for s: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_panel_box.set_texture_margin(s, 46.0)
		_panel_box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		_panel_box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	ci.draw_style_box(_panel_box, r)


## 풍선·작은 판(구운 돌 + 얇은 합금 테, 9칸 늘림).
static func tip(ci: CanvasItem, r: Rect2) -> void:
	if _tip_box == null:
		_tip_box = StyleBoxTexture.new()
		_tip_box.texture = TIP_TEX
		for s: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_tip_box.set_texture_margin(s, 16.0)
	ci.draw_rect(r.grow(-3.0), Color(0.07, 0.066, 0.062, 0.92))
	ci.draw_style_box(_tip_box, r)


static func _box() -> StyleBoxTexture:
	if _well_box == null:
		_well_box = StyleBoxTexture.new()
		_well_box.texture = WELL_TEX
		for s: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_well_box.set_texture_margin(s, 10.0)
	return _well_box


## 판에 파인 칸. state: 0 빈칸 · 1 올림 · 2 받을 수 있음(끌 때) · 3 고름. grade_col.a > 0이면 등급 테·바닥 빛.
static func well(ci: CanvasItem, r: Rect2, state := 0, grade_col := Color(0, 0, 0, 0), legend := false) -> void:
	ci.draw_style_box(_box(), r)
	var inner := r.grow(-4.0)
	if r.size.x > 70.0 or r.size.y > 70.0:   # 큰 칸은 늘어난 가운데 결을 덮음(흐린 얼룩처럼 보임)
		ci.draw_rect(r.grow(-7.0), Color(0.05, 0.047, 0.044, 0.6))
	if grade_col.a > 0.0:
		# 바닥에서 올라오는 옅은 빛(칸 높이의 40%까지, 위로 갈수록 0)
		var n := 6
		for k in n:
			var hh := minf(inner.size.y * 0.3, 26.0) * (1.0 - float(k) / float(n))
			ci.draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - hh), Vector2(inner.size.x, hh)), Color(grade_col, 0.02 if not legend else 0.03))
		var c := clampf(inner.size.x * 0.12, 3.0, 7.0)
		ci.draw_polyline(Ash.closed(Ash.chamfer(inner.grow(-0.5), c)), Color(grade_col, 0.78), 1.3, true)
		if legend:
			ci.draw_polyline(Ash.closed(Ash.chamfer(inner.grow(-2.5), c)), Color(grade_col, 0.25 + 0.12 * sin(Ash.t * 2.2)), 1.0, true)
	match state:
		1:
			ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(-1.0), 7.0)), Color(HOVER, 0.85), 1.6, true)
			ci.draw_rect(inner, Color(1.0, 0.9, 0.7, 0.05))
		2:
			ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(-1.0), 7.0)), Color(Ash.EMBER, 0.75), 1.6, true)
		3:
			ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(0.5), 7.0)), Color(HOVER, 1.0), 2.0, true)


## 글(아래 그늘 한 겹). align 0 왼 · 1 가운데 · 2 오른.
static func text(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color, font: Font = null, align := 0, width := -1.0) -> float:
	return Ash.text(ci, at, s, size, col, font if font != null else UiKit.body(), align, width)


## 창 머리: 제목(부리체) + 오른쪽 닫기 X. 돌려줌 = 제목 끝 x.
static func header(ci: CanvasItem, w: float, title: String, close_r: Rect2, close_hover: bool, y := 50.0) -> float:
	var tw := Ash.text(ci, Vector2(62.0, y), title, UiKit.T_TITLE, GOLD, UiKit.serif())
	var xc := HOVER if close_hover else DIM
	var c := close_r.get_center()
	ci.draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), xc, 2.0, true)
	ci.draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), xc, 2.0, true)
	return 62.0 + tw


## 탭 글(작게): 고른 것 = 금빛 + 밑 마름모. 돌려줌 = 누를 자리.
static func tab(ci: CanvasItem, at: Vector2, label: String, on: bool, hover: bool, size := UiKit.T_HEAD) -> Rect2:
	var f := UiKit.serif()
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	Ash.text(ci, at, label, size, GOLD if on else (CREAM if hover else DIM), f)
	if on:
		Ash.diamond(ci, at + Vector2(w * 0.5, 9.0), 3.0, GOLD)
	return Rect2(at + Vector2(-8, -size - 4.0), Vector2(w + 16.0, size + 14.0))


## 새긴 나눔 줄(가운데 짧은 마름모). 판 위에 파인 선 = 위 그늘 + 아래 빛받이.
static func rule(ci: CanvasItem, a: Vector2, b: Vector2, mark := true) -> void:
	ci.draw_line(a, b, Color(0, 0, 0, 0.5), 1.0)
	ci.draw_line(a + Vector2(0, 1), b + Vector2(0, 1), Color(LINE, 0.35), 1.0)
	if mark:
		Ash.diamond(ci, (a + b) * 0.5 + Vector2(0, 0.5), 3.0, Color(LINE, 0.8))


## 능력치 한 줄: 이름(왼) ... 값(오른). 올리면 줄이 밝아짐. 돌려줌 = 줄 자리.
static func stat(ci: CanvasItem, x: float, y: float, w: float, label: String, val: String, mouse: Vector2, size := UiKit.T_BODY) -> Rect2:
	var rr := Rect2(x - 4.0, y - size - 3.0, w + 8.0, size + 9.0)
	var hov := rr.has_point(mouse)
	if hov:
		ci.draw_rect(rr, Color(1.0, 0.86, 0.6, 0.06))
	Ash.text(ci, Vector2(x, y), label, size, CREAM if hov else DIM)
	Ash.text(ci, Vector2(x + w, y), val, size, NUM, UiKit.body_b(), 2)
	return rr
