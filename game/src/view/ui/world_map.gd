class_name WorldMap
extends Control
## 큰 지도(Tab·M·미니맵 누르기, 디아블로4·POE의 전체 지도): 화면 가운데에 지금 지도 전체를 크게 그린다.
## 가 본 곳만 보인다(미니맵과 같은 안개 그림을 같이 씀). 화면과 같은 방향으로 돌려 그린다(위 = 화면 위).
## 표시: 나(화살표)·귀환 등불(밝힘 금빛 / 꺼짐 잿빛 고리)·출구·볼거리·구역 이름. 아래 줄에 범례(개조식).
## 열려 있는 동안 화면 클릭을 먹는다(지도 보다가 엉뚱한 곳으로 걸어가지 않게). 닫기: 같은 키·Esc·아무 곳 누르기.

const FONT: Font = preload("res://assets/fonts/NotoSansKR-Bold.ttf")
const FONT_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const GOLD := Color(1.0, 0.84, 0.5)

var world: World
var minimap: Minimap
var _t := 0.0
var _zoom := 1.0          ## 1 = 가 본 곳에 맞춤. 휠로 0.5~3배
var _focus := Rect2()     ## 열 때 잡은 가 본 곳 상자(지도 좌표)


func setup(w: World, mm: Minimap) -> void:
	world = w
	minimap = mm
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false


func toggle() -> void:
	visible = not visible
	_fit_screen()
	_t = 0.0
	_zoom = 1.0
	if visible:
		# 가 본 곳 + 내 자리를 감싸는 상자를 화면에 꽉 차게(디아블로4 지도처럼 처음엔 다녀온 곳 위주)
		var r := minimap.seen_rect()
		if r.size == Vector2.ZERO:
			r = Rect2(world.player.pos, Vector2.ZERO)
		r = r.expand(world.player.pos).grow(14.0)
		_focus = r
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = minf(_zoom * 1.2, 3.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = maxf(_zoom / 1.2, 0.35)
		else:
			visible = false
		accept_event()
		queue_redraw()


func tick(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	_fit_screen()
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.011, 0.012, 0.93))
	var tex := minimap.seen_texture()
	if tex == null:
		return
	var m := world.map
	var origin := minimap.map_origin()
	var box := _focus if _focus.size != Vector2.ZERO else m.bounds.grow(4.0)
	# 돌린 뒤의 상자 크기에 맞춰 화면 86%×70%에 넣는다(너무 크게 키우지는 않음: 1m = 최대 9화소)
	var rot := minimap.rot
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	var mid := box.get_center()
	for c0 in corners:
		var c := (c0 - mid).rotated(rot)
		mn = mn.min(c)
		mx = mx.max(c)
	var area := vs * Vector2(0.86, 0.70)
	var k := minf(area.x / maxf(mx.x - mn.x, 1.0), area.y / maxf(mx.y - mn.y, 1.0))
	k = minf(k, 6.5) * _zoom
	var center := vs * Vector2(0.5, 0.5) + Vector2(0, -20)
	var to_screen := func(p: Vector2) -> Vector2:
		return (p - mid).rotated(rot) * k + center
	# 지도 그림(가 본 곳) — 지도 좌표 1화소 = 1m, 그림 왼쪽 위 = origin
	draw_set_transform(center, rot, Vector2(k, k))
	draw_texture_rect(tex, Rect2(origin - mid, Vector2(tex.get_width(), tex.get_height())), false, Color(1, 1, 1, 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
		var tw := FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string_outline(FONT, sp + Vector2(-tw * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.9))
		draw_string(FONT, sp + Vector2(-tw * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.78, 0.72, 0.6))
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
			"reward":
				draw_rect(Rect2(sp2 - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.78, 0.43))
			_:
				pass
	for lm in m.landmarks:
		var at2 := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		if minimap.is_seen(at2):
			var sp3: Vector2 = to_screen.call(at2)
			draw_rect(Rect2(sp3 - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.75, 0.35), false, 1.5)
	# 나(바라보는 쪽 화살표)
	var pp: Vector2 = to_screen.call(world.player.pos)
	var f := world.player.facing + rot
	var tip := pp + Vector2(cos(f), sin(f)) * 12.0
	var l := pp + Vector2(cos(f + 2.5), sin(f + 2.5)) * 8.0
	var r := pp + Vector2(cos(f - 2.5), sin(f - 2.5)) * 8.0
	draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(1, 1, 1))
	draw_arc(pp, 15.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35 + 0.25 * sin(_t * 4.0)), 1.5)
	# 제목·범례
	var title := m.name
	var tw2 := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string_outline(FONT, Vector2(vs.x * 0.5 - tw2 * 0.5, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0, 0, 0))
	draw_string(FONT, Vector2(vs.x * 0.5 - tw2 * 0.5, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, BONE)
	var y := 92.0
	var x := vs.x * 0.5 - 360.0
	draw_colored_polygon(PackedVector2Array([Vector2(x + 10, y - 12), Vector2(x + 4, y + 2), Vector2(x + 16, y + 2)]), Color.WHITE)
	x = _legend(x + 24, y, "나")
	draw_circle(Vector2(x + 8, y - 5), 5.0, GOLD)
	x = _legend(x + 20, y, "귀환 등불")
	draw_arc(Vector2(x + 8, y - 5), 6.0, 0.0, TAU, 16, Color(0.55, 0.53, 0.5), 2.0)
	x = _legend(x + 20, y, "꺼진 등불")
	_diamond(Vector2(x + 8, y - 5), 7.0, Color(0.8, 0.85, 0.95))
	x = _legend(x + 20, y, "출구")
	draw_rect(Rect2(Vector2(x + 4, y - 9), Vector2(8, 8)), Color(0.95, 0.75, 0.35), false, 1.5)
	x = _legend(x + 20, y, "볼거리")
	_legend(x + 30, y, "휠 확대 · Tab · M · Esc 닫기", Color(0.55, 0.52, 0.48))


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
