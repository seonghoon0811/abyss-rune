class_name WorldMap
extends Control
## 큰 지도(Tab·M·미니맵 누르기): 가 본 곳의 가장자리 선을 내 캐릭터 둘레에 겹쳐 그린다(디아블로4·POE 겹친 지도).
## g1.3.46: 화면을 까맣게 덮지 않는다 — 뒤 게임이 비치고, 펴 둔 채로 걷고 싸울 수 있다(누르기·휠은 게임으로 지나감).
## 지도 위 내 자리 = 화면 가운데(카메라가 캐릭터를 가운데 둔다) → 선 지도가 실제 캐릭터를 따라 움직인다.
## 가 본 곳만 보인다(미니맵과 같은 안개 그림을 같이 씀). 화면과 같은 방향으로 돌려 그린다(위 = 화면 위).
## 표시: 나(화살표)·귀환 등불(밝힘 금빛 / 꺼짐 잿빛 고리)·출구·구역 이름. 위 줄에 범례(개조식). 닫기: 같은 키·Esc.
## '볼거리'(지도 랜드마크)와 보상 자리 표시는 뺐다(성훈 님 12-16: 왜 있는지 모르겠음 — 갈 곳을 미리 알려 줘 샛길 찾는 맛을 깎음).

const FONT_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const GOLD := Color(1.0, 0.84, 0.5)

var world: World
var minimap: Minimap
const SCALE := 3.2        ## 지도 1m = 화면 3.2px(들판 한 장이 화면에 거의 다 들어온다)

var _t := 0.0
var _dim: Control          ## 아주 옅은 어둠(선 지도 밑)
var _lines: Control        ## 선 지도(작은 지도와 같은 map_lines 셰이더) — 표식·글자 밑
var _mat: ShaderMaterial


func setup(w: World, mm: Minimap) -> void:
	world = w
	minimap = mm
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # 겹쳐 보기: 누르기·휠은 뒤 게임이 받는다
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false
	# g1.3.53: 선은 작은 지도와 같은 셰이더로(두 지도가 같은 모양). 뒤 게임 위에 겹치므로 바닥은 아주 옅게.
	_mat = ShaderMaterial.new()
	_mat.shader = Minimap.LINES
	_mat.set_shader_parameter(&"line_w", 1.7)
	_mat.set_shader_parameter(&"line_a", 0.88)
	_mat.set_shader_parameter(&"fill_a", 0.11)
	_mat.set_shader_parameter(&"road_a", 0.4)
	_mat.set_shader_parameter(&"glow_a", 0.26)
	_mat.set_shader_parameter(&"shade_a", 0.55)
	_mat.set_shader_parameter(&"block_a", 0.45)
	_dim = Control.new()
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.show_behind_parent = true
	_dim.draw.connect(func() -> void: _dim.draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.011, 0.014, 0.14)))
	add_child(_dim)
	_lines = Control.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.show_behind_parent = true
	_lines.material = _mat
	_lines.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lines.draw.connect(_draw_lines)
	add_child(_lines)


func toggle() -> void:
	visible = not visible
	_fit_screen()
	_t = 0.0
	queue_redraw()
	_dim.queue_redraw()
	_lines.queue_redraw()


func tick(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()
		_dim.queue_redraw()
		_lines.queue_redraw()


## 선 지도: 가 본 곳 그림(알파 = 본 곳)을 내 자리 가운데·화면 방향으로 돌려 깐다. 선·바닥은 셰이더가 base_tex에서 뽑는다.
func _draw_lines() -> void:
	var tex := minimap.seen_texture()
	if tex == null:
		return
	_lines.size = size
	_mat.set_shader_parameter(&"base_tex", minimap.base_texture())
	var mid := world.player.interp_pos(1.0)
	var trect := Rect2(minimap.map_origin() - mid, Vector2(tex.get_width(), tex.get_height()) / Minimap.RES)
	_lines.draw_set_transform(size * 0.5, minimap.rot, Vector2(SCALE, SCALE))
	_lines.draw_texture_rect(tex, trect, false)
	_lines.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	_fit_screen()
	var vs := size
	# 화면 전체를 덮지 않고 아주 살짝만 어둡게(_dim) + 선 지도(_lines) — 둘 다 이 그림 밑에 깔린다. 뒤 게임이 그대로 비친다
	_dim.size = vs
	if minimap.seen_texture() == null:
		return
	var m := world.map
	# 내 자리 = 화면 가운데(카메라가 캐릭터를 가운데 둔다) → 지도 위 화살표가 실제 캐릭터와 겹친다(디아블로4·POE 겹친 지도)
	var rot := minimap.rot
	var mid := world.player.interp_pos(1.0)
	var k := SCALE
	var center := vs * 0.5
	var to_screen := func(p: Vector2) -> Vector2:
		return (p - mid).rotated(rot) * k + center
	# 구역 이름(가 본 구역만)
	for z in m.zones:
		var sum := Vector2.ZERO
		var n := 0
		for aid: String in z.get("areas", []):
			for s in m.areas:
				if s.id == aid:
					sum += s.bbox.get_center()
					n += 1
		if n == 0:
			continue
		var zc := sum / n
		if not minimap.is_seen(zc):
			continue
		var name := str(z.get("name", ""))
		var sp: Vector2 = to_screen.call(zc)
		if sp.distance_to(center) < 120.0:
			continue   # 내 캐릭터 위에 글자를 얹지 않는다(지금 있는 구역 이름은 미니맵 아래·띠로 이미 나온다)
		var zf := UiKit.serif()
		var tw := zf.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string_outline(zf, sp + Vector2(-tw * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.9))
		draw_string(zf, sp + Vector2(-tw * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.82, 0.75, 0.6))
	# 표식
	for mk in m.markers:
		var at := MapDef.marker_pos(mk)
		if not minimap.is_seen(at):
			continue
		var sp2: Vector2 = to_screen.call(at)
		match str(mk["type"]):
			"lamp":
				if world.is_lamp_lit(str(mk["id"])):
					var pulse := 0.5 + 0.5 * sin(_t * 3.0)
					draw_arc(sp2, 10.0 + pulse * 2.0, 0.0, TAU, 24, Color(GOLD, 0.5), 2.0)
					draw_circle(sp2, 5.0, GOLD)
				else:
					draw_arc(sp2, 6.0, 0.0, TAU, 18, Color(0.55, 0.53, 0.5), 2.0)
			"exit":
				_diamond(sp2, 8.0, Color(0.8, 0.85, 0.95))
			_:
				pass
	# 나(바라보는 쪽 화살표) — 캐릭터 발밑과 겹치므로 작게, 캐릭터 앞쪽으로 조금 내밀어 그린다
	var pp: Vector2 = center
	var f := world.player.facing + rot
	var fd := Vector2(cos(f), sin(f))
	var base_pt := pp + fd * 16.0
	var tip := base_pt + fd * 11.0
	var l := base_pt + Vector2(cos(f + 2.4), sin(f + 2.4)) * 7.0
	var r := base_pt + Vector2(cos(f - 2.4), sin(f - 2.4)) * 7.0
	draw_colored_polygon(PackedVector2Array([tip + fd, l + (l - base_pt).normalized(), r + (r - base_pt).normalized()]), Color(0, 0, 0, 0.6))
	draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(1, 0.96, 0.88, 0.95))
	# 제목·범례
	UiKit.draw_title(self, vs.x * 0.5, 54, m.name, 32)
	var y := 100.0
	var x := vs.x * 0.5 - 250.0
	draw_colored_polygon(PackedVector2Array([Vector2(x + 10, y - 12), Vector2(x + 4, y + 2), Vector2(x + 16, y + 2)]), Color.WHITE)
	x = _legend(x + 24, y, "나")
	draw_circle(Vector2(x + 8, y - 5), 5.0, GOLD)
	x = _legend(x + 20, y, "귀환 등불")
	draw_arc(Vector2(x + 8, y - 5), 6.0, 0.0, TAU, 16, Color(0.55, 0.53, 0.5), 2.0)
	x = _legend(x + 20, y, "꺼진 등불")
	_diamond(Vector2(x + 8, y - 5), 7.0, Color(0.8, 0.85, 0.95))
	x = _legend(x + 20, y, "출구")
	_legend(x + 30, y, "Tab · M · Esc 닫기", Color(0.62, 0.58, 0.52))


func _legend(x: float, y: float, text: String, col := BONE) -> float:
	draw_string(FONT_R, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	return x + FONT_R.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 10.0


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


## 화면 전체를 덮는다(부모가 CanvasLayer라 앵커만으로는 크기가 늦게 맞는 경우가 있어 직접 맞춘다).
func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
