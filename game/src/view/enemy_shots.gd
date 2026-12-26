class_name EnemyShots
extends Node3D
## 적이 쏜 것의 그림(g1.3.129, 862에서 다시 지음). 규칙 세계 world.shots를 읽기만 한다.
## 전에는 누가 쏘든 형광 분홍 막대와 흰 공이었다 → 쏘는 이마다 제 것을 쏜다(balance enemies.*.shot.look).
##   quarrel 사슬 석궁수의 짧고 굵은 쇠촉 살 · reed 수비대 궁수의 긴 옛 화살(검은 깃) · levy 징발군의 쇠살(천 끈) ·
##   crown 왕관 활잡이의 흰 깃 화살(갈고리 촉) · rune 룬 사제의 깨진 룬돌 · ray 룬 핵 드론의 가는 빛살
## 화살은 마지막에 떨어져 땅에 박히고, 벽에 맞으면 그 자리에 박혀 떨다가 사라진다.

const HIGH := 1.15          ## 쏜 몸의 손·가슴 높이
const DIP := 0.22           ## 사거리 끝에서 땅으로 떨어지는 초
const STUCK := 1.5          ## 박혀 있는 초
## 길이, 자루 굵기, 자루 빛깔, 깃 빛깔, 깃 크기, 촉 크기
const ARROWS := {
	"quarrel": [0.78, 0.034, Color(0.20, 0.15, 0.11), Color(0.30, 0.22, 0.15), 0.15, 0.24],
	"reed": [1.30, 0.022, Color(0.40, 0.33, 0.23), Color(0.10, 0.11, 0.12), 0.20, 0.20],
	"levy": [0.95, 0.028, Color(0.30, 0.31, 0.33), Color(0.33, 0.40, 0.47), 0.14, 0.22],
	"crown": [1.25, 0.024, Color(0.26, 0.17, 0.11), Color(0.80, 0.78, 0.72), 0.22, 0.26],
}
const WIND := Color(0.86, 0.46, 0.36, 0.55)    ## 화살이 가른 바람: 적의 붉은 기가 옅게
const SMOKE := Color(0.50, 0.17, 0.12, 0.85)    ## 룬돌이 끄는 탄내
const RAY := Color(0.98, 0.78, 0.42, 0.85)

static var _made: Dictionary = {}   ## 모양 이름 → 메시
var _nodes: Dictionary = {}         ## 투사체 id → Node3D
var _stuck: Array[Dictionary] = []  ## {node, t}


func render(world: World, alpha: float, looks: Dictionary) -> void:
	var seen := {}
	for s: Dictionary in world.shots:
		var id := int(s["id"])
		seen[id] = true
		var look := str(looks.get(str(s["kind"]), "quarrel"))
		var n: Node3D = _nodes.get(id)
		if n == null:
			n = make(look, float(id))
			add_child(n)
			_nodes[id] = n
		var p: Vector2 = (s["prev"] as Vector2).lerp(s["pos"], alpha)
		var v: Vector2 = s["vel"]
		var h := HIGH + float(s.get("fly", 0.0))
		var down := 0.0
		if ARROWS.has(look):
			down = 1.0 - clampf(float(s["life"]) / DIP, 0.0, 1.0)
			h = lerpf(h, 0.12, down * down)
		n.position = Vector3(p.x, h, p.y)
		n.rotation = Vector3(0.0, -v.angle(), -0.42 * down)
		if n.has_node("Turn"):
			(n.get_node("Turn") as Node3D).rotation = Vector3(1.0, 0.6, 0.3) * float(s["life"]) * 7.0
	for id: int in _nodes.keys():
		if not seen.has(id):
			(_nodes[id] as Node3D).queue_free()
			_nodes.erase(id)


## 투사체가 끝난 까닭(world의 shot_end). 화살은 벽이나 땅에 박혀 남는다.
func ended(id: int, why: String) -> void:
	var n: Node3D = _nodes.get(id)
	if n == null or not n.has_meta("arrow") or why == "hit":
		return
	_nodes.erase(id)
	n.get_node("Trail").queue_free()
	_stuck.append({"node": n, "t": 0.0, "tilt": n.rotation.z})


func _process(delta: float) -> void:
	for i in range(_stuck.size() - 1, -1, -1):
		var it := _stuck[i]
		var n := it["node"] as Node3D
		var t := float(it["t"]) + delta
		it["t"] = t
		n.rotation.z = float(it["tilt"]) + 0.09 * sin(t * 70.0) * exp(-9.0 * t)
		n.position.y -= maxf(t - STUCK + 0.4, 0.0) * delta * 2.0
		if t >= STUCK:
			n.queue_free()
			_stuck.remove_at(i)


func clear_all() -> void:
	for n: Node3D in _nodes.values():
		n.queue_free()
	for it in _stuck:
		(it["node"] as Node3D).queue_free()
	_nodes.clear()
	_stuck.clear()


## 투사체 하나. 앞(+X)으로 날고 촉이 원점이다.
static func make(look: String, seed_at := 0.0) -> Node3D:
	var root := Node3D.new()
	if ARROWS.has(look):
		root.set_meta("arrow", true)
		root.add_child(_part(arrow_mesh(look)))
		root.add_child(_trail(1.9, 0.10, WIND, 0.0, seed_at, -float((ARROWS[look] as Array)[0]) * 0.7))
		return root
	if look == "ray":
		root.add_child(_trail(1.7, 0.26, Color(RAY, 0.35), 0.0, seed_at, 0.0))
		root.add_child(_trail(1.2, 0.09, Color(1.0, 0.95, 0.82, 1.0), 0.0, seed_at, 0.0))
		root.add_child(_glow(RAY, 0.5))
		return root
	var turn := Node3D.new()   # 깨진 룬돌: 검은 돌과 갈라진 틈의 불빛, 곁을 도는 조각 셋
	turn.name = "Turn"
	turn.add_child(_part(stone_mesh()))
	for k in 3:
		var chip := _part(_ember_chip())
		var a := TAU * float(k) / 3.0
		chip.position = Vector3(cos(a), 0.4 * sin(a * 2.0), sin(a)) * 0.27
		chip.rotation = Vector3(a, a * 2.0, 0.0)
		turn.add_child(chip)
	root.add_child(turn)
	root.add_child(_trail(2.1, 0.55, SMOKE, 1.0, seed_at, 0.1))
	root.add_child(_glow(Color(0.95, 0.34, 0.16), 0.45))
	return root


static func _part(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _glow(c: Color, power: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = Color(c, 1.0)
	light.light_energy = power
	light.omni_range = 1.9
	light.shadow_enabled = false
	return light


static func _trail(long: float, wide: float, tint: Color, rough: float, seed_at: float, head: float) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/view/shaders/shot_trail.gdshader")
	mat.set_shader_parameter(&"tint", tint)
	mat.set_shader_parameter(&"rough", rough)
	mat.set_shader_parameter(&"seed", fposmod(seed_at * 0.37, 1.0))
	mat.set_shader_parameter(&"noise_tex", preload("res://assets/textures/noise_rg.png"))
	var quad := QuadMesh.new()
	quad.size = Vector2(long, wide)
	quad.center_offset = Vector3(head - long * 0.5, 0.0, 0.0)
	var mi := _part(quad)
	mi.name = "Trail"
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-long - 1.0, -0.6, -0.6), Vector3(long + 1.5, 1.2, 1.2))
	return mi


static func _flat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = rough
	mat.metallic = metal
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func arrow_mesh(look: String) -> ArrayMesh:
	if _made.has(look):
		return _made[look]
	var spec: Array = ARROWS[look]
	var long := float(spec[0])
	var thick := float(spec[1])
	var vane := float(spec[4])
	var tip := float(spec[5])
	var mesh := ArrayMesh.new()
	var along := Basis(Vector3.BACK, -PI * 0.5)   # 원기둥의 +Y를 +X로
	var st := SurfaceTool.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = thick
	shaft.bottom_radius = thick * 0.85
	shaft.height = long - tip * 0.6
	shaft.radial_segments = 6
	shaft.rings = 1
	st.append_from(shaft, 0, Transform3D(along, Vector3(-tip * 0.6 - shaft.height * 0.5, 0.0, 0.0)))
	st.set_material(_flat(spec[2], 0.85))
	st.commit(mesh)
	st = SurfaceTool.new()   # 깃: 뒤로 젖혀진 세 장
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var out := Vector3.UP.rotated(Vector3.RIGHT, TAU * float(k) / 3.0 + 0.5)
		var x := -long + 0.03
		var q: Array[Vector3] = [Vector3(x + vane * 1.7, 0, 0), Vector3(x + vane * 0.9, 0, 0) + out * vane * 0.42, Vector3(x - vane * 0.25, 0, 0) + out * vane * 0.5, Vector3(x + vane * 0.1, 0, 0)]
		st.set_normal(out.cross(Vector3.RIGHT))
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[i])
	st.set_material(_flat(spec[3], 0.95))
	st.commit(mesh)
	st = SurfaceTool.new()   # 촉: 납작한 네모뿔, crown은 뒤로 뻗은 갈고리 둘
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = tip * 0.27
	head.height = tip
	head.radial_segments = 4
	head.rings = 1
	st.append_from(head, 0, Transform3D(along * Basis.from_scale(Vector3(1.0, 1.0, 0.45)), Vector3(-tip * 0.5, 0.0, 0.0)))
	if look == "crown":
		for s: float in [-1.0, 1.0]:
			st.append_from(head, 0, Transform3D(Basis(Vector3.UP, s * 2.75) * along * Basis.from_scale(Vector3(0.4, 0.7, 0.4)), Vector3(-tip * 0.95, 0.0, s * tip * 0.24)))
	st.set_material(_flat(Color(0.62, 0.62, 0.62), 0.38, 0.6))
	st.commit(mesh)
	if look == "levy":   # 조마다 매는 천 끈
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var b := -long * 0.62
		for s: float in [-1.0, 1.0]:
			for q: Vector3 in [Vector3(b, 0, 0), Vector3(b - 0.42, 0.05, s * 0.13), Vector3(b - 0.36, 0.02, s * 0.03)]:
				st.add_vertex(q)
		st.set_material(_flat(Color(0.44, 0.52, 0.60), 0.95))
		st.commit(mesh)
	_made[look] = mesh
	return mesh


static func stone_mesh() -> ArrayMesh:
	if not _made.has("stone"):
		var mesh := ArrayMesh.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		TossFx._add_lump(st, Vector3(0.05, 0.02, 0.0), 0.15, 2.6)
		TossFx._add_lump(st, Vector3(-0.09, 0.03, 0.07), 0.12, 7.1)
		TossFx._add_lump(st, Vector3(-0.06, -0.05, -0.09), 0.11, 4.2)
		st.generate_normals()
		st.set_material(_flat(Color(0.13, 0.12, 0.12), 0.8))
		st.commit(mesh)
		st = SurfaceTool.new()   # 돌 틈으로 내비치는 식지 않은 룬
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		TossFx._add_lump(st, Vector3(-0.03, 0.02, -0.01), 0.135, 9.4)
		st.generate_normals()
		st.set_material(_hot())
		st.commit(mesh)
		_made["stone"] = mesh
	return _made["stone"]


static func _ember_chip() -> ArrayMesh:
	if not _made.has("chip"):
		var mesh := ArrayMesh.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		TossFx._add_lump(st, Vector3.ZERO, 0.035, 3.3)
		st.generate_normals()
		st.set_material(_hot())
		st.commit(mesh)
		_made["chip"] = mesh
	return _made["chip"]


static func _hot() -> StandardMaterial3D:
	if not _made.has("hot"):
		var mat := _flat(Color(0.30, 0.05, 0.03), 0.6)
		mat.emission_enabled = true
		mat.emission = Color(0.85, 0.20, 0.08)
		mat.emission_energy_multiplier = 0.9
		_made["hot"] = mat
	return _made["hot"]
