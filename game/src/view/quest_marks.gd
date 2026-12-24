class_name QuestMarks
extends Node3D
## 할 말이 있는 사람 머리 위 표시(g1.3.275, 성훈 님 12-22 15:57 「퀘스트가 있거나 그러면 느낌표나 뭔 표시를 두는 게 맞지 않아?」).
## 누구나 아는 모양 그대로: 새 이야기 = 밝은 느낌표 · 마칠 수 있음 = 밝은 물음표 · 하는 중 = 흐린 물음표. 이야기만 하는 사람은 없음.
## 획은 돌에 정으로 판 우리 룬 새김, 켜진 것은 홈에 등불 빛이 고인다(tools/ui/build_quest_marks.py).
## 메인 = 크고 잿불 빛, 부탁 = 작고 달빛 흰빛. 천천히 숨 쉬듯 밝아졌다 가라앉는다. 작은 지도·큰 지도도 같은 그림을 쓴다.

const TEX: Texture2D = preload("res://assets/ui/quest_marks.png")
const CELL := 256.0
const COL := {"new": 0, "ready": 1, "doing": 2}
const GLYPH_BOTTOM := 100.0     ## 칸 가운데에서 획 맨 아래까지(화소) — 이름표 위에 앉히는 기준
const SIZE_MAIN := 0.0052       ## 화소당 m(획 높이 약 1.0m)
const SIZE_FAVOR := 0.0040
const SHOW_R := 40.0
const FLAME := Color(1.0, 0.72, 0.34)

var _t := 0.0
var _check := 0.0
var _marks: Array[Dictionary] = []
var bright: Dictionary = {}     ## 밝은 표시(느낌표·밝은 물음표)가 뜬 사람
var _pool: Dictionary = {}      ## 사람 → Sprite3D


func tick(w: World, focus: Vector3, speaking: String, dt: float) -> void:
	_t += dt
	_check -= dt
	if _check <= 0.0:
		_check = 0.2
		_marks = w.quests.marks()
		bright.clear()
		for m in _marks:
			if str(m["kind"]) != "doing":
				bright[str(m["who"])] = true
	var want := {}
	for m in _marks:
		want[str(m["who"])] = m
	for who: String in want:
		if not _pool.has(who):
			_pool[who] = _sprite()
	for who: String in _pool.keys():
		var s: Sprite3D = _pool[who]
		var show := 0.0
		if want.has(who):
			var m: Dictionary = want[who]
			var i := w.inter.index_of("npc:" + who)
			var it: Dictionary = w.inter.items[i] if i >= 0 else {}
			var main := bool(m["main"])
			var px := SIZE_MAIN if main else SIZE_FAVOR
			var at: Vector2 = m["pos"]
			var d := Vector2(focus.x, focus.z).distance_to(at)
			var breath := 0.5 + 0.5 * sin(_t * TAU / 3.4 + float(who.hash() % 7))
			var on := str(m["kind"]) != "doing"
			s.frame = int(COL[str(m["kind"])]) + (0 if main else 3)
			s.pixel_size = px * (1.0 + (0.035 * breath if on else 0.0))
			# 이름표(머리 + 0.35m, 6m 안에서만 뜸) 위에 앉는다
			var lift := 0.62 if d < 7.0 else 0.3
			var h := InteractView.person_height(it) if not it.is_empty() else 1.8
			var y := h + lift + GLYPH_BOTTOM * px
			s.position = Vector3(at.x, move_toward(s.position.y, y, dt * 1.6) if s.visible else y, at.y)
			var lum := 0.92 + 0.42 * breath if on else 0.95
			s.modulate = Color(lum, lum, lum, s.modulate.a)
			show = 0.0 if who == speaking else clampf((SHOW_R - d) / 5.0, 0.0, 1.0)   # 말풍선이 뜬 동안은 비켜 준다
		s.modulate.a = move_toward(s.modulate.a, show, dt * 5.0)
		s.visible = s.modulate.a > 0.01


## 지금 화면에 보이는 표시들의 네모(밑에 뜨는 이름표 자리까지) — 알림 띠가 비켜 갈 자리.
func screen_rects(cam: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s: Sprite3D in _pool.values():
		if not s.visible or cam.is_position_behind(s.position):
			continue
		var c := cam.unproject_position(s.position)
		var r := c.distance_to(cam.unproject_position(s.position + cam.global_basis.y * GLYPH_BOTTOM * s.pixel_size))
		out.append(Rect2(c.x - maxf(r * 0.5, 44.0), c.y - r, maxf(r, 88.0), r * 2.0 + 26.0))
	return out


func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = TEX
	s.hframes = 3
	s.vframes = 2
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.no_depth_test = true
	s.render_priority = 7
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.modulate.a = 0.0
	s.visible = false
	add_child(s)
	return s


# ------------------------------------------------------------------ 지도 위 표시(작은 지도·큰 지도가 같이 씀)

## lim > 0 = 둥근 작은 지도: 원 밖에 있는 메인 표시와 마칠 수 있는 부탁은 가장자리에 붙어 방향을 가리킨다.
static func draw_on(ci: CanvasItem, w: World, to_screen: Callable, seen: Callable, c: Vector2, lim: float, k: float) -> void:
	var now := w.quests.shown()
	var goal: Vector2 = now["goal"]
	for m: Dictionary in now["marks"]:
		var kind := str(m["kind"])
		var main := bool(m["main"])
		var at: Vector2 = m["pos"]
		if main and kind != "doing" and at.distance_to(goal) < 1.0:
			goal = Vector2.INF   # 할 일 자리가 바로 이 사람 — 표시 하나면 된다
		if not main and not bool(seen.call(at)):
			continue             # 아직 안 가 본 곳의 부탁은 미리 알려 주지 않는다
		var sp: Vector2 = to_screen.call(at)
		var size := (25.0 if main else 19.0) * k
		if lim > 0.0 and sp.distance_to(c) > lim - size * 0.4:
			if kind == "doing" or (not main and kind != "ready"):
				continue
			sp = _rim(ci, sp, c, lim, size, FLAME if main else Color(0.8, 0.88, 1.0))
		draw_glyph(ci, sp, size, int(COL[kind]) + (0 if main else 3))
	for at: Vector2 in now["favors"]:   # 맡은 부탁의 할 일 자리: 작은 흰빛 점(메인의 잿불보다 약하게)
		var fp: Vector2 = to_screen.call(at)
		if lim > 0.0 and fp.distance_to(c) > lim - 7.0:
			continue
		ci.draw_circle(fp, 4.6 * k, Color(0, 0, 0, 0.75))
		ci.draw_circle(fp, 3.2 * k, Color(0.8, 0.88, 1.0))
	if goal == Vector2.INF:
		return
	# 사람이 아닌 할 일 자리(등불·쓰러진 전령): 잿불 하나
	var gp: Vector2 = to_screen.call(goal)
	if lim > 0.0 and gp.distance_to(c) > lim - 7.0:
		gp = _rim(ci, gp, c, lim, 14.0, FLAME)
	var b := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU / 2.2)
	ci.draw_circle(gp, (9.0 + 3.0 * b) * k, Color(FLAME, 0.16 + 0.1 * b))
	ci.draw_circle(gp, 5.6 * k, Color(0, 0, 0, 0.75))
	ci.draw_circle(gp, 4.2 * k, FLAME)
	ci.draw_circle(gp, 2.2 * k, Color(1.0, 0.96, 0.84))


## 지도 위 퀘스트 표시가 차지하는 자리(이름이 그 위에 겹치지 않게 먼저 잡는다, 12-23). draw_on과 같은 거르기.
static func map_rects(w: World, to_screen: Callable, seen: Callable, k: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for m in w.quests.marks():
		var at: Vector2 = m["pos"]
		if not bool(m["main"]) and not bool(seen.call(at)):
			continue
		var size := (25.0 if bool(m["main"]) else 19.0) * k
		var sp: Vector2 = to_screen.call(at)
		out.append(Rect2(sp - Vector2(size, size) * 0.5, Vector2(size, size)))
	return out


static func draw_glyph(ci: CanvasItem, at: Vector2, size: float, frame: int) -> void:
	var src := Rect2(float(frame % 3) * CELL, floorf(float(frame) / 3.0) * CELL, CELL, CELL)
	ci.draw_texture_rect_region(TEX, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), src)


## 원 밖의 자리 → 가장자리 안쪽 점. 바깥쪽을 보는 쐐기 하나를 그려 방향을 알린다.
static func _rim(ci: CanvasItem, sp: Vector2, c: Vector2, lim: float, size: float, col: Color) -> Vector2:
	var d := (sp - c).normalized()
	var n := d.orthogonal()
	var tip := c + d * (lim + 1.0)
	var base := c + d * (lim - 8.0)
	ci.draw_colored_polygon(PackedVector2Array([tip + d * 2.0, base + n * 8.0, base - n * 8.0]), Color(0, 0, 0, 0.75))
	ci.draw_colored_polygon(PackedVector2Array([tip, base + n * 5.5 + d, base - n * 5.5 + d]), col)
	return c + d * (lim - 10.0 - size * 0.42)
