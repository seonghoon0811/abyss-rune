class_name PlateKit
extends Node3D
## 룬 판: 두께와 깊은 홈이 있는 쇠돌 판(방패·성문·성벽·빛칼·거신의 도끼날)을 만들고, 나타나 움직이다 부서지게 한다.
## 판 하나 = 메시 하나 + 셰이더 하나(fx_plate). 움직임은 t(초)를 받아 자리를 돌려주는 함수로 넘긴다.

const PLATE: Shader = preload("res://src/view/shaders/fx_plate.gdshader")
const SUN := Color(1.0, 0.56, 0.18)

static var _made: Dictionary = {}
var props: Array[Dictionary] = []
var _now := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 77


## 겉테 하나에서 안으로 줄여 가며 쌓은 판: [줄인 몫, 두께 몫, 홈, 모서리].
const RINGS := [[1.0, 0.0, 0.0, 0.6], [0.99, 0.62, 0.0, 1.0], [0.93, 1.0, 0.0, 0.5], [0.84, 1.0, 0.0, 0.3], [0.815, 0.55, 1.0, 0.0], [0.745, 0.55, 1.0, 0.0],
	[0.72, 0.92, 0.0, 0.7], [0.46, 1.12, 0.0, 0.2], [0.435, 0.6, 1.0, 0.0], [0.375, 0.6, 1.0, 0.0], [0.35, 1.2, 0.0, 0.8], [0.0, 1.45, 0.0, 0.3]]


static func _slab(st: SurfaceTool, line: PackedVector2Array, mid: Vector2, depth: float, tf := Transform3D.IDENTITY) -> void:
	var n := line.size()
	for s: float in [1.0, -1.0]:
		for j in RINGS.size() - 1:
			for i in n:
				var k := (i + 1) % n
				var q := [[j, i], [j, k], [j + 1, i], [j, k], [j + 1, k], [j + 1, i]]
				if s < 0.0:
					q.reverse()
				for c: Array in q:
					var rg: Array = RINGS[int(c[0])]
					var p := mid + (line[int(c[1])] - mid) * float(rg[0])
					st.set_color(Color(float(rg[2]), float(rg[3]), 0.0))
					st.add_vertex(tf * Vector3(p.x, p.y, s * depth * 0.5 * float(rg[1])))


static func _box(st: SurfaceTool, c: Vector3, h: Vector3) -> void:
	var line := PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	_slab(st, line, Vector2.ZERO, h.z * 2.0, Transform3D(Basis.IDENTITY, c))


## 이름난 꼴(한 번만 만든다). 앞 = +z, 위 = +y, 발은 y 0(방패·둥근 방패·칼은 가운데가 0).
static func mesh(kind: String) -> ArrayMesh:
	if _made.has(kind):
		return _made[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	match kind:
		"shield":   # 어깨가 넓고 아래로 모인 긴 방패(너비 1.5, 높이 2)
			_slab(st, PackedVector2Array([Vector2(0, -1.05), Vector2(0.36, -0.72), Vector2(0.62, -0.1), Vector2(0.75, 0.55), Vector2(0.5, 0.86), Vector2(0.16, 0.95),
				Vector2(0, 0.8), Vector2(-0.16, 0.95), Vector2(-0.5, 0.86), Vector2(-0.75, 0.55), Vector2(-0.62, -0.1), Vector2(-0.36, -0.72)]), Vector2(0, 0.12), 0.24)
		"disc":   # 톱날 돋은 둥근 방패(반지름 1)
			var l := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				l.append(Vector2(cos(a), sin(a)) * [1.0, 0.8, 0.84][i % 3])
			_slab(st, l, Vector2.ZERO, 0.26)
		"slab":   # 성벽 한 장(너비 1.6, 높이 1): 윗모서리가 깨져 비스듬하다
			_slab(st, PackedVector2Array([Vector2(-0.78, -0.1), Vector2(0.78, -0.1), Vector2(0.8, 0.82), Vector2(0.42, 1.0), Vector2(-0.3, 0.93), Vector2(-0.8, 0.76)]), Vector2(0, 0.45), 0.5)
		"gate":   # 성문: 두 기둥 사이 두 짝(너비 5, 높이 1)
			for s: float in [-1.0, 1.0]:
				_slab(st, PackedVector2Array([Vector2(s * 0.06, 0.0), Vector2(s * 1.02, 0.0), Vector2(s * 1.98, 0.0), Vector2(s * 1.98, 0.8), Vector2(s * 1.4, 0.9), Vector2(s * 0.06, 0.97)]) if s > 0.0
					else PackedVector2Array([Vector2(-0.06, 0.97), Vector2(-1.4, 0.9), Vector2(-1.98, 0.8), Vector2(-1.98, 0.0), Vector2(-1.02, 0.0), Vector2(-0.06, 0.0)]), Vector2(s * 1.0, 0.46), 0.34)
				_slab(st, PackedVector2Array([Vector2(-0.3, -0.1), Vector2(0.3, -0.1), Vector2(0.24, 1.05), Vector2(0.0, 1.2), Vector2(-0.24, 1.05)]), Vector2(0, 0.5), 0.75, Transform3D(Basis.IDENTITY, Vector3(s * 2.25, 0, 0)))
		"blade":   # 칼날(길이 1, +x로 찌름, 너비 0.2)
			_slab(st, PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.12, -0.1), Vector2(0.72, -0.075), Vector2(1.0, 0.0), Vector2(0.72, 0.075), Vector2(0.12, 0.1), Vector2(0.0, 0.05)]), Vector2(0.42, 0.0), 0.07)
		"axe":   # 도끼: 자루 끝이 0, +y로 길이 1, 날은 +x
			_box(st, Vector3(0, 0.45, 0), Vector3(0.022, 0.5, 0.024))
			_slab(st, PackedVector2Array([Vector2(0.03, 0.66), Vector2(0.2, 0.6), Vector2(0.36, 0.5), Vector2(0.44, 0.68), Vector2(0.45, 0.86), Vector2(0.38, 1.05), Vector2(0.2, 0.93), Vector2(0.03, 0.9)]), Vector2(0.2, 0.78), 0.1)
			_slab(st, PackedVector2Array([Vector2(-0.03, 0.88), Vector2(-0.2, 0.92), Vector2(-0.24, 0.78), Vector2(-0.2, 0.66), Vector2(-0.03, 0.7)]), Vector2(-0.12, 0.79), 0.13)
	st.generate_normals()
	_made[kind] = st.commit()
	return _made[kind]


## 앞을 보는 자리: face = 판의 앞(+z).
static func face(at: Vector3, d: Vector3, s := Vector3.ONE, up := Vector3.UP) -> Transform3D:
	var z := d.normalized()
	var x := up.cross(z).normalized()
	return Transform3D(Basis(x * s.x, z.cross(x) * s.y, z * s.z), at)


## 판 하나. move(t) = 그때 자리. up·out = 뭉쳐 드는 초·부서지는 초. delay 뒤에 나타난다. life < 0이면 끝낼 때까지(finish).
func add(kind: String, life: float, move: Callable, heat := 1.0, up := 0.08, out := 0.25, delay := 0.0, whole := 0.0, tint := SUN) -> Dictionary:
	var m := ShaderMaterial.new()
	m.shader = PLATE
	m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	m.set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)
	m.set_shader_parameter(&"seed", _rng.randf() * 5.0)
	m.set_shader_parameter(&"heat", heat)
	m.set_shader_parameter(&"whole", whole)
	m.set_shader_parameter(&"show", 0.0)
	m.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	var n := MeshInstance3D.new()
	n.mesh = mesh(kind)
	n.material_override = m
	n.visible = false
	if whole > 0.0:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var p := {"n": n, "m": m, "t": -delay, "life": life, "move": move, "up": up, "out": out, "heat": heat}
	props.append(p)
	return p


func finish(p: Dictionary, out := 0.3) -> void:
	if float(p["life"]) < 0.0:
		p["life"] = maxf(float(p["t"]), 0.0) + out
		p["out"] = out


func render(dt: float) -> void:
	_now += dt
	for i in range(props.size() - 1, -1, -1):
		var p := props[i]
		p["t"] = float(p["t"]) + dt
		var t := float(p["t"])
		var life := float(p["life"])
		var n := p["n"] as MeshInstance3D
		if life >= 0.0 and t >= life:
			n.queue_free()
			props.remove_at(i)
			continue
		n.visible = t >= 0.0
		if t < 0.0:
			continue
		n.global_transform = (p["move"] as Callable).call(t)
		var k := smoothstep(0.0, maxf(float(p["up"]), 0.001), t)
		if life >= 0.0:
			k *= 1.0 - smoothstep(life - float(p["out"]), life, t)
		var m := p["m"] as ShaderMaterial
		m.set_shader_parameter(&"show", k)
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"heat", float(p["heat"]) * (1.0 + 1.2 * exp(-t * 9.0)))


func clear_all() -> void:
	for p in props:
		(p["n"] as Node3D).queue_free()
	props.clear()
