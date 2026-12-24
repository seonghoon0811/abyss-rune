class_name RuneHeart
extends Node3D
## 이름 있는 적의 몸에 박힌 룬 하나(g1.3.557). 흩어진 주황 조각 대신 이것 하나가 그 적의 힘이 나오는 자리다.
## 열두 룬은 빛이 같고 모양으로 갈린다. 모델 = assets/runes(이름은 룬 id). 자리 = balance named.foes.*.heart.

const SHADER: Shader = preload("res://src/view/shaders/rune_heart.gdshader")
const DIR := "res://assets/runes/%s.glb"
const IRON := ["iron", "metal", "steel", "alloy"]   ## 재질 이름에 이것이 들면 쇠로

static var _meshes: Dictionary = {}   ## 룬 id → 조각을 한 겹으로 합친 메시(재질마다 면 하나)
var _mats: Array[ShaderMaterial] = []
var _fall := -1.0
var _vel := Vector3.ZERO
var _floor := 0.0


func setup(rune: String, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(rune)
	for i in mi.mesh.get_surface_count():
		var nm := (mi.mesh as ArrayMesh).surface_get_name(i)
		var m := ShaderMaterial.new()
		m.shader = SHADER
		if IRON.any(func(k: String) -> bool: return nm.contains(k)):
			m.set_shader_parameter(&"base", Color(0.52, 0.51, 0.49))
			m.set_shader_parameter(&"metal", 0.6)
			m.set_shader_parameter(&"rough", 0.45)
		mi.set_surface_override_material(i, m)
		_mats.append(m)
	mi.scale = Vector3.ONE * size
	mi.set_meta(&"rune", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 룬의 빛이 남은 몫(1 켜짐 → 0 꺼짐)
func lit() -> float:
	return 1.0 - smoothstep(0.1, 1.1, _fall)


static var _ring: ArrayMesh


## 룬이 뚫고 나오며 뒤집힌 겉면 조각: 룬 둘레에 비스듬히 선 뾰족한 판 여덟. 안쪽 밑동만 룬 빛을 받는다(정점 색 R).
static func splinters(size: float) -> MeshInstance3D:
	if _ring == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / 8.0
			var out := Vector3(cos(a), sin(a), 0.0)
			var side := Vector3(-sin(a), cos(a), 0.0)
			var foot := out * rng.randf_range(0.86, 1.0) - Vector3.BACK * 0.25
			var tip := out * rng.randf_range(1.0, 1.3) + Vector3.BACK * rng.randf_range(0.1, 0.45) + side * rng.randf_range(-0.2, 0.2)
			var half := side * rng.randf_range(0.2, 0.42)
			var back := foot + out * rng.randf_range(0.22, 0.36)
			for f: Array in [[foot - half, foot + half, tip], [foot + half, back, tip], [back, foot - half, tip]]:
				st.set_normal(((f[2] as Vector3) - (f[0] as Vector3)).cross((f[1] as Vector3) - (f[0] as Vector3)).normalized())
				for v: Vector3 in f:
					st.set_color(Color(0.08 if v != tip and v != back and f[1] != back and f[0] != back else 0.0, 0.0, 0.0))
					st.add_vertex(v)
		_ring = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _ring
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"base", Color(0.21, 0.185, 0.165))
	m.set_shader_parameter(&"rough", 0.9)
	mi.material_override = m
	mi.scale = Vector3.ONE * size
	mi.set_meta(&"rune", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ready() -> void:   # setup에서 끄면 나무에 들 때 엔진이 다시 켠다
	set_process(_fall >= 0.0)


## 쓰러질 때: 몸에서 떨어져 나와 바닥에 박히고, 떨어지는 동안 핵이 꺼진다. to = 몸이 굳어 부서져도 남는 곳(EnemyView).
func drop(to: Node3D, floor_y: float) -> void:
	if _fall >= 0.0:
		return
	_fall = 0.0
	reparent(to)
	_floor = floor_y + 0.1
	_vel = global_basis.z.normalized() * 1.1 + Vector3.UP * 1.6
	set_process(true)


func _process(delta: float) -> void:
	_fall += delta
	for m in _mats:
		m.set_shader_parameter(&"step_now", 3.0 * (1.0 - smoothstep(0.1, 1.1, _fall)))
	if _vel == Vector3.ZERO:
		if _fall > 1.2:
			set_process(false)
		return
	_vel.y -= 12.0 * delta
	global_position += _vel * delta
	rotate_x(delta * 5.0)
	if global_position.y <= _floor:
		global_position.y = _floor
		_vel = Vector3(_vel.x * 0.4, -_vel.y * 0.25, _vel.z * 0.4) if _vel.y < -1.5 else Vector3.ZERO


static func _mesh(rune: String) -> ArrayMesh:
	if _meshes.has(rune):
		return _meshes[rune]
	var scene := (load(DIR % rune) as PackedScene).instantiate() as Node3D
	var tools := {}   # 재질 이름 → SurfaceTool
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := mi.transform
		var up := mi.get_parent()
		while up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			var nm := mat.resource_name if mat != null else ""
			if not tools.has(nm):
				tools[nm] = SurfaceTool.new()
			(tools[nm] as SurfaceTool).append_from(mi.mesh, i, xf)
	scene.free()
	var out := ArrayMesh.new()
	for nm: String in tools:
		(tools[nm] as SurfaceTool).commit(out)
		out.surface_set_name(out.get_surface_count() - 1, nm)
	_meshes[rune] = out
	return out
