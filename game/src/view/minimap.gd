class_name Minimap
extends Control
## 오른쪽 위 미니맵(Q3 3-8). 가 본 곳만 밝힌다(안개). 1픽셀 = 1m 지도 그림을 만들어 두고,
## 플레이어 둘레(reveal m)를 지날 때마다 그 부분만 칠한다 → 매 프레임 비용 거의 없음.
## 화면과 같은 방향으로 돌려 그린다(카메라 yaw만큼) → 미니맵 위쪽 = 화면 위쪽. 큰 지도(Tab, 5단계)도 같은 그림을 쓴다.
## g1.3.45: 둥근 지도 + 깎은 쇠 고리(라스트 에포크·디아블로식 모서리 지도). 원 안만 그리려고 지도 그림을
## 원 모양 다각형에 입혀 그린다(새 셰이더 없이 — 셰이더 미리 그리기 수를 늘리지 않음).

const RADIUS := 118.0                   ## 지도 원 반지름(화면 px) — build_ui_art.MM_R
const PAD := 26.0                       ## 고리·장식 여백 — build_ui_art.MM_PAD
const SIZE := Vector2(RADIUS + PAD, RADIUS + PAD) * 2.0
const SPAN_M := 110.0                   ## 지도 원 지름이 보여 주는 거리(m)
const TOP := 6.0                        ## 화면 위에서 떨어진 거리

const LOOK_COL := {
	# 잿빛 세계 규칙(g1.1.6): 바닥은 채도 낮은 회색 계열, 길만 조금 밝게 해 길 안내가 보이게
	"road": Color(0.66, 0.62, 0.55), "trail": Color(0.52, 0.49, 0.45),
	"grass": Color(0.33, 0.34, 0.31), "farm": Color(0.38, 0.36, 0.33),
	"stone": Color(0.45, 0.45, 0.45), "ash": Color(0.3, 0.29, 0.29), "yard": Color(0.28, 0.26, 0.24), "crypt": Color(0.42, 0.42, 0.46),
}

var world: World
var reveal_r: float = 22.0
var rot := 0.0            ## 카메라 yaw(라디안). 지도 방향 → 화면 방향 회전
var _base: Image          ## 지도 전체(안개 없음)
var _seen: Image          ## 가 본 곳만 칠한 그림(화면에 그리는 것)
var _tex: ImageTexture
var _edge: Image          ## 갈 수 있는 곳의 가장자리 선(큰 지도 겹쳐 보기용, g1.3.46)
var _seen_edge: Image     ## 가 본 곳의 가장자리 선만
var _edge_tex: ImageTexture
var _origin := Vector2.ZERO
var _last_reveal := Vector2.INF
var _seen_cells: Dictionary = {}   ## 지도 id → [_seen, _seen_edge] (다시 돌아오면 이어서)
var _bases: Dictionary = {}        ## 지도 id → [_base, _origin, _edge] (불러오는 화면에서 미리 만든다)
var _mask: Image                   ## 밝히는 원 모양(흰 원) — 칠하기를 엔진 함수 한 번으로


signal clicked


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		clicked.emit()


## 큰 지도가 같이 쓰는 것들: 가 본 곳 그림 · 그림 왼쪽 위의 지도 좌표 · 본 곳인지.
func seen_texture() -> Texture2D:
	return _tex


## 가 본 곳의 가장자리 선(큰 지도가 게임 위에 겹쳐 그릴 때 — 바닥을 칠하지 않고 선만).
func seen_edge_texture() -> Texture2D:
	return _edge_tex


func map_origin() -> Vector2:
	return _origin


func is_seen(at: Vector2) -> bool:
	return _is_seen(at)


## 가 본 곳을 감싸는 지도 좌표 상자(아직 아무 데도 안 봤으면 크기 0).
func seen_rect() -> Rect2:
	if _seen == null:
		return Rect2()
	var r := _seen.get_used_rect()
	return Rect2(_origin + Vector2(r.position), Vector2(r.size))


func setup(w: World, reveal: float) -> void:
	world = w
	reveal_r = reveal
	rot = deg_to_rad(w.data.num("camera.yaw"))
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP   # 누르면 큰 지도(Hud가 clicked를 받는다)
	tooltip_text = ""
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -SIZE.x - 6
	offset_right = -6
	offset_top = TOP
	offset_bottom = TOP + SIZE.y
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rebuild()


## 지도 그림을 미리 만들어 둔다(불러오는 화면에서). 지도가 바뀌는 순간에는 꺼내 쓰기만 한다.
func prebuild(m: MapDef) -> void:
	if _bases.has(m.id):
		return
	var box := m.bounds.grow(4.0)
	var origin := box.position.floor()
	var wpx := int(ceil(box.size.x)) + 1
	var hpx := int(ceil(box.size.y)) + 1
	var base := Image.create(wpx, hpx, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var order := m.areas.duplicate()
	order.sort_custom(func(a: MapShape, b: MapShape) -> bool:
		return _rank(a.look) < _rank(b.look))
	for s: MapShape in order:
		var col: Color = LOOK_COL.get(s.look, Color(0.4, 0.4, 0.4))
		var sp := s.spans(origin, 1.0, 0.5, wpx, hpx)   # 1화소 = 1m, 화소 가운데가 모양 안인 줄 구간
		for k in range(0, sp.size(), 3):
			base.fill_rect(Rect2i(sp[k + 1], sp[k], sp[k + 2] - sp[k + 1] + 1, 1), col)
	for b in m.blocks:
		var bp := b.spans(origin, 1.0, 0.5, wpx, hpx)
		for k in range(0, bp.size(), 3):
			for x in range(bp[k + 1], bp[k + 2] + 1):
				if base.get_pixel(x, bp[k]).a > 0.0:
					base.set_pixel(x, bp[k], Color(0.12, 0.11, 0.1))
	_bases[m.id] = [base, origin, _edges(base)]


## 갈 수 있는 화소 중 이웃(위아래·좌우)이 바깥이거나 막힌 곳 = 가장자리. 바이트 배열로 한 번에 돈다.
static func _edges(base: Image) -> Image:
	var w := base.get_width()
	var h := base.get_height()
	var src := base.get_data()
	var walk := PackedByteArray()
	walk.resize(w * h)
	for i in w * h:
		walk[i] = 1 if src[i * 4 + 3] > 0 and src[i * 4] > 40 else 0   # 막힌 건물(0.12 ≈ 31)은 갈 수 없는 곳
	var out := PackedByteArray()
	out.resize(w * h * 4)
	out.fill(0)
	for y in range(1, h - 1):
		var row := y * w
		for x in range(1, w - 1):
			var i := row + x
			if walk[i] == 0:
				continue
			if walk[i - 1] == 0 or walk[i + 1] == 0 or walk[i - w] == 0 or walk[i + w] == 0:
				out[i * 4] = 255
				out[i * 4 + 1] = 255
				out[i * 4 + 2] = 255
				out[i * 4 + 3] = 255
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


## 지도가 바뀌면 그 지도 그림으로 바꾼다.
func rebuild() -> void:
	var m := world.map
	prebuild(m)
	_base = _bases[m.id][0]
	_origin = _bases[m.id][1]
	_edge = _bases[m.id][2]
	if _seen_cells.has(m.id):
		_seen = _seen_cells[m.id][0]
		_seen_edge = _seen_cells[m.id][1]
	else:
		_seen = Image.create(_base.get_width(), _base.get_height(), false, Image.FORMAT_RGBA8)
		_seen.fill(Color(0, 0, 0, 0))
		_seen_edge = Image.create(_base.get_width(), _base.get_height(), false, Image.FORMAT_RGBA8)
		_seen_edge.fill(Color(0, 0, 0, 0))
		_seen_cells[m.id] = [_seen, _seen_edge]
	if _mask == null:
		var r := int(reveal_r)
		_mask = Image.create(r * 2 + 1, r * 2 + 1, false, Image.FORMAT_RGBA8)
		_mask.fill(Color(0, 0, 0, 0))
		for y in r * 2 + 1:
			for x in r * 2 + 1:
				if (x - r) * (x - r) + (y - r) * (y - r) <= r * r:
					_mask.set_pixel(x, y, Color.WHITE)
	_tex = ImageTexture.create_from_image(_seen)
	_edge_tex = ImageTexture.create_from_image(_seen_edge)
	_last_reveal = Vector2.INF
	tick()


static func _rank(look: String) -> int:
	return 2 if look == "road" else (1 if look == "trail" else 0)


## 매 프레임: 플레이어가 2m 이상 움직였으면 둘레를 밝힌다.
func tick() -> void:
	var p := world.player.pos
	if _last_reveal == Vector2.INF or p.distance_squared_to(_last_reveal) > 4.0:
		_reveal(p)
		_last_reveal = p
	queue_redraw()


## 둘레 원만큼 지도 그림을 '가 본 그림'에 옮긴다. 화소 하나씩 GDScript로 돌지 않고 엔진 함수(원 모양 마스크)로.
func _reveal(p: Vector2) -> void:
	var r := int(reveal_r)
	var c := Vector2i((p - _origin).floor())
	var src := Rect2i(c - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))
	var clipped := src.intersection(Rect2i(Vector2i.ZERO, _base.get_size()))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	var piece := _base.get_region(clipped)
	var mask := _mask.get_region(Rect2i(clipped.position - src.position, clipped.size))
	_seen.blend_rect_mask(piece, mask, Rect2i(Vector2i.ZERO, clipped.size), clipped.position)
	_tex.update(_seen)
	_seen_edge.blend_rect_mask(_edge.get_region(clipped), mask, Rect2i(Vector2i.ZERO, clipped.size), clipped.position)
	_edge_tex.update(_seen_edge)


## 가 본 비율(0~1) — 봇·결과 화면용.
func seen_ratio() -> float:
	var total := 0
	var seen := 0
	for y in range(0, _base.get_height(), 2):
		for x in range(0, _base.get_width(), 2):
			if _base.get_pixel(x, y).a > 0.0:
				total += 1
				if _seen.get_pixel(x, y).a > 0.0:
					seen += 1
	return float(seen) / float(maxi(total, 1))


func _draw() -> void:
	var scale_px := RADIUS * 2.0 / SPAN_M
	var p := world.player.interp_pos(1.0)
	var c := SIZE * 0.5
	draw_circle(c, RADIUS + 1.0, Color(0.03, 0.028, 0.03, 0.86))
	# 지도 그림을 원 다각형에 입힌다: 화면 점 → 지도 좌표(카메라만큼 거꾸로 돌림) → 그림 UV
	var n := 56
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tex_size := Vector2(_tex.get_width(), _tex.get_height())
	for k in n:
		var a := float(k) * TAU / float(n)
		var sp := c + Vector2(cos(a), sin(a)) * RADIUS
		pts.append(sp)
		var at := p + ((sp - c) / scale_px).rotated(-rot)
		uvs.append((at - _origin) / tex_size)
	draw_polygon(pts, PackedColorArray([Color(1, 1, 1, 0.95)]), uvs, _tex)
	var lim := RADIUS - 5.0
	# 표식: 본 곳에 있는 것만
	for mk in world.map.markers:
		var at := MapDef.marker_pos(mk)
		if not _is_seen(at):
			continue
		var sp := _to_screen(at, p, scale_px)
		if sp.distance_to(c) > lim:
			continue
		var col := Color(0.8, 0.85, 0.95)   # 출구(묘소 입구) — 큰 지도 마름모와 같은 색(g1.3.9: 파란 고리 없앰)
		match str(mk["type"]):
			"reward":
				continue   # g1.3.46: 보상 자리는 지도에 미리 찍지 않는다(샛길 찾는 맛)
			"rest":
				col = Color(0.5, 1.0, 0.6)
			"gate":
				col = Color(0.85, 0.85, 0.85)
			"lamp":
				# 귀환 등불: 밝힌 것 = 금빛 점 + 빛 고리, 꺼진 것 = 잿빛 빈 고리
				if world.is_lamp_lit(str(mk["id"])):
					draw_arc(sp, 7.0, 0.0, TAU, 20, Color(1.0, 0.84, 0.5, 0.45), 2.0)
					draw_circle(sp, 3.5, Color(1.0, 0.86, 0.55))
				else:
					draw_arc(sp, 4.0, 0.0, TAU, 14, Color(0.55, 0.53, 0.5), 1.5)
				continue
		draw_circle(sp, 4.5, Color(0, 0, 0, 0.6))
		draw_circle(sp, 3.5, col)
	# 플레이어(바라보는 방향 화살표 + 검은 테)
	var f := world.player.facing + rot
	var tip := c + Vector2(cos(f), sin(f)) * 8.0
	var l := c + Vector2(cos(f + 2.5), sin(f + 2.5)) * 6.0
	var r := c + Vector2(cos(f - 2.5), sin(f - 2.5)) * 6.0
	draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(0, 0, 0, 0.7))
	draw_colored_polygon(PackedVector2Array([c + (tip - c) * 0.8, c + (l - c) * 0.75, c + (r - c) * 0.75]), Color(1.0, 0.95, 0.85))
	# 쇠 고리(안쪽 그늘 포함) + 큰 지도 키
	draw_texture_rect(UiKit.RING, Rect2(Vector2.ZERO, SIZE), false)
	UiKit.draw_keycap(self, c + Vector2(-RADIUS * 0.74, RADIUS * 0.74), "Tab", 10)


## 지도 좌표 → 미니맵 화면 좌표(플레이어가 가운데, 카메라만큼 돌림).
func _to_screen(at: Vector2, p: Vector2, scale_px: float) -> Vector2:
	return (at - p).rotated(rot) * scale_px + SIZE * 0.5


func _is_seen(at: Vector2) -> bool:
	var c := Vector2i((at - _origin).floor())
	for d: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		var q := c + d
		if q.x >= 0 and q.y >= 0 and q.x < _seen.get_width() and q.y < _seen.get_height() and _seen.get_pixel(q.x, q.y).a > 0.0:
			return true
	return false
