class_name Minimap
extends Control
## 오른쪽 위 미니맵(Q3 3-8). 가 본 곳만 밝힌다(안개). 지도 그림을 만들어 두고,
## 플레이어 둘레(reveal m)를 지날 때마다 그 부분만 칠한다 → 매 프레임 비용 거의 없음.
## 화면과 같은 방향으로 돌려 그린다(카메라 yaw만큼) → 미니맵 위쪽 = 화면 위쪽. 큰 지도(Tab, 5단계)도 같은 그림을 쓴다.
## g1.3.45: 둥근 지도 + 깎은 쇠 고리(라스트 에포크·디아블로식 모서리 지도). 원 안만 그리려고 지도 그림을
## 원 모양 다각형에 입혀 그린다.
## g1.3.53: 칠한 회색 덩어리 → 윤곽선 지도(성훈 님 12-16 「Tab 지도에 비해 너무 짜침」). 지도 그림은 1m = 2화소로
## 구조(R 갈 수 있는 곳·G 길·B 건물)만 담고, 선·옅은 바닥·안쪽 빛 띠는 map_lines.gdshader가 화면 px 굵기로 그린다
## (Tab 지도도 같은 셰이더 — 두 지도가 같은 모양).

const RADIUS := 118.0                   ## 지도 원 반지름(화면 px) — build_ui_art.MM_R
const PAD := 26.0                       ## 고리·장식 여백 — build_ui_art.MM_PAD
const SIZE := Vector2(RADIUS + PAD, RADIUS + PAD) * 2.0
const SPAN_M := 84.0                    ## 지도 원 지름이 보여 주는 거리(m) — g1.3.53: 110 → 84(선이 읽히게)
const TOP := 6.0                        ## 화면 위에서 떨어진 거리
const RES := 2.0                        ## 지도 그림 1m = 2화소(선이 매끄럽게)
const LINES: Shader = preload("res://src/view/shaders/map_lines.gdshader")
const SMALL_BLOCK_M2 := 10.0            ## 이보다 작은 소품 막힘은 지도에 안 그림(m²)

var world: World
var reveal_r: float = 22.0
var rot := 0.0            ## 카메라 yaw(라디안). 지도 방향 → 화면 방향 회전
var _base: Image          ## 지도 전체 구조(안개 없음)
var _seen: Image          ## 가 본 곳만 옮긴 그림(알파 = 본 곳)
var _tex: ImageTexture
var _base_tex: ImageTexture   ## 지도 구조 그림(셰이더가 선을 뽑는다)
var _origin := Vector2.ZERO
var _last_reveal := Vector2.INF
var _seen_cells: Dictionary = {}   ## 지도 id → _seen (다시 돌아오면 이어서)
var _bases: Dictionary = {}        ## 지도 id → [_base, _origin, _base_tex] (불러오는 화면에서 미리 만든다)
var _mask: Image                   ## 밝히는 원 모양(흰 원) — 칠하기를 엔진 함수 한 번으로
var _map_layer: Control            ## 선 지도(셰이더 재질) — 배경 위, 표식·고리 아래
var _overlay: Control              ## 가장자리 그늘·표식·나·쇠 고리
var _shade: Control      ## 가장자리 그늘(한 번만 그림)
var _rim: Control        ## 쇠 고리(한 번만 그림)
var line_mat: ShaderMaterial       ## 작은 지도 선 재질(큰 지도는 같은 셰이더로 따로)


signal clicked


## 둥근 테 안만 누른 것으로 친다(g1.3.486): 네모 전체가 받아서 둘레 네 귀퉁이를 눌러도 걸음이 안 나갔다.
func _has_point(p: Vector2) -> bool:
	return p.distance_to(SIZE * 0.5) <= minf(SIZE.x, SIZE.y) * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		clicked.emit()


## 큰 지도가 같이 쓰는 것들: 가 본 곳 그림 · 지도 구조 그림 · 그림 왼쪽 위의 지도 좌표 · 본 곳인지.
func seen_texture() -> Texture2D:
	return _tex


func base_texture() -> Texture2D:
	return _base_tex


func map_origin() -> Vector2:
	return _origin


## 다른 지도(가 본 곳)의 그림(g1.3.115 세계 지도: 지역 모양 안·정보 패널 작은 그림). 안 가 봤으면 빈 사전.
## {seen: 가 본 곳 그림, base: 구조 그림, origin: 왼쪽 위 지도 좌표, size_m: 크기(m), explored: 걸을 곳 중 본 비율(0~1)}
## explored는 무거워서(화소 훑기) 지도마다 한 번 재고, 다음엔 세계 지도를 열 때 다시 잰다(fresh = true).
var _explored_cache: Dictionary = {}


func map_art(id: String, fresh := false) -> Dictionary:
	if not _bases.has(id) or not _seen_cells.has(id):
		return {}
	var base: Image = _bases[id][0]
	var seen: Image = _seen_cells[id]
	var tex: Texture2D = _tex if seen == _seen else ImageTexture.create_from_image(seen)
	if fresh or not _explored_cache.has(id):
		var bd := base.get_data()
		var sd := seen.get_data()
		var walk := 0
		var got := 0
		for i in range(0, bd.size(), 4 * 3):   # 3화소마다(1.5m) — 비율만 보면 충분
			if bd[i] > 127:
				walk += 1
				if sd[i + 3] > 127:
					got += 1
		_explored_cache[id] = float(got) / maxf(float(walk), 1.0)
	return {"seen": tex, "base": _bases[id][2], "origin": _bases[id][1],
		"size_m": Vector2(base.get_width(), base.get_height()) / RES, "explored": _explored_cache[id]}


func is_seen(at: Vector2) -> bool:
	return _is_seen(at)


## 가 본 곳의 점들(지도 좌표, step m 간격으로 성기게) — 전체 지도를 열 때 배율 맞추기용.
func seen_points(step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if _seen == null:
		return out
	var st := maxi(int(step * RES), 1)
	var r := _seen.get_used_rect()
	for y in range(r.position.y, r.end.y, st):
		for x in range(r.position.x, r.end.x, st):
			if _seen.get_pixel(x, y).a > 0.5 and _base.get_pixel(x, y).r > 0.5:
				out.append(_origin + Vector2(x, y) / RES)
	return out


## 가 본 곳을 감싸는 지도 좌표 상자(아직 아무 데도 안 봤으면 크기 0).
func seen_rect() -> Rect2:
	if _seen == null:
		return Rect2()
	var r := _seen.get_used_rect()
	return Rect2(_origin + Vector2(r.position) / RES, Vector2(r.size) / RES)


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
	line_mat = ShaderMaterial.new()
	line_mat.shader = LINES
	line_mat.set_shader_parameter(&"line_w", 1.1)
	line_mat.set_shader_parameter(&"fill_a", 0.5)
	line_mat.set_shader_parameter(&"road_a", 0.26)
	line_mat.set_shader_parameter(&"glow_a", 0.38)
	# 12-23 성훈 님 카드 「가 잿불 길」: 지도 선은 잿불 호박빛(Tab·M 지도와 같은 색)
	line_mat.set_shader_parameter(&"line_col", EMBER_LINE)
	line_mat.set_shader_parameter(&"block_col", EMBER_BLOCK)
	_map_layer = Control.new()
	_map_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_layer.size = SIZE
	_map_layer.material = line_mat
	_map_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_map_layer.draw.connect(_draw_map)
	add_child(_map_layer)
	# 가장자리 그늘과 쇠 고리는 바뀌지 않는다 → 저마다 한 번만 그린다(g1.3.423, 매 장 다각형 48개를 다시 그리던 것)
	_shade = _still_layer(_draw_shade)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.size = SIZE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_rim = _still_layer(func() -> void: _draw_ring(_rim, SIZE * 0.5))
	rebuild()


func _still_layer(paint: Callable) -> Control:
	var l := Control.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = SIZE
	l.draw.connect(paint)
	add_child(l)
	return l


## 지도 그림을 미리 만들어 둔다(불러오는 화면에서). 지도가 바뀌는 순간에는 꺼내 쓰기만 한다.
## 그림 = 구조만: R 갈 수 있는 곳(1), G 길(큰길 1·샛길 0.6), B 건물·막힌 곳(1), A 늘 1. 1m = RES화소.
func prebuild(m: MapDef) -> void:
	if not _bases.has(m.id):
		_bases[m.id] = make_base(m)


func has_base(id: String) -> bool:
	return _bases.has(id)


## 뒤에서 make_base로 그려 둔 그림을 넣는다.
func adopt(id: String, base: Array) -> void:
	_bases[id] = base


## 큰 들판 한 장은 점마다 갈 수 있는지 재는 데만 10초가 넘어(g1.3.342), 걷기 격자처럼 tests/bake_nav.gd가 구워 둔 그림을 읽는다.
## 지문이 다르면(지도나 격자가 바뀌었는데 안 구웠으면) 쓰지 않고 그 자리에서 그린다.
static func baked_path(id: String) -> String:
	return NavGrid.BAKED_DIR + id + "_mini.bin"


## 그림을 정하는 것 전부의 지문: 걷기 격자의 지문 + 모양의 종류(길·샛길·소품) + 강 + 화소 크기.
static func _print_of(m: MapDef, nav: NavGrid) -> int:
	var v: Array = [1, RES, SMALL_BLOCK_M2, nav.shape_print(), nav.cell, m.bounds]
	for list: Array in [m.areas, m.blocks]:
		for s: MapShape in list:
			v.append(s.look)
	for rv in m.rivers:
		v.append([rv["pts"], rv.get("w", 20.0)])
	return hash(v)


func _load_baked(m: MapDef, nav: NavGrid) -> Array:
	if not FileAccess.file_exists(baked_path(m.id)):
		return []
	var f := FileAccess.open_compressed(baked_path(m.id), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_64() != _print_of(m, nav):
		return []
	var origin := Vector2(f.get_float(), f.get_float())
	var w := f.get_32()
	var h := f.get_32()
	var px := f.get_buffer(w * h * 4)
	if px.size() != w * h * 4:
		return []
	var base := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px)
	return [base, origin, ImageTexture.create_from_image(base)]


static func save_baked(m: MapDef, nav: NavGrid, base: Array) -> void:
	var im: Image = base[0]
	var at: Vector2 = base[1]
	var f := FileAccess.open_compressed(baked_path(m.id), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_64(_print_of(m, nav))
	f.store_float(at.x)
	f.store_float(at.y)
	f.store_32(im.get_width())
	f.store_32(im.get_height())
	f.store_buffer(im.get_data())
	f.close()


func make_base(m: MapDef, nav: NavGrid = null) -> Array:
	if nav == null and world != null:
		nav = NavGrid.for_map(m, world.data.num("world.nav_cell"), world.data.num("world.clearance"))
	if nav != null:
		var got := _load_baked(m, nav)
		if not got.is_empty():
			return got
	return draw_base(m, nav)


## 그림을 처음부터 그린다. nav = 걷기 격자(없으면 갈 수 없는 곳을 지우지 않는다).
static func draw_base(m: MapDef, nav: NavGrid) -> Array:
	var box := m.bounds.grow(4.0)
	var origin := box.position.floor()
	var wpx := int(ceil(box.size.x * RES)) + 1
	var hpx := int(ceil(box.size.y * RES)) + 1
	var cell := 1.0 / RES
	var base := Image.create(wpx, hpx, false, Image.FORMAT_RGBA8)
	# 알파는 모두 1: '가 본 곳' 그림의 알파가 지도 모양에 잘리지 않아야 바깥 테두리 선이 반쪽이 되지 않는다
	base.fill(Color(0, 0, 0, 1))
	for rv in m.rivers:   # 강: 못 걷는데 길 칸(G)만 켠다 → 셰이더가 물빛으로 칠한다
		var bed := MapShape.make_path(rv["pts"], float(rv.get("w", 20.0)), "water", 0.0)
		var wp := bed.spans(origin, cell, 0.5, wpx, hpx)
		for k in range(0, wp.size(), 3):
			base.fill_rect(Rect2i(wp[k + 1], wp[k], wp[k + 2] - wp[k + 1] + 1, 1), Color(0.0, 1.0, 0.0, 1.0))
	var order := m.areas.duplicate()
	order.sort_custom(func(a: MapShape, b: MapShape) -> bool:
		return _rank(a.look) < _rank(b.look))
	for s: MapShape in order:
		var road := 1.0 if s.look == "road" else (0.6 if s.look == "trail" else 0.0)
		var col := Color(1.0, road, 0.0, 1.0)
		var sp := s.spans(origin, cell, 0.5, wpx, hpx)   # 화소 가운데가 모양 안인 줄 구간
		for k in range(0, sp.size(), 3):
			base.fill_rect(Rect2i(sp[k + 1], sp[k], sp[k + 2] - sp[k + 1] + 1, 1), col)
	var small: Array[MapShape] = []
	for b in m.blocks:
		# 작은 소품·표식(통·상자·바위 하나)은 지도에 찍지 않는다 — 점박이 지도가 된다(디아블로4: 벽·건물만 선)
		if (b.look == "prop" or b.look == "marker") and b.bbox.get_area() < SMALL_BLOCK_M2:
			small.append(b)
			continue
		var bp := b.spans(origin, cell, 0.5, wpx, hpx)
		for k in range(0, bp.size(), 3):
			for x in range(bp[k + 1], bp[k + 2] + 1):
				if base.get_pixel(x, bp[k]).r > 0.5:
					base.set_pixel(x, bp[k], Color(0.0, 0.0, 1.0, 1.0))
	_carve_unreachable(base, origin, small, nav)
	return [base, origin, ImageTexture.create_from_image(base)]


## g1.3.100: 지도에는 '실제로 갈 수 있는 곳'만 길로 그린다(성훈 님 12-21 「미니맵엔 갈 수 있는 길처럼 보이는데 못 가」).
## 모양(areas)은 길인데 걷기 격자에선 못 가는 칸 — 소품·벽 사이에 갇힌 빈 땅(섬), 몸이 안 들어가는 좁은 틈, 막힌 샛길 끝 —
## 을 지도에서 지운다. 걷기 격자는 벽에서 몸 반지름만큼 깎여 있으므로 둘레 0.5m 안에 걷는 칸이 있으면 갈 수 있는 곳으로 본다.
## 작은 소품 막힘(지도에 안 그리는 것) 자리는 그대로 둔다(점박이 지도 방지).
const REACH_PROBE: Array[Vector2] = [Vector2.ZERO, Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5),
	Vector2(0.36, 0.36), Vector2(-0.36, 0.36), Vector2(0.36, -0.36), Vector2(-0.36, -0.36)]


static func _carve_unreachable(base: Image, origin: Vector2, small: Array[MapShape], nav: NavGrid) -> void:
	if nav == null:
		return
	var cell := 1.0 / RES
	for y in base.get_height():
		for x in base.get_width():
			var c := base.get_pixel(x, y)
			if c.r < 0.5:
				continue
			var p := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
			var ok := false
			for o in REACH_PROBE:
				if nav.walkable(p + o):
					ok = true
					break
			if not ok:
				for b in small:
					if b.bbox.grow(0.6).has_point(p):
						ok = true
						break
			if not ok:
				base.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))


## 지도가 바뀌면 그 지도 그림으로 바꾼다.
func rebuild() -> void:
	var m := world.map
	prebuild(m)
	_base = _bases[m.id][0]
	_origin = _bases[m.id][1]
	_base_tex = _bases[m.id][2]
	if _seen_cells.has(m.id):
		_seen = _seen_cells[m.id]
	else:
		_seen = Image.create(_base.get_width(), _base.get_height(), false, Image.FORMAT_RGBA8)
		_seen.fill(Color(0, 0, 0, 0))
		_seen_cells[m.id] = _seen
	if _mask == null:
		var r := int(reveal_r * RES)
		_mask = Image.create(r * 2 + 1, r * 2 + 1, false, Image.FORMAT_RGBA8)
		_mask.fill(Color(0, 0, 0, 0))
		for y in r * 2 + 1:
			for x in r * 2 + 1:
				if (x - r) * (x - r) + (y - r) * (y - r) <= r * r:
					_mask.set_pixel(x, y, Color.WHITE)
	_tex = ImageTexture.create_from_image(_seen)
	line_mat.set_shader_parameter(&"base_tex", _base_tex)
	_last_reveal = Vector2.INF
	tick()


static func _rank(look: String) -> int:
	return 2 if look == "road" else (1 if look == "trail" else 0)


## 매 프레임: 플레이어가 2m 이상 움직였으면 둘레를 밝힌다.
func tick() -> void:
	var p := world.player.pos
	if _last_reveal == Vector2.INF or p.distance_squared_to(_last_reveal) > 4.0:
		var t0 := Time.get_ticks_usec()
		_reveal(p)
		HitchLog.add(&"작은 지도 밝히기", t0)
		_last_reveal = p
	queue_redraw()
	_map_layer.queue_redraw()
	_overlay.queue_redraw()


## 둘레 원만큼 지도 그림을 '가 본 그림'에 옮긴다. 화소 하나씩 GDScript로 돌지 않고 엔진 함수(원 모양 마스크)로.
func _reveal(p: Vector2) -> void:
	var r := int(reveal_r * RES)
	var c := Vector2i(((p - _origin) * RES).floor())
	var src := Rect2i(c - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))
	var clipped := src.intersection(Rect2i(Vector2i.ZERO, _base.get_size()))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	var piece := _base.get_region(clipped)
	var mask := _mask.get_region(Rect2i(clipped.position - src.position, clipped.size))
	_seen.blend_rect_mask(piece, mask, Rect2i(Vector2i.ZERO, clipped.size), clipped.position)
	_tex.update(_seen)


## 가 본 비율(0~1) — 봇·결과 화면용.
func seen_ratio() -> float:
	var total := 0
	var seen := 0
	for y in range(0, _base.get_height(), 4):
		for x in range(0, _base.get_width(), 4):
			if _base.get_pixel(x, y).r > 0.5:
				total += 1
				if _seen.get_pixel(x, y).a > 0.0:
					seen += 1
	return float(seen) / float(maxi(total, 1))


## 배경: 짙은 판 + 가운데가 조금 밝은 둥근 그러데이션(지도가 떠 보이지 않게).
func _draw() -> void:
	var c := SIZE * 0.5
	draw_circle(c, RADIUS + 1.0, Color(0.022, 0.02, 0.022, 0.9))
	for k in 5:
		var f := float(k) / 5.0
		draw_circle(c, RADIUS * (0.95 - f * 0.55), Color(0.07, 0.06, 0.05, 0.12))


## 선 지도(셰이더): 지도 그림을 원 다각형에 입힌다 — 화면 점 → 지도 좌표(카메라만큼 거꾸로 돌림) → 그림 UV.
func _draw_map() -> void:
	if _tex == null:
		return
	var scale_px := RADIUS * 2.0 / SPAN_M
	var p := world.player.interp_pos(1.0)
	var c := SIZE * 0.5
	var n := 56
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tex_m := Vector2(_tex.get_width(), _tex.get_height()) / RES
	for k in n:
		var a := float(k) * TAU / float(n)
		var sp := c + Vector2(cos(a), sin(a)) * RADIUS
		pts.append(sp)
		var at := p + ((sp - c) / scale_px).rotated(-rot)
		uvs.append((at - _origin) / tex_m)
	_map_layer.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, 1)]), uvs, _tex)


## 가장자리 안쪽 그늘(지도가 고리 밑으로 스며드는 느낌 — 디아블로4 모서리 지도).
func _draw_shade() -> void:
	var c := SIZE * 0.5
	var seg := 48
	for k in seg:
		var a0 := float(k) * TAU / float(seg)
		var a1 := float(k + 1) * TAU / float(seg)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var dark := Color(0.02, 0.018, 0.02, 0.85)
		var clear := Color(0.02, 0.018, 0.02, 0.0)
		_shade.draw_polygon(PackedVector2Array([c + d0 * RADIUS, c + d1 * RADIUS, c + d1 * (RADIUS - 22.0), c + d0 * (RADIUS - 22.0)]),
			PackedColorArray([dark, dark, clear, clear]))


var _camp_map: MapDef          ## _camp_at을 셈한 지도
var _camp_at := Vector2.INF

## 시작 구역(야영지) 한가운데. 들판 한 장은 바닥이 750개라 매 장 찾으면 4ms가 든다(g1.3.423) → 지도마다 한 번.
static func _camp_center(m: MapDef) -> Vector2:
	var ids := {}
	for aid: String in m.zones[0].get("areas", []):
		ids[aid] = true
	var sum := Vector2.ZERO
	var n := 0
	for a in m.areas:
		if ids.has(a.id):
			sum += a.bbox.get_center()
			n += 1
	return sum / n if n > 0 else Vector2.INF


## 표식·적·할 일·나.
func _draw_overlay() -> void:
	var o := _overlay
	var scale_px := RADIUS * 2.0 / SPAN_M
	var p := world.player.interp_pos(1.0)
	var c := SIZE * 0.5
	var lim := RADIUS - 5.0
	# 표식: 본 곳에 있는 것만
	for mk in world.map.markers:
		var at := MapDef.marker_pos(mk)
		if at.distance_to(p) * scale_px > lim or not _is_seen(at):   # 가까운 것만 '가 본 곳'인지 본다(그림 화소를 읽는 일이라 느림)
			continue
		var sp := _to_screen(at, p, scale_px)
		match str(mk["type"]):
			"lamp":
				# 귀환 등불: 밝힌 것 = 금빛 점 + 빛 고리, 꺼진 것 = 잿빛 빈 고리
				if world.is_lamp_lit(str(mk["id"])):
					o.draw_circle(sp, 9.0, Color(1.0, 0.7, 0.3, 0.16))
					o.draw_arc(sp, 6.5, 0.0, TAU, 20, Color(1.0, 0.84, 0.5, 0.55), 1.5)
					o.draw_circle(sp, 3.2, Color(1.0, 0.88, 0.6))
				else:
					o.draw_arc(sp, 4.0, 0.0, TAU, 14, Color(0.0, 0.0, 0.0, 0.6), 3.0)
					o.draw_arc(sp, 4.0, 0.0, TAU, 14, Color(0.62, 0.58, 0.52), 1.4)
			"exit", "gate":
				# 출구(던전 입구·지도 문): Tab 지도와 같은 마름모(g1.3.9: 파란 고리 없앰)
				var r := 5.0
				var rr := r + 1.5
				o.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -rr), sp + Vector2(rr, 0), sp + Vector2(0, rr), sp + Vector2(-rr, 0)]),
					Color(0, 0, 0, 0.6))
				o.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0)]),
					Color(0.8, 0.85, 0.95))
				_small_label(sp + Vector2(0, -9), str(mk.get("name", "")), Color(0.8, 0.86, 1.0))
			"rest":
				o.draw_circle(sp, 4.5, Color(0, 0, 0, 0.6))
				o.draw_circle(sp, 3.2, Color(0.5, 1.0, 0.6))
			"settle":
				draw_home(o, sp, 1.0, world.places.home == str(mk["id"]))
				_small_label(sp + Vector2(0, -8), str(mk.get("name", "")), Color(1.0, 0.86, 0.55))
			_:
				pass   # 보상 자리는 지도에 미리 찍지 않는다(g1.3.46, 샛길 찾는 맛)
	for rp in rumor_marks(world, world.map):
		var rs := _to_screen(rp, p, scale_px)
		if rs.distance_to(c) < lim:
			draw_rumor(o, rs, 1.0)
	# 닫힌 문(g1.3.178): 길을 가로지르는 주황 막대 — 열면 사라진다
	for dr in world.map.doors:
		var da := MapDef.marker_pos(dr)
		if world.door_open(dr) or not _is_seen(da):
			continue
		var sd := Vector2.from_angle(deg_to_rad(float(dr.get("yaw", 0.0)))).orthogonal() * (float(dr.get("w", 4.0)) * 0.5 + 0.6)
		var d0 := _to_screen(da - sd, p, scale_px)
		var d1 := _to_screen(da + sd, p, scale_px)
		if d0.distance_to(c) < lim and d1.distance_to(c) < lim:
			o.draw_line(d0, d1, Color(0, 0, 0, 0.7), 5.0)
			o.draw_line(d0, d1, Color(1.0, 0.62, 0.28), 2.6)
	# 적 점(g1.3.132, QA 12-21 「미니맵에 몬스터가 점으로 표시되면 좋겠다」): 가까운 살아 있는 적만
	draw_enemy_dots(o, world, func(q: Vector2) -> Vector2: return _to_screen(q, p, scale_px), c, lim, 1.0)
	# 거점 이름(g1.3.103, 성훈 님 12-21 「시작 지점 ~야영지 표기」): 시작 지도 첫 구역(잿불 야영지)
	if world.map.kind == "field" and not world.map.zones.is_empty():
		var z: Dictionary = world.map.zones[0]
		if _camp_map != world.map:
			_camp_map = world.map
			_camp_at = _camp_center(world.map)
		if _camp_at != Vector2.INF:
			var sz := _to_screen(_camp_at, p, scale_px)
			if sz.distance_to(c) < lim - 12.0:
				o.draw_circle(sz, 4.0, Color(0, 0, 0, 0.6))
				o.draw_colored_polygon(PackedVector2Array([sz + Vector2(-3, 3), sz + Vector2(0, -4), sz + Vector2(3, 3)]), Color(1.0, 0.7, 0.3))
				_small_label(sz + Vector2(0, 24), str(z.get("name", "")), Color(1.0, 0.86, 0.55))
	# 퀘스트 느낌표·물음표와 할 일 자리(g1.3.275): 이름 글자에 가리지 않게 그 뒤에
	QuestMarks.draw_on(o, world, func(q: Vector2) -> Vector2: return _to_screen(q, p, scale_px), _is_seen, c, lim, 1.0)
	# 돌아가는 문(귀환)
	if world.portal_here():
		var spp := _to_screen(world.portal["at"], p, scale_px)
		if spp.distance_to(c) < lim:
			o.draw_arc(spp, 5.0, 0.0, TAU, 18, Color(1.0, 0.8, 0.45), 2.0)
			o.draw_circle(spp, 2.4, Color(1.0, 0.92, 0.7))
	# 나(g1.3.241): 지도에서 혼자 쓰는 청록 화살촉 + 바라보는 쪽 빛 부채
	draw_me(o, c, world.player.facing + rot, 1.0, -1.0)


## 내 표시(g1.3.241 성훈 님 12-22 「내 캐릭터가 어딨는지도 잘 안 보이고」 → 12-23 카드 「가 잿불 길」로 다시 그림).
## 청록 화살 대신 불꽃 촉: 검은 테 · 호박빛 몸 · 흰 심, 앞으로 빛 부채, 둘레에 숨 쉬는 잿불. 작은 지도·Tab·M·세계 지도가 같이 쓴다.
## 퀘스트 잿불 점과 색이 가까우므로 모양(촉·부채)과 흰 심으로 가른다. f = 화면에서 바라보는 각도, k = 크기 배율,
## ping = 지도를 편 뒤 지난 시간(초, 음수면 퍼지는 빛 없음).
const ME := Color(1.0, 0.7, 0.32)
const ME_CORE := Color(1.0, 0.98, 0.9)
const EMBER_LINE := Color(1.0, 0.76, 0.44)    ## 지도 선(가 잿불 길)
const EMBER_BLOCK := Color(0.5, 0.32, 0.16)


static func draw_me(ci: CanvasItem, c: Vector2, f: float, k: float, ping: float) -> void:
	if ping >= 0.0 and ping < 1.5:
		for i in 2:
			var q := ping / 1.1 - float(i) * 0.28
			if q > 0.0 and q < 1.0:
				ci.draw_arc(c, lerpf(14.0, 110.0, 1.0 - pow(1.0 - q, 2.5)) * k, 0.0, TAU, 72, Color(ME, (1.0 - q) * 0.75), (3.5 - q * 2.5) * k, true)
	var fw := Vector2.from_angle(f)
	var sd := Vector2.from_angle(f + PI * 0.5)
	var b := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.003)
	ci.draw_circle(c, 22.0 * k, Color(0, 0, 0, 0.28))
	ci.draw_circle(c, (16.0 + 2.0 * b) * k, Color(ME, 0.12 + 0.06 * b))
	var cone := PackedVector2Array([c])
	var ccol := PackedColorArray([Color(ME, 0.5)])
	for i in 11:
		var a := f - 0.5 + 1.0 * float(i) / 10.0
		cone.append(c + Vector2.from_angle(a) * 44.0 * k)
		ccol.append(Color(ME, 0.0))
	ci.draw_polygon(cone, ccol)
	ci.draw_colored_polygon(PackedVector2Array([c + fw * 19.0 * k, c + sd * 9.0 * k - fw * 7.0 * k, c - fw * 2.5 * k, c - sd * 9.0 * k - fw * 7.0 * k]), Color(0.12, 0.05, 0.0, 0.95))
	ci.draw_colored_polygon(PackedVector2Array([c + fw * 16.0 * k, c + sd * 6.8 * k - fw * 5.5 * k, c - fw * 1.0 * k, c - sd * 6.8 * k - fw * 5.5 * k]), ME)
	ci.draw_colored_polygon(PackedVector2Array([c + fw * 12.0 * k, c + sd * 3.4 * k - fw * 2.5 * k, c + fw * 2.0 * k, c - sd * 3.4 * k - fw * 2.5 * k]), ME_CORE)


func _draw_ring(o: Control, c: Vector2) -> void:
	# 쇠 고리(안쪽 그늘 포함) + 큰 지도 키
	o.draw_texture_rect(UiKit.RING, Rect2(Vector2.ZERO, SIZE), false)
	UiKit.draw_keycap(o, c + Vector2(-RADIUS * 0.74, RADIUS * 0.74), "Tab", 10)


const ENEMY_SENSE := 34.0   ## 이 거리 안의 적만 지도에 찍는다(m) — 작은 지도 반지름(42m)보다 조금 안: 멀리 있는 무리까지 다 보이면 탐험 맛이 줄어든다


## 적 점: 보통 = 작은 붉은 점 · 정예 = 주황 점 · 네임드 = 붉은 점 + 금빛 고리 · 보스 = 큰 점 + 두 겹 고리.
## 작은 지도·Tab 겹친 지도·M 전체 지도가 같이 쓴다. clip_c·lim: 이 원 밖은 안 그림(lim ≤ 0이면 자르지 않음). k = 크기 배율.
static func draw_enemy_dots(ci: CanvasItem, w: World, to_screen: Callable, clip_c: Vector2, lim: float, k: float) -> void:
	var me := w.player.pos
	for e in w.enemies:
		if e.state == Enemy.State.DEAD or e.pos.distance_squared_to(me) > ENEMY_SENSE * ENEMY_SENSE:
			continue
		var sp: Vector2 = to_screen.call(e.pos)
		if lim > 0.0 and sp.distance_to(clip_c) > lim - 3.0:
			continue
		match e.rank:
			"boss":
				ci.draw_circle(sp, 6.5 * k, Color(0, 0, 0, 0.7))
				ci.draw_circle(sp, 4.6 * k, Color(0.95, 0.16, 0.12))
				ci.draw_arc(sp, 7.5 * k, 0.0, TAU, 20, Color(1.0, 0.78, 0.35), 1.6 * k)
				ci.draw_arc(sp, 10.0 * k, 0.0, TAU, 24, Color(1.0, 0.78, 0.35, 0.45), 1.2 * k)
			"named":
				ci.draw_circle(sp, 5.0 * k, Color(0, 0, 0, 0.7))
				ci.draw_circle(sp, 3.4 * k, Color(0.95, 0.2, 0.14))
				ci.draw_arc(sp, 5.6 * k, 0.0, TAU, 16, Color(1.0, 0.78, 0.35), 1.4 * k)
			"elite":
				ci.draw_circle(sp, 4.0 * k, Color(0, 0, 0, 0.7))
				ci.draw_circle(sp, 2.9 * k, Color(1.0, 0.55, 0.15))
			_:
				ci.draw_circle(sp, 3.2 * k, Color(0, 0, 0, 0.65))
				ci.draw_circle(sp, 2.1 * k, Color(0.9, 0.18, 0.14))


## 작은 지도 위 작은 이름(원 밖으로 나가면 안 그림).
func _small_label(at: Vector2, text: String, col: Color) -> void:
	if text == "":
		return
	var f := UiKit.body()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var c := SIZE * 0.5
	if at.distance_to(c) + tw * 0.5 > RADIUS - 8.0:
		return
	var base := at + Vector2(-tw * 0.5, 0)
	_overlay.draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
	_overlay.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


## 지도 좌표 → 미니맵 화면 좌표(플레이어가 가운데, 카메라만큼 돌림).
func _to_screen(at: Vector2, p: Vector2, scale_px: float) -> Vector2:
	return (at - p).rotated(rot) * scale_px + SIZE * 0.5


func _is_seen(at: Vector2) -> bool:
	var c := Vector2i(((at - _origin) * RES).floor())
	for d: Vector2i in [Vector2i.ZERO, Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6)]:
		var q := c + d
		if q.x >= 0 and q.y >= 0 and q.x < _seen.get_width() and q.y < _seen.get_height() and _seen.get_pixel(q.x, q.y).a > 0.0:
			return true
	return false


## 거점 표시(야영지와 같은 불꽃 세모). 귀환지로 고른 곳은 둘레에 고리.
static func draw_home(ci: CanvasItem, at: Vector2, k: float, chosen: bool) -> void:
	ci.draw_circle(at, 4.0 * k, Color(0, 0, 0, 0.6))
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 3) * k, at + Vector2(0, -4) * k, at + Vector2(3, 3) * k]), Color(1.0, 0.7, 0.3))
	if chosen:
		ci.draw_arc(at, 7.0 * k, 0.0, TAU, 20, Color(1.0, 0.84, 0.5, 0.8), 1.5)


## 소문으로 표시된 자리(이 지도의 것, 아직 안 끝낸 것만).
static func rumor_marks(w: World, m: MapDef) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for mk in m.markers:
		var key := m.id + "/" + str(mk.get("id", ""))
		if w.places.marks.has(key) and not w.inter.done.has(key):
			out.append(MapDef.marker_pos(mk))
	return out


## 소문 자리: 가운데가 빈 호박빛 가위표.
static func draw_rumor(ci: CanvasItem, at: Vector2, k: float) -> void:
	for d: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		ci.draw_line(at + d * 1.6 * k, at + d * 4.6 * k, Color(0, 0, 0, 0.7), 3.4 * k)
		ci.draw_line(at + d * 1.6 * k, at + d * 4.4 * k, Color(1.0, 0.72, 0.34), 1.7 * k)
