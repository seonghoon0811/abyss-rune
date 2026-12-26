class_name BlowFx
extends Node3D
## 보스가 몸으로 치는 힘(g1.3.473, 성훈 님 12-24 「지금도 별로야」): 휘두르기·물기·내지르기·내려찍기는 바닥의 붉은 표시만 크고
## 닿는 순간에는 작은 번쩍임뿐이라 보스가 때리는 것으로 안 읽혔다. 닿는 순간마다 셋을 얹는다:
##   ① 궤적   판정 넓이 그대로 공기를 가르고 지나가는 빛(부채꼴 · 한 바퀴 · 줄)
##   ② 파편   맞은 땅에서 뜯겨 나는 돌조각과 휘두른 쪽으로 밀려 나는 먼지
##   ③ 무게   보스 몸이 닿는 순간 아주 잠깐 박힌다(손맛 멈춤)
## 판정은 정하지 않는다. 색은 보스마다 하나(BodyFx.LOOK).

const ARC: Shader = preload("res://src/view/shaders/blow_arc.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const CHUNKS: PackedScene = preload("res://assets/fx/slab_chunks.glb")
const SLOTS := 8               ## 한꺼번에 떠 있는 궤적
const LIFE := 0.34             ## 지나간 자리가 식는 초
const SEG := Vector2i(36, 6)
const HOLD := {"slam": 0.11, "bite": 0.07, "swipe": 0.05, "rush": 0.05, "crack": 0.1, "void_slash": 0.05}   ## 몸이 박히는 초
const SHAKE := {"slam": 0.5, "bite": 0.25, "swipe": 0.26, "rush": 0.34, "crack": 0.45, "void_slash": 0.25}

var fx: CombatFx
var _stone: ShaderMaterial    ## 돌조각 재질(튀는 부스러기와 같은 결, 구른다)
var _arcs: Array[MeshInstance3D] = []
var _age: Array[float] = []
var _next := 0
var _rocks: Array[CPUParticles3D] = []
var _rock_next := 0


func _ready() -> void:
	var mesh := _grid()
	for i in SLOTS:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := ShaderMaterial.new()
		m.shader = ARC
		m.set_shader_parameter(&"noise_tex", NOISE)
		m.set_shader_parameter(&"life", LIFE)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-1.2, -1, -1.2), Vector3(2.4, 2, 2.4))
		mi.visible = false
		add_child(mi)
		_arcs.append(mi)
		_age.append(-1.0)
	var scene := CHUNKS.instantiate()
	var stones := scene.find_children("*", "MeshInstance3D", true, false)
	for i in 4:
		_rocks.append(_rock_node((stones[i % stones.size()] as MeshInstance3D).mesh))
	scene.free()


static func _grid() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in SEG.x + 1:
		for y in SEG.y + 1:
			st.set_uv(Vector2(float(x) / SEG.x, float(y) / SEG.y))
			st.add_vertex(Vector3(float(x) / SEG.x, 0.0, float(y) / SEG.y))
	for x in SEG.x:
		for y in SEG.y:
			var a := x * (SEG.y + 1) + y
			for k: int in [a, a + 1, a + SEG.y + 2, a, a + SEG.y + 2, a + SEG.y + 1]:
				st.add_index(k)
	return st.commit()


func _rock_node(mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	if _stone == null:
		_stone = SplatFx.grit_mat(Color(0.25, 0.235, 0.22), 0.95)
	p.material_override = _stone
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = 12
	p.lifetime = 0.85
	p.gravity = Vector3(0, -19, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var box := mesh.get_aabb().size
	var unit := 1.0 / maxf(maxf(box.x, box.y), maxf(box.z, 0.01))   # 한 변 1m로 맞춘 뒤 크기를 준다
	p.scale_amount_min = 0.1 * unit
	p.scale_amount_max = 0.34 * unit
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.75, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	add_child(p)
	return p


func warm_nodes() -> Array[Node]:
	return [_arcs[0], _rocks[0]]


## 몸으로 친 것이면 그린다. way = 휘두른 쪽(+1 왼 → 오른). 돌려주는 값 = 화면 흔들림(0 = 몸으로 친 것이 아님).
func strike(v: EnemyView, o: Dictionary, col: Color, way: float) -> float:
	var what := str(o.get("fx", "slam"))
	if not HOLD.has(what):
		return 0.0
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var fwd := Vector3(d.x, 0.0, d.y)
	var at := Vector3(c.x, 0.0, c.y)
	var high := clampf(0.42 * v.scale_k, 0.5, 1.1)
	match str(o["shape"]):
		"cone":
			var ln := float(o.get("length", 3.0))
			_arc(at + Vector3(0, high, 0), fwd, ln, deg_to_rad(float(o.get("angle", 90.0))), way, col, 0.1)
			_rock(at + fwd * ln * 0.72, fwd * 0.8 + Vector3.UP * 0.7, 0.5 + ln * 0.12, 6.5)
			_gust(at, fwd, ln, deg_to_rad(float(o.get("angle", 90.0))))
		"line":
			var length := float(o.get("length", 5.0))
			_bar(at + Vector3(0, high * 0.8, 0), fwd, length, float(o.get("width", 1.6)) * 1.25, col)
			for k in 2:
				_rock(at + fwd * length * (0.45 + 0.45 * float(k)), fwd + Vector3.UP * 0.8, float(o.get("width", 1.6)) * 0.4, 7.0)
			if fx.impact != null:
				fx.impact.scuff(at + fwd * length * 0.35, d, length * 0.55)
		"circle":
			var r := float(o.get("r", 2.5))
			if what in ["swipe", "void_slash"]:   # 몸을 돌려 둘레를 쓴다
				_arc(at + Vector3(0, high, 0), fwd, r, TAU, way, col, 0.2)
				for k in 3:
					var a := fwd.rotated(Vector3.UP, TAU * float(k) / 3.0)
					_rock(at + a * r * 0.75, a + Vector3.UP * 0.7, 0.8, 5.5)
			else:
				_rock(at, Vector3.UP, r * 0.45, 9.0, 75.0)
				_rock(at, Vector3.UP, r * 0.3, 6.0, 60.0)
	v.model.hitstop(float(HOLD[what]))
	return float(SHAKE[what])


func _slot(at: Vector3, fwd: Vector3, size: float, col: Color, sweep: float) -> ShaderMaterial:
	var i := _next
	_next = (_next + 1) % SLOTS
	var mi := _arcs[i]
	mi.transform = Transform3D(Basis(fwd, Vector3.UP, fwd.cross(Vector3.UP)).scaled(Vector3.ONE * size), at)
	mi.visible = true
	_age[i] = 0.0
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(&"tint", col)
	m.set_shader_parameter(&"sweep", sweep)
	m.set_shader_parameter(&"size", size)
	m.set_shader_parameter(&"t", 0.0)
	return m


func _arc(at: Vector3, fwd: Vector3, r: float, span: float, way: float, col: Color, sweep: float) -> void:
	var m := _slot(at, fwd, r * 1.04, col, sweep)
	m.set_shader_parameter(&"line", 0.0)
	m.set_shader_parameter(&"span", span)
	m.set_shader_parameter(&"way", way)
	m.set_shader_parameter(&"r_in", 0.42 if span < TAU - 0.1 else 0.5)
	m.set_shader_parameter(&"lean", 0.13 if span < TAU - 0.1 else 0.04)


func _bar(at: Vector3, fwd: Vector3, length: float, width: float, col: Color) -> void:
	var m := _slot(at, fwd, length * 1.05, col, 0.09)
	m.set_shader_parameter(&"line", 1.0)
	m.set_shader_parameter(&"wide", width / maxf(length, 0.5))


## 땅에서 뜯겨 나는 돌조각.
func _rock(at: Vector3, dir: Vector3, spread_r: float, speed: float, spread := 38.0) -> void:
	var p := _rocks[_rock_next]
	_rock_next = (_rock_next + 1) % _rocks.size()
	p.global_position = at + Vector3(0, 0.15, 0)
	p.emission_sphere_radius = maxf(spread_r, 0.2)
	p.direction = dir.normalized()
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.restart()


## 휘두른 끝을 따라 바깥으로 밀려 나는 먼지.
func _gust(at: Vector3, fwd: Vector3, ln: float, span: float) -> void:
	if fx.impact == null:
		return
	fx.impact.scuff(at, Vector2(fwd.x, fwd.z), ln * 0.85)
	for i in 5:
		var a := fwd.rotated(Vector3.UP, lerpf(-0.45, 0.45, float(i) / 4.0) * span)
		fx.impact.dust(at + a * ln * 0.82, 1, 0.3, 3.2, 1.3, 0.5, a)


func clear() -> void:
	for i in SLOTS:
		_age[i] = -1.0
		_arcs[i].visible = false


func tick(delta: float) -> void:
	for i in SLOTS:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		var m := _arcs[i].material_override as ShaderMaterial
		m.set_shader_parameter(&"t", _age[i])
		if _age[i] > LIFE + 0.22:
			_age[i] = -1.0
			_arcs[i].visible = false
