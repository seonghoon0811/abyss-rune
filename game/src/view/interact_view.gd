class_name InteractView
extends Node3D
## 탐험 상호작용 그림(g1.3.126). 규칙(Interacts.items_of)과 같은 목록으로 지도마다 한 번 짓고, 상태(열림·부서짐·드러남)를 맞춘다.
## 예전엔 보상 표식마다 같은 보물상자 + 금빛 불빛 → 이제 곳마다 다른 그릇(약탈 궤짝 더미·부서진 수레 짐·순례자 짐·석관·광차·
## 룬 공구함·결정에 먹힌 짐), 재로 굳은 주검과 짐, 꺼진 룬 비석, 룬 제단, 무너질 잔해, 사슬 우리.
## 사람(npc, NPC 상호작용 기준서 v1): 모델은 MapView의 야영지 사람을 그대로 쓰고 이 목록엔 이름표·테두리만 붙인다
## (커서 올림 = 몸 테두리 + 이름·칭호, 가까우면 이름표만 옅게. 할 말이 있는 사람의 느낌표·물음표는 QuestMarks).
## 표시: 아직 안 한 것엔 작은 룬 금빛 티끌이 오르고(불빛 수는 늘리지 않음), 커서가 올라가면 겉 테두리가 빛나며 이름이 뜬다.

const RIM_SHADER: Shader = preload("res://src/view/shaders/interact_rim.gdshader")
const GOLD := Color(1.0, 0.78, 0.42)
const ALTAR_COL := Color(0.62, 0.5, 1.0)

## 부서진 뒤 남는 것(납작하게 흩어진 조각)
const BROKEN := {
	"rubble": [["rubble_a", -0.9, 0.6, 0.3, 10.0, 0.0], ["rubble_a", 1.0, 0.2, 0.25, 80.0, 0.0], ["ruin_beam", -0.2, 1.1, 0.25, 70.0, 0.0]],
	"rubble_mine": [["rubble_a", -0.9, 0.6, 0.3, 10.0, 0.0], ["mine_support", 0.6, 1.0, 0.35, 90.0, -0.15]],
	"rubble_rift": [["rubble_a", -0.9, 0.6, 0.3, 10.0, 0.0], ["crystal_cluster_b", 1.0, 0.2, 0.3, 80.0, 0.0]],
	"post": [["rubble_a", 0.2, 0.1, 0.22, 30.0, 0.0], ["rubble_a", -0.4, 0.3, 0.16, 110.0, 0.0]],
	"cage": [["ruin_beam", -0.5, 0.6, 0.2, 80.0, 0.0], ["ruin_beam", 0.6, 0.3, 0.2, 20.0, 0.0], ["rubble_a", 0.0, -0.2, 0.25, 0.0, 0.0]],
}

var items: Array[Dictionary] = []
var roots: Array[Node3D] = []
var _whole: Array[Node3D] = []    ## 성한 모양
var _broken: Array[Node3D] = []   ## 부서진 뒤 모양(없으면 null)
var _glints: Array[CPUParticles3D] = []
var speaking := ""      ## 말풍선이 떠 있는 사람(talk 키) — 이름표와 겹치지 않게
var _labels: Array[Label3D] = []
var _meshes: Array = []           ## 항목마다 MeshInstance3D 목록(테두리 덧그리기)
var _lights: Array = []           ## 항목마다 불빛(없으면 null)
var _hover := -1
var _people: Dictionary = {}      ## 항목 번호 → 사람 모델(CharacterModel, 보일 때만 집힘·이름표)
const PERSON_COL := Color(0.96, 0.9, 0.76)   ## 사람 이름표(바랜 흰빛 — 물건의 금빛과 가름)
var _rim: ShaderMaterial
var _mv: MapView
var _state: Array[int] = []       ## 0 = 보통, 1 = 마침(열림·탁본·축복·부서짐), -1 = 숨음(잔해 밑)
var _fx: Array[Dictionary] = []   ## 한 번 터지는 연출 {node, t, life}


func build(mv: MapView, map: MapDef) -> void:
	_mv = mv
	items = Interacts.items_of(map)
	_rim = ShaderMaterial.new()
	_rim.shader = RIM_SHADER
	for it in items:
		if str(it["what"]) == "npc":
			_add_person(mv, it)
			continue
		var root := Node3D.new()
		var at: Vector2 = it["pos"]
		root.position = Vector3(at.x, 0.0, at.y)
		root.rotation.y = deg_to_rad(float(it.get("yaw", 45.0)))
		add_child(root)
		var look := InteractLooks.key_of(it, map)
		var whole := _compose(InteractLooks.LOOKS.get(look, InteractLooks.LOOKS["traveler_pack"]) as Array)
		root.add_child(whole)
		var broken: Node3D = null
		if BROKEN.has(look):
			broken = _compose(BROKEN[look] as Array)
			broken.visible = false
			root.add_child(broken)
		var meshes: Array = []
		for c: Node in whole.find_children("*", "MeshInstance3D", true, false):
			meshes.append(c)
		var what := str(it["what"])
		var col := ALTAR_COL if what == "altar" else GOLD
		var high := 0.9 if what in ["cache", "remains"] else (1.6 if what in ["stele", "altar", "cage"] else 1.0)
		var g := mv._motes(Vector3(0, high * 0.6, 0), 0.55, 7 if what != "rubble" else 4, col)
		root.add_child(g)
		var lab := Label3D.new()
		lab.text = str(it["name"])
		lab.font = UiKit.serif()
		lab.font_size = 34
		lab.pixel_size = 0.0045 * CameraRig.text_k
		lab.outline_size = 10
		lab.outline_modulate = Color(0, 0, 0, 0.85)
		lab.modulate = Color(0.95, 0.84, 0.6)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.position = Vector3(0, high + 0.9, 0)
		lab.visible = false
		root.add_child(lab)
		var l: OmniLight3D = null
		if what == "altar" or str(it.get("grade", "")) in ["elite", "boss"]:
			# 정예·보스 그릇과 룬 제단만 작은 불빛 하나(예전 보상 표식과 같은 수 — 불빛 예산 그대로)
			l = OmniLight3D.new()
			l.position = Vector3(0, 1.5, 0.4)
			l.light_color = col
			l.light_energy = 1.1 if what == "altar" else 0.9
			l.omni_range = 5.5
			l.omni_attenuation = 1.4
			l.shadow_enabled = false
			root.add_child(l)
		roots.append(root)
		_whole.append(whole)
		_broken.append(broken)
		_glints.append(g)
		_labels.append(lab)
		_meshes.append(meshes)
		_lights.append(l)
		_state.append(0)


## 말 걸 수 있는 사람: 자리(root)·이름표만 짓고 몸은 MapView 사람 모델을 테두리 대상으로 쓴다.
func _add_person(mv: MapView, it: Dictionary) -> void:
	var root := Node3D.new()
	var at: Vector2 = it["pos"]
	root.position = Vector3(at.x, 0.0, at.y)
	add_child(root)
	var cm := mv.npc_model(str(it["talk"]))
	var meshes: Array = []
	if cm != null:
		for c: Node in cm.find_children("*", "MeshInstance3D", true, false):
			meshes.append(c)
	var lab := Label3D.new()
	lab.text = str(it["name"])
	lab.font = UiKit.serif()
	lab.font_size = 34
	lab.pixel_size = 0.0045 * CameraRig.text_k
	lab.outline_size = 10
	lab.outline_modulate = Color(0, 0, 0, 0.85)
	lab.modulate = PERSON_COL
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.position = Vector3(0, person_height(it) + 0.35, 0)
	lab.visible = false
	root.add_child(lab)
	roots.append(root)
	_whole.append(root)
	_broken.append(null)
	_glints.append(null)
	_labels.append(lab)
	_meshes.append(meshes)
	_lights.append(null)
	_state.append(0)
	_people[items.find(it)] = cm


## 사람 머리 위 높이(앉은 사람은 낮게).
static func person_height(it: Dictionary) -> float:
	return (1.15 if bool(it.get("low", false)) else 1.8) * float(it.get("size", 1.0))


## 교대 나팔(g1.3.336): 부는 쪽은 낮고 가늘게, 울리는 쪽은 위로 벌어진다. size = 길이(m).
static func _horn(size: float, mat: Material) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 18
	const RINGS := 14
	var rings: Array[PackedVector3Array] = []
	for k in RINGS + 1:
		var u := float(k) / RINGS
		var mid := Vector3(0, 0.34 * u * u * size, (u - 0.5) * size)
		var up := Vector3(0, 1, -0.68 * u).normalized()
		var r := size * (0.03 + 0.03 * u + 0.17 * pow(u, 6.0))
		var ring := PackedVector3Array()
		for i in N + 1:
			var a := TAU * float(i) / N
			ring.append(mid + (Vector3.RIGHT * cos(a) + up * sin(a)) * r)
		rings.append(ring)
	for k in RINGS:
		for i in N:
			for v: Vector2i in [Vector2i(k, i), Vector2i(k + 1, i), Vector2i(k + 1, i + 1), Vector2i(k, i), Vector2i(k + 1, i + 1), Vector2i(k, i + 1)]:
				st.add_vertex(rings[v.x][v.y])
	st.generate_normals()
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var root := Node3D.new()
	root.add_child(mi)
	return root


func _compose(parts: Array) -> Node3D:
	var n := Node3D.new()
	for p: Array in parts:
		var model := str(p[0])
		if model == "@bell":
			var bl := CryptView.bell(float(p[3]) * 0.55, float(p[3]), _mv.kit.named("copper_patch"))
			bl.position = Vector3(float(p[1]), float(p[5]), float(p[2]))
			n.add_child(bl)
			continue
		if model == "@horn":
			var hn := _horn(float(p[3]), _mv.kit.named("copper_patch"))
			hn.position = Vector3(float(p[1]), float(p[5]), float(p[2]))
			n.add_child(hn)
			continue
		if model == "@board":
			var bd := _board(float(p[3]), str(p[7]))
			bd.position = Vector3(float(p[1]), float(p[5]), float(p[2]))
			bd.rotation = Vector3(deg_to_rad(float(p[6])), deg_to_rad(float(p[4])), 0)
			n.add_child(bd)
			continue
		var size := float(p[3])   # 높이(m). 음수면 너비(납작한 모델 — 높이로 맞추면 수십 m로 커짐, g1.3.179)
		var piece := _mv._model_node(model, Vector2(float(p[1]), float(p[2])), maxf(-size, -1.0), size if size > 0.0 else -1.0,
			deg_to_rad(float(p[4])), float(p[5]))
		if p.size() > 6:
			piece.rotation.x = deg_to_rad(float(p[6]))
		n.add_child(piece)
	return n


## 글 적힌 판자(셈판·이정표·방): 말뚝 둘에 널빤지 넷을 어긋나게 박고 앞면(+z)에 분필 자국. high = 전체 높이(m), marks = tally | text | "".
static func _board(high: float, marks: String) -> Node3D:
	var n := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/textures/plank_diff.jpg")
	wood.normal_enabled = true
	wood.normal_texture = load("res://assets/textures/plank_nor.jpg")
	wood.albedo_color = Color(0.62, 0.52, 0.42)
	wood.roughness = 0.95
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.8
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = Color(0.86, 0.84, 0.78)
	chalk.roughness = 1.0
	var add := func(size: Vector3, at: Vector3, roll: float, mat: Material) -> void:
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.position = at
		mi.rotation.z = roll
		if mat == chalk:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var wide := high * 0.78
	for sx: float in [-1.0, 1.0]:
		add.call(Vector3(0.09, high + 0.2, 0.08), Vector3(sx * wide * 0.38, high * 0.5 - 0.1, -0.05), sx * 0.03, wood)
	var each := high * 0.15
	for k in 4:   # 널빤지: 길이와 기울기가 저마다 조금씩 다르다
		var long := wide * (1.0 - 0.05 * float((k * 3) % 4))
		add.call(Vector3(long, each * 0.94, 0.035), Vector3(0.02 * float(k % 3 - 1), high * 0.42 + each * float(k), 0.012 * float(k % 2)), 0.018 * float((k * 2) % 3 - 1), wood)
	if marks == "":
		return n
	for row in 3:
		var y := high * 0.42 + each * (2.95 - float(row) * 1.0)
		if marks == "tally":   # 다섯씩 묶은 금: 셋은 다 찼고 마지막 줄은 덜 찼다
			for g in [3, 3, 1][row] as int:
				var x0 := -wide * 0.38 + float(g) * wide * 0.27
				for t in 4:
					add.call(Vector3(0.022, each * 0.62, 0.008), Vector3(x0 + float(t) * 0.062, y, 0.036), 0.07 * float((t + row) % 3 - 1), chalk)
				add.call(Vector3(0.022, 0.32, 0.008), Vector3(x0 + 0.093, y, 0.04), 1.15, chalk)
		else:   # 글줄: 멀리서 줄로만 읽힌다
			var x := -wide * 0.36
			for t in 6:
				var len := wide * (0.07 + 0.03 * float((t * 5 + row * 3) % 3))
				add.call(Vector3(len, each * 0.16, 0.008), Vector3(x + len * 0.5, y, 0.036), 0.02 * float((t + row) % 3 - 1), chalk)
				x += len + wide * 0.03
	return n


## 규칙 상태에 맞춘다(지도를 다시 볼 때·소식이 올 때).
func sync(inter: Interacts) -> void:
	for i in items.size():
		var it := items[i]
		var st := 0
		var key := inter.key_of(it)
		if str(it["what"]) == "npc" and i < inter.items.size():
			_labels[i].text = str(inter.items[i]["name"])
		if not str(it["what"]) == "npc" and i < inter.items.size() and bool(inter.items[i].get("away", false)):
			st = -1   # 아직 없는 것·지금 다른 곳에 있는 무리의 것(g1.3.201)
		elif inter.done.has(key):
			st = 1
		elif str(it["hidden_by"]) != "" and not inter.done.has(key.get_base_dir() + "/" + str(it["hidden_by"])):
			st = -1
		if i < inter.items.size() and (str(it.get("group", "")) != "" or it.has("legs")):
			var at: Vector2 = inter.items[i]["pos"]
			roots[i].position = _mv._v3(at)
		_apply_state(i, st)


func _apply_state(i: int, st: int) -> void:
	if _state[i] == st and roots[i].visible == (st >= 0):
		return
	_state[i] = st
	var it := items[i]
	var what := str(it["what"])
	roots[i].visible = st >= 0
	if _glints[i] != null:
		_glints[i].emitting = st == 0
		_glints[i].visible = st == 0
	if what in Interacts.BREAK:
		_whole[i].visible = st != 1
		if _broken[i] != null:
			_broken[i].visible = st == 1
	if st == 1:
		_labels[i].text = _done_name(it)
		if what == "stele":
			_glow_glyphs(i)
		if what == "cover":
			_labels[i].visible = false
		if what == "herb":
			_whole[i].visible = false   # 딴 자리에는 남지 않는다
			_labels[i].visible = false
	var l: OmniLight3D = _lights[i]
	if l != null:
		if what == "altar":
			l.light_energy = 1.8 if st == 1 else 1.1
		else:
			l.visible = st == 0
	if st != 0 and _hover == i:
		set_hover(-1)


func _done_name(it: Dictionary) -> String:
	match str(it["what"]):
		"cache", "remains":
			return ("읽은 " if str(it["look"]) in ["signpost", "tally_board", "ledger"] else "뒤진 ") + str(it["name"])
		"stele":
			return str(it["name"]) + " · 탁본 완료"
		"altar":
			return "축복받은 룬 제단"
	return str(it["name"])


## 탁본한 비석: 새김의 깊은 골이 금빛으로 달아오른다(빛 수는 그대로 — 스스로 밝기만).
func _glow_glyphs(i: int) -> void:
	var lit := _mv.kit.named("rune_rubbed")
	for mi: MeshInstance3D in _meshes[i]:
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(s) == _mv.kit.named("rune_glyph"):
				mi.set_surface_override_material(s, lit)


## 커서 아래 항목(화면 좌표). 쓸 수 있거나 부술 수 있는 것만. 가장 앞(카메라에 가까운) 것.
func pick(camera: Camera3D, screen: Vector2, inter: Interacts) -> int:
	if camera == null:
		return -1
	var best := -1
	var best_d := INF
	for i in items.size():
		if _state[i] != 0 or not roots[i].visible:
			continue
		if i >= inter.items.size() or not inter.is_open_to_use(inter.items[i]):
			continue
		var base := roots[i].global_position
		if camera.is_position_behind(base):
			continue
		var what := str(items[i]["what"])
		if what == "npc" and not _person_shown(i):
			continue
		var h := 0.8 if what in ["cache", "remains"] else (1.6 if what in ["stele", "altar", "cage"] else 0.9)
		if what == "npc":
			h = person_height(items[i])
		h = maxf(h, float(items[i].get("wide", 0.0)))
		var a := camera.unproject_position(base + Vector3(0, 0.1, 0))
		var b := camera.unproject_position(base + Vector3(0, h, 0))
		var side := camera.unproject_position(base + camera.global_basis.x * (1.0 if what in ["cache", "rubble", "altar"] else (0.45 if what == "npc" else maxf(0.7, float(items[i].get("wide", 0.0))))))
		var r := maxf(a.distance_to(side), 16.0)
		var d := Geometry2D.get_closest_point_to_segment(screen, a, b).distance_to(screen)
		if d > r:
			continue
		var depth := camera.global_position.distance_to(base)
		if depth < best_d:
			best_d = depth
			best = i
	return best


func set_hover(i: int) -> void:
	if i == _hover:
		return
	if _hover >= 0 and _hover < items.size():
		if _people.has(_hover):
			(_people[_hover] as CharacterModel).set_overlay(0.0, 0.0)
		else:
			for mi: MeshInstance3D in _meshes[_hover]:
				mi.material_overlay = null
	_hover = i
	if i >= 0:
		if _people.has(i):
			# 사람: 적에게 커서를 올릴 때와 같은 몸 덧그리기(가장자리 빛) — 물건용 테두리는 옷 전체를 하얗게 덮었다
			var cm: CharacterModel = _people[i]
			cm.set_overlay(0.0, 1.0)
			cm._overlay.set_shader_parameter(&"hover_color", Color(1.0, 0.8, 0.52))   # 호박빛(적은 잿빛 흰색)
		else:
			for mi: MeshInstance3D in _meshes[i]:
				mi.material_overlay = _rim


## 이름표: 커서가 올라갔거나 가까이(6m) 있으면.
func tick(focus: Vector3, delta: float) -> void:
	for i in items.size():
		if not roots[i].visible:
			continue
		var near := roots[i].global_position.distance_squared_to(focus) < 36.0
		if _people.has(i) and not _person_shown(i):
			_labels[i].visible = false
			continue
		var show := 1.0 if i == _hover else (0.7 if near and _state[i] == 0 else 0.0)
		if speaking != "" and str(items[i].get("talk", "")) == speaking:
			show = 0.0   # 말풍선에 이름이 있다
		var a := move_toward(_labels[i].modulate.a if _labels[i].visible else 0.0, show, delta * 6.0)   # 서서히 떠오르고 스러진다
		_labels[i].visible = a > 0.01
		_labels[i].modulate.a = a
		_labels[i].outline_modulate.a = 0.85 * a
	for j in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[j]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= float(f["life"]):
			(f["node"] as Node).queue_free()
			_fx.remove_at(j)


## 지금 보이는 이름표들이 화면에서 차지하는 자리(구역 이름 띠가 비켜 가게, Hud._dodge_marks).
func label_rects(cam: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for lab in _labels:
		if not lab.is_visible_in_tree() or cam.is_position_behind(lab.global_position):
			continue
		var c := cam.unproject_position(lab.global_position)
		var k := c.distance_to(cam.unproject_position(lab.global_position + cam.global_basis.y * lab.pixel_size))   # 글꼴 한 점이 화면에서 몇 점인지
		var size := lab.font.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lab.font_size) * k
		out.append(Rect2(c - size * 0.5, size))
	return out


## 손 쓰기를 마쳤을 때: 그릇·주검은 룬 금 티끌이 한 번 솟고, 비석은 새김이 밝아지며, 제단은 자줏빛이 솟는다.
func on_done(id: String) -> void:
	var i := _index(id)
	if i < 0:
		return
	var what := str(items[i]["what"])
	var col := ALTAR_COL if what == "altar" else GOLD
	_burst(roots[i].position + Vector3(0, 0.6, 0), col, 26 if what == "cache" else 16, 1.6, 0.5)
	_apply_state(i, 1)


## 부쉈을 때: 흙먼지·돌 부스러기 + 드러난 것 보이기.
func on_broken(id: String, inter: Interacts) -> void:
	var i := _index(id)
	if i < 0:
		return
	_burst(roots[i].position + Vector3(0, 0.5, 0), Color(0.62, 0.58, 0.52), 30, 1.1, 1.3, true)
	_apply_state(i, 1)
	sync(inter)


func on_hit(id: String) -> void:
	var i := _index(id)
	if i < 0:
		return
	_burst(roots[i].position + Vector3(0, 0.6, 0), Color(0.6, 0.56, 0.5), 8, 0.6, 0.9, true)
	var w := _whole[i]
	var tw := create_tween()
	tw.tween_property(w, "position", Vector3(0.06, 0, 0.04), 0.04)
	tw.tween_property(w, "position", Vector3(-0.05, 0, -0.03), 0.05)
	tw.tween_property(w, "position", Vector3.ZERO, 0.06)


func _person_shown(i: int) -> bool:
	var cm: CharacterModel = _people.get(i)
	return cm != null and cm.visible


func _index(id: String) -> int:
	for i in items.size():
		if str(items[i]["id"]) == id:
			return i
	return -1


func _burst(at: Vector3, col: Color, amount: int, life: float, spread_v: float, dust := false) -> void:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22) if dust else Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if dust else BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _mv._soft_dot()
	q.material = m
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = spread_v * 0.6
	p.initial_velocity_max = spread_v * 1.8
	p.gravity = Vector3(0, -2.5 if dust else 0.6, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8 if dust else 1.3
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 0.9 if not dust else 0.75))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true   # 나무에 넣은 뒤(귀환 교훈 — 넣기 전 emitting은 변환 오류)
	_fx.append({"node": p, "t": 0.0, "life": life + 0.3})
