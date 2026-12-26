class_name SplatFx
extends Node3D
## 그 적이 지닌 것으로 된 땅(named.foes.*.ground·enemies.*.ground, TelegraphFx.MATTER)이 터질 때 튀는 것(g1.3.786).
## 그전에는 이름 있는 적 여든여섯 모두에게서 같은 흰 별이 번쩍였다. 판정은 정하지 않는다.
## 노드는 종류마다 다섯을 처음 쓸 때 만들어 돌려 쓴다.

const POOL_CLOD := 12   ## 흙은 여러 줄이 한꺼번에 달리는 돌진(다섯 줄에 둘씩)까지
const POOL := 5   ## 다섯 자리가 한꺼번에 터지는 기술(등가시·돌 조각)까지

const TUMBLE := 1.3   ## 세로로 한 바퀴 돌 때 앞뒤로 구르는 몫

## 종류 → 겹마다 [모양, 빛깔, 거칠기, 수, 크기(m) 작게·크게, 빠르기(m/s), 중력, 초]. 뒤의 dust = [수, 크기, 짙기, 빛](흙먼지 연기).
const KINDS := {
	"comb": [["hex", Color(0.52, 0.36, 0.15), 0.55, 12, 0.08, 0.22, 6.5, 17.0, 0.9], ["drop", Color(0.50, 0.21, 0.02), 0.08, 18, 0.05, 0.13, 5.5, 15.0, 0.8]],
	"wax": [["drop", Color(0.78, 0.69, 0.52), 0.32, 22, 0.06, 0.18, 5.0, 14.0, 0.85]],
	"ink": [["drop", Color(0.012, 0.012, 0.018), 0.12, 20, 0.05, 0.14, 6.0, 15.0, 0.8], ["sheet", Color(0.60, 0.54, 0.42), 0.9, 7, 0.22, 0.36, 4.2, 4.0, 1.3]],
	"mill": [["block", Color(0.34, 0.32, 0.29), 0.95, 9, 0.07, 0.17, 6.0, 18.0, 0.8]],
	"ash": [["flake", Color(0.24, 0.23, 0.22), 1.0, 20, 0.05, 0.13, 3.6, 2.4, 1.4]],
	"spore": [["flake", Color(0.62, 0.60, 0.34), 1.0, 30, 0.05, 0.14, 3.4, -0.6, 1.7], ["block", Color(0.40, 0.33, 0.20), 0.9, 8, 0.05, 0.10, 4.6, 12.0, 0.8]],
	"slab": [["slab", Color(0.27, 0.26, 0.245), 0.9, 12, 0.18, 0.42, 6.5, 19.0, 0.9]],
	"net": [["rope", Color(0.40, 0.31, 0.19), 0.9, 12, 0.18, 0.40, 5.5, 14.0, 0.9], ["drop", Color(0.16, 0.20, 0.21), 0.06, 16, 0.04, 0.09, 5.5, 14.0, 0.7]],
	"link": [["link", Color(0.15, 0.14, 0.14), 0.4, 12, 0.14, 0.26, 6.0, 18.0, 0.9]],
	"plate": [["sheet", Color(0.17, 0.16, 0.16), 0.4, 8, 0.24, 0.46, 6.0, 15.0, 1.0], ["block", Color(0.19, 0.085, 0.035), 0.9, 10, 0.05, 0.11, 6.5, 18.0, 0.8]],
	"oil": [["drop", Color(0.010, 0.008, 0.006), 0.05, 24, 0.06, 0.17, 5.5, 14.0, 0.85]],
	"glass": [["pane", Color(0.34, 0.42, 0.39), 0.05, 20, 0.12, 0.34, 6.5, 15.0, 0.95]],
	"plume": [["feather", Color(0.055, 0.060, 0.080), 0.5, 20, 0.20, 0.38, 4.2, 1.8, 1.8]],
	"shade": [["drop", Color(0.004, 0.003, 0.006), 1.0, 18, 0.08, 0.22, 4.0, -1.5, 0.9]],
	"plank": [["plank", Color(0.23, 0.15, 0.085), 0.8, 12, 0.20, 0.55, 6.0, 17.0, 0.95]],
	# 보스(g1.3.793): 자리가 커서 조각도 크고 많다
	"door": [["slab", Color(0.23, 0.22, 0.205), 0.9, 16, 0.22, 0.60, 7.0, 19.0, 1.0]],
	"gate": [["plank", Color(0.17, 0.11, 0.065), 0.8, 14, 0.30, 0.85, 6.8, 17.0, 1.05], ["block", Color(0.16, 0.155, 0.16), 0.4, 8, 0.07, 0.14, 7.5, 19.0, 0.9]],
	"cog": [["cog", Color(0.22, 0.185, 0.135), 0.4, 12, 0.16, 0.44, 7.0, 18.0, 1.0], ["block", Color(0.14, 0.13, 0.12), 0.4, 12, 0.05, 0.10, 7.5, 19.0, 0.8]],
	"web": [["drop", Color(0.40, 0.33, 0.27), 0.45, 18, 0.07, 0.20, 5.0, 13.0, 0.95], ["rope", Color(0.55, 0.53, 0.48), 0.8, 12, 0.14, 0.34, 4.4, 5.0, 1.2]],
	"dial": [["slab", Color(0.21, 0.205, 0.195), 0.6, 12, 0.16, 0.42, 6.8, 19.0, 0.95], ["block", Color(0.40, 0.29, 0.13), 0.3, 10, 0.05, 0.11, 7.5, 18.0, 0.9]],
	"gush": [["drop", Color(0.30, 0.38, 0.38), 0.05, 34, 0.06, 0.20, 7.5, 14.0, 1.0]],
	"tomb": [["slab", Color(0.24, 0.23, 0.22), 0.9, 12, 0.22, 0.55, 6.6, 19.0, 0.95], ["flake", Color(0.12, 0.10, 0.085), 1.0, 18, 0.05, 0.13, 5.0, 9.0, 1.0]],
	"root": [["plank", Color(0.15, 0.105, 0.065), 0.95, 14, 0.16, 0.50, 6.4, 17.0, 1.0], ["flake", Color(0.10, 0.12, 0.045), 1.0, 14, 0.06, 0.14, 4.4, 5.0, 1.3]],
	"tile": [["sheet", Color(0.24, 0.13, 0.085), 0.85, 22, 0.16, 0.36, 7.0, 16.0, 1.05]],
	"shutter": [["plank", Color(0.23, 0.165, 0.09), 0.4, 14, 0.24, 0.62, 7.0, 18.0, 1.0]],
	"rope": [["rope", Color(0.33, 0.25, 0.15), 0.9, 18, 0.22, 0.56, 6.0, 15.0, 1.0]],
	"ore": [["block", Color(0.17, 0.16, 0.152), 0.9, 18, 0.12, 0.38, 7.2, 19.0, 0.95], ["shard", Color(0.42, 0.37, 0.31), 0.2, 8, 0.06, 0.14, 7.5, 18.0, 0.9]],
	"boot": [["block", Color(0.13, 0.11, 0.09), 1.0, 16, 0.05, 0.15, 5.2, 16.0, 0.8]],
	# 던진 것이 땅에 닿을 때(g1.3.824, MESH)
	"clod": [["block", Color(0.115, 0.085, 0.058), 1.0, 14, 0.05, 0.16, 5.4, 16.0, 0.8], ["flake", Color(0.10, 0.082, 0.06), 1.0, 14, 0.04, 0.10, 4.4, 8.0, 0.9]],
	"spine": [["shard", Color(0.40, 0.36, 0.28), 0.7, 9, 0.07, 0.20, 5.6, 16.0, 0.85], ["block", Color(0.115, 0.085, 0.058), 1.0, 10, 0.04, 0.11, 4.8, 15.0, 0.7]],
	"salt": [["block", Color(0.46, 0.45, 0.43), 0.6, 18, 0.06, 0.24, 6.4, 17.0, 0.9]],
	"crystal": [["shard", Color(0.30, 0.48, 0.58), 0.08, 22, 0.12, 0.38, 7.0, 17.0, 1.0]],
}
const DUST := {"mill": [9, 1.5, 0.62, 0.25], "ash": [10, 1.7, 0.60, 0.05], "spore": [8, 1.6, 0.42, 0.15], "slab": [5, 1.2, 0.42, 0.0], "wax": [2, 0.9, 0.22, 0.2], "comb": [2, 0.8, 0.2, 0.1], "ink": [2, 0.8, 0.22, 0.0], "net": [2, 0.8, 0.25, 0.1],
	"link": [4, 1.0, 0.35, 0.1], "plate": [4, 1.0, 0.35, 0.1], "oil": [2, 0.8, 0.2, 0.0], "glass": [2, 0.8, 0.2, 0.2], "plume": [3, 1.0, 0.25, 0.1], "shade": [5, 1.4, 0.5, 0.0], "plank": [4, 1.0, 0.35, 0.1],
	"door": [12, 1.8, 0.6, 0.1], "gate": [9, 1.6, 0.5, 0.1], "cog": [7, 1.5, 0.45, 0.2], "web": [5, 1.5, 0.4, 0.0], "dial": [8, 1.6, 0.45, 0.1], "gush": [8, 1.7, 0.35, 0.1], "tomb": [12, 1.8, 0.6, 0.0],
	"root": [10, 1.6, 0.55, 0.0], "tile": [9, 1.6, 0.5, 0.2], "shutter": [7, 1.5, 0.45, 0.1], "rope": [6, 1.4, 0.4, 0.1], "ore": [12, 1.8, 0.6, 0.1], "boot": [9, 1.4, 0.55, 0.0], "crystal": [6, 1.4, 0.4, 0.2],
	"clod": [6, 1.3, 0.45, 0.05], "spine": [4, 1.0, 0.35, 0.05], "salt": [5, 1.2, 0.4, 0.2]}

## 던진 물건 → 튀는 것. 없으면 흙덩이.
const MESH := {"nm_t_spine": "spine", "nm_t_saltpost": "salt", "nm_t_urn": "ash", "nm_t_bill": "ink", "vial": "glass", "net": "net", "nm_t_spore": "spore"}

var _sets := {}     ## 종류 → [[겹마다 CPUParticles3D]…]
var _next := {}


static func of_mesh(mesh: String) -> String:
	return str(MESH.get(mesh, "clod"))


## 자리(반지름 r)에서 위로 튄다. 줄 모양이면 줄을 따라 여러 번 부른다.
func burst(kind: String, at: Vector3, r: float, impact: GroundImpact, lean := Vector3.ZERO) -> void:
	if not KINDS.has(kind):
		return
	var pool := POOL_CLOD if kind == "clod" else POOL
	if not _sets.has(kind):
		_sets[kind] = range(pool).map(func(_i: int) -> Array: return (KINDS[kind] as Array).map(_make))
		_next[kind] = 0
	var row: Array = _sets[kind][_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % pool
	for p: CPUParticles3D in row:
		p.position = at + Vector3(0, 0.12, 0)
		p.emission_sphere_radius = maxf(r * 0.6, 0.15)
		p.direction = (Vector3.UP * 1.4 + lean).normalized()
		p.restart()
	if impact != null:
		var d: Array = DUST[kind]
		impact.dust(at, int(d[0]), r * 0.55, 2.4, float(d[1]), float(d[2]), lean * 0.4, float(d[3]))


## 튀는 돌·흙·나무 조각의 결. 입자의 각을 따라 구른다.
static func grit_mat(tone: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TossFx.SOIL
	m.set_shader_parameter(&"noise_tex", BossFx.BREATH_NOISE)
	m.set_shader_parameter(&"tone", tone)
	m.set_shader_parameter(&"rough", rough)
	m.set_shader_parameter(&"tumble", TUMBLE)
	return m


func _make(d: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _mesh(str(d[0]))
	if str(d[0]) in ["slab", "block", "plank", "cog", "sheet", "flake", "hex", "rope", "link"] or (str(d[0]) == "shard" and float(d[2]) >= 0.6):   # 돌·나무·쇠 조각은 결이 있어야 상자로 안 보인다(g1.3.950)
		p.material_override = grit_mat(d[1], float(d[2]))
	elif str(d[0]) == "feather":
		p.material_override = TossFx.plume_mat(Color(0.20, 0.20, 0.25), Color(0.10, 0.10, 0.13), 0.12, 26.0)
	elif str(d[0]) == "pane":
		p.material_override = TossFx.glass_mat(1.0, 0.16)
	elif str(d[0]) == "shard":   # 수정 조각은 땅에서 솟는 결정과 같은 결(g1.3.976, 전에는 한 색으로 칠한 세모판)
		var gem := ShaderMaterial.new()
		gem.shader = SpikeMesh.CRYSTAL_SHADER
		gem.set_shader_parameter(&"noise_tex", BossFx.BREATH_NOISE)
		gem.set_shader_parameter(&"body", (d[1] as Color).darkened(0.45))
		gem.set_shader_parameter(&"glow", (d[1] as Color).lightened(0.25))
		p.material_override = gem
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = d[1]
		m.roughness = float(d[2])
		p.material_override = m
	if p.material_override is ShaderMaterial:
		(p.material_override as ShaderMaterial).set_shader_parameter(&"tumble", 0.45 if str(d[0]) == "feather" else TUMBLE)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.97
	p.amount = int(d[3])
	p.scale_amount_min = float(d[4])
	p.scale_amount_max = float(d[5])
	p.spread = 52.0
	p.initial_velocity_min = float(d[6]) * 0.4
	p.initial_velocity_max = float(d[6])
	p.gravity = Vector3(0, -float(d[7]), 0)
	p.lifetime = float(d[8])
	p.particle_flag_rotate_y = str(d[0]) != "drop"
	p.particle_flag_align_y = str(d[0]) == "drop"   # 물·기름은 구르지 않고 날아가는 쪽으로 늘어진다
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.75, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	add_child(p)
	return p


## 한 변이 1m쯤인 작은 모양.
static func _mesh(kind: String) -> Mesh:
	match kind:
		"hex":
			var h := CylinderMesh.new()
			h.top_radius = 0.5
			h.bottom_radius = 0.5
			h.height = 0.28
			h.radial_segments = 6
			h.rings = 1
			return h
		"sheet":   # 찢긴 낱장·찌그러진 철판·깨진 기와(g1.3.959, 전에는 반듯한 네모)
			return _cut(PackedVector2Array([Vector2(-0.33, -0.50), Vector2(0.12, -0.46), Vector2(0.20, -0.36), Vector2(0.36, -0.40), Vector2(0.33, 0.08),
				Vector2(0.24, 0.18), Vector2(0.30, 0.44), Vector2(-0.02, 0.50), Vector2(-0.10, 0.38), Vector2(-0.36, 0.42), Vector2(-0.30, -0.06)]), 0.035)
		"flake":   # 재·이끼·포자 딱지
			return _cut(PackedVector2Array([Vector2(-0.30, -0.22), Vector2(-0.06, -0.46), Vector2(0.10, -0.30), Vector2(0.34, -0.28), Vector2(0.26, 0.04),
				Vector2(0.40, 0.26), Vector2(0.06, 0.30), Vector2(-0.08, 0.48), Vector2(-0.24, 0.20), Vector2(-0.42, 0.10)]), 0.05)
		"slab", "block":
			return _chunk(Vector3(1.0, 0.36, 0.72) if kind == "slab" else Vector3(1.0, 0.66, 0.80))
		"feather":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			TossFx.add_plume(st, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.5)), 1.0, 0.17, 0.16)
			return st.commit()
		"pane":   # 얇은 유리 조각. UV2가 세모의 자리라 깨진 모서리만 빛난다
			var pane := SurfaceTool.new()
			pane.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v: Array in [[Vector3(-0.28, 0, -0.5), Vector2(1, 0)], [Vector3(0.32, 0, -0.22), Vector2(0, 1)], [Vector3(-0.06, 0, 0.5), Vector2.ZERO]]:
				pane.set_normal(Vector3.UP)
				pane.set_uv2(v[1])
				pane.add_vertex(v[0])
			return pane.commit()
		"shard":
			return _splinter()
		"plank":
			return _cut(PackedVector2Array([Vector2(-0.09, -0.36), Vector2(-0.05, -0.50), Vector2(-0.01, -0.40), Vector2(0.03, -0.46), Vector2(0.08, -0.33),
				Vector2(0.10, 0.10), Vector2(0.08, 0.39), Vector2(0.05, 0.35), Vector2(0.01, 0.50), Vector2(-0.04, 0.37), Vector2(-0.08, 0.43), Vector2(-0.10, 0.05)]), 0.08)
		"link":
			var t := TorusMesh.new()
			t.inner_radius = 0.28
			t.outer_radius = 0.5
			t.rings = 8
			t.ring_segments = 5
			return t
		"cog":
			var teeth := PackedVector2Array()
			for i in 9:   # 이가 돋은 톱니. 둘은 부러졌다
				for q: Array in [[0.0, 0.36], [0.12, 0.38 if i in [2, 6] else 0.5], [0.42, 0.40 if i in [2, 6] else 0.5], [0.54, 0.36]]:
					teeth.append(Vector2.from_angle((float(i) + float(q[0])) * TAU / 9.0) * float(q[1]))
			return _cut(teeth, 0.16)
		"rope":
			return _frayed()
	return _spatter()


## 끊어진 밧줄 토막: 세 가닥이 꼬이고 양 끝은 풀려 벌어진다. 긴 쪽이 +Y.
static func _frayed() -> ArrayMesh:
	const RINGS := 9
	const SIDES := 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 3:
		var dot := func(i: int, k: int) -> Vector3:
			var v := float(i) / float(RINGS - 1)
			var loose := pow(absf(v * 2.0 - 1.0), 5.0)   # 끝에서만 벌어진다
			var a := TAU * float(strand) / 3.0 + v * TAU * 0.9
			var mid := Vector3(cos(a), 0.0, sin(a)) * (0.045 + 0.07 * loose) + Vector3(0.10 * sin(v * 2.6), v - 0.5, 0.0)
			var way := TAU * float(k) / float(SIDES)
			return mid + Vector3(cos(way), 0.0, sin(way)) * (0.050 - 0.036 * loose)
		for i in RINGS - 1:
			for k in SIDES:
				for q: Array in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
					st.set_smooth_group(0)
					st.add_vertex(dot.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()


## 튀는 물·기름 한 움큼(g1.3.976, 전에는 매끈한 구슬): 머리가 +Y로 앞서고 꼬리가 가늘어지며, 곁에 떨어져 나온 작은 방울이 따른다.
static func _spatter() -> ArrayMesh:
	const RINGS := 9
	const SIDES := 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [머리 자리, 길이, 굵기, 휘어짐]
	for d: Array in [[Vector3(0.0, 0.50, 0.0), 1.30, 0.125, 0.16], [Vector3(0.24, 0.16, 0.10), 0.70, 0.065, -0.12], [Vector3(-0.20, -0.06, -0.12), 0.42, 0.05, 0.10], [Vector3(0.05, -0.92, 0.04), 0.15, 0.045, 0.0]]:
		var dot := func(i: int, k: int) -> Vector3:
			var v := float(i) / float(RINGS - 1)
			var w := sin(PI * pow(v, 0.52)) * (1.0 - 0.25 * sin(v * 17.0) * v) * float(d[2])   # 앞이 둥글고, 꼬리는 잘록잘록 끊어지려 한다
			var way := TAU * float(k % SIDES) / float(SIDES)
			var lump := 1.0 + 0.22 * sin(way * 2.0 + v * 5.0)
			return (d[0] as Vector3) + Vector3(sin(v * 3.4) * float(d[3]), -v * float(d[1]), v * v * float(d[3]) * 0.7) + Vector3(cos(way), 0.0, sin(way)) * w * lump
		for i in RINGS - 1:
			for k in SIDES:
				for q: Array in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
					st.set_smooth_group(0)
					st.add_vertex(dot.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()


## 부러진 결정 한 토막: 다섯 모, 한쪽은 비스듬히 뾰족하고 다른 쪽은 부러졌다. UV = 옆면마다 0~1, COLOR.r = 맑기.
static func _splinter() -> ArrayMesh:
	const SIDES := 5
	var ring := func(y: float, r: float, slant: float) -> PackedVector3Array:
		var dots := PackedVector3Array()
		for k in SIDES:
			var way := TAU * (float(k) + 0.35 * sin(float(k) * 2.7)) / float(SIDES)
			dots.append(Vector3(cos(way) * r, y + cos(way) * slant, sin(way) * r * 0.72))
		return dots
	var rows := [ring.call(-0.50, 0.13, 0.10), ring.call(0.12, 0.20, 0.03), ring.call(0.34, 0.15, -0.12)]
	var tip := Vector3(0.07, 0.54, 0.02)
	var stump := Vector3(0.02, -0.42, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var put := func(p: Vector3, uv: Vector2) -> void:
		st.set_color(Color(clampf(0.75 + p.y * 0.5, 0.0, 1.0), 0, 0))
		st.set_uv(uv)
		st.add_vertex(p)
	for k in SIDES:
		var n := (k + 1) % SIDES
		for i in 2:
			for q: Array in [[i, k, Vector2(0, i * 0.5)], [i, n, Vector2(1, i * 0.5)], [i + 1, k, Vector2(0, i * 0.5 + 0.5)], [i, n, Vector2(1, i * 0.5)], [i + 1, n, Vector2(1, i * 0.5 + 0.5)], [i + 1, k, Vector2(0, i * 0.5 + 0.5)]]:
				put.call(rows[q[0]][q[1]], q[2])
		for q: Array in [[rows[2][k], Vector2(0, 0)], [rows[2][n], Vector2(1, 0)], [tip, Vector2(0.5, 1)], [rows[0][n], Vector2(1, 0)], [rows[0][k], Vector2(0, 0)], [stump, Vector2(0.5, 1)]]:
			put.call(q[0], q[1])
	st.generate_normals()
	return st.commit()


## 깨진 돌 한 조각: 모난 스무 면이 저마다 들고 나고, 한쪽은 쪼개져 납작하다.
static func _chunk(size: Vector3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(size)
	var g := (1.0 + sqrt(5.0)) * 0.5
	var dots := PackedVector3Array()
	for v: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
			Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		var p := v.normalized() * rng.randf_range(0.34, 0.74)
		p.x = minf(p.x, 0.30)
		dots.append(p * size)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i: int in [0, 5, 11, 0, 1, 5, 0, 7, 1, 0, 10, 7, 0, 11, 10, 1, 9, 5, 5, 4, 11, 11, 2, 10, 10, 6, 7, 7, 8, 1, 3, 4, 9, 3, 2, 4, 3, 6, 2, 3, 8, 6, 3, 9, 8, 4, 5, 9, 2, 11, 4, 6, 10, 2, 8, 7, 6, 9, 1, 8]:
		st.add_vertex(dots[i])
	st.generate_normals()
	return st.commit()


## 도려낸 꼴(xz)에 두께를 준다.
static func _cut(shape: PackedVector2Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(shape)
	for up: float in [0.5, -0.5]:
		st.set_normal(Vector3(0, signf(up), 0))
		for k in range(0, tri.size(), 3):
			var one := [shape[tri[k]], shape[tri[k + 1]], shape[tri[k + 2]]]
			if ((one[1] - one[0]) as Vector2).cross(one[2] - one[0]) * up < 0.0:
				one.reverse()
			for q: Vector2 in one:
				st.add_vertex(Vector3(q.x, thick * up, q.y))
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		st.set_normal(out)
		for q: Vector3 in [Vector3(a.x, 0.5, a.y), Vector3(a.x, -0.5, a.y), Vector3(b.x, 0.5, b.y), Vector3(b.x, 0.5, b.y), Vector3(a.x, -0.5, a.y), Vector3(b.x, -0.5, b.y)]:
			st.add_vertex(Vector3(q.x, q.y * thick, q.z))
	return st.commit()
