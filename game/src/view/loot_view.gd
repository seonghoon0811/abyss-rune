class_name LootView
extends Node3D
## 바닥에 떨어진 장비 그림(g1.3.186 다시 지음 — 장비 기준서 v1 7장 · 12-21 「플래시 게임 같다」 지적: 원뿔 빛기둥·세모 판·
## 겹치는 글자 이름표를 버림). 참고작 자리만 따름:
##  - 떨어짐: 쓰러진 자리에서 0.45초 포물선으로 튀어 내려앉음(디아블로4·POE2).
##  - 바닥: 무기는 실제 무기 모델이 누움(직업 무기 glb), 그 밖의 부위는 바닥 모델이 아직 없어 등급 색 빛만 고인다(그래픽 판 몫).
##  - 땅에 박혀 타는 룬: 각인된·고대 유물 곁에만 — 빛기둥 대신 룬 돌 하나가 흙에 박혀 홈 속에서 탄다. 룬 스민은 바닥 빛뿐.
##  - 이름표: 화면 위 2D 상자(검은 바탕 + 등급 색 1px 테 + 등급 색 이름). 서로 겹치면 위로 쌓는다(POE2·라스트 에포크 이름표 쌓기).
##    커서를 올리면 테·바탕이 밝아지고, 왼쪽 누름 = 다가가 줍기(main이 loot_id로 넘김), G = 가까운 것.
## 규칙은 Loot(world.loot.drops) — 여기서는 id로 맞춰 짓고 지운다.
## g1.3.224 떨어질 때·주울 때 빛(우리 세계 = 빛이 귀한 어둠 — 좋은 것일수록 둘레를 밝힌다):
##  - 날아오름: 각인된 이상은 포물선 따라 등급 색 불티 꼬리.
##  - 내려앉음: 룬 스민 = 작은 반짝임 · 각인된 = 금빛 번쩍 + 고리 · 고대 유물 = 룬 돌이 땅을 치며 박히고 불티와 큰 번쩍.
##  - 바닥: 각인된 이상은 작은 등불처럼 둘레를 밝힘(빛 수 상한 LIGHT_MAX — 1060 예산), 고대 유물은 숨 쉬듯 밝아졌다 어두워지고 1.6초마다 작은 반짝임.
##  - 주움: 물건이 빛줄기가 되어 몸으로 빨려 들고, 몸에서 작은 번쩍(고대 유물은 고리).

const RISE := 0.45            ## 튀어 오르는 시간(초)
const LABEL_FS := 14
const LABEL_PAD := Vector2(9, 5)
const LABEL_FAR := 34.0       ## 이보다 먼 것은 이름표를 그리지 않음(m)
const SHADER: Shader = preload("res://src/view/shaders/loot_glow.gdshader")
const WEAPON_SCENES := {"greatsword": "res://assets/weapons/greatsword.glb", "bow": "res://assets/weapons/bow.glb",
	"staff": "res://assets/weapons/lamp_staff.glb", "lamp_staff": "res://assets/weapons/lamp_staff.glb"}
const STONE_R := [0.0, 0.0, 0.0, 0.42, 0.62, 0.62]   ## 등급별 땅에 박히는 룬의 반지름(m, 0 = 없음)

const LIGHT_MAX := 6           ## 바닥 장비 빛(OmniLight) 수 상한 — 가까운 좋은 것부터
const LIGHT := [0.0, 0.0, 0.0, 0.9, 2.2, 2.6]      ## 등급별 빛 세기(0 = 없음)
const LIGHT_R := [0.0, 0.0, 0.0, 3.2, 6.5, 7.0]    ## 등급별 빛 닿는 거리(m)

var world: World
var vfx: VfxKit
var _sparks: Array[Dictionary] = []   ## 주운 물건이 몸으로 날아가는 빛 {from, t, grade}
var terrain_h: Callable = Callable()   ## 땅 높이(지도 그림이 넘김, 없으면 0)
var _nodes: Dictionary = {}   ## id → {root, stone, glow, t, from, to, grade, name}
var hovered := -1
var _time := 0.0
var _layer: CanvasLayer
var _labels: Control
var _rects: Dictionary = {}   ## id → 이번 칸 이름표 자리(화면)
var _anchors: Dictionary = {} ## id → 물건 자리(화면)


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


## 땅에 박혀 타는 룬 조각: 각인된 것은 룬 하나가 비스듬히 박혀 홈 속만 타고, 고대 유물은 더 크고 불길이 핥아 오른다.
## 룬 모양은 물건 이름마다 정해져 있어 같은 물건은 늘 같은 룬이 박힌다.
func _rune_stone(grade: int, item_name: String) -> Node3D:
	var id: String = RelicFx.IDS[absi(hash(item_name)) % RelicFx.IDS.size()]
	var size: float = STONE_R[clampi(grade, 0, 5)]
	var m := ShaderMaterial.new()
	m.shader = RelicFx.RELIC
	m.set_shader_parameter(&"noise3", BoomFx.NOISE3)
	m.set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)
	m.set_shader_parameter(&"seed", float(absi(hash(item_name)) % 50) * 0.1)
	m.set_shader_parameter(&"lit", 0.0)
	var top := Node3D.new()
	var n := MeshInstance3D.new()
	n.name = "rune"
	n.mesh = load("res://assets/fx/rune/%s.res" % id)
	n.material_override = m
	# 위에서 비스듬히 떨어져 박힌 꼴: 아래 셋에 하나는 흙 속
	n.transform = Transform3D((Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.28)).scaled(Vector3.ONE * size), Vector3(0.5, size * 0.5, 0.32))
	top.add_child(n)
	if grade >= 4:
		top.add_child(FireFx.flame(Vector3(0.42, 0.02, 0.24), 0.2, 0.75))
	else:
		top.add_child(FireFx.flame(Vector3(0.44, 0.02, 0.26), 0.1, 0.34, "ember", "campfire"))
	return top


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
	# 각인된·고대 유물: 곁에 박혀 타는 룬
	var stone: Node3D = null
	if float(STONE_R[clampi(grade, 0, 5)]) > 0.0:
		stone = _rune_stone(grade, str(it["name"]))
		root.add_child(stone)
	var lamp: OmniLight3D = null
	if float(LIGHT[clampi(grade, 0, 5)]) > 0.0:
		lamp = OmniLight3D.new()
		lamp.light_color = Gear.grade_color(grade).lerp(Color(1.0, 0.5, 0.18), 0.6)   # 타는 룬의 빛
		lamp.omni_range = float(LIGHT_R[clampi(grade, 0, 5)])
		lamp.omni_attenuation = 1.4
		lamp.light_energy = 0.0
		lamp.shadow_enabled = false
		lamp.position.y = 0.6
		root.add_child(lamp)
	var name_s := str(it["name"])
	if grade >= 4:
		name_s = "✦ " + name_s
	_nodes[int(d["id"])] = {"root": root, "stone": stone, "glow": glow, "t": 0.0, "from": from, "to": to, "grade": grade,
		"name": name_s, "lamp": lamp, "landed": false, "acc": 0.0, "age": 0.0, "lit_t": 0.0}
	_place(int(d["id"]))


func _place(id: int) -> void:
	var n: Dictionary = _nodes[id]
	var t := clampf(float(n["t"]) / RISE, 0.0, 1.0)
	var from: Vector2 = n["from"]
	var to: Vector2 = n["to"]
	var p := from.lerp(to, t)
	var y := _h(p) + sin(t * PI) * 1.6
	(n["root"] as Node3D).position = Vector3(p.x, y, p.y)
	if n["stone"] != null:
		(n["stone"] as Node3D).visible = t >= 1.0
	var grade := int(n["grade"])
	if vfx != null and t < 1.0 and grade >= 4 and int(t * 10.0) != int(n.get("trail_k", -1)):   # 고대 유물: 날아오르는 동안 잔빛
		n["trail_k"] = int(t * 10.0)
		vfx.star(Vector3(p.x, y + 0.2, p.y), Gear.grade_color(grade), 0.35, 0.18, 2.0)
	if t >= 1.0 and not bool(n["landed"]):
		n["landed"] = true
		_land(Vector3(to.x, _h(to), to.y), grade)


## 내려앉는 순간. 첫 칸부터 놓인 것(저장 불러오기·시험)은 _make 뒤 바로 RISE라 여기 오지 않는다.
func _land(at: Vector3, grade: int) -> void:
	if vfx == null:
		return
	var c := Gear.grade_color(grade)
	match grade:
		2:
			vfx.star(at + Vector3(0, 0.3, 0), c, 0.5, 0.12, 2.0)
		3:
			vfx.star(at + Vector3(0, 0.4, 0), c, 1.0, 0.16, 3.0)
			vfx.ring_burst(at + Vector3(0, 0.05, 0), c, 14, 3.0)
			vfx.light(at + Vector3(0, 0.8, 0), c, 2.5, 5.0, 0.4)
		4, 5:   # 룬 돌이 땅을 치며 박힘: 치솟는 불티 + 튀는 돌 불꽃 + 둘레를 밝히는 빛
			vfx.star(at + Vector3(0, 0.4, 0), c, 1.6, 0.16, 4.0)
			vfx.sparks(at + Vector3(0.5, 0.3, 0.32), Vector3.UP, c, 26, 7.0, 38.0, 0.35, 0.7, 11.0)
			vfx.ring_burst(at + Vector3(0, 0.05, 0), c, 30, 5.0)
			vfx.ring_burst(at + Vector3(0, 0.05, 0), Color(1.0, 0.85, 0.55), 16, 2.2)
			vfx.light(at + Vector3(0, 1.2, 0), c, 7.0, 10.0, 0.9)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"loot_drop":
			var id := int(e["id"])
			var i := world.loot.index_of(id)
			if i >= 0 and not _nodes.has(id):
				_make(world.loot.drops[i], e["from"])
		&"loot_pick", &"loot_gone":
			var id := int(e["id"])
			if e["kind"] == &"loot_pick" and _nodes.has(id):   # 주움: 몸으로 빨려 드는 빛
				_sparks.append({"from": (_nodes[id]["root"] as Node3D).global_position + Vector3(0, 0.3, 0), "t": 0.0,
					"grade": int(_nodes[id]["grade"]), "last": Vector3.INF})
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
		if n["stone"] != null and bool(n["landed"]):   # 박힌 순간 가장 뜨겁고, 뒤로는 숨 쉬듯 탄다
			n["age"] = float(n["age"]) + dt
			var age := float(n["age"])
			var m := ((n["stone"] as Node3D).get_child(0) as MeshInstance3D).material_override as ShaderMaterial
			m.set_shader_parameter(&"lit", minf(age / 0.35, 1.05))
			m.set_shader_parameter(&"heat", 0.62 + 0.16 * sin(_time * 1.9 + float(id)) + 1.6 * exp(-age * 3.0) + (0.4 if id == hovered else 0.0))
		if int(n["grade"]) >= 4 and vfx != null and bool(n["landed"]):   # 고대 유물: 1.6초마다 숨 쉬듯 작은 반짝임
			n["acc"] = float(n["acc"]) + dt
			if float(n["acc"]) > 1.6:
				n["acc"] = 0.0
				vfx.star((n["root"] as Node3D).global_position + Vector3(0, 0.35, 0), Gear.grade_color(4), 0.55, 0.3, 2.2)
	_tick_lights(dt)
	_tick_sparks(dt)
	_layout()
	_labels.queue_redraw()


## 바닥 장비 빛: 좋은 것·가까운 것 LIGHT_MAX개만 켬. 고대 유물은 숨 쉬듯, 내려앉은 뒤 0.5초에 걸쳐 밝아짐.
func _tick_lights(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var order: Array = []
	for id: int in _nodes:
		var n: Dictionary = _nodes[id]
		if n["lamp"] == null:
			continue
		var d := 0.0
		if cam != null:
			d = cam.global_position.distance_to((n["root"] as Node3D).global_position)
		order.append([-float(n["grade"]) * 100.0 + d, id])
	order.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	for i in order.size():
		var n: Dictionary = _nodes[int(order[i][1])]
		var lamp := n["lamp"] as OmniLight3D
		var on := i < LIGHT_MAX and bool(n["landed"])
		if on:
			n["lit_t"] = minf(float(n["lit_t"]) + dt / 0.5, 1.0)
		var grade := int(n["grade"])
		var breath := 1.0 if grade < 4 else 0.8 + 0.2 * sin(_time * 1.6 + float(order[i][1]))
		var hov := 1.3 if int(order[i][1]) == hovered else 1.0
		lamp.visible = on
		lamp.light_energy = float(LIGHT[clampi(grade, 0, 5)]) * float(n["lit_t"]) * breath * hov


## 주운 물건 → 몸: 0.28초 동안 휘어 날아드는 빛 + 도착 번쩍.
func _tick_sparks(dt: float) -> void:
	if world == null or world.player == null:
		_sparks.clear()
		return
	var pp := world.player.pos
	var to := Vector3(pp.x, _h(pp) + 1.1, pp.y)
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["t"] = float(s["t"]) + dt / 0.28
		var f := clampf(float(s["t"]), 0.0, 1.0)
		var from: Vector3 = s["from"]
		var c := Gear.grade_color(int(s["grade"]))
		var at := from.lerp(to, f * f) + Vector3(0, sin(f * PI) * 0.8, 0)
		if vfx != null and (s["last"] as Vector3) != Vector3.INF:
			vfx.beam(s["last"], at, Color(c, 2.0), 0.08 if int(s["grade"]) < 4 else 0.14, 0.18)
		s["last"] = at
		if f >= 1.0:
			if vfx != null:
				vfx.star(to, c, 0.6 if int(s["grade"]) < 4 else 1.4, 0.14, 3.0)
				if int(s["grade"]) >= 4:
					vfx.ring_burst(Vector3(pp.x, _h(pp) + 0.1, pp.y), c, 20, 3.5)
					vfx.light(to, c, 4.0, 6.0, 0.5)
			_sparks.remove_at(i)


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
		var tw := UiKit.body_b().get_string_size(str(_nodes[id]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS).x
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
		_labels.draw_string(UiKit.body_b(), r.position + Vector2(LABEL_PAD.x, LABEL_PAD.y + LABEL_FS - 1.0), str(n["name"]),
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
