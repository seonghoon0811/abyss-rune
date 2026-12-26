class_name IceFloorView
extends Node3D
## 얼음 갇힌 저수조의 이름 있는 적이 바닥에 남기는 것(FoeRules rime·holes, g1.3.695). 규칙은 정하지 않는다.
##  서리 등 = 얼어붙은 고리(그 위로 뛰어내리면 저도 미끄러진다) · 얼음 낚는 자 = 뚫린 구멍과 거기 걸쳐 둔 낚싯대(곁에서 기술을 쓰면 입질로 안다)

const GLAZE := preload("res://src/view/shaders/rime_ring.gdshader")
const COLD := Color(0.62, 0.86, 1.0)
const FLOAT := Color(1.0, 0.42, 0.14)
const HOLE_R := 0.72

var _vfx: VfxKit
var _fx: CombatFx
var _rime: Node3D
var _holes := {}          ## 번호 → {node, bob, t}
static var _water: StandardMaterial3D
static var _wood: StandardMaterial3D
static var _ember: StandardMaterial3D


func setup(vfx: VfxKit, fx: CombatFx) -> void:
	_vfx = vfx
	_fx = fx


func freeze(at: Vector2, r0: float, r: float) -> void:
	thaw()
	_rime = Node3D.new()
	_rime.position = Vector3(at.x, 0.0, at.y)
	add_child(_rime)
	var glaze := ShaderMaterial.new()
	glaze.shader = GLAZE
	glaze.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	glaze.set_shader_parameter(&"wake", 0.0)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring(r0, r)
	ring.material_override = glaze
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rime.add_child(ring)
	for i in 15:   # 바깥 가장자리를 따라 들고일어난 얼음 조각. 고르게 서면 톱니처럼 보여 몰리고 비는 데를 둔다
		var a := TAU * i / 15.0 + 0.34 * sin(i * 5.3)
		_shard(_rime, Vector3(cos(a), 0.0, sin(a)) * (r - 0.35 * absf(sin(i * 2.7))), a, 0.30 + 0.34 * absf(sin(i * 3.9)), 0.9 + 0.35 * sin(i * 1.7), i)
	_rime.set_meta(&"glaze", glaze)
	create_tween().tween_property(glaze, ^"shader_parameter/wake", 1.0, 0.25)


func thaw() -> void:
	if is_instance_valid(_rime):
		var old := _rime
		var tw := create_tween()
		tw.tween_property(old.get_meta(&"glaze"), ^"shader_parameter/wake", 0.0, 0.6)
		tw.parallel().tween_property(old, ^"position:y", -0.35, 0.6)
		tw.tween_callback(old.queue_free)
	_rime = null


## 제가 얼린 바닥에 미끄러졌다: 고리가 깨지며 조각이 튄다.
func crash(at: Vector2) -> void:
	var p := Vector3(at.x, 0.2, at.y)
	_fx.shock(p, 2.6, 0.45, COLD)
	_vfx.sparks(p, Vector3.UP, COLD, 26, 5.0, 75.0, 0.6, 0.5, 10.0)


func dig(n: int, at: Vector2) -> void:
	var hole := Node3D.new()
	hole.position = Vector3(at.x, 0.0, at.y)
	hole.rotation.y = n * 1.7
	add_child(hole)
	_dress()
	_part(hole, _pool(HOLE_R, n), _water, Vector3(0.0, 0.035, 0.0))
	_part(hole, _crust(HOLE_R, n), CharacterModel.rime_mat(), Vector3.ZERO)
	for i in 5:   # 뚫리며 밀려난 얼음장: 한쪽에 몰려 비스듬히 얹힘
		var a := 0.5 + i * 0.62 + (2.1 if i > 2 else 0.0) + 0.3 * sin(n * 1.3 + i)
		_shard(hole, Vector3(cos(a), 0.0, sin(a)) * HOLE_R * (1.25 + 0.16 * float(i % 3)), a, 0.42 + 0.13 * float((i * 2 + n) % 3), 1.25, i + n)
	# 구멍에 걸쳐 둔 낚싯대: 막대 둘을 엇걸고 휘는 대 끝에 작은 등을 단다
	_stick(hole, Vector3(-1.15, 0.10, 0.12), Vector3(1.10, 0.16, -0.10), 0.034)
	_stick(hole, Vector3(-0.10, 0.17, -1.0), Vector3(0.14, 0.12, 1.05), 0.028)
	var bob := Node3D.new()
	bob.position = Vector3(0.02, 0.16, 0.0)
	hole.add_child(bob)
	_stick(bob, Vector3.ZERO, Vector3(0.05, 0.62, 0.0), 0.022)
	_stick(bob, Vector3(0.05, 0.62, 0.0), Vector3(0.26, 0.98, 0.0), 0.015)
	_stick(bob, Vector3(0.26, 0.98, 0.0), Vector3(0.30, 0.74, 0.0), 0.006)
	var glow := SphereMesh.new()
	glow.radius = 0.055
	glow.height = 0.13
	glow.radial_segments = 8
	glow.rings = 4
	_part(bob, glow, _ember, Vector3(0.30, 0.68, 0.0))
	_holes[n] = {"node": hole, "bob": bob, "t": 0.0}


func shut(n: int) -> void:
	if not _holes.has(n):
		return
	var hole := _holes[n]["node"] as Node3D
	_holes.erase(n)
	var tw := create_tween()
	tw.tween_property(hole, ^"scale", Vector3(0.05, 1.0, 0.05), 0.35)
	tw.tween_callback(hole.queue_free)


## 헛입질: 구멍에서 물이 솟는다.
func bite(at: Vector2) -> void:
	var p := Vector3(at.x, 0.15, at.y)
	_fx.shock(p, 1.8, 0.5, COLD)
	_vfx.sparks(p, Vector3.UP, Color(0.55, 0.74, 0.82), 24, 6.0, 30.0, 0.7, 0.6, 10.0)


func _process(delta: float) -> void:
	for h: Dictionary in _holes.values():
		h["t"] = float(h["t"]) + delta
		var t := float(h["t"])
		(h["bob"] as Node3D).rotation = Vector3(0.05 * sin(t * 1.3), 0.0, 0.07 * sin(t * 2.1) + 0.05 * sin(t * 5.7) * maxf(sin(t * 0.6), 0.0))   # 물살에 까딱인다


static func _dress() -> void:
	if _water != null:
		return
	_water = StandardMaterial3D.new()
	_water.albedo_color = Color(0.006, 0.022, 0.034)
	_water.roughness = 0.10
	_water.metallic_specular = 0.6
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = Color(0.17, 0.12, 0.08)
	_wood.roughness = 0.9
	_ember = StandardMaterial3D.new()
	_ember.albedo_color = Color(0.5, 0.2, 0.05)
	_ember.emission_enabled = true
	_ember.emission = FLOAT
	_ember.emission_energy_multiplier = 2.4


static func _part(to: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	to.add_child(m)
	return m


static func _stick(to: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.8
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 6
	c.rings = 1
	var m := _part(to, c, _wood, (a + b) * 0.5)
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


## 구멍 테의 들쭉날쭉한 정도(1 안팎).
static func _wob(a: float, n: int) -> float:
	return 1.0 + 0.09 * sin(a * 3.0 + n) + 0.06 * sin(a * 5.0 + n * 2.3) + 0.04 * sin(a * 11.0)


static func _pool(r: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a), 0.0, sin(a)) * r * _wob(a, n) * 1.04, Vector3(cos(b), 0.0, sin(b)) * r * _wob(b, n) * 1.04]:
			st.add_vertex(p)
	return st.commit()


## 구멍 둘레에 번진 서리: 안쪽 턱은 높고 바깥으로 갈수록 바닥에 스민다.
static func _crust(r: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 40
	for i in k + 1:
		var a := TAU * i / k
		var o := Vector3(cos(a), 0.0, sin(a))
		var far := 1.55 + 0.28 * sin(a * 4.0 + n * 1.9) + 0.16 * sin(a * 9.0 + n)
		for row: Array in [[0.98, 0.01], [1.03, 0.13 + 0.05 * sin(a * 7.0 + n)], [1.22, 0.08 + 0.03 * sin(a * 13.0)], [far, 0.008]]:
			st.set_uv(Vector2(float(row[0]) * r, a * r))
			st.add_vertex(o * r * _wob(a, n) * float(row[0]) + Vector3(0.0, row[1], 0.0))
	_weave(st, k, 4)
	st.generate_normals()
	return st.commit()


static func _weave(st: SurfaceTool, n: int, rows: int) -> void:
	for i in n:
		for j in rows - 1:
			var p := i * rows + j
			for q: int in [p, p + 1, p + rows, p + 1, p + rows + 1, p + rows]:
				st.add_index(q)


## 깨져 들린 얼음장 한 조각: 모서리 다섯이 제각각인 판을 바깥으로 뉘어 세운다.
static func _shard(to: Node3D, at: Vector3, yaw: float, size: float, lean: float, seed_n: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for i in 5:
		var a := TAU * i / 5.0 + 0.45 * sin(seed_n * 2.1 + i * 1.7)
		var d := size * (0.72 + 0.34 * sin(seed_n * 1.3 + i * 2.9))
		var p := Vector3(0.0, sin(a) * d * 1.15, cos(a) * d)
		top.append(p * 0.86 + Vector3(size * 0.11, 0.0, 0.0))
		low.append(p - Vector3(size * 0.09, 0.0, 0.0))
	for i in range(1, 4):
		for p: Vector3 in [top[0], top[i], top[i + 1], low[0], low[i + 1], low[i]]:
			st.add_vertex(p)
	for i in 5:
		var j := (i + 1) % 5
		for p: Vector3 in [top[i], low[i], top[j], top[j], low[i], low[j]]:
			st.add_vertex(p)
	st.generate_normals()
	var m := _part(to, st.commit(), CharacterModel.rime_mat(), at + Vector3(0.0, size * 0.22, 0.0))
	m.basis = Basis(Vector3.UP, -yaw) * Basis(Vector3.BACK, -lean)


## 얇게 언 고리: 안팎 가장자리가 들쭉날쭉하다.
static func _ring(r0: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	var rows := 5
	for i in n + 1:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0.0, sin(a))
		var wob := 0.16 * sin(a * 7.0) + 0.10 * sin(a * 17.0 + 1.3)
		for j in rows:
			var u := float(j) / (rows - 1)
			var rad := lerpf(r0 - 0.25 - wob * 0.6, r + 0.25 + wob, u)   # 바깥 띠는 서릿발이라 판정보다 조금 넓게 번진다
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u * (r - r0), a * r))
			st.set_color(Color(1.0, 1.0, 1.0, sin(PI * u)))
			st.add_vertex(o * rad + Vector3(0.0, 0.04, 0.0))
	_weave(st, n, rows)
	st.generate_normals()
	return st.commit()
