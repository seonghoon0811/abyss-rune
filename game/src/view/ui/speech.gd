class_name Speech
extends Control
## 말풍선(g1.3.275): 사람이 하는 말은 모두 말하는 사람 머리 위에 붙는다(코디 12-22 「대사 글자가 어느 사람의 말인지 알아보기 어렵다」).
##  - 이야기 장면의 말(소식 quest_line)과 야영지 사람 혼잣말(MapView.saying)이 같은 모양. 이야기 쪽이 글자가 조금 크다.
##  - 그을린 종이 같은 어두운 바탕 + 말하는 사람을 가리키는 꼬리 + 첫 줄에 이름. 테두리 선은 긋지 않는다.
##  - 말하는 사람이 화면 밖이면 풍선은 화면 안에 남고 꼬리가 그쪽을 가리킨다. 게임은 멈추지 않고 클릭도 막지 않는다.
##  - 사람 '-'(본 것)는 꼬리·이름 없이 주인공 위에 옅게.

const W_STORY := 330.0
const W_BARK := 250.0
const SIZE_STORY := 20
const SIZE_BARK := 16
const PAD := Vector2(16, 11)
const TAIL := 13.0
const EDGE := 18.0
const BOTTOM := 190.0    ## 행동 막대 자리
const INK := Color(0.045, 0.04, 0.036)

var view: WorldView
var world: World
var target: TargetFrame   ## 화면 위 적 이름과 체력 띠: 풍선이 가리지 않게 그 아래로 비켜선다
var _line: Dictionary = {}
var _a := 0.0
var _out := false
var shown := Rect2()   ## 지금 그린 풍선 자리(없으면 크기 0) — 지역 이름 띠가 비켜 간다


func setup(w: World) -> void:
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # 크기까지 화면에 맞춘다(preset만 쓰면 크기 0으로 남는다)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(e: Dictionary) -> void:
	_line = e
	_a = 0.0
	_out = false


func hush() -> void:
	_out = true


func tick(dt: float) -> void:
	_a = move_toward(_a, 0.0 if _out else 1.0, dt * 5.0)
	if _out and _a <= 0.0:
		_line = {}
	if view == null or view.map_view == null:
		return
	view.map_view.hush = world.quests.scene != "" or world.tale.running()
	if view.map_view.inter_view != null:
		var who := str(_line.get("who", ""))
		view.map_view.inter_view.speaking = who if who != "" else str(view.map_view.saying().get("talk", ""))
	_clear_view()
	queue_redraw()


## 이야기를 하는 사람이 벽이나 지붕 뒤에 있으면 그 둘레를 뚫어 보인다(말풍선 꼬리가 벽만 가리키던 것).
func _clear_view() -> void:
	var who := str(_line.get("who", ""))
	var head := view.speaker_head(who) if not who in ["", "-", "hero"] and not world.tale.black else Vector3.INF
	if head == Vector3.INF:
		RenderingServer.global_shader_parameter_set(&"speaker_pos", Vector4(0, -1000, 0, 0))
	else:
		RenderingServer.global_shader_parameter_set(&"speaker_pos", Vector4(head.x, head.y - 0.9, head.z, _a))


func _draw() -> void:
	shown = Rect2()
	if view == null or view.map_view == null or view.camera == null:
		return
	_crew_names()
	if not _line.is_empty():
		var who := str(_line["who"])
		if world.tale.black:   # 눈을 감고 듣는 말: 화면 가운데
			who = "hero"
		var head := view.speaker_head(who)
		if head == Vector3.INF:   # 몸이 안 보이는 말(벽이 부르는 소리, 결정에 담긴 목소리): 장면 자리에서 난다
			head = view.scene_head(str(_line.get("scene", "")))
		_bubble(head, str(_line["name"]), str(_line["text"]), _a, true, who == "-")
		return
	var s := view.map_view.saying()
	if not s.is_empty():
		_bubble(s["head"], str(s["name"]), str(s["text"]), float(s["a"]), false, false)


## 프롤로그 길동무의 이름(g1.3.369): 말하고 있는 사람은 풍선에 이름이 있으니 뺀다. 쓰러진 사람은 흐리게.
func _crew_names() -> void:
	var f := UiKit.serif()
	for m in view.crew_view.names():
		if str(_line.get("who", "")) == str(m["who"]) or view.camera.is_position_behind(m["head"]):
			continue
		var at := view.camera.unproject_position(m["head"])
		var x := at.x - f.get_string_size(str(m["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5
		var a := 0.45 if bool(m["down"]) else 0.9
		draw_string_outline(f, Vector2(x, at.y - 2.0), str(m["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(INK, a * 0.8))
		draw_string(f, Vector2(x, at.y - 2.0), str(m["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UiKit.BONE, a))


func _bubble(head: Vector3, who: String, text: String, a: float, story: bool, plain: bool) -> void:
	if head == Vector3.INF or a <= 0.01:
		return
	if not story and (view.camera.is_position_behind(head) or not get_rect().grow(-20.0).has_point(view.camera.unproject_position(head))):
		return   # 안 보이는 사람의 혼잣말은 띄우지 않는다
	var f := UiKit.serif()
	var fs := SIZE_STORY if story else SIZE_BARK
	var ns := fs - 3
	var lines := UiKit.wrap_words(text, f, fs, W_STORY if story else W_BARK)
	var w := 0.0
	for l in lines:
		w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var has_name := who != "" and not plain
	if has_name:
		w = maxf(w, f.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x)
	var lh := float(fs) * 1.38
	var box := Vector2(w, lh * lines.size() + (float(ns) * 1.45 if has_name else 0.0)) + PAD * 2.0
	var cam := view.camera
	var tip := cam.unproject_position(head)
	if cam.is_position_behind(head):
		tip = Vector2(size.x * 0.5, size.y)
	var pos := Vector2(tip.x - box.x * 0.5, tip.y - TAIL - 4.0 - box.y)
	pos.x = clampf(pos.x, EDGE, maxf(size.x - EDGE - box.x, EDGE))
	pos.y = clampf(pos.y, EDGE, maxf(size.y - BOTTOM - box.y, EDGE))
	if target != null and target.engaged():
		pos.y = below(Rect2(pos, box), target.get_rect())
	var r := Rect2(pos, box)
	shown = r
	var bg := Color(INK, (0.62 if plain else 0.86) * a)
	draw_colored_polygon(_torn(r, text.hash()), bg)
	if not plain:
		# 꼬리: 풍선 가장자리에서 말하는 사람 쪽으로(화면 밖이면 그 방향으로 짧게)
		var from := Vector2(clampf(tip.x, r.position.x + 24.0, r.end.x - 24.0), r.end.y - 1.0)
		var to := tip - Vector2(0, 2)
		if to.y < r.position.y:   # 화면 위쪽 밖
			from = Vector2(from.x, r.position.y + 1.0)
			to = from + (tip - from).limit_length(TAIL + 6.0)
			draw_colored_polygon(PackedVector2Array([from + Vector2(-9, 0), to, from + Vector2(9, 0)]), bg)
		elif to.y < r.end.y:   # 머리가 풍선보다 위·옆에 있다
			from = Vector2(r.position.x + 1.0 if tip.x < r.get_center().x else r.end.x - 1.0, clampf(tip.y, r.position.y + 16.0, r.end.y - 16.0))
			to = from + (tip - from).limit_length(TAIL + 6.0)
			draw_colored_polygon(PackedVector2Array([from + Vector2(0, -8), to, from + Vector2(0, 8)]), bg)
		else:
			to = from + (to - from).limit_length(TAIL + 8.0)
			if to.y - from.y > 2.0:
				draw_colored_polygon(PackedVector2Array([from + Vector2(-9, 0), from + Vector2(9, 0), to]), bg)
	var y := r.position.y + PAD.y
	if has_name:
		y += float(ns)
		draw_string(f, Vector2(r.position.x + PAD.x, y), who, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, Color(UiKit.GOLD, a))
		y += float(ns) * 0.45
	for l in lines:
		y += lh
		draw_string(f, Vector2(r.position.x + PAD.x, y - lh * 0.24), l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(0.8, 0.78, 0.74, a) if plain else Color(0.95, 0.91, 0.84, a))


## 풍선 r이 띠 bar에 걸리면 띠 아래로 내린 세로 자리, 아니면 제자리.
static func below(r: Rect2, bar: Rect2) -> float:
	return bar.end.y + 6.0 if r.intersects(bar) else r.position.y


## 모서리를 그을려 뜯은 듯 조금씩 들쭉날쭉한 바탕(같은 말이면 늘 같은 모양).
static func _torn(r: Rect2, seed_v: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_v
	var c := 7.0
	var corners := [r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), r.end - Vector2(0, c),
		r.end - Vector2(c, 0), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), r.position + Vector2(0, c)]
	for i in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		var d := b - a
		var n := maxi(int(d.length() / 26.0), 1)
		var side := d.normalized().orthogonal()
		for j in n:
			out.append(a + d * (float(j) / float(n)) + side * rg.randf_range(-1.6, 1.6))
	return out
