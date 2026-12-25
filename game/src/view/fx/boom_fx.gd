class_name BoomFx
extends Node3D
## 터지는 순간의 뼈대: 땅이 먼저 갈라지고(vein) → 불의 껍질이 0.2초에 부풀며 실처럼 찢어지고(shell) → 돌이 솟구친다(chunk).
## 참고작(라스트 에포크 대장간 지기·운석, 로스트아크)의 폭발을 0.13초씩 끊어 보고 정한 차례다.
## 규칙 세계를 모른다 — 자리·크기·빛깔만 받는다(실험대 tests/fx_lab.gd --boom에서 게임 없이 볼 수 있게).

const SHELL: Shader = preload("res://src/view/shaders/fx_shell.gdshader")
const VEIN: Shader = preload("res://src/view/shaders/fx_vein.gdshader")
const CHUNK: Shader = preload("res://src/view/shaders/fx_chunk.gdshader")
const ARC: Shader = preload("res://src/view/shaders/fx_arc.gdshader")
const WEB: Texture2D = preload("res://assets/fx/veins.png")
const NOISE3: Texture3D = preload("res://assets/fx/noise3d.png")
const N_SHELL := 40
const N_VEIN := 24
const N_CHUNK := 260
const N_ARC := 32

var clock := 0.0
var rng := RandomNumberGenerator.new()
var _mm: Array[MultiMesh] = []
var _mat: Array[ShaderMaterial] = []
var _next := [0, 0, 0, 0]
## 속이 찬 불로 대신 그려 주는 함수(RuneFx._blaze). 그렸으면 true — 껍질은 가벼운 그리기에서만 쓴다(큰 껍질이 겹치면 무늬 입힌 판으로 보인다, 12-24).
var blaze := Callable()
var fissure := Callable()     ## 달아오른 금도 진짜로 꺼진 틈으로(PathFx._fissure). 납작한 그물 그림은 주황 나무뿌리로 보인다
var blaze_arc := Callable()   ## 칼 궤적의 불도 같은 까닭으로 속이 찬 불(RuneFx._blaze_arc)


func _init() -> void:
	rng.seed = 5


func build() -> void:
	var dome := SphereMesh.new()
	dome.radial_segments = 96
	dome.rings = 40
	dome.radius = 1.0
	dome.height = 2.0
	var flat := PlaneMesh.new()
	flat.size = Vector2(2, 2)
	_pool(VEIN, flat, N_VEIN, 56.0)
	_pool(SHELL, dome, N_SHELL, 62.0)
	_pool(CHUNK, rock_mesh(), N_CHUNK, 0.0)
	_pool(ARC, _band(), N_ARC, 61.0)
	_mat[0].set_shader_parameter(&"web", WEB)
	_mat[2].set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)


func _pool(sh: Shader, mesh: Mesh, n: int, order: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"noise3", NOISE3)
	_mat.append(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	_mm.append(mm)
	var mi := MultiMeshInstance3D.new()
	mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh == CHUNK else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
	mi.sorting_offset = order
	add_child(mi)
	clear(_mm.size() - 1)


func clear(k := -1) -> void:
	for p in _mm.size():
		if k < 0 or p == k:
			for i in _mm[p].instance_count:
				_mm[p].set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0.01), Vector3.ZERO), Vector3(0, -40, 0)))


func tick(now: float) -> void:
	clock = now
	for m in _mat:
		m.set_shader_parameter(&"clock", now)


func _put(p: int, x: Vector3, y: Vector3, z: Vector3, at: Vector3, c: Color, u: Color) -> void:
	var i: int = _next[p]
	_next[p] = (i + 1) % _mm[p].instance_count
	_mm[p].set_instance_transform(i, Transform3D(Basis(x, y, z), at))
	_mm[p].set_instance_color(i, c)
	_mm[p].set_instance_custom_data(i, u)


## 땅의 금. run = 끝까지 뻗는 초, life = 남아 있는 초, cool = 식는 빠르기.
func vein(at: Vector3, r: float, c: Color, run := 0.18, life := 4.0, power := 1.0, cool := 0.8, delay := 0.0) -> void:
	if fissure.is_valid() and bool(fissure.call(at, r, c, life, power, delay)):
		return
	var a := rng.randf() * TAU
	_put(0, Vector3(cos(a), 0, sin(a)) * r, Vector3(clock + delay, run, life), Vector3(rng.randi_range(0, 3), power, 0), Vector3(at.x, 0.05, at.z),
		Color(c.r, c.g, c.b, cool), Color(0, 0, 0, 0))


## 불의 껍질. tall = 높이 몫(1 = 반구), grain = 결 굵기(클수록 잘게), to = 쏠리는 쪽(수평), lean = 쏠림.
func shell(at: Vector3, r: float, c: Color, life := 0.5, swell := 0.22, power := 1.0, tall := 0.8, grain := 1.0, rim := 1.0, smoke := 0.4,
		to := Vector3.ZERO, lean := 0.0, delay := 0.0) -> void:
	# 속이 찬 것으로 그릴 빛깔: 불 · 황혼 불(+3) · 눈보라(+6). 번개 푸름만 껍질로 남는다
	var hue := 0.0 if c.r > c.b * 1.7 else (3.0 if c.r > c.g else (6.0 if c.r > 0.3 else -1.0))
	if maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) < 0.12:   # 빛깔이 거의 없는 바람: 눈구름이 아니라 땅에서 말려 오른 흙먼지
		hue = 9.0
	if r >= 0.5 and hue >= 0.0 and blaze.is_valid() and bool(blaze.call(at, r, power, tall, life, to, lean, smoke + hue, delay)):
		return
	_put(1, Vector3(r, tall, rng.randf() * TAU), Vector3(clock + delay, life, swell), Vector3(grain, rng.randf() * 9.0 + 1.0, lean), at,
		Color(c.r, c.g, c.b, power), Color(to.x, to.z, rim, smoke))


func chunk(at: Vector3, v: Vector3, size: float, life: float, c: Color, power := 1.0, delay := 0.0) -> void:
	var ax := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)).normalized() * rng.randf_range(4.0, 13.0)
	_put(2, v, Vector3(clock + delay, life, size), ax, at, Color(c.r, c.g, c.b, power), Color(rng.randf() * 20.0, rng.randf_range(-0.1, 0.8), 0, 0))


## 칼이 지나간 길. reach·inner = 바깥·안쪽 반지름, dir = 앞, arc = 도는 각(rad, 음수면 반대로), run = 베는 초, life = 남는 초.
func arc(at: Vector3, dir: Vector2, reach: float, inner: float, ang: float, c: Color, run := 0.12, life := 0.34, power := 1.0, fat := 0.35, tilt := 0.0, delay := 0.0) -> void:
	if reach > 2.0 and c.r > c.b * 2.4 and blaze_arc.is_valid() and bool(blaze_arc.call(at, dir, reach, ang, power, life, tilt, delay)):
		return
	_put(3, Vector3(reach, inner, fat), Vector3(clock + delay, run, life), Vector3(dir.angle() - ang * 0.5, ang, rng.randf() * 9.0), at,
		Color(c.r, c.g, c.b, power), Color(tilt, 0.0, dir.angle(), 1.0))


## 호를 따라 72마디, 가로 8마디 판.
static func _band() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 73:
		for j in 9:
			v.append(Vector3(i, j, 0))
			uv.append(Vector2(i / 72.0, j / 8.0))
			if i < 72 and j < 8:
				var b := i * 9 + j
				idx.append_array([b, b + 1, b + 9, b + 1, b + 10, b + 9])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## 터짐 한 번. r = 판정 반지름, k = 세기, to = 쏠리는 쪽(없으면 사방).
func burst(at: Vector3, r: float, c: Color, k := 1.0, to := Vector3.ZERO, rocks := true, delay := 0.0) -> void:
	var lean := 0.6 if to != Vector3.ZERO else 0.0
	vein(at, r * 1.15, c, 0.12, 3.4, 0.9, 1.9, delay)
	shell(at, r * 0.62, c, 0.3, 0.12, 1.7 * k, 1.15, 1.0, 0.3, 0.0, to, lean, delay)            # 속: 흰 덩이
	shell(at, r * 1.0, c, 0.52, 0.22, 1.0 * k, 0.78, 1.35, 0.9, 0.55, to, lean, delay + 0.02)   # 몸: 그물로 찢어지는 불
	shell(at, r * 1.22, c, 0.34, 0.26, 0.5 * k, 0.42, 1.9, 1.5, 0.0, to, lean * 0.6, delay + 0.03)   # 땅을 훑는 얇은 테
	if not rocks:
		return
	for i in int(9.0 + 5.0 * k):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		if to != Vector3.ZERO:
			d = (d * 0.6 + to).normalized()
		var big := i % 4 == 0
		chunk(at + d * rng.randf_range(0.15, 0.6) * r, d * rng.randf_range(1.2, 4.6) * sqrt(r) + Vector3(0, rng.randf_range(4.5, 9.5) * (0.8 if big else 1.0), 0),
			rng.randf_range(0.2, 0.34) if big else rng.randf_range(0.07, 0.17), rng.randf_range(1.5, 2.6), c, 0.8, delay + rng.randf_range(0.0, 0.05))


## 모난 돌 하나(반지름 1쯤): 스무 면을 흔들어 면마다 꺾이게.
static func rock_mesh() -> ArrayMesh:
	var g := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in v.size():
		v[i] = v[i].normalized() * r.randf_range(0.62, 1.12)
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(0, f.size(), 3):
		for k: int in [0, 2, 1]:
			st.add_vertex(v[f[i + k]])
	st.generate_normals()
	return st.commit()
