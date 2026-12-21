class_name WorldMap
extends Control
## 큰 지도 두 가지(g1.3.103, 성훈 님 12-21 「탭 지도도 내가 조작할 수 있어야 해 · 탐험한 곳이 아래로 내려가서 불편」).
##  · Tab = 겹친 지도(디아블로4·POE): 뒤 게임이 비치고, 펴 둔 채 우클릭으로 걸을 수 있다. 내 자리가 화면 가운데.
##           휠 = 확대·축소(마우스 자리 기준), 좌클릭 끌기 = 지도 옮기기(펴 둔 동안 좌클릭은 공격 대신 지도), 두 번 누르기 = 내 자리로.
##  · M = 전체 지도(디아블로4 M 지도·로스트아크 월드맵): 화면을 덮고 가 본 곳 전체가 한눈에 들어오게 맞춰 연다.
##           끌기·휠·두 번 누르기는 같고, 위 탭으로 [지역 지도 | 세계 지도]. 세계 지도 = data/world.json(6단계 월드 설계 v2 9장).
## 선 지도는 작은 지도와 같은 셰이더(map_lines) — 가 본 곳의 가장자리를 화면 px 굵기로 그린다. 화면과 같은 방향으로 돌려 그린다.
## 이름 표기(g1.3.103): 구역 이름 · 거점(잿불 야영지) · 지하 입구(어디로 가는지) · 귀환 등불 이름(전체 지도) · 돌아가는 문.

const FONT_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const GOLD := Color(1.0, 0.84, 0.5)
const DIM := Color(0.6, 0.56, 0.5)
const RIFT := Color(0.78, 0.5, 0.95)
const SCALE := 3.2        ## 지도 1m = 화면 3.2px(배율 1)
const ZOOM_MIN := 0.35
const ZOOM_MAX := 4.0
const WORLD_PATH := "res://data/world.json"

enum Mode { OFF, OVERLAY, FULL }

var world: World
var minimap: Minimap
var mode: Mode = Mode.OFF
var tab := "area"          ## FULL: area 지역 지도 · world 세계 지도
var layer := "surface"     ## 세계 지도에서 보는 장
var zoom := 1.0
var pan := Vector2.ZERO    ## OVERLAY: 내 자리에서 옮긴 만큼(지도 m) · FULL: 보는 가운데(지도 m)
var _drag := false
var _dragged := 0.0
var _t := 0.0
var _dim: Control          ## 바탕(겹친 지도 = 아주 옅게 · 전체 지도 = 짙게)
var _lines: Control        ## 선 지도(작은 지도와 같은 map_lines 셰이더) — 표식·글자 밑
var _mat: ShaderMaterial
var _wdata: Dictionary = {}
var _hit: Array = []       ## [Rect2, 할 일] 이번에 그린 단추들(누르기 판정)


func setup(w: World, mm: Minimap) -> void:
	world = w
	minimap = mm
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # 입력은 main이 handle_input으로 먼저 넘겨준다
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false
	_mat = ShaderMaterial.new()
	_mat.shader = Minimap.LINES
	_dim = Control.new()
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.show_behind_parent = true
	_dim.draw.connect(_draw_dim)
	add_child(_dim)
	_lines = Control.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.show_behind_parent = true
	_lines.material = _mat
	_lines.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lines.draw.connect(_draw_lines)
	add_child(_lines)
	var f := FileAccess.open(WORLD_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_wdata = parsed


func is_full() -> bool:
	return mode == Mode.FULL


## Tab: 겹친 지도 열기·닫기(전체 지도가 열려 있으면 겹친 지도로 바꿈).
func toggle() -> void:
	if mode == Mode.OVERLAY:
		close()
	else:
		_open(Mode.OVERLAY)


## M: 전체 지도 열기·닫기.
func toggle_full() -> void:
	if mode == Mode.FULL:
		close()
	else:
		_open(Mode.FULL)


func close() -> void:
	mode = Mode.OFF
	visible = false
	_drag = false


func _open(m: Mode) -> void:
	mode = m
	visible = true
	_drag = false
	_t = 0.0
	_fit_screen()
	if m == Mode.OVERLAY:
		zoom = 1.0
		pan = Vector2.ZERO
		_apply_style(false)
	else:
		tab = "area"
		layer = _layer_of(world.map)
		_fit_seen()
		_apply_style(true)
	_redraw()


func _apply_style(full: bool) -> void:
	_mat.set_shader_parameter(&"line_w", 1.9 if full else 1.7)
	_mat.set_shader_parameter(&"line_a", 0.95 if full else 0.88)
	_mat.set_shader_parameter(&"fill_a", 0.42 if full else 0.11)
	_mat.set_shader_parameter(&"road_a", 0.5 if full else 0.4)
	_mat.set_shader_parameter(&"glow_a", 0.34 if full else 0.26)
	_mat.set_shader_parameter(&"shade_a", 0.7 if full else 0.55)
	_mat.set_shader_parameter(&"block_a", 0.55 if full else 0.45)


## 전체 지도를 열 때: 가 본 곳 전체가 화면 80%에 들어오게 가운데·배율을 맞춘다(탐험한 곳이 화면 밖으로 밀리지 않게).
func _fit_seen() -> void:
	var r := minimap.seen_rect()
	if r.size.x < 1.0:
		pan = world.player.pos
		zoom = 1.0
		return
	# 가 본 칸을 성기게 훑어 화면 방향으로 돌린 범위를 잰다(상자 네 귀를 돌리면 45° 지도에서 너무 커져 작게 열렸다)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var pts := minimap.seen_points(3.0)
	for c: Vector2 in pts:
		var q := (c - r.get_center()).rotated(minimap.rot)
		lo = lo.min(q)
		hi = hi.max(q)
	if pts.is_empty():
		lo = Vector2(-10, -10)
		hi = Vector2(10, 10)
	var vs := get_viewport_rect().size
	var avail := Vector2(vs.x * 0.82, vs.y * 0.7)
	var ext := (hi - lo).max(Vector2(20, 20))
	zoom = clampf(minf(avail.x / ext.x, avail.y / ext.y) / SCALE, ZOOM_MIN, 2.2)
	pan = r.get_center() + ((lo + hi) * 0.5).rotated(-minimap.rot)


func tick(delta: float) -> void:
	if visible:
		_t += delta
		_redraw()


func _redraw() -> void:
	queue_redraw()
	_dim.queue_redraw()
	_lines.queue_redraw()


# ------------------------------------------------------------------ 입력

## main._input이 지도가 펴져 있을 때 먼저 넘겨준다. 돌려주는 것: 먹었나(게임으로 안 넘김).
## 겹친 지도: 휠·좌클릭(끌기)만 먹고 우클릭(이동)·키는 게임으로. 전체 지도: 마우스는 다 먹는다.
func handle_input(event: InputEvent) -> bool:
	if mode == Mode.OFF:
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed and _area_view():
					_zoom_at(mb.position, 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
				return true
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if _click(mb.position):
						return true
					if mb.double_click and _area_view():
						_recenter()
						return true
					_drag = _area_view()
					_dragged = 0.0
				else:
					_drag = false
				return true
			_:
				return mode == Mode.FULL
	if event is InputEventMouseMotion:
		if _drag:
			var mm := event as InputEventMouseMotion
			_dragged += mm.relative.length()
			var d := mm.relative.rotated(-minimap.rot) / (SCALE * zoom)
			pan -= d
			_redraw()
			return true
		return false
	return false


func _area_view() -> bool:
	return mode == Mode.OVERLAY or tab == "area"


func _recenter() -> void:
	if mode == Mode.OVERLAY:
		pan = Vector2.ZERO
	else:
		pan = world.player.interp_pos(1.0)
		zoom = maxf(zoom, 1.0)
	_redraw()


## 마우스 자리의 지도 점이 그대로 있게 배율을 바꾼다.
func _zoom_at(at: Vector2, f: float) -> void:
	var before := _to_map(at)
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	var after := _to_map(at)
	pan += before - after
	_redraw()


func _click(at: Vector2) -> bool:
	for h: Array in _hit:
		if (h[0] as Rect2).has_point(at):
			var what := str(h[1])
			if what.begins_with("tab:"):
				tab = what.substr(4)
				if tab == "world":
					layer = _layer_of(world.map)
			elif what.begins_with("layer:"):
				layer = what.substr(6)
			elif what == "me":
				_recenter()
			elif what == "close":
				close()
			_redraw()
			return true
	return false


# ------------------------------------------------------------------ 좌표

func _mid() -> Vector2:
	return world.player.interp_pos(1.0) + pan if mode == Mode.OVERLAY else pan


func _k() -> float:
	return SCALE * zoom


func _to_screen(p: Vector2) -> Vector2:
	return (p - _mid()).rotated(minimap.rot) * _k() + size * 0.5


func _to_map(sp: Vector2) -> Vector2:
	return _mid() + ((sp - size * 0.5) / _k()).rotated(-minimap.rot)


# ------------------------------------------------------------------ 그리기

func _draw_dim() -> void:
	_dim.size = size
	if mode == Mode.FULL:
		_dim.draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.016, 0.018, 0.93))
		# 가장자리 어둡게(지도가 화면 가운데 떠 보이게)
		var c := size * 0.5
		for k in 6:
			var f := float(k) / 6.0
			_dim.draw_circle(c, size.length() * (0.32 - f * 0.04), Color(0.06, 0.05, 0.045, 0.06))
	else:
		_dim.draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.011, 0.014, 0.14))


## 선 지도: 가 본 곳 그림(알파 = 본 곳)을 보는 가운데·화면 방향으로 돌려 깐다. 선·바닥은 셰이더가 base_tex에서 뽑는다.
func _draw_lines() -> void:
	if not _area_view():
		return
	var tex := minimap.seen_texture()
	if tex == null:
		return
	_lines.size = size
	_mat.set_shader_parameter(&"base_tex", minimap.base_texture())
	var trect := Rect2(minimap.map_origin() - _mid(), Vector2(tex.get_width(), tex.get_height()) / Minimap.RES)
	_lines.draw_set_transform(size * 0.5, minimap.rot, Vector2(_k(), _k()))
	_lines.draw_texture_rect(tex, trect, false)
	_lines.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	_fit_screen()
	_hit.clear()
	if minimap.seen_texture() == null:
		return
	if _area_view():
		_draw_area()
	else:
		_draw_world()
	_draw_frame()


## 지역 지도 위 이름·표식.
func _draw_area() -> void:
	var m := world.map
	var full := mode == Mode.FULL
	var center := _to_screen(world.player.interp_pos(1.0))
	var placed: Array[Rect2] = []
	# 구역 이름(가 본 구역만). 겹치면 건너뜀(먼저 그린 것이 이김: 거점 → 나머지)
	for zi in m.zones.size():
		var z: Dictionary = m.zones[zi]
		var zc := _zone_center(z)
		if zc == Vector2.INF or not minimap.is_seen(zc):
			continue
		var sp := _to_screen(zc)
		var camp := zi == 0 and m.kind == "field"
		var name := str(z.get("name", ""))
		if sp.distance_to(center) < 40.0 and not camp:
			sp.y -= 46.0   # 내 화살표 위에 얹지 않게 위로 비킴(지금 있는 구역도 이름이 보이게)
		_label(sp, name, 22 if camp else 18, GOLD if camp else Color(0.86, 0.78, 0.62), placed, true)
	# 표식
	for mk in m.markers:
		var at := MapDef.marker_pos(mk)
		if not minimap.is_seen(at):
			continue
		var sp2 := _to_screen(at)
		match str(mk["type"]):
			"lamp":
				var lit := world.is_lamp_lit(str(mk["id"]))
				if lit:
					var pulse := 0.5 + 0.5 * sin(_t * 3.0)
					draw_arc(sp2, 10.0 + pulse * 2.0, 0.0, TAU, 24, Color(GOLD, 0.5), 2.0)
					draw_circle(sp2, 5.0, GOLD)
				else:
					draw_arc(sp2, 6.0, 0.0, TAU, 18, Color(0.55, 0.53, 0.5), 2.0)
				if full and mk.has("name"):
					_label(sp2 + Vector2(0, 24), str(mk["name"]), 13, GOLD if lit else DIM, placed, false)
			"exit":
				_diamond(sp2, 8.0, Color(0.8, 0.85, 0.95))
				var to := str(mk.get("to", ""))
				var nm := str(mk.get("name", ""))
				var down := to != "" and _depth_rank(world.data.map(to)) > _depth_rank(m)
				var txt := (nm + " 입구") if down and not nm.ends_with("틈") else nm
				_label(sp2 + Vector2(0, -16), ("▼ " if down else "▲ ") + txt, 15, Color(0.82, 0.88, 1.0), placed, false)
			"rest":
				draw_circle(sp2, 5.0, Color(0.5, 1.0, 0.6))
	# 돌아가는 문(귀환)
	if not world.portal.is_empty() and m.id == world.data.str_of("world.start_map"):
		var pp := _to_screen(world.portal["at"])
		draw_arc(pp, 9.0, 0.0, TAU, 24, Color(1.0, 0.8, 0.45), 2.5)
		draw_circle(pp, 4.0, Color(1.0, 0.92, 0.7))
		_label(pp + Vector2(0, 26), "돌아가는 문 · %s" % str(world.portal["name"]), 14, GOLD, placed, false)
	# 나(바라보는 쪽 화살표)
	var f := world.player.facing + minimap.rot
	var fd := Vector2(cos(f), sin(f))
	var base_pt := center + fd * (16.0 if mode == Mode.OVERLAY and pan == Vector2.ZERO else 2.0)
	var tip := base_pt + fd * 11.0
	var l := base_pt + Vector2(cos(f + 2.4), sin(f + 2.4)) * 7.0
	var r := base_pt + Vector2(cos(f - 2.4), sin(f - 2.4)) * 7.0
	draw_colored_polygon(PackedVector2Array([tip + fd, l + (l - base_pt).normalized(), r + (r - base_pt).normalized()]), Color(0, 0, 0, 0.6))
	draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(1, 0.96, 0.88, 0.95))


## 위 제목·탭·범례·아래 조작 안내.
func _draw_frame() -> void:
	var vs := size
	var full := mode == Mode.FULL
	if full:
		# 탭 [지역 지도 | 세계 지도]
		var tabs := [["area", world.map.name], ["world", "세계 지도"]]
		var x := vs.x * 0.5 - 250.0
		for t: Array in tabs:
			var on := tab == str(t[0])
			var rr := Rect2(x, 22, 240, 46)
			_button(rr, str(t[1]), on, "tab:" + str(t[0]), 24)
			x += 260.0
		_button(Rect2(vs.x - 70, 22, 46, 46), "✕", false, "close", 22)
		if _area_view():
			_button(Rect2(vs.x - 190, 22, 110, 46), "내 자리", false, "me", 17)
	else:
		UiKit.draw_title(self, vs.x * 0.5, 54, world.map.name, 32)
	if _area_view():
		var y := 100.0
		var x2 := vs.x * 0.5 - 300.0
		draw_colored_polygon(PackedVector2Array([Vector2(x2 + 10, y - 12), Vector2(x2 + 4, y + 2), Vector2(x2 + 16, y + 2)]), Color.WHITE)
		x2 = _legend(x2 + 24, y, "나")
		draw_circle(Vector2(x2 + 8, y - 5), 5.0, GOLD)
		x2 = _legend(x2 + 20, y, "귀환 등불")
		draw_arc(Vector2(x2 + 8, y - 5), 6.0, 0.0, TAU, 16, Color(0.55, 0.53, 0.5), 2.0)
		x2 = _legend(x2 + 20, y, "꺼진 등불")
		_diamond(Vector2(x2 + 8, y - 5), 7.0, Color(0.8, 0.85, 0.95))
		x2 = _legend(x2 + 20, y, "입구·출구")
		draw_arc(Vector2(x2 + 8, y - 5), 6.0, 0.0, TAU, 16, Color(1.0, 0.8, 0.45), 2.0)
		_legend(x2 + 20, y, "돌아가는 문(T 귀환)")
	var hint := "끌기 지도 옮기기 · 휠 확대·축소 · 두 번 누르기 내 자리 · M 전체 지도 · Tab·Esc 닫기"
	if full:
		hint = "끌기 지도 옮기기 · 휠 확대·축소 · 두 번 누르기 내 자리 · Tab 겹친 지도 · M·Esc 닫기" if _area_view() \
			else "위 단추로 장 바꾸기 · 밝은 곳 = 가 본 곳 · 흐린 곳 = 아직 길이 없음 · M·Esc 닫기"
	var hw := FONT_R.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var hy := vs.y - (30.0 if full else 192.0)
	draw_string_outline(FONT_R, Vector2(vs.x * 0.5 - hw * 0.5, hy), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.85))
	draw_string(FONT_R, Vector2(vs.x * 0.5 - hw * 0.5, hy), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.66, 0.58))


# ------------------------------------------------------------------ 세계 지도

## 세계 지도 한 장(장 하나): 지역·지하·작은 심연을 마디로, 지역 문·계단은 선으로. 가 본 곳은 밝게, 아직 지어지지 않은 곳은 안개.
func _draw_world() -> void:
	var vs := size
	var layers: Array = _wdata.get("layers", [])
	# 장 단추
	var lx := vs.x * 0.5 - float(layers.size()) * 85.0
	for ly: Dictionary in layers:
		_button(Rect2(lx, 84, 160, 38), str(ly["name"]), layer == str(ly["id"]), "layer:" + str(ly["id"]), 18)
		lx += 170.0
	var box := Rect2(vs.x * 0.5 - 520.0, 150.0, 1040.0, vs.y - 230.0)
	var sx := box.size.x / 1000.0
	var sy := box.size.y / 600.0
	var to_s := func(a: Array) -> Vector2:
		return box.position + Vector2(float(a[0]) * sx, float(a[1]) * sy)
	var locked := false
	for ly: Dictionary in layers:
		if str(ly["id"]) == layer and bool(ly.get("locked", false)):
			locked = true
	if locked:
		var t1 := "아직 아무도 그 아래까지 내려가 본 적 없다"
		var t2 := "작은 심연 가장 깊은 곳 너머 — 이곳의 이름을 아는 사람은 없다"
		_center_text(box.get_center() + Vector2(0, -14), t1, 26, Color(0.78, 0.72, 0.62))
		_center_text(box.get_center() + Vector2(0, 24), t2, 16, DIM)
		return
	var nodes := _nodes_in(layer)
	var by_id := {}
	for n: Dictionary in _wdata.get("nodes", []):
		by_id[str(n["id"])] = n
	# 바탕 모양 먼저(지역 덩어리) → 길 → 마디·글자(길이 덩어리 밑에 묻히지 않게)
	for n: Dictionary in nodes:
		if str(n.get("kind", "")) in ["region", "hub"]:
			var sa := 1.0 if _visited(n) else (0.55 if _is_ready(n) else 0.3)
			_blob(to_s.call(n["at"]), float(n.get("r", 80)) * sx, Color(0.15, 0.13, 0.11, 0.7 * sa), Color(0.75, 0.66, 0.5, sa), int(hash(str(n["name"]))))
	# 설계상 이어질 길(점선) — 숨김(이음 굴)은 양쪽을 다 가 봤을 때만
	for ln: Dictionary in _wdata.get("links", []):
		var a: Dictionary = by_id.get(str(ln["a"]), {})
		var b: Dictionary = by_id.get(str(ln["b"]), {})
		if a.is_empty() or b.is_empty() or str(a["layer"]) != layer or str(b["layer"]) != layer:
			continue
		if bool(ln.get("hidden", false)) and not (_visited(a) and _visited(b)):
			continue
		var pa: Vector2 = to_s.call(a["at"])
		var pb: Vector2 = to_s.call(b["at"])
		var ready := _is_ready(a) and _is_ready(b)
		_dashed(pa, pb, Color(0.8, 0.72, 0.56, 0.55 if ready else 0.25), 2.0)
		if ln.has("name"):
			_center_text((pa + pb) * 0.5 + Vector2(0, -8), str(ln["name"]), 13, Color(0.7, 0.64, 0.54, 0.8 if ready else 0.45))
	# 실제로 이어진 길(지도 출구) — 같은 장 안
	for n: Dictionary in nodes:
		if not n.has("map") or not _visited(n):
			continue
		var m := world.data.map(str(n["map"]))
		if m == null:
			continue
		for mk in m.markers_of("exit"):
			for n2: Dictionary in nodes:
				if n2 != n and str(n2.get("map", "")) == str(mk.get("to", "")):
					draw_line(to_s.call(n["at"]), to_s.call(n2["at"]), Color(0.95, 0.82, 0.55, 0.8), 3.0, true)
	# 마디
	for n: Dictionary in nodes:
		_world_node(n, to_s.call(n["at"]), sx, by_id)


func _world_node(n: Dictionary, p: Vector2, sx: float, by_id: Dictionary) -> void:
	var kind := str(n.get("kind", "region"))
	var ready := _is_ready(n)
	var seen := _visited(n)
	var here := str(n.get("map", "")) == world.map.id and kind != "camp"
	var a := 1.0 if seen else (0.55 if ready else 0.28)
	var name := str(n["name"])
	match kind:
		"region", "hub":
			var r := float(n.get("r", 80)) * sx
			_center_text(p + Vector2(0, -r * 0.3), name, 24 if kind == "region" else 20, Color(0.95, 0.86, 0.64, a))
			var sub := ("Lv " + str(n["lv"])) if n.has("lv") else ""
			if here:
				sub += "  ·  지금 여기"
			_center_text(p + Vector2(0, -r * 0.3 + 22), sub, 14, GOLD if here else Color(0.75, 0.7, 0.6, a))
			if not ready:
				_center_text(p + Vector2(0, -r * 0.3 + 42), "아직 길이 없음", 13, Color(0.6, 0.56, 0.5, 0.6))
			elif not seen:
				_center_text(p + Vector2(0, -r * 0.3 + 42), "가 보지 않은 곳", 13, Color(0.7, 0.64, 0.54, 0.8))
			# 이 지역에서 내려가는 지하(아래 장) 이름
			var downs: PackedStringArray = []
			for o: Dictionary in by_id.values():
				if str(o.get("from", "")) == str(n["id"]):
					downs.append(str(o["name"]))
			if not downs.is_empty():
				_center_text(p + Vector2(0, r + 22), "▼ 지하 · " + " · ".join(downs), 13, Color(0.78, 0.84, 1.0, a))
			if n.has("about"):
				_center_text(p + Vector2(0, r + (41 if not downs.is_empty() else 22)), str(n["about"]), 12, Color(0.7, 0.66, 0.58, a * 0.9))
		"camp":
			# 거점: 모닥불 표시(불꽃 세모 둘)
			draw_circle(p, 13.0, Color(0.05, 0.04, 0.03, 0.9))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 6), p + Vector2(0, -10), p + Vector2(6, 6)]), Color(1.0, 0.6, 0.25))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 6), p + Vector2(0, -3), p + Vector2(3, 6)]), Color(1.0, 0.9, 0.6))
			draw_arc(p, 13.0, 0.0, TAU, 24, GOLD, 1.5)
			_center_text(p + Vector2(0, 30), name, 16, GOLD)
		"dungeon":
			var col := Color(0.8, 0.85, 0.95, a)
			_diamond(p, 14.0, Color(0.05, 0.05, 0.06, 0.9))
			_diamond(p, 11.0, col)
			_center_text(p + Vector2(0, 34), name, 17, Color(0.9, 0.9, 0.95, a))
			var sub := ("Lv " + str(n["lv"])) if n.has("lv") else ""
			if n.has("from") and by_id.has(str(n["from"])):
				sub += "  ·  ▲ " + str((by_id[str(n["from"])] as Dictionary)["name"])
			_center_text(p + Vector2(0, 54), sub, 13, Color(0.7, 0.7, 0.75, a))
			if n.has("about"):
				_center_text(p + Vector2(0, 72), str(n["about"]), 12, Color(0.65, 0.64, 0.6, a))
			if not ready:
				_center_text(p + Vector2(0, 90 if n.has("about") else 72), "아직 길이 없음", 12, Color(0.6, 0.56, 0.5, 0.6))
		"rift":
			var pts := PackedVector2Array()
			for i in 10:
				var ang := float(i) / 10.0 * TAU
				pts.append(p + Vector2(cos(ang), sin(ang)) * (22.0 if i % 2 == 0 else 11.0))
			draw_colored_polygon(pts, Color(RIFT, 0.85 * a))
			_center_text(p + Vector2(0, 46), name, 18, Color(0.9, 0.8, 1.0, a))
			if n.has("lv"):
				_center_text(p + Vector2(0, 66), "Lv " + str(n["lv"]), 13, Color(0.75, 0.68, 0.82, a))
			# 실제로 어느 지하에서 갈라졌나(지도 출구 back)
			var up := _rift_from(n)
			if up != "":
				_center_text(p + Vector2(0, 86), "▲ " + up, 13, Color(0.75, 0.7, 0.8, a))
			elif n.has("about"):
				_center_text(p + Vector2(0, 86), str(n["about"]), 12, Color(0.65, 0.6, 0.7, a))
			if not ready:
				_center_text(p + Vector2(0, 104), "아직 길이 없음", 12, Color(0.6, 0.56, 0.5, 0.6))
	if here and not (kind in ["region", "hub"]):
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		draw_arc(p, 30.0 + pulse * 4.0, 0.0, TAU, 40, Color(GOLD, 0.8), 2.5)
		_center_text(p + Vector2(0, -38), "지금 여기", 15, GOLD)


func _rift_from(n: Dictionary) -> String:
	if not n.has("map"):
		return ""
	var m := world.data.map(str(n["map"]))
	if m == null:
		return ""
	var names: PackedStringArray = []
	for mk in m.markers_of("exit"):
		var up := world.data.map(str(mk.get("to", "")))
		if up != null:
			names.append(up.name)
	return " · ".join(names)


func _nodes_in(ly: String) -> Array:
	var out: Array = []
	for n: Dictionary in _wdata.get("nodes", []):
		if str(n.get("layer", "")) == ly and not bool(n.get("hidden", false)):
			out.append(n)
	return out


func _is_ready(n: Dictionary) -> bool:
	return bool(n.get("ready", true))


func _visited(n: Dictionary) -> bool:
	return n.has("map") and world.visited.has(str(n["map"]))


static func _layer_of(m: MapDef) -> String:
	match m.depth:
		"지하":
			return "under"
		"작은 심연":
			return "rift"
		"대심연":
			return "abyss"
	return "surface" if m.kind == "field" else "under"


static func _depth_rank(m: MapDef) -> int:
	if m == null:
		return 0
	match m.depth:
		"지하":
			return 1
		"작은 심연":
			return 2
		"대심연":
			return 3
	return 0 if m.kind == "field" else 1


# ------------------------------------------------------------------ 그리기 조각

func _zone_center(z: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for aid: String in z.get("areas", []):
		for s in world.map.areas:
			if s.id == aid:
				sum += s.bbox.get_center()
				n += 1
	return sum / n if n > 0 else Vector2.INF


## 이름 한 줄(글자 테 + 그림자). avoid = 이미 놓은 글자 상자들(겹치면 안 그림, 필수면 아래로 비켜 그림).
func _label(at: Vector2, text: String, px: int, col: Color, placed: Array[Rect2], must: bool) -> void:
	var f := UiKit.serif() if px >= 16 else FONT_R
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var r := Rect2(at.x - tw * 0.5 - 4, at.y - px, tw + 8, px + 6)
	for o in placed:
		if o.intersects(r):
			if not must:
				return
			r.position.y = o.end.y + 2
	if not Rect2(Vector2.ZERO, size).grow(-4).encloses(r):
		return
	placed.append(r)
	var base := Vector2(r.position.x + 4, r.end.y - 6)
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.9))
	draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _center_text(at: Vector2, text: String, px: int, col: Color) -> void:
	var f := UiKit.serif() if px >= 16 else FONT_R
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(f, at + Vector2(-tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.85 * col.a))
	draw_string(f, at + Vector2(-tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _button(r: Rect2, text: String, on: bool, what: String, px: int) -> void:
	draw_rect(r, Color(0.07, 0.06, 0.05, 0.95) if not on else Color(0.2, 0.15, 0.08, 0.95))
	draw_rect(r, Color(0.62, 0.48, 0.28) if on else Color(0.38, 0.31, 0.22), false, 1.5)
	if on:
		draw_line(Vector2(r.position.x + 8, r.end.y - 3), Vector2(r.end.x - 8, r.end.y - 3), GOLD, 2.0)
	_center_text(Vector2(r.get_center().x, r.get_center().y + px * 0.36), text, px, GOLD if on else BONE)
	_hit.append([r, what])


func _legend(x: float, y: float, text: String, col := BONE) -> float:
	draw_string_outline(FONT_R, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
	draw_string(FONT_R, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	return x + FONT_R.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 10.0


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var len := a.distance_to(b)
	if len < 1.0:
		return
	var d := (b - a) / len
	var t := 0.0
	while t < len:
		draw_line(a + d * t, a + d * minf(t + 10.0, len), col, w, true)
		t += 18.0


## 지역 덩어리: 울퉁불퉁한 원(손으로 그린 지도 느낌).
func _blob(c: Vector2, r: float, fill: Color, edge: Color, seed_v: int) -> void:
	var pts := PackedVector2Array()
	var n := 36
	for i in n:
		var ang := float(i) / float(n) * TAU
		var k := 1.0 + 0.08 * sin(ang * 3.0 + float(seed_v % 17)) + 0.05 * sin(ang * 7.0 + float(seed_v % 23))
		pts.append(c + Vector2(cos(ang) * 1.45, sin(ang)) * r * k)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, edge, 2.0, true)


## 화면 전체를 덮는다(부모가 CanvasLayer라 앵커만으로는 크기가 늦게 맞는 경우가 있어 직접 맞춘다).
func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
