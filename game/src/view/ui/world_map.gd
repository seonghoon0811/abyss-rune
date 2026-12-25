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
	_setup_world_layers()
	_setup_sheets()
	var f := FileAccess.open(WORLD_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_wdata = parsed


## 지도 id → 세계 지도에 적힌 권장 레벨("1~6"), 없으면 빈칸(화면 위 지도 이름 밑 한 줄에 씀).
func level_of(map_id: String) -> String:
	for n: Dictionary in _wdata.get("nodes", []):
		if _has_map(n, map_id) and n.has("lv") and str(n.get("kind", "")) != "camp":
			return str(n["lv"])
	return ""


## 이 마디가 그 지도인가. 여러 장으로 나뉜 들판(sheets)은 어느 장이든 같은 마디, 던전 아래층은 첫 층의 마디.
static func _has_map(n: Dictionary, map_id: String) -> bool:
	var id := World.base_map_id(map_id)
	return n.has("map") and (str(n["map"]) == id or (n.get("sheets", []) as Array).has(id))


## 지역 마디의 장들 {장 id: 표(data/field.json)}. 한 장짜리 지역이면 빈 사전.
static func _sheets(n: Dictionary) -> Dictionary:
	var out := {}
	for s: String in n.get("sheets", []):
		if GameData.field().has(s):
			out[s] = GameData.field()[s]
	return out


## 지역 지도의 크기(여러 장이면 모두 합친 것).
func _extent(n: Dictionary) -> Rect2:
	var r := Rect2()
	for f: Dictionary in _sheets(n).values():
		var b: Array = f["bounds"]
		var q := Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
		r = q if r.size.x <= 0.0 else r.merge(q)
	return r if r.size.x > 0.0 else world.data.map(str(n["map"])).bounds


## 지역의 던전·지하로 가는 출구 {to, at, name}(여러 장이면 모두).
func _exits_in(n: Dictionary) -> Array:
	var sh := _sheets(n)
	var out: Array = []
	for f: Dictionary in sh.values():
		out.append_array(f["exits"])
	return out if not sh.is_empty() else world.data.map(str(n["map"])).markers_of("exit")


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
	_load_arts(false)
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
	_mat.set_shader_parameter(&"line_w", 1.2 if full else 1.1)
	_mat.set_shader_parameter(&"line_a", 0.85 if full else 0.8)
	_mat.set_shader_parameter(&"fill_a", 0.42 if full else 0.11)
	_mat.set_shader_parameter(&"road_a", 0.5 if full else 0.4)
	_mat.set_shader_parameter(&"glow_a", 0.34 if full else 0.26)
	_mat.set_shader_parameter(&"shade_a", 0.7 if full else 0.55)
	_mat.set_shader_parameter(&"block_a", 0.55 if full else 0.45)
	if not full:   # 12-23 카드 「가 잿불 길」: 겹친 지도는 칠 없이 호박빛 선 + 안쪽 잿불 번짐(어두운 들판에서도 또렷하게)
		_mat.set_shader_parameter(&"line_w", 1.4)
		_mat.set_shader_parameter(&"line_a", 0.9)
		_mat.set_shader_parameter(&"fill_a", 0.0)
		_mat.set_shader_parameter(&"road_a", 0.0)
		_mat.set_shader_parameter(&"glow_a", 0.55)
		_mat.set_shader_parameter(&"shade_a", 0.6)
		_mat.set_shader_parameter(&"block_a", 0.22)
	_mat.set_shader_parameter(&"line_col", Minimap.EMBER_LINE)
	_mat.set_shader_parameter(&"block_col", Minimap.EMBER_BLOCK)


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
		if _wz_to > 0.0:
			var k := 1.0 - exp(-delta * 9.0)
			_wzoom = lerpf(_wzoom, _wz_to, k)
			_wpan = _wpan.lerp(_wp_to, k)
			_wclamp()
			if absf(_wzoom - _wz_to) < 0.005 and _wpan.distance_to(_wp_to) < 0.5:
				_wzoom = _wz_to
				_wz_to = -1.0
		_redraw()


func _redraw() -> void:
	queue_redraw()
	_dim.queue_redraw()
	_lines.queue_redraw()
	if _inset != null:
		_inset.queue_redraw()
		for c: Control in _sheet_ctl.values():
			c.queue_redraw()
		_thumb.queue_redraw()


# ------------------------------------------------------------------ 입력

## main._input이 지도가 펴져 있을 때 먼저 넘겨준다. 돌려주는 것: 먹었나(게임으로 안 넘김).
## 겹친 지도: 휠·좌클릭(끌기)만 먹고 우클릭(이동)·키는 게임으로. 전체 지도: 마우스는 다 먹는다.
func handle_input(event: InputEvent) -> bool:
	if mode == Mode.OFF:
		return false
	var world_tab := mode == Mode.FULL and tab == "world"
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var f := 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
				if mb.pressed and _area_view():
					_zoom_at(mb.position, f)
				elif mb.pressed and world_tab and _box.has_point(mb.position):
					_wzoom_at(mb.position, f)
				return true
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if _click(mb.position):
						return true
					if mb.double_click and _area_view():
						_recenter()
						return true
					if mb.double_click and world_tab:
						_wz_to = 1.0
						_wp_to = Vector2(500, 300)
						_redraw()
						return true
					_drag = _area_view() or (world_tab and _box.has_point(mb.position))
					_dragged = 0.0
				else:
					if world_tab and _drag and _dragged < 6.0:
						_world_pick(mb.position)
					_drag = false
				return true
			_:
				return mode == Mode.FULL
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag:
			_dragged += mm.relative.length()
			if world_tab:
				_wz_to = -1.0
				_wpan -= mm.relative / _wsc()
				_wclamp()
			else:
				var d := mm.relative.rotated(-minimap.rot) / (SCALE * zoom)
				pan -= d
			_redraw()
			return true
		if world_tab:
			_world_hover(mm.position)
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
					_open_world()
			elif what.begins_with("layer:"):
				layer = what.substr(6)
				_sel = ""
				_wzoom = 1.0
				_wpan = Vector2(500, 300)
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
	if mode == Mode.FULL and tab == "world":
		_dim.draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.016, 0.018, 0.96))
		_draw_world_art()
		return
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


## 큰 들판의 다른 장들(좌표가 하나라 제자리에 그대로 이어 그린다): 가 본 장마다 판 하나. 세계 지도에서는 지역 모양 안에 줄여 그린다.
var _sheet_ctl: Dictionary = {}     ## 장 id → Control(선 지도 셰이더)

func _setup_sheets() -> void:
	for s: String in GameData.field():
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.show_behind_parent = true
		c.material = _mat.duplicate()
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		c.draw.connect(_draw_sheet.bind(s, c))
		add_child(c)
		_sheet_ctl[s] = c


func _draw_sheet(s: String, c: Control) -> void:
	c.size = size
	if not _arts.has(s):
		return
	var a: Dictionary = _arts[s]
	var m := c.material as ShaderMaterial
	var org: Vector2 = a["origin"]
	var sm: Vector2 = a["size_m"]
	if _area_view():
		if s == world.map.id or not GameData.field().has(world.map.id):
			return
		for k: StringName in [&"line_w", &"line_a", &"fill_a", &"road_a", &"glow_a", &"shade_a", &"block_a"]:
			m.set_shader_parameter(k, _mat.get_shader_parameter(k))
		m.set_shader_parameter(&"base_tex", a["base"])
		c.draw_set_transform(size * 0.5, minimap.rot, Vector2(_k(), _k()))
		c.draw_texture_rect(a["seen"], Rect2(org - _mid(), sm), false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	for n: Dictionary in _nodes_in(layer):
		if str(n.get("kind", "")) != "region" or not _has_map(n, s):
			continue
		for k: StringName in [&"line_w", &"line_a", &"fill_a", &"road_a", &"glow_a", &"shade_a", &"block_a"]:
			m.set_shader_parameter(k, _inset_mat.get_shader_parameter(k))
		m.set_shader_parameter(&"base_tex", a["base"])
		var xf := _region_xf(n)
		var tl := _w2s(_rxf(xf, org))
		c.draw_texture_rect(a["seen"], Rect2(tl, _w2s(_rxf(xf, org + sm)) - tl), false)


## 가 본 들판 장들의 그림을 지금 것으로(지도를 펼 때 한 번).
func _load_arts(fresh: bool) -> void:
	_arts.clear()
	for id: String in world.visited:
		var a := minimap.map_art(id, fresh)
		if not a.is_empty():
			_arts[id] = a


func _draw() -> void:
	_fit_screen()
	_hit.clear()
	_me_sp = Vector2.INF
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
	_me_sp = center
	var placed: Array[Rect2] = []
	# 퀘스트 표시 자리를 먼저 잡아 이름이 그 위에 겹치지 않게(12-23 성훈 님 캡처: 「잿불 야영지」 위 물음표)
	for qr in QuestMarks.map_rects(world, _to_screen, minimap.is_seen, 1.5):
		placed.append(qr)
	# 구역 이름(가 본 구역만). 겹치면 건너뜀(먼저 그린 것이 이김: 거점 → 나머지)
	for zi in m.zones.size():
		var z: Dictionary = m.zones[zi]
		var zc := _zone_center(z)
		if z.has("label_at"):
			zc = Vector2(float(z["label_at"][0]), float(z["label_at"][1]))   # 지도에 적은 이름 자리(대표 구조물 곁)
		if zc == Vector2.INF or not minimap.is_seen(zc):
			continue
		var sp := _to_screen(zc)
		var camp := zi == 0 and m.kind == "field"
		var name := str(z.get("name", ""))
		# g1.3.169(성훈 님 지적 16번): 이름은 그 장소 자리에 고정 — 예전엔 내 화살표 40px 안이면 위로 비켜서
		# 걸을 때마다 이름이 위아래로 옮겨 다녔다. 화살표가 글자 위에 그려지므로 가려지지 않는다.
		_label(sp, name, 22 if camp else 18, Color(1.0, 0.86, 0.6) if camp else Color(0.98, 0.8, 0.58), placed, true)
		var zl: Vector2i = GameData.zone_levels().get(m.id, {}).get(str(z.get("id", "")), Vector2i.ZERO)
		if zl.y > 1:   # 그 구역 적 레벨(g1.3.240) — 색 = 나와의 차이
			var zst := world.thr.state_of(zl.x)
			_label(sp + Vector2(0, 20), "Lv %s%s" % [Terms.levels(zl.x, zl.y), ["", " · 위험", " · 닫힘"][zst]], 14,
				TargetFrame.gap_color(zl.x - world.player.level), placed, true)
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
				if full and mk.has("name") and str(mk["name"]) != str(m.zone_at(at).get("name", "")):   # 구역 이름과 같으면 한 번만
					_label(sp2 + Vector2(0, 24), str(mk["name"]), 13, GOLD if lit else DIM, placed, false)
			"exit":
				_diamond(sp2, 8.0, Color(0.8, 0.85, 0.95))
				var to := str(mk.get("to", ""))
				var nm := str(mk.get("name", ""))
				var down := to != "" and _depth_rank(world.data.map(to)) > _depth_rank(m)
				var txt := (nm + " 입구") if down and not nm.ends_with("틈") else nm
				var xr := world.thr.exit_lv(mk)
				var xc := Color(0.82, 0.88, 1.0)
				if xr.x > 0:
					var xs := world.thr.state_of(xr.x)
					txt += "  Lv %s%s" % [Terms.levels(xr.x, xr.y), ["", " · 위험", " · 닫힘"][xs]]
					if xs != Threshold.PASS:
						xc = TargetFrame.gap_color(xr.x - world.player.level)
				_label(sp2 + Vector2(0, -16), ("▼ " if down else "▲ ") + txt, 15, xc, placed, false)
			"rest":
				draw_circle(sp2, 5.0, Color(0.5, 1.0, 0.6))
			"settle":   # 거점(g1.3.201): 작은 지도의 야영지 표시와 같은 불꽃 세모
				Minimap.draw_home(self, sp2, 1.7, world.places.home == str(mk["id"]))
	# 소문으로 알게 된 자리(g1.3.205): 안 가 본 땅이라도 찍는다
	for rp in Minimap.rumor_marks(world, m):
		Minimap.draw_rumor(self, _to_screen(rp), 1.5)
	if m.id == world.map.id:
		QuestMarks.draw_on(self, world, _to_screen, minimap.is_seen, Vector2.ZERO, 0.0, 1.5)
	# 적 점(g1.3.132 QA): 작은 지도와 같은 규칙(가까운 적만)
	Minimap.draw_enemy_dots(self, world, _to_screen, Vector2.ZERO, 0.0, 1.4)
	# 돌아가는 문(귀환)
	if world.portal_here() and m.id == world.map.id:
		var pp := _to_screen(world.portal["at"])
		draw_arc(pp, 9.0, 0.0, TAU, 24, Color(1.0, 0.8, 0.45), 2.5)
		draw_circle(pp, 4.0, Color(1.0, 0.92, 0.7))
		_label(pp + Vector2(0, 26), "돌아가는 문 · %s" % str(world.portal["name"]), 14, GOLD, placed, false)
	# 나(g1.3.241): 청록 화살촉. 지도를 펴면 내 자리에서 빛이 한 번 퍼진다
	Minimap.draw_me(self, center, world.player.facing + minimap.rot, 1.25, _t)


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
		Minimap.draw_me(self, Vector2(x2 + 10, y - 4), -PI * 0.5, 0.6, -1.0)
		x2 = _legend(x2 + 24, y, "나", Minimap.ME)
		draw_circle(Vector2(x2 + 8, y - 5), 5.0, GOLD)
		x2 = _legend(x2 + 20, y, "귀환 등불")
		draw_arc(Vector2(x2 + 8, y - 5), 6.0, 0.0, TAU, 16, Color(0.55, 0.53, 0.5), 2.0)
		x2 = _legend(x2 + 20, y, "꺼진 등불")
		_diamond(Vector2(x2 + 8, y - 5), 7.0, Color(0.8, 0.85, 0.95))
		x2 = _legend(x2 + 20, y, "입구·출구")
		draw_arc(Vector2(x2 + 8, y - 5), 6.0, 0.0, TAU, 16, Color(1.0, 0.8, 0.45), 2.0)
		_legend(x2 + 20, y, "돌아가는 문(T 귀환)")
	# 늘 떠 있던 아래 조작 안내 줄은 뺌(12-22 성훈 님 「이런건 왜 있는지」).


# ------------------------------------------------------------------ 세계 지도

## g1.3.115 세계 지도 다시 짓기(성훈 님 12-21 13:23 「월드맵 UI/UX 디자인 보완 및 더 세부적으로」).
## 화면: 왼쪽 = 깊이 판(지상 → 지하 → 작은 심연 → ??? 네 장을 위에서 아래로, 누르면 그 장) ·
##       가운데 = 판화 지도(바탕 그림 assets/ui/worldmap_*.png 위에 지역 모양·길·아이콘·안개, 휠 확대·끌기) ·
##       오른쪽 = 고른 곳 정보(이름·레벨·상태·설명·이어진 곳·탐험 비율·귀환 등불·가 본 모습 작은 지도).
## 참고: 디아블로4 지도(지역 경계 + 거점·던전 아이콘 + 고른 곳 정보), POE2 지역 목록(막·레벨), 로스트아크 대륙 지도(지역 칸 → 정보),
## 라스트 에포크 시대 지도(층·시대를 단추로 바꿈). 우리 것: 지상에서 지하로 내려가는 '깊이'가 세계의 뼈대라 장 바꾸기를 깊이 판으로.
const ART := {
	"surface": preload("res://assets/ui/worldmap_surface.png"),
	"under": preload("res://assets/ui/worldmap_under.png"),
	"rift": preload("res://assets/ui/worldmap_rift.png"),
}
const KIND_NAME := {
	"region": "지상 지역", "camp": "거점", "entrance": "지하 입구", "landmark": "랜드마크",
	"dungeon": "던전", "hub": "열린 지하 · 대공동", "rift": "작은 심연", "seal": "봉인",
}
const W_ZOOM_MAX := 3.0

var _wzoom := 1.0
var _wpan := Vector2(500, 300)        ## 세계 지도에서 보는 가운데(장 좌표 0~1000 × 0~600)
var _sel := ""                        ## 고른 마디 id(빈칸 = 지금 있는 곳)
var _hover := ""
var _whit: Array = []                 ## [화면 가운데, 반지름, id] — 이번에 그린 마디
var _box := Rect2()                   ## 지도 칸(화면)
var _inset: Control                   ## 지역 모양 안에 가 본 곳 선 지도(map_lines)
var _inset_mat: ShaderMaterial
var _thumb: Control                   ## 정보 패널의 가 본 모습 작은 지도
var _thumb_mat: ShaderMaterial
var _thumb_rect := Rect2()
var _arts: Dictionary = {}            ## 지도 id → minimap.map_art(연 순간 한 번)
var _icons: Array[Rect2] = []         ## 세계 지도의 마디 아이콘 자리(이름이 비켜 감)
var _placed: Array[Rect2] = []        ## 세계 지도에 이미 놓은 이름 상자(겹치면 작은 이름은 뺌)
var _wz_to := -1.0                    ## 지역을 누르면 그쪽으로 부드럽게 다가감(목표 배율·가운데, -1 = 안 움직임)
var _wp_to := Vector2.ZERO
var _by_id: Dictionary = {}


func _setup_world_layers() -> void:
	_inset_mat = ShaderMaterial.new()
	_inset_mat.shader = Minimap.LINES
	_inset = Control.new()
	_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset.show_behind_parent = true
	_inset.material = _inset_mat
	_inset.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_inset.draw.connect(_draw_inset)
	add_child(_inset)
	_thumb_mat = ShaderMaterial.new()
	_thumb_mat.shader = Minimap.LINES
	_thumb = Control.new()
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thumb.material = _thumb_mat
	_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_thumb.draw.connect(_draw_thumb)
	add_child(_thumb)
	for m: ShaderMaterial in [_inset_mat, _thumb_mat]:
		m.set_shader_parameter(&"line_w", 1.3)
		m.set_shader_parameter(&"line_a", 0.9)
		m.set_shader_parameter(&"fill_a", 0.5)
		m.set_shader_parameter(&"road_a", 0.5)
		m.set_shader_parameter(&"glow_a", 0.3)
		m.set_shader_parameter(&"shade_a", 0.6)
		m.set_shader_parameter(&"block_a", 0.5)


## 세계 지도 탭을 열 때: 지금 장·지금 있는 곳을 고르고, 가 본 지도들의 그림·탐험 비율을 한 번 잰다.
func _open_world() -> void:
	layer = _layer_of(world.map)
	_wzoom = 1.0
	_wpan = Vector2(500, 300)
	_sel = ""
	_load_arts(true)


func _w2s(p: Vector2) -> Vector2:
	return _box.get_center() + (p - _wpan) * _wsc()


func _s2w(sp: Vector2) -> Vector2:
	return _wpan + (sp - _box.get_center()) / _wsc()


func _wsc() -> float:
	return minf(_box.size.x / 1000.0, _box.size.y / 600.0) * _wzoom


func _wlayout() -> void:
	var vs := size
	_box = Rect2(Vector2(236, 96), Vector2(vs.x - 236 - 380, vs.y - 96 - 64))


## 끌기·확대 뒤 지도가 칸 밖으로 다 나가지 않게.
func _wclamp() -> void:
	var half := _box.size * 0.5 / _wsc()
	_wpan.x = clampf(_wpan.x, minf(half.x, 500.0), maxf(1000.0 - half.x, 500.0))
	_wpan.y = clampf(_wpan.y, minf(half.y, 300.0), maxf(600.0 - half.y, 300.0))


func _wzoom_at(at: Vector2, f: float) -> void:
	_wz_to = -1.0
	var before := _s2w(at)
	_wzoom = clampf(_wzoom * f, 1.0, W_ZOOM_MAX)
	_wpan += before - _s2w(at)
	_wclamp()
	_redraw()


## 바탕(뒤): 판화 지도 그림을 지도 칸에 보이는 만큼만 잘라 깐다 + 칸 테두리 그늘.
func _draw_world_art() -> void:
	_wlayout()
	var tex: Texture2D = ART.get(layer)
	var d := _dim
	d.draw_rect(_box.grow(6), Color(0.0, 0.0, 0.0, 0.6))
	if tex == null:
		# ??? : 빈 어둠 + 가운데 봉인 고리
		d.draw_rect(_box, Color(0.012, 0.008, 0.014))
		var c := _box.get_center()
		for k in 5:
			d.draw_arc(c, 90.0 + k * 22.0, 0.0, TAU, 72, Color(0.35, 0.22, 0.32, 0.25 - k * 0.04), 2.0)
		return
	var sc := _wsc()
	var src_tl := (_s2w(_box.position)) * 2.0
	var src_sz := _box.size / sc * 2.0
	d.draw_texture_rect_region(tex, _box, Rect2(src_tl, src_sz))
	d.draw_rect(_box, Color(0.45, 0.38, 0.28, 0.8), false, 1.5)


## 지역 모양 안의 가 본 곳(실제 지도가 있는 지역 — 지금은 잿빛 들판).
func _draw_inset() -> void:
	_inset.size = size
	if mode != Mode.FULL or tab != "world":
		return
	for n: Dictionary in _nodes_in(layer):
		if str(n.get("kind", "")) != "region" or not n.has("map") or n.has("sheets") or not _arts.has(str(n["map"])):   # 여러 장이면 _draw_sheet
			continue
		var a: Dictionary = _arts[str(n["map"])]
		var xf := _region_xf(n)
		if xf.is_empty():
			continue
		_inset_mat.set_shader_parameter(&"base_tex", a["base"])
		var org: Vector2 = a["origin"]
		var sm: Vector2 = a["size_m"]
		var tl := _w2s(_rxf(xf, org))
		var br := _w2s(_rxf(xf, org + sm))
		_inset.draw_texture_rect(a["seen"], Rect2(tl, br - tl), false)


## 실제 지도 좌표(m) → 그 지역 안 세계 지도 자리. 지역 모양(가로 1.45 r × 세로 r) 안 85%에 지도 전체가 들어가게, 북이 위.
func _region_xf(n: Dictionary) -> Dictionary:
	var r := float(n.get("r", 80))
	var b := _extent(n)
	var k := minf(r * 1.45 * 2.0 * 0.85 / maxf(b.size.x, 1.0), r * 2.0 * 0.85 / maxf(b.size.y, 1.0))
	return {"c": Vector2(n["at"][0], n["at"][1]), "mc": b.get_center(), "k": k}


func _rxf(xf: Dictionary, p: Vector2) -> Vector2:
	return (xf["c"] as Vector2) + (p - (xf["mc"] as Vector2)) * float(xf["k"])


## 마디의 장 좌표. 실제 지도가 있는 지역 안의 거점·입구는 그 지도 속 실제 자리(야영지 = 지도 시작점, 입구 = 출구 표식).
func _node_at(n: Dictionary, by_id: Dictionary) -> Vector2:
	var at := Vector2(n["at"][0], n["at"][1])
	var par: Dictionary = by_id.get(str(n.get("parent", "")), {})
	if par.is_empty() or not par.has("map"):
		return at
	var xf := _region_xf(par)
	if xf.is_empty():
		return at
	match str(n.get("kind", "")):
		"camp":
			var sp: Variant = GameData.field().get(str(par["map"]), {}).get("spawn")
			return _rxf(xf, Vector2(float(sp[0]), float(sp[1])) if sp is Array else world.data.map(str(par["map"])).spawn)
		"entrance", "dungeon":   # 던전 = 땅 위 건물(수도원): 들판의 문 자리에
			var to: Dictionary = by_id.get(str(n.get("to", "")), {}) if str(n["kind"]) == "entrance" else n
			for mk: Dictionary in _exits_in(par):
				if to.has("map") and str(mk.get("to", "")) == str(to["map"]):
					return _rxf(xf, MapDef.marker_pos(mk))
	return at


## 실제 지도 출구로 이어진 입구가 없는데 아래 장 던전이 실제로 이 지역 지도에서 열려 있으면(지금 광산·공방 입구가 들판에 있음)
## 그 입구도 그린다 — 지도에 있는데 세계 지도에 없으면 거짓이 된다.
func _extra_entrances(nodes: Array, by_id: Dictionary) -> Array:
	var out: Array = []
	for n: Dictionary in nodes:
		if str(n.get("kind", "")) != "region" or not n.has("map"):
			continue
		var xf := _region_xf(n)
		for mk: Dictionary in _exits_in(n):
			var to := str(mk.get("to", ""))
			var shown := false
			for o: Dictionary in nodes:
				if str(o.get("kind", "")) == "entrance" and by_id.has(str(o.get("to", ""))) \
						and str((by_id[str(o["to"])] as Dictionary).get("map", "")) == to:
					shown = true
			if shown or to == "":
				continue
			var dn: Dictionary = {}
			for o2: Dictionary in by_id.values():
				if str(o2.get("map", "")) == to:
					dn = o2
			if dn.is_empty() or str(dn.get("layer", "")) == str(n["layer"]):
				continue
			var p := _rxf(xf, MapDef.marker_pos(mk))
			out.append({"id": "x_" + to, "layer": n["layer"], "kind": "entrance", "name": str(mk.get("name", dn["name"])),
				"to": dn["id"], "parent": n["id"], "at": [p.x, p.y], "_real": true,
				"about": "지금은 이 들판에 입구가 있다(설계상 자리: %s — 그 지역이 생기면 옮김)." % _design_home(dn, by_id)})
	return out


func _design_home(dn: Dictionary, by_id: Dictionary) -> String:
	var f: Dictionary = by_id.get(str(dn.get("from", "")), {})
	return str(f.get("name", "?"))


## 세계 지도 한 장.
func _draw_world() -> void:
	_wlayout()
	_whit.clear()
	_placed.clear()
	var by_id := {}
	for n: Dictionary in _wdata.get("nodes", []):
		by_id[str(n["id"])] = n
	var nodes := _nodes_in(layer)
	nodes.append_array(_extra_entrances(nodes, by_id))
	for n: Dictionary in nodes:
		by_id[str(n["id"])] = n
	_by_id = by_id
	var sc := _wsc()
	var locked := _layer_locked(layer)
	if locked:
		var c := _box.get_center()
		_center_text(c + Vector2(0, -14), "아직 아무도 그 아래까지 내려가 본 적 없다", 26, Color(0.78, 0.72, 0.62))
		_center_text(c + Vector2(0, 24), "작은 심연 가장 깊은 곳 너머 — 이곳의 이름을 아는 사람은 없다", 16, DIM)
	else:
		# 1) 지역·대공동 모양(안 가 본 곳은 안개)
		for n: Dictionary in nodes:
			if str(n.get("kind", "")) in ["region", "hub"]:
				_draw_region(n, sc)
		# 2) 길: 설계상(점선) · 가 본 길(실선) · 지역 문 아이콘
		for ln: Dictionary in _wdata.get("links", []):
			var a: Dictionary = by_id.get(str(ln["a"]), {})
			var b: Dictionary = by_id.get(str(ln["b"]), {})
			if a.is_empty() or b.is_empty() or str(a["layer"]) != layer or str(b["layer"]) != layer:
				continue
			if bool(ln.get("hidden", false)) and not (_visited(a) and _visited(b)):
				continue
			_draw_link(ln, a, b, by_id, sc)
		# 3) 마디: 이름은 지역 이름·다른 아이콘·먼저 놓은 이름을 비켜 놓고, 놓을 데가 없으면 뺀다(가리키면 나온다, g1.3.495).
		#    갈 수 있는 곳부터 놓아 못 가는 곳의 이름이 자리를 빼앗지 않게.
		var marks: Array = nodes.filter(func(n: Dictionary) -> bool: return not str(n.get("kind", "")) in ["region", "hub"])
		for n: Dictionary in nodes:
			if str(n.get("kind", "")) in ["region", "hub"]:
				_placed.append(_region_name_box(n, sc))
		_icons.clear()
		for n: Dictionary in marks:
			_icons.append(Rect2(_w2s(_node_at(n, by_id)) - Vector2(15, 15), Vector2(30, 30)))
		marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _name_rank(a) < _name_rank(b))
		for n: Dictionary in marks:
			_draw_node(n, _w2s(_node_at(n, by_id)), by_id)
		# 4) 지역 이름(아이콘 위에 — 지역 모양 위쪽 가장자리)
		for n: Dictionary in nodes:
			if str(n.get("kind", "")) in ["region", "hub"]:
				_region_label(n, sc)
		# 5) 지금 여기
		_draw_here(nodes, by_id)
	_draw_gauge()
	_draw_info(by_id)
	_draw_world_legend()
	_draw_tip(by_id)


## 이름 놓는 차례: 가리킨 곳 → 야영지 → 갈 수 있는 던전 → 갈 수 있는 입구 → 아직 못 가는 곳.
func _name_rank(n: Dictionary) -> int:
	if str(n["id"]) == _hover or str(n["id"]) == _sel_id():
		return 0
	var k := {"camp": 1, "dungeon": 2, "rift": 2, "landmark": 3, "entrance": 4}
	return int(k.get(str(n.get("kind", "")), 5)) + (0 if _is_ready(n) else 10)


## 지역 이름 띠와 그 밑줄이 차지하는 자리(_region_label과 같은 셈).
func _region_name_box(n: Dictionary, sc: float) -> Rect2:
	var top := _w2s(Vector2(n["at"][0], n["at"][1])) + Vector2(0, -float(n.get("r", 80)) * sc * 1.02)
	var px := 26 if str(n["kind"]) == "region" else 22
	var tw := UiKit.serif().get_string_size(str(n["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return Rect2(top.x - tw * 0.5 - 22, top.y - px * 0.95, tw + 44, px * 1.35 + 24)


## 마디 이름(둘째 줄 sub = 레벨)을 아이콘 아래 → 오른쪽 → 왼쪽 → 위 차례로 빈 데에 놓는다. 빈 데가 없으면 가리킨 것만 아래에 쓴다.
func _node_name(p: Vector2, text: String, px: int, col: Color, hot: bool, sub := "", sub_col := Color.WHITE, icon := 14.0) -> void:
	var f := UiKit.serif() if px >= 16 else FONT_R
	var tw := maxf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, FONT_R.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var hh := float(px) + (22.0 if sub != "" else 6.0)
	var box := Vector2(tw + 8.0, hh)
	var spots: Array[Vector2] = [p + Vector2(-box.x * 0.5, icon + 4.0), p + Vector2(icon + 4.0, -hh * 0.5), p + Vector2(-icon - 4.0 - box.x, -hh * 0.5), p + Vector2(-box.x * 0.5, -icon - 6.0 - hh)]
	var at := Vector2.INF
	for s: Vector2 in spots:
		var r := Rect2(s, box)
		if _box.encloses(r) and not _placed.any(func(o: Rect2) -> bool: return o.intersects(r)) and not _icons.any(func(o: Rect2) -> bool: return o.grow(-3.0).intersects(r)):
			at = s
			break
	if at == Vector2.INF:
		if not hot:
			return
		at = spots[0]
	if hot:
		draw_rect(Rect2(at, box).grow(2.0), Color(0.03, 0.025, 0.02, 0.9))
	_placed.append(Rect2(at, box))
	_center_text(at + Vector2(box.x * 0.5, float(px)), text, px, col)
	if sub != "":
		_center_text(at + Vector2(box.x * 0.5, float(px) + 16.0), sub, 12, sub_col)


func _layer_locked(ly: String) -> bool:
	for l: Dictionary in _wdata.get("layers", []):
		if str(l["id"]) == ly:
			return bool(l.get("locked", false))
	return false


func _region_pts(n: Dictionary, sc: float, grow := 0.0) -> PackedVector2Array:
	var c := _w2s(Vector2(n["at"][0], n["at"][1]))
	var r := float(n.get("r", 80)) * sc + grow
	var seed_v := int(hash(str(n["name"])))
	var pts := PackedVector2Array()
	for i in 48:
		var ang := float(i) / 48.0 * TAU
		var k := 1.0 + 0.07 * sin(ang * 3.0 + float(seed_v % 17)) + 0.045 * sin(ang * 7.0 + float(seed_v % 23)) + 0.02 * sin(ang * 13.0)
		pts.append(c + Vector2(cos(ang) * 1.45, sin(ang)) * r * k)
	return pts


## 지역 모양: 가 본 곳 = 금빛 두 줄 경계(그을린 바깥 선 + 밝은 안 선) + 옅은 칠 · 갈 수 있으나 안 가 본 곳 = 흐린 경계 + 옅은 안개 ·
## 아직 길이 없는 곳 = 짙은 잿빛 안개(이름만). 고르거나 마우스를 올리면 경계가 밝아진다.
func _draw_region(n: Dictionary, sc: float) -> void:
	var seen := _visited(n)
	var ready := _is_ready(n)
	var id := str(n["id"])
	var hot := id == _hover or id == _sel_id()
	var pts := _region_pts(n, sc)
	var closed := pts.duplicate()
	closed.append(pts[0])
	if seen:
		draw_colored_polygon(pts, Color(0.95, 0.8, 0.5, 0.05))
	else:
		draw_colored_polygon(pts, Color(0.02, 0.02, 0.02, 0.35 if ready else 0.55))
	draw_polyline(closed, Color(0, 0, 0, 0.75), 5.0, true)
	var edge := Color(0.95, 0.78, 0.48, 0.95) if seen else (Color(0.72, 0.64, 0.5, 0.7) if ready else Color(0.5, 0.47, 0.42, 0.45))
	if hot:
		edge = Color(1.0, 0.88, 0.6, 1.0)
		draw_polyline(closed, Color(1.0, 0.7, 0.3, 0.25), 9.0, true)
	draw_polyline(closed, edge, 2.0 if seen or hot else 1.4, true)
	if not seen:
		# 안개: 연기 조각이 지역 모양 위를 천천히 떠돈다
		var c := _w2s(Vector2(n["at"][0], n["at"][1]))
		var r := float(n.get("r", 80)) * sc
		var a := 0.5 if ready else 0.75
		for i in 9:
			var ang := float(i) * 2.399 + _t * 0.05 * (1.0 if i % 2 == 0 else -1.0)
			var d := r * (0.15 + 0.6 * fmod(float(i) * 0.37, 1.0))
			var p := c + Vector2(cos(ang) * 1.45, sin(ang)) * d
			var s := r * (0.9 + 0.3 * sin(_t * 0.3 + float(i)))
			draw_texture_rect(_fog_tex(), Rect2(p - Vector2(s, s * 0.7), Vector2(s * 2.0, s * 1.4)), false, Color(0.5, 0.48, 0.45, a * 0.6))
	_whit.append([_w2s(Vector2(n["at"][0], n["at"][1])), float(n.get("r", 80)) * sc, id, true])


func _region_label(n: Dictionary, sc: float) -> void:
	var seen := _visited(n)
	var ready := _is_ready(n)
	var c := _w2s(Vector2(n["at"][0], n["at"][1]))
	var r := float(n.get("r", 80)) * sc
	var top := c + Vector2(0, -r * 1.02)
	var name := str(n["name"])
	var px := 26 if str(n["kind"]) == "region" else 22
	var col := Color(0.98, 0.88, 0.64) if seen else (Color(0.85, 0.78, 0.64, 0.85) if ready else Color(0.66, 0.62, 0.56, 0.7))
	# 이름 띠(어두운 바탕 + 양옆 마름모)
	var f := UiKit.serif()
	var tw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var band := Rect2(top.x - tw * 0.5 - 22, top.y - px * 0.95, tw + 44, px * 1.35)
	draw_rect(band, Color(0.03, 0.025, 0.02, 0.78))
	draw_line(band.position + Vector2(10, band.size.y), band.end - Vector2(10, 0), Color(col, 0.6), 1.0)
	_diamond(Vector2(band.position.x + 9, band.get_center().y), 4.0, Color(col, 0.8))
	_diamond(Vector2(band.end.x - 9, band.get_center().y), 4.0, Color(col, 0.8))
	_center_text(top + Vector2(0, px * 0.05), name, px, col)
	var sub := ("Lv " + str(n["lv"])) if n.has("lv") else ""
	if not ready:
		sub += ("  ·  " if sub != "" else "") + ("이야기 뒤의 땅" if _band(n) == "deep" else "길 없음")
	elif not seen:
		sub += ("  ·  " if sub != "" else "") + "가 보지 않은 곳"
	# 이름 띠 밑에 제 바탕을 깔아 지역 경계선이 글자를 가로지르지 않게
	var sw := FONT_R.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(top.x - sw * 0.5 - 8, band.end.y + 2, sw + 16, 20), Color(0.03, 0.025, 0.02, 0.78))
	_center_text(Vector2(top.x, band.end.y + 17), sub, 14, Color(_lv_col(n), 0.95 if ready else 0.8))


## 길 하나. 지역 문(gate)은 두 지역 경계 사이 가운데에 문 아이콘 + 이름. 숨은 굴은 양쪽을 다 가 본 뒤에만.
func _draw_link(ln: Dictionary, a: Dictionary, b: Dictionary, by_id: Dictionary, sc: float) -> void:
	var pa := _w2s(_node_at(a, by_id))
	var pb := _w2s(_node_at(b, by_id))
	var ready := _is_ready(a) and _is_ready(b)
	var walked := _visited(a) and _visited(b)
	var kind := str(ln.get("kind", "road"))
	# 지역 모양 경계에서 끊어 그린다(가운데 이름·아이콘과 겹치지 않게)
	var ra := (float(a.get("r", 0)) * sc * 0.9) if str(a.get("kind", "")) in ["region", "hub"] else 16.0
	var rb := (float(b.get("r", 0)) * sc * 0.9) if str(b.get("kind", "")) in ["region", "hub"] else 16.0
	var dir := (pb - pa).normalized()
	var ea := pa + dir * _blob_reach(dir, ra)
	var eb := pb - dir * _blob_reach(-dir, rb)
	var col := Color(0.95, 0.8, 0.5, 0.9) if walked else Color(0.8, 0.72, 0.56, 0.5 if ready else 0.28)
	if walked:
		draw_line(ea, eb, Color(0, 0, 0, 0.6), 5.0, true)
		draw_line(ea, eb, col, 2.2, true)
	else:
		_dashed(ea, eb, col, 2.0)
	var mid := (ea + eb) * 0.5
	if kind == "gate":
		_gate_icon(mid, col)
		if ln.has("name"):
			_center_text(mid + Vector2(0, 30), str(ln["name"]), 14, Color(0.86, 0.78, 0.62, 0.95 if ready else 0.6))
	elif ln.has("name"):
		var ic := "⇣ " if kind == "stairs" else ""
		_center_text(mid + Vector2(0, -8), ic + str(ln["name"]), 13, Color(0.78, 0.72, 0.62, 0.9 if ready else 0.5))


## 지역 모양(가로 1.45배 타원)의 가운데에서 dir 쪽 경계까지 거리.
func _blob_reach(dir: Vector2, r: float) -> float:
	if r <= 20.0:
		return r
	var ex := r * 1.45
	return 1.0 / sqrt((dir.x * dir.x) / (ex * ex) + (dir.y * dir.y) / (r * r))


## 안개 조각 그림(한 번 만듦): 가장자리로 사라지는 구름 덩어리, 흰색 + 알파.
static var _fog: Texture2D
static func _fog_tex() -> Texture2D:
	if _fog != null:
		return _fog
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.045
	n.fractal_octaves = 4
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var fall := clampf(1.0 - d, 0.0, 1.0)
			var v := clampf(n.get_noise_2d(x, y) * 0.8 + 0.55, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, fall * fall * v))
	_fog = ImageTexture.create_from_image(img)
	return _fog


## 지역 문: 두 기둥 + 아치(동판화 선).
func _gate_icon(c: Vector2, col: Color) -> void:
	draw_circle(c, 15.0, Color(0.03, 0.025, 0.02, 0.9))
	draw_arc(c, 15.0, 0.0, TAU, 32, Color(col, 0.8), 1.2)
	var l := c + Vector2(-6, 8)
	var r := c + Vector2(6, 8)
	draw_line(l, l + Vector2(0, -10), col, 2.0)
	draw_line(r, r + Vector2(0, -10), col, 2.0)
	draw_arc(c + Vector2(0, -2), 6.0, PI, TAU, 12, col, 2.0)
	draw_line(c + Vector2(-9, 8), c + Vector2(9, 8), col, 1.5)


## 마디 아이콘 + 이름. 고를 수 있게 판정 원을 남긴다.
func _draw_node(n: Dictionary, p: Vector2, by_id: Dictionary) -> void:
	if not _box.grow(-4).has_point(p):
		return
	var kind := str(n.get("kind", ""))
	var ready := _is_ready(n)
	var seen := _visited(n) or (kind in ["camp", "entrance", "landmark"] and _visited(by_id.get(str(n.get("parent", "")), {})) and ready)
	var a := 1.0 if seen else (0.7 if ready else 0.42)
	var id := str(n["id"])
	var hot := id == _hover or id == _sel_id()
	var gold := Color(1.0, 0.84, 0.5, a)
	var bone := Color(0.9, 0.84, 0.7, a)
	var r := 13.0
	if hot:
		draw_circle(p, r + 9.0, Color(1.0, 0.75, 0.35, 0.18))
		draw_arc(p, r + 6.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.55, 0.9), 1.5)
	match kind:
		"camp":
			draw_circle(p, r, Color(0.05, 0.04, 0.03, 0.92))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 6), p + Vector2(0, -10), p + Vector2(6, 6)]), Color(1.0, 0.6, 0.25, a))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 6), p + Vector2(0, -3), p + Vector2(3, 6)]), Color(1.0, 0.9, 0.6, a))
			draw_line(p + Vector2(-8, 8), p + Vector2(8, 5), Color(0.5, 0.35, 0.2, a), 2.0)
			draw_arc(p, r, 0.0, TAU, 24, gold, 1.5)
			_node_name(p, str(n["name"]), 16, gold, hot)
		"entrance":
			# 내려가는 계단: 어두운 마름모 + 층계 세 줄 + 아래 화살
			_diamond(p, r + 1.0, Color(0.04, 0.04, 0.05, 0.92))
			_diamond_line(p, r + 1.0, Color(0.78, 0.85, 1.0, a), 1.4)
			for k in 3:
				var y := -5.0 + k * 4.0
				var w := 7.0 - k * 2.0
				draw_line(p + Vector2(-w, y), p + Vector2(w, y), Color(0.85, 0.9, 1.0, a), 1.5)
			_node_name(p, "▼ " + str(n["name"]), 14, Color(0.82, 0.88, 1.0, a), hot)
		"landmark":
			# 첨탑: 가는 세모 + 십자
			draw_circle(p, r + 2.0, Color(0.04, 0.035, 0.03, 0.92))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 9), p + Vector2(0, -12), p + Vector2(5, 9)]), Color(0.75, 0.7, 0.62, a))
			draw_line(p + Vector2(-4, -6), p + Vector2(4, -6), bone, 1.5)
			draw_arc(p, r + 2.0, 0.0, TAU, 24, bone, 1.4)
			_node_name(p, str(n["name"]), 15, bone, hot)
		"dungeon":
			# 아치 문
			draw_circle(p, r + 1.0, Color(0.04, 0.04, 0.05, 0.92))
			var col := Color(0.8, 0.85, 0.95, a)
			draw_line(p + Vector2(-6, 8), p + Vector2(-6, -1), col, 2.0)
			draw_line(p + Vector2(6, 8), p + Vector2(6, -1), col, 2.0)
			draw_arc(p + Vector2(0, -1), 6.0, PI, TAU, 12, col, 2.0)
			draw_rect(Rect2(p + Vector2(-3.5, 0), Vector2(7, 8)), Color(0, 0, 0, 0.9))
			draw_arc(p, r + 1.0, 0.0, TAU, 24, Color(col, a * 0.8), 1.3)
			_node_name(p, str(n["name"]), 15, Color(0.9, 0.9, 0.95, a), hot, ("Lv " + str(n["lv"])) if n.has("lv") else "", Color(_lv_col(n), maxf(a, 0.6)))
			_node_lock(n, p)
		"rift":
			var pts := PackedVector2Array()
			for i in 10:
				var ang := float(i) / 10.0 * TAU + _t * 0.15
				pts.append(p + Vector2(cos(ang), sin(ang)) * ((r + 7.0) if i % 2 == 0 else (r - 3.0)))
			draw_colored_polygon(pts, Color(0.6, 0.36, 0.53, 0.9 * a))
			draw_circle(p, 5.0, Color(0.08, 0.04, 0.07, 1.0))
			_node_name(p, str(n["name"]), 17, Color(0.92, 0.8, 0.92, a), hot, ("Lv " + str(n["lv"])) if n.has("lv") else "", Color(_lv_col(n), maxf(a, 0.6)), 20.0)
			_node_lock(n, p)
		"seal":
			draw_arc(p, r + 6.0, 0.0, TAU, 36, Color(0.6, 0.45, 0.58, 0.6), 2.0)
			_center_text(p + Vector2(0, 5), "???", 15, Color(0.7, 0.6, 0.68, 0.8))
	_whit.append([p, r + 8.0, id, false])


## 마디 갈래: main 이야기로 지나는 길 · back 나중에 되돌아오는 곳 · deep 메인 이야기 뒤의 고레벨 땅(g1.3.240).
static func _band(n: Dictionary) -> String:
	return str(n.get("band", "main"))


static func _lv_lo(n: Dictionary) -> int:
	return str(n.get("lv", "")).split("~")[0].to_int()


## 레벨 글자 색 = 나와의 차이.
func _lv_col(n: Dictionary) -> Color:
	return TargetFrame.gap_color(_lv_lo(n) - world.player.level) if n.has("lv") else BONE


## 지금 내 레벨로 닫힌 곳이면 아이콘 오른쪽 위에 자물쇠, 되돌아오는 곳이면 굽은 화살.
func _node_lock(n: Dictionary, p: Vector2) -> void:
	if world.thr.state_of(_lv_lo(n)) == Threshold.CLOSED:
		var c := p + Vector2(13, -12)
		draw_circle(c, 8.0, Color(0.03, 0.025, 0.02, 0.95))
		draw_rect(Rect2(c + Vector2(-4, -1), Vector2(8, 6)), Color(1.0, 0.5, 0.4))
		draw_arc(c + Vector2(0, -1), 3.0, PI, TAU, 10, Color(1.0, 0.5, 0.4), 1.6)
	if _band(n) == "back":
		var b := p + Vector2(-14, -12)
		draw_circle(b, 8.0, Color(0.03, 0.025, 0.02, 0.95))
		draw_arc(b, 4.5, -PI * 0.9, PI * 0.5, 14, Color(0.65, 0.85, 0.75), 1.6)
		draw_colored_polygon(PackedVector2Array([b + Vector2(-4, 4.5), b + Vector2(1, 1.5), b + Vector2(1, 7.5)]), Color(0.65, 0.85, 0.75))


func _diamond_line(c: Vector2, r: float, col: Color, w: float) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), col, w, true)


## 지금 있는 곳: 실제 지도가 지역 안에 그려지면 그 안 내 자리, 아니면 그 마디 위에 룬 고리가 숨 쉰다.
func _draw_here(nodes: Array, by_id: Dictionary) -> void:
	if _layer_of(world.map) != layer:
		return
	var at := Vector2.INF
	for n: Dictionary in nodes:
		if not _has_map(n, world.map.id):
			continue
		if str(n.get("kind", "")) == "region":
			var xf := _region_xf(n)
			if not xf.is_empty():
				at = _rxf(xf, world.player.interp_pos(1.0))
		elif str(n.get("kind", "")) != "camp":
			at = _node_at(n, by_id)
	if at == Vector2.INF:
		return
	var p := _w2s(at)
	Minimap.draw_me(self, p, world.player.facing + (0.0 if world.map.kind == "field" else minimap.rot), 1.0, fmod(_t, 3.0))
	var tw := FONT_R.get_string_size("지금 여기", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(p + Vector2(-tw * 0.5 - 6, -50), Vector2(tw + 12, 20)), Color(0.05, 0.035, 0.02, 0.85))
	_center_text(p + Vector2(0, -35), "지금 여기", 14, Minimap.ME_CORE)


## 깊이 판(왼쪽): 네 장을 위에서 아래로. 장 이름·레벨·가 본 곳 수, 지금 장 표시, 누르면 바꿈.
func _draw_gauge() -> void:
	var layers: Array = _wdata.get("layers", [])
	var x := 22.0
	var w := 196.0
	var y0 := _box.position.y
	var h := (_box.size.y - 12.0 * float(layers.size() - 1)) / float(maxi(layers.size(), 1))
	h = minf(h, 150.0)
	var here := _layer_of(world.map)
	# 내려가는 줄(판 사이)
	var cx := x + 18.0
	draw_line(Vector2(cx, y0 + 20), Vector2(cx, y0 + (h + 12.0) * float(layers.size() - 1) + 20), Color(0.55, 0.45, 0.3, 0.7), 2.0)
	for i in layers.size():
		var ly: Dictionary = layers[i]
		var id := str(ly["id"])
		var r := Rect2(x, y0 + float(i) * (h + 12.0), w, h)
		var on := id == layer
		var locked := bool(ly.get("locked", false))
		draw_rect(r, Color(0.06, 0.05, 0.04, 0.94) if not on else Color(0.16, 0.12, 0.07, 0.96))
		draw_rect(r, Color(0.7, 0.55, 0.32) if on else Color(0.32, 0.27, 0.2), false, 1.5 if on else 1.0)
		if on:
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), GOLD)
		# 깊이 마디(마름모) — 지금 장이면 빛남
		var dc := Vector2(cx, r.position.y + 22)
		_diamond(dc, 8.0, Color(0.04, 0.03, 0.02))
		_diamond_line(dc, 8.0, GOLD if id == here else Color(0.6, 0.5, 0.36), 1.5)
		if id == here:
			_diamond(dc, 4.0, GOLD)
		var tx := x + 38.0
		var name_col := GOLD if on else (DIM if locked else BONE)
		UiProbe.ds(self, UiKit.serif(), Vector2(tx, r.position.y + 30), str(ly["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, name_col)
		var yy := r.position.y + 54
		# g1.3.240(성훈 님 12-22 「지상이나 지하에도 고랩존」): 층마다 레벨 하나가 아니라 갈래마다. 색 = 나와의 차이
		for bd: Array in [["main", "지나는 길"], ["back", "되돌아올 곳"], ["deep", "이야기 뒤"]]:
			var br := _band_range(id, str(bd[0]))
			if br.x > 0:
				UiProbe.ds(self, FONT_R, Vector2(tx, yy), str(bd[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.66, 0.58))
				UiProbe.ds(self, FONT_R, Vector2(tx + 76, yy), "Lv " + Terms.levels(br.x, br.y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TargetFrame.gap_color(br.x - world.player.level))
				yy += 18
		if not locked:
			var tot := 0
			var got := 0
			for n: Dictionary in _nodes_in(id):
				if str(n.get("kind", "")) in ["region", "hub", "dungeon", "rift"]:
					tot += 1
					if _visited(n):
						got += 1
			UiProbe.ds(self, FONT_R, Vector2(tx, yy), "가 본 곳 %d / %d" % [got, tot], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.66, 0.58))
			yy += 20
		if id == here:
			UiProbe.ds(self, FONT_R, Vector2(tx, yy), "◆ 지금 이 장", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
		if i < layers.size() - 1:
			_center_text(Vector2(cx, r.end.y + 10), "▼", 12, Color(0.6, 0.5, 0.36))
		_hit.append([r, "layer:" + id])


## 한 장에서 그 갈래 곳들의 가장 낮은~높은 레벨(없으면 0).
func _band_range(ly: String, band: String) -> Vector2i:
	var out := Vector2i.ZERO
	for n: Dictionary in _nodes_in(ly):
		if n.has("lv") and _band(n) == band and str(n.get("kind", "")) != "seal":
			var ps := str(n["lv"]).split("~")
			out.x = mini(out.x, ps[0].to_int()) if out.x > 0 else ps[0].to_int()
			out.y = maxi(out.y, ps[ps.size() - 1].to_int())
	return out


func _sel_id() -> String:
	if _sel != "":
		return _sel
	# 지금 있는 곳
	for n: Dictionary in _wdata.get("nodes", []):
		if _has_map(n, world.map.id) and str(n.get("kind", "")) != "camp":
			return str(n["id"])
	return ""


## 정보 패널(오른쪽): 고른 곳(없으면 지금 있는 곳).
func _draw_info(by_id: Dictionary) -> void:
	var r := Rect2(size.x - 362.0, _box.position.y, 340.0, _box.size.y)
	UiKit.draw_panel(self, r)
	_thumb_rect = Rect2()
	var n: Dictionary = by_id.get(_sel_id(), {})
	var x := r.position.x + 24.0
	var w := r.size.x - 48.0
	var y := r.position.y + 40.0
	if n.is_empty() or str(n.get("layer", "")) != layer:
		var ly: Dictionary = {}
		for l: Dictionary in _wdata.get("layers", []):
			if str(l["id"]) == layer:
				ly = l
		UiProbe.ds(self, UiKit.serif(), Vector2(x, y + 6), str(ly.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 28, GOLD)
		y += 34
		y = _para(x, y, w, str(ly.get("about", "아직 아무도 모른다.")), Color(0.78, 0.74, 0.66))
		y += 12
		return
	var kind := str(n.get("kind", ""))
	var ready := _is_ready(n)
	var here := _has_map(n, world.map.id) and kind != "camp"
	var seen := _visited(n)
	# 갈래·이름·레벨
	UiProbe.ds(self, FONT_R, Vector2(x, y - 12), str(KIND_NAME.get(kind, "")), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.62, 0.48))
	var nm := str(n["name"]) if kind != "seal" else "???"
	var lines := UiKit.wrap_words(nm, UiKit.serif(), 26, w)
	for ln: String in lines:
		UiProbe.ds(self, UiKit.serif(), Vector2(x, y + 16), ln, HORIZONTAL_ALIGNMENT_LEFT, w, 26, GOLD if here else Color(0.96, 0.88, 0.7))
		y += 32
	if n.has("lv"):
		UiProbe.ds(self, FONT_R, Vector2(x, y + 6), "적 레벨 %s   (나 %d)" % [str(n["lv"]), world.player.level], HORIZONTAL_ALIGNMENT_LEFT, w, 15, _lv_col(n))
		y += 24
	# 상태 칩
	var chip := "지금 여기" if here else ("가 본 곳" if seen else ("가 보지 않은 곳" if ready else ("이야기 뒤의 땅 · 추후" if _band(n) == "deep" else ("되돌아올 곳 · 추후" if _band(n) == "back" else "길 없음 · 공사 중"))))
	var cc := GOLD if here else (Color(0.85, 0.8, 0.65) if seen else (Color(0.7, 0.66, 0.58) if ready else Color(0.58, 0.54, 0.5)))
	var cw := FONT_R.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20.0
	draw_rect(Rect2(x, y, cw, 22), Color(cc, 0.12))
	draw_rect(Rect2(x, y, cw, 22), Color(cc, 0.7), false, 1.0)
	UiProbe.ds(self, FONT_R, Vector2(x + 10, y + 16), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cc)
	y += 38
	if n.has("about"):
		y = _para(x, y, w, str(n["about"]), Color(0.8, 0.76, 0.68))
		y += 8
	y = _draw_gate(n, x, y, w, here)
	# 이어진 곳
	var links := _links_of(n, by_id)
	if not links.is_empty():
		draw_line(Vector2(x, y), Vector2(x + w, y), Color(0.45, 0.38, 0.28, 0.8), 1.0)
		y += 22
		UiProbe.ds(self, FONT_R, Vector2(x, y), "이어진 곳", HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.62, 0.48))
		y += 20
		for t: String in links:
			if y > r.end.y - 30:
				break
			UiProbe.ds(self, FONT_R, Vector2(x + 4, y), t, HORIZONTAL_ALIGNMENT_LEFT, w - 4, 14, Color(0.86, 0.82, 0.74))
			y += 21
	# 가 본 지도: 탐험 비율·귀환 등불·작은 그림
	var sh := _sheets(n)
	if kind != "camp" and (sh.keys().any(func(s: String) -> bool: return _arts.has(s)) or (n.has("map") and sh.is_empty() and _arts.has(str(n["map"])))):
		y += 8
		draw_line(Vector2(x, y), Vector2(x + w, y), Color(0.45, 0.38, 0.28, 0.8), 1.0)
		y += 22
		var ex := 0.0
		var lit := 0
		var lamps := 0
		if sh.is_empty():
			ex = float(_arts[str(n["map"])]["explored"])
			for mk in world.data.map(str(n["map"])).markers_of("lamp"):
				lamps += 1
				lit += int(world.is_lamp_lit(str(mk["id"]), str(n["map"])))
		else:   # 여러 장: 넓이로 무게를 두어 합친다
			var area := 0.0
			for s: String in sh:
				var b: Array = sh[s]["bounds"]
				var ar := (float(b[2]) - float(b[0])) * (float(b[3]) - float(b[1]))
				area += ar
				ex += ar * (float(_arts[s]["explored"]) if _arts.has(s) else 0.0)
				lamps += int(sh[s]["lamps"])
				for key: String in world.lit_lamps:
					lit += int(key.begins_with(s + "/"))
			ex /= maxf(area, 1.0)
		UiProbe.ds(self, FONT_R, Vector2(x, y), "탐험 %d%%" % int(round(ex * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, w, 14, BONE)
		var bar := Rect2(x + 86, y - 10, w - 86, 8)
		draw_rect(bar, Color(0.1, 0.09, 0.08))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ex, bar.size.y)), Color(0.85, 0.66, 0.36))
		y += 22
		if lamps > 0:
			UiProbe.ds(self, FONT_R, Vector2(x, y), "귀환 등불 %d / %d" % [lit, lamps], HORIZONTAL_ALIGNMENT_LEFT, w, 14, BONE)
			y += 22
		var room := r.end.y - 20.0 - y
		if room > 80.0 and kind != "region":
			_thumb_rect = Rect2(x, y, w, minf(room, w * 0.8))
			draw_rect(_thumb_rect, Color(0.02, 0.02, 0.02, 0.85))
			draw_rect(_thumb_rect, Color(0.4, 0.34, 0.25), false, 1.0)
	_thumb_n = n


## 막힌 까닭과 여는 방법(g1.3.240). 지금 그냥 지나갈 수 있는 곳이면 까닭은 접고 한 줄만.
func _draw_gate(n: Dictionary, x: float, y: float, w: float, here: bool) -> float:
	if not n.has("lv") or here or str(n.get("kind", "")) in ["camp", "seal"]:
		return y
	var g: Dictionary = n.get("gate", {})
	var lo := _lv_lo(n)
	var st := world.thr.state_of(lo)
	draw_line(Vector2(x, y), Vector2(x + w, y), Color(0.45, 0.38, 0.28, 0.8), 1.0)
	y += 22
	var head: String = ["지금 들어갈 수 있다", "위험 · 경고를 본 뒤 들어갈 수 있다", "닫힘 · 레벨 %d부터 들어갈 수 있다" % world.thr.open_lv(lo)][st]
	if not _is_ready(n) and st != Threshold.CLOSED:
		head = "추후 열리는 곳"
	draw_string(FONT_R, Vector2(x, y), head, HORIZONTAL_ALIGNMENT_LEFT, w, 15, TargetFrame.gap_color(lo - world.player.level))
	y += 10
	if g.is_empty() or (st == Threshold.PASS and _is_ready(n)):
		return y + 12
	var kn: Dictionary = _wdata.get("gate_kinds", {})
	y += 14
	draw_string(FONT_R, Vector2(x, y), "막는 것 · " + str(kn.get(str(g["kind"]), "")), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.62, 0.48))
	y = _para(x, y + 4, w, str(g["why"]), Color(0.8, 0.76, 0.68)) + 18
	draw_string(FONT_R, Vector2(x, y), "여는 방법", HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.62, 0.48))
	return _para(x, y + 4, w, str(g["how"]), Color(0.72, 0.9, 0.8)) + 10


var _thumb_n: Dictionary = {}


## 정보 패널 작은 지도(가 본 곳). 지도 전체가 칸에 들어가게, 북이 위.
func _draw_thumb() -> void:
	_thumb.size = size
	if mode != Mode.FULL or tab != "world" or _thumb_rect.size.x < 10.0 or not _thumb_n.has("map"):
		return
	var a: Dictionary = _arts.get(str(_thumb_n["map"]), {})
	if a.is_empty():
		return
	_thumb_mat.set_shader_parameter(&"base_tex", a["base"])
	var sm: Vector2 = a["size_m"]
	var k := minf(_thumb_rect.size.x / sm.x, _thumb_rect.size.y / sm.y) * 0.94
	var sz := sm * k
	_thumb.draw_texture_rect(a["seen"], Rect2(_thumb_rect.get_center() - sz * 0.5, sz), false)


func _links_of(n: Dictionary, by_id: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var id := str(n["id"])
	for ln: Dictionary in _wdata.get("links", []):
		var other := ""
		if str(ln["a"]) == id:
			other = str(ln["b"])
		elif str(ln["b"]) == id:
			other = str(ln["a"])
		if other == "" or not by_id.has(other):
			continue
		var o: Dictionary = by_id[other]
		if bool(ln.get("hidden", false)) and not (_visited(n) and _visited(o)):
			out.append("? 숨은 길")
			continue
		var how := str({"gate": "지역 문", "stairs": "계단", "road": "길", "tunnel": "굴"}.get(str(ln.get("kind", "")), "길"))
		var lname := (" · " + str(ln["name"])) if ln.has("name") else ""
		out.append("⇄ %s%s → %s" % [how, lname, str(o["name"]) if str(o.get("kind", "")) != "seal" else "???"])
	# 아래 장으로(이 지역에 딸린 지하) · 위 장으로(이 던전이 딸린 지역)
	for o: Dictionary in by_id.values():
		if str(o.get("from", "")) == id:
			out.append("▼ 지하 · " + str(o["name"]))
		if str(o.get("parent", "")) == id and str(o.get("kind", "")) in ["camp", "entrance", "landmark", "dungeon"]:
			out.append(("● " if str(o["kind"]) == "camp" else "· ") + str(o["name"]))
	if n.has("from") and by_id.has(str(n["from"])):
		out.append("▲ 위 · " + str((by_id[str(n["from"])] as Dictionary)["name"]))
	if n.has("to") and by_id.has(str(n["to"])):
		out.append("▼ 아래 · " + str((by_id[str(n["to"])] as Dictionary)["name"]))
	if n.has("source"):
		out.append("▲ 갈라진 곳 · " + str(n["source"]))
	var up := _rift_from(n)
	if up != "" and str(n.get("kind", "")) == "rift":
		out.append("▲ 지금 입구 · " + up)
	return out


func _para(x: float, y: float, w: float, text: String, col: Color) -> float:
	for ln: String in UiKit.wrap_words(text, FONT_R, 14, w):
		UiProbe.ds(self, FONT_R, Vector2(x, y + 14), ln, HORIZONTAL_ALIGNMENT_LEFT, w, 14, col)
		y += 21
	return y


## 지도 칸 아래 범례.
func _draw_world_legend() -> void:
	var y := _box.end.y + 22.0
	var x := _box.position.x + 8.0
	var items := [["camp", "거점"], ["entrance", "지하 입구"], ["dungeon", "던전"], ["landmark", "랜드마크"], ["rift", "작은 심연"], ["gate", "지역 문"]]
	for it: Array in items:
		var p := Vector2(x + 8, y - 5)
		match str(it[0]):
			"camp":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 5), p + Vector2(0, -8), p + Vector2(5, 5)]), Color(1.0, 0.6, 0.25))
			"entrance":
				_diamond_line(p, 7.0, Color(0.78, 0.85, 1.0), 1.3)
			"dungeon":
				draw_arc(p + Vector2(0, 1), 5.0, PI, TAU, 10, Color(0.8, 0.85, 0.95), 1.6)
				draw_line(p + Vector2(-5, 1), p + Vector2(-5, 6), Color(0.8, 0.85, 0.95), 1.6)
				draw_line(p + Vector2(5, 1), p + Vector2(5, 6), Color(0.8, 0.85, 0.95), 1.6)
			"landmark":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 6), p + Vector2(0, -9), p + Vector2(4, 6)]), Color(0.75, 0.7, 0.62))
			"rift":
				draw_circle(p, 5.0, Color(0.6, 0.36, 0.53))
			"gate":
				draw_arc(p, 5.0, PI, TAU, 10, GOLD, 1.6)
		x = _legend(x + 20, y, str(it[1]))
	x = _legend(x + 6, y, "─ 가 본 길", Color(0.95, 0.8, 0.5))
	x = _legend(x, y, "┄ 아직 안 간 길", Color(0.75, 0.68, 0.55))
	_legend(x, y, "안개 = 가 보지 않은 곳", DIM)


## 세계 지도 입력: 휠 확대, 끌기, 누르기 = 고르기.
func _world_pick(at: Vector2) -> void:
	var best := ""
	var best_d := INF
	for h: Array in _whit:
		var c: Vector2 = h[0]
		var rr: float = h[1]
		var d := at.distance_to(c)
		if bool(h[3]):
			# 지역 모양: 타원 안이면 고름(아이콘이 우선)
			var q := (at - c) / Vector2(rr * 1.45, rr)
			if q.length() <= 1.0 and best == "":
				best = str(h[2])
				best_d = 1e6
			continue
		if d <= rr and d < best_d:
			best = str(h[2])
			best_d = d
	_sel = best
	# 지역·대공동을 누르면 그 지역이 지도 칸을 채우게 부드럽게 다가감(다시 누르거나 두 번 누르면 처음 크기)
	var n: Dictionary = _by_id.get(best, {})
	if not n.is_empty() and str(n.get("kind", "")) in ["region", "hub"]:
		var base := minf(_box.size.x / 1000.0, _box.size.y / 600.0)
		var r := float(n.get("r", 80))
		var want := clampf(minf(_box.size.x / (r * 1.45 * 2.0 * 1.3), _box.size.y / (r * 2.0 * 1.5)) / base, 1.0, W_ZOOM_MAX)
		if absf(_wzoom - want) < 0.05:
			want = 1.0
		_wz_to = want
		_wp_to = Vector2(n["at"][0], n["at"][1]) if want > 1.0 else Vector2(500, 300)
	_redraw()


## 마우스를 올린 곳 이름 풍선: 이름 · 갈래 · 상태(누르면 자세히).
func _draw_tip(by_id: Dictionary) -> void:
	if _hover == "" or _drag:
		return
	var n: Dictionary = by_id.get(_hover, {})
	if n.is_empty():
		return
	var mp := get_local_mouse_position()
	var name := str(n["name"]) if str(n.get("kind", "")) != "seal" else "???"
	var ready := _is_ready(n)
	var st := "지금 여기" if _has_map(n, world.map.id) and str(n.get("kind", "")) != "camp" \
		else ("가 본 곳" if _visited(n) else ("가 보지 않은 곳" if ready else "길 없음"))
	var sub := str(KIND_NAME.get(str(n.get("kind", "")), "")) + ("  ·  Lv " + str(n["lv"]) if n.has("lv") else "") + "  ·  " + st
	var f := UiKit.serif()
	var w := maxf(f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, FONT_R.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 24.0
	var r := Rect2(mp + Vector2(18, 14), Vector2(w, 52))
	if r.end.x > _box.end.x:
		r.position.x = mp.x - 18 - w
	if r.end.y > _box.end.y:
		r.position.y = mp.y - 14 - r.size.y
	draw_rect(r, Color(0.03, 0.025, 0.02, 0.94))
	draw_rect(r, Color(0.62, 0.48, 0.28), false, 1.2)
	UiProbe.ds(self, f, r.position + Vector2(12, 23), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	UiProbe.ds(self, FONT_R, r.position + Vector2(12, 42), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.78, 0.72, 0.62))


func _world_hover(at: Vector2) -> void:
	var prev := _hover
	_hover = ""
	if not _box.has_point(at):
		if prev != "":
			_redraw()
		return
	for h: Array in _whit:
		if not bool(h[3]) and at.distance_to(h[0]) <= float(h[1]):
			_hover = str(h[2])
			break
	if _hover == "":
		for h: Array in _whit:
			if bool(h[3]):
				var q := (at - (h[0] as Vector2)) / Vector2(float(h[1]) * 1.45, float(h[1]))
				if q.length() <= 1.0:
					_hover = str(h[2])
					break
	if prev != _hover:
		_redraw()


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
	if (n.get("sheets", []) as Array).any(func(s: String) -> bool: return world.visited.has(s)):
		return true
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
	if m != null and m.theme == "tower":
		return -1   # 등탑 위(g1.3.178)는 땅보다 높다
	if m == null:
		return 0
	var fl := 1 if World.base_map_id(m.id) != m.id else 0   # 던전 아래층(g1.3.181)은 같은 깊이에서 한 단 더 아래
	match m.depth:
		"지하":
			return 10 + fl
		"작은 심연":
			return 20 + fl
		"대심연":
			return 30 + fl
	return 0 if m.kind == "field" else 10 + fl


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
## 이름은 제자리에 둔 채 내 표시가 그 위에 오면 흐려진다(12-23 「잿불 야영지」가 내 표시와 겹침 · 12-21 이름이 나를 따라 움직이면 안 됨).
var _me_sp := Vector2.INF


func _label(at: Vector2, text: String, px: int, col: Color, placed: Array[Rect2], must: bool) -> void:
	var f := UiKit.serif() if px >= 16 else FONT_R
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var r := Rect2(at.x - tw * 0.5 - 4, at.y - px, tw + 8, px + 6)
	for o in placed:
		if o.intersects(r):
			if not must:
				return
			r.position.y = o.end.y + 2
	var scr := Rect2(Vector2.ZERO, size).grow(-10)
	if not scr.has_point(at):
		return   # 가리키는 자리가 화면 밖이면 이름도 없음
	# g1.3.241: 자리는 화면 안인데 글자만 넘치면 안쪽으로 민다(예전에는 왼쪽에서 이름이 잘렸다)
	r.position = r.position.clamp(scr.position, scr.end - r.size)
	placed.append(r)
	var base := Vector2(r.position.x + 4, r.end.y - 6)
	if _me_sp != Vector2.INF and r.grow(28).has_point(_me_sp):
		col.a *= lerpf(0.22, 1.0, clampf((r.get_center().distance_to(_me_sp) - 10.0) / 50.0, 0.0, 1.0))
	if must:   # 이름 밑 잿불 줄(가 잿불 길)
		draw_line(Vector2(r.position.x + 2, r.end.y + 1), Vector2(r.end.x - 2, r.end.y + 1), Color(1.0, 0.7, 0.35, 0.75 * col.a), 1.5)
		draw_line(Vector2(r.position.x + 10, r.end.y + 3), Vector2(r.end.x - 10, r.end.y + 3), Color(1.0, 0.6, 0.25, 0.3 * col.a), 3.0)
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.9 * col.a))
	UiProbe.ds(self, f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _center_text(at: Vector2, text: String, px: int, col: Color) -> void:
	var f := UiKit.serif() if px >= 16 else FONT_R
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(f, at + Vector2(-tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.85 * col.a))
	UiProbe.ds(self, f, at + Vector2(-tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _button(r: Rect2, text: String, on: bool, what: String, px: int) -> void:
	draw_rect(r, Color(0.07, 0.06, 0.05, 0.95) if not on else Color(0.2, 0.15, 0.08, 0.95))
	draw_rect(r, Color(0.62, 0.48, 0.28) if on else Color(0.38, 0.31, 0.22), false, 1.5)
	if on:
		draw_line(Vector2(r.position.x + 8, r.end.y - 3), Vector2(r.end.x - 8, r.end.y - 3), GOLD, 2.0)
	_center_text(Vector2(r.get_center().x, r.get_center().y + px * 0.36), text, px, GOLD if on else BONE)
	_hit.append([r, what])


func _legend(x: float, y: float, text: String, col := BONE) -> float:
	draw_string_outline(FONT_R, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
	UiProbe.ds(self, FONT_R, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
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
