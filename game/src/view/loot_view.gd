class_name LootView
extends Node3D
## 바닥에 떨어진 장비 그림(g1.3.186 다시 지음 — 장비 기준서 v1 7장 · 12-21 「플래시 게임 같다」 지적: 원뿔 빛기둥·세모 판·
## 겹치는 글자 이름표를 버림). 참고작 자리만 따름:
##  - 떨어짐: 쓰러진 자리에서 0.45초 포물선으로 튀어 내려앉음(디아블로4·POE2).
##  - 바닥: 무기는 실제 무기 모델이 누움(직업 무기 glb), 그 밖의 부위는 바닥 모델이 아직 없어 등급 색 빛만 고인다(그래픽 판 몫).
##  - 빛줄기: 각인된(금빛)·고대 유물(잿불 주황)만 — 가는 세로 빛(디아블로4는 전설 이상만 빛기둥). 룬 스민은 바닥 빛뿐.
##  - 이름표: 화면 위 2D 상자(검은 바탕 + 등급 색 1px 테 + 등급 색 이름). 서로 겹치면 위로 쌓는다(POE2·라스트 에포크 이름표 쌓기).
##    커서를 올리면 테·바탕이 밝아지고, 왼쪽 누름 = 다가가 줍기(main이 loot_id로 넘김), G = 가까운 것.
## 규칙은 Loot(world.loot.drops) — 여기서는 id로 맞춰 짓고 지운다.

const RISE := 0.45            ## 튀어 오르는 시간(초)
const LABEL_FS := 14
const LABEL_PAD := Vector2(9, 5)
const LABEL_FAR := 34.0       ## 이보다 먼 것은 이름표를 그리지 않음(m)
const SHADER: Shader = preload("res://src/view/shaders/loot_glow.gdshader")
const WEAPON_SCENES := {"greatsword": "res://assets/weapons/greatsword.glb", "bow": "res://assets/weapons/bow.glb",
	"staff": "res://assets/weapons/lamp_staff.glb", "lamp_staff": "res://assets/weapons/lamp_staff.glb"}
const BEAM_H := [0.0, 0.0, 0.0, 2.4, 3.8, 3.8]   ## 등급별 빛줄기 높이(m, 0 = 없음)

var world: World
var terrain_h: Callable = Callable()   ## 땅 높이(지도 그림이 넘김, 없으면 0)
var _nodes: Dictionary = {}   ## id → {root, beam, glow, t, from, to, grade, name}
var hovered := -1
var _time := 0.0
var _layer: CanvasLayer
var _labels: Control
var _rects: Dictionary = {}   ## id → 이번 칸 이름표 자리(화면)
var _anchors: Dictionary = {} ## id → 물건 자리(화면)
static var _beam_tex: ImageTexture   ## 빛줄기 그림(아래 밝고 위로·옆으로 사라짐) — 한 번만 그림


func setup(w: World) -> void:
	world = w
	_layer = CanvasLayer.new()
	_layer.layer = 0   # HUD(1)·창보다 아래 — 창이 이름표를 덮는다
	add_child(_layer)
	_labels = Control.new()
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_labels)
	_labels.draw.connect(_draw_labels)


func clear_all() -> void:
	for id: int in _nodes:
		(_nodes[id]["root"] as Node3D).queue_free()
	_nodes.clear()
	_rects.clear()


func _h(p: Vector2) -> float:
	return float(terrain_h.call(p)) if terrain_h.is_valid() else 0.0


func _glow_mat(grade: int, mode: int, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"col", Gear.grade_color(grade))
	m.set_shader_parameter(&"mode", mode)
	m.set_shader_parameter(&"strength", strength)
	return m


## 빛줄기 재질: 카메라를 향해 Y축으로만 도는 판(StandardMaterial 고정 Y 빌보드) + 더하기 섞기.
func _beam_mat(grade: int) -> StandardMaterial3D:
	if _beam_tex == null:
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			var v := pow(float(y) / 63.0, 1.6)   # 아래(y 큼)가 밝음
			for x in 16:
				var e := 1.0 - absf((float(x) + 0.5) / 8.0 - 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, pow(e, 2.2) * v))
		_beam_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_texture = _beam_tex
	m.albedo_color = Gear.grade_color(grade)
	return m


## 무기 모델을 바닥에 눕힌다: 가장 긴 축을 가로로, 바닥에 닿게, 길이 약 1m.
func _weapon_mesh(kind: String) -> Node3D:
	var path := str(WEAPON_SCENES.get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(inst)
	var box := AABB()
	var first := true
	for c: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var b := mi.get_aabb()
		b = _rel(inst, mi) * b
		box = b if first else box.merge(b)
		first = false
	if first:
		return holder
	var s := box.size
	# 긴 축이 Y면 X축으로 눕힘, Z면 그대로(가로), X면 그대로
	if s.y >= s.x and s.y >= s.z:
		inst.rotation.x = PI * 0.5
		box = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO) * box
	var long := maxf(maxf(box.size.x, box.size.y), box.size.z)
	var k := 1.0 / maxf(long, 0.01)
	inst.scale = Vector3.ONE * k
	var c := box.get_center() * k
	inst.position = Vector3(-c.x, -box.position.y * k + 0.03, -c.z)
	holder.rotation.y = randf() * TAU
	return holder


## 트리 밖 노드의 상대 변환(부모를 따라 곱함).
func _rel(top: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur != null and cur != top:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _make(d: Dictionary, from: Vector2) -> void:
	var it: Dictionary = d["item"]
	var grade := int(it["grade"])
	var root := Node3D.new()
	add_child(root)
	var to: Vector2 = d["pos"]
	# 바닥에 고인 빛(가로 판)
	var glow := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(0.85, 0.85) if grade < 4 else Vector2(1.2, 1.2)
	gq.orientation = PlaneMesh.FACE_Y
	glow.mesh = gq
	glow.material_override = _glow_mat(grade, 0, 0.45 + 0.15 * float(grade - 2))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.04
	root.add_child(glow)
	# 무기면 실제 무기 모델
	if str(it.get("slot", "")) == "weapon":
		var wm := _weapon_mesh(str(it.get("kind", "")))
		if wm != null:
			root.add_child(wm)
	# 각인된·고대 유물: 가는 빛줄기
	var beam: MeshInstance3D = null
	var bh: float = BEAM_H[clampi(grade, 0, 5)]
	if bh > 0.0:
		beam = MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = Vector2(0.22 if grade < 4 else 0.32, bh)
		beam.mesh = bq
		beam.material_override = _beam_mat(grade)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position.y = bh * 0.5
		root.add_child(beam)
	_nodes[int(d["id"])] = {"root": root, "beam": beam, "glow": glow, "t": 0.0, "from": from, "to": to, "grade": grade,
		"name": str(it["name"])}
	_place(int(d["id"]))


func _place(id: int) -> void:
	var n: Dictionary = _nodes[id]
	var t := clampf(float(n["t"]) / RISE, 0.0, 1.0)
	var from: Vector2 = n["from"]
	var to: Vector2 = n["to"]
	var p := from.lerp(to, t)
	var y := _h(p) + sin(t * PI) * 1.6
	(n["root"] as Node3D).position = Vector3(p.x, y, p.y)
	if n["beam"] != null:
		(n["beam"] as MeshInstance3D).visible = t >= 1.0


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"loot_drop":
			var id := int(e["id"])
			var i := world.loot.index_of(id)
			if i >= 0 and not _nodes.has(id):
				_make(world.loot.drops[i], e["from"])
		&"loot_pick", &"loot_gone":
			var id := int(e["id"])
			if _nodes.has(id):
				(_nodes[id]["root"] as Node3D).queue_free()
				_nodes.erase(id)
		&"map_loaded":
			clear_all()


func tick(dt: float) -> void:
	_time += dt
	# 규칙과 맞추기(시험 도구가 사건 없이 넣은 것·지운 것)
	var live := {}
	for d: Dictionary in world.loot.drops:
		live[int(d["id"])] = true
		if not _nodes.has(int(d["id"])):
			_make(d, d["pos"])
			_nodes[int(d["id"])]["t"] = RISE
			_place(int(d["id"]))
	for id: int in _nodes.keys():
		if not live.has(id):
			(_nodes[id]["root"] as Node3D).queue_free()
			_nodes.erase(id)
			continue
		var n: Dictionary = _nodes[id]
		if float(n["t"]) < RISE:
			n["t"] = float(n["t"]) + dt
			_place(id)
		if n["beam"] != null:
			var m := (n["beam"] as MeshInstance3D).material_override as StandardMaterial3D
			var k := 0.8 + 0.2 * sin(_time * 2.2 + float(id)) + (0.35 if id == hovered else 0.0)
			m.albedo_color = Color(Gear.grade_color(int(n["grade"])), clampf(k, 0.0, 1.0))
	_layout()
	_labels.queue_redraw()


## 이름표 자리: 물건 위 0.35m를 화면에 찍고, 아래(가까운 것)부터 놓으며 겹치면 위로 올린다.
func _layout() -> void:
	_rects.clear()
	_anchors.clear()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var order: Array = []
	for id: int in _nodes:
		var n: Dictionary = _nodes[id]
		if float(n["t"]) < RISE:
			continue
		var wp := (n["root"] as Node3D).global_position
		if cam.is_position_behind(wp) or cam.global_position.distance_to(wp) > LABEL_FAR + 20.0:
			continue
		var a := cam.unproject_position(wp + Vector3(0, 0.35, 0))
		if a.x < -100 or a.x > vs.x + 100 or a.y < -40 or a.y > vs.y + 40:
			continue
		_anchors[id] = cam.unproject_position(wp)
		order.append([a.y, id, a])
	order.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) > float(q[0]))
	var placed: Array[Rect2] = []
	for o: Array in order:
		var id := int(o[1])
		var a: Vector2 = o[2]
		var tw := UiKit.SANS.get_string_size(str(_nodes[id]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS).x
		var sz := Vector2(tw, LABEL_FS) + LABEL_PAD * 2.0
		var r := Rect2(Vector2(a.x - sz.x * 0.5, a.y - sz.y), sz)
		for _k in 24:
			var hit := false
			for q in placed:
				if q.grow(1.0).intersects(r):
					r.position.y = q.position.y - sz.y - 2.0
					hit = true
			if not hit:
				break
		placed.append(r)
		_rects[id] = r


func _draw_labels() -> void:
	for id: int in _rects:
		var r: Rect2 = _rects[id]
		var n: Dictionary = _nodes[id]
		var grade := int(n["grade"])
		var col := Gear.grade_color(grade)
		var hov := id == hovered
		# 쌓여서 물건에서 떨어진 이름표는 가는 선으로 물건과 잇는다
		var a: Vector2 = _anchors.get(id, r.get_center())
		if a.y - r.end.y > 14.0:
			_labels.draw_line(Vector2(r.get_center().x, r.end.y), a, Color(col, 0.35), 1.0)
		_labels.draw_rect(r, Color(0.09, 0.08, 0.07, 0.92) if hov else Color(0.02, 0.02, 0.025, 0.82))
		_labels.draw_rect(r, Color(col, 1.0 if hov else 0.7), false, 1.0)
		if grade >= 4:
			_labels.draw_rect(r.grow(2.0), Color(col, 0.3), false, 1.0)
		_labels.draw_string(UiKit.SANS, r.position + Vector2(LABEL_PAD.x, LABEL_PAD.y + LABEL_FS - 1.0), str(n["name"]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS, col.lightened(0.3) if hov else col)


## 화면 좌표 아래 바닥 장비 id(이름표 상자 안, 또는 물건 둘레 22px).
func pick(camera: Camera3D, screen_pos: Vector2) -> int:
	if camera == null:
		return -1
	for id: int in _rects:
		if (_rects[id] as Rect2).has_point(screen_pos):
			return id
	var best := -1
	var bd := 22.0
	for id: int in _anchors:
		var dd := screen_pos.distance_to(_anchors[id])
		if dd < bd:
			bd = dd
			best = id
	return best
