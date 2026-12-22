class_name AbyssView
extends Node3D
## 대심연 모래의 왕국 시험 구간 그림(기획서 20 · 시트 12 「웅장한_자리」·「깊이_장면」). MapView가 theme "abyss"일 때 바닥·가장자리 대신 이것을 짓는다.
## 웅장함을 내는 법(기획서 20 「쿼터뷰에서 웅장함을 내는 법」):
##  ① 폭 3m로 좁혔다가 연다 ② 발밑으로 내려다보게 한다 ③ 카메라가 물러나도 끝이 안 보인다(도시가 화면의 몇 배)
##  ④ 40·120·300m 아래 세 겹 ⑤ 집채만 한 사슬 고리 곁에 사람 크기 의자 하나 ⑥ 창이 가까운 곳부터 켜진다(내가 끈 거리만 빼고)
## 도시는 집 모양 여덟 가지를 MultiMesh로 — 그리기 호출 수십, 창은 셰이더가 그린다(불빛 0개).

const STONE: Shader = preload("res://src/view/shaders/abyss_stone.gdshader")
const WINDOW: Shader = preload("res://src/view/shaders/abyss_window.gdshader")
const CITY: Shader = preload("res://src/view/shaders/abyss_city.gdshader")
const FALL: Shader = preload("res://src/view/shaders/abyss_fall.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")

const DOWN := Vector3(-0.7071, 0.0, -0.7071)        ## 화면 위쪽 = 수도가 열리는 쪽
const CHAIN_AT := Vector3(-14.6, 1.2, -35.2)        ## 첫 고리가 난간에 걸친 자리
const CORE := Vector3(-215.0, -300.0, -247.0)       ## 왕궁(도시 가운데)
const LOW := -14.0                                  ## 길 아래 지붕들이 선 높이
const GOLD := Color(1.0, 0.74, 0.44)
const WAVE_SPEED := 62.0                            ## 창이 켜지며 번지는 빠르기(m/s)
const BREATH_EVERY := 45.0                          ## 이 나라의 긴 박자(시트 12 지층_분위기)
const BREATH_TIME := 11.0

var map: MapDef
var kit: EnvKit
var vista := 0.0          ## 카메라가 물러난 정도(0~1) — 부드럽게 이은 값
var vista_zoom := 2.2
var vista_shift := Vector3.ZERO
var dusk := 0.0           ## 0 = 닫힌 문 앞(어둑함) → 1 = 발밑의 수도(노을)
var stilled := false      ## 모래가 멈춰 있나(소리 쪽도 이것을 본다)
var calm := 0.0           ## 화면 정보를 옅게 하는 정도(0~1)

var _mats: Array[ShaderMaterial] = []      ## 가까운 돌(밤 상자를 같이 받음)
var _city: ShaderMaterial
var _roofs: ShaderMaterial
var _falls: Array[ShaderMaterial] = []
var _dust: Array[CPUParticles3D] = []
var _windows: Array[Dictionary] = []       ## {mat, light, street, at, on, base}
var _off: Dictionary = {}                  ## 거리 id → 꺼진 뒤 지난 초
var _touch := Vector3.ZERO
var _t := 0.0
var _sand_t := 0.0
var _wave := -1.0                          ## 켜진 거리(m), -1 = 아직 굴을 안 나옴
var _still_t := -1.0
var _still_done := false
var _linger := 0.0
var _vista_raw := 0.0
var _breath_t := 0.0
var _fill: OmniLight3D
var _far: Array[Node3D] = []               ## 도시·사슬: 모래 물길에 들기 전엔 그리지 않는다(삼각형 90만)


func build(mv: MapView, m: MapDef) -> void:
	map = m
	kit = mv.kit
	_city = _city_mat()
	_roofs = _city_mat()
	_roofs.set_shader_parameter(&"alone", 1.0)
	_roofs.set_shader_parameter(&"dusk_top", Color(0.30, 0.33, 0.42))
	_roofs.set_shader_parameter(&"haze_k", 0.034)
	_roofs.set_shader_parameter(&"haze_low", Color(0.055, 0.060, 0.080))
	_build_gate()
	_build_stair()
	_build_court()
	_build_alley(mv)
	_build_well()
	_build_tunnel()
	_build_ledge()
	_build_roofs()
	var n0 := get_child_count()
	_build_city()
	_build_chain()
	for i in range(n0, get_child_count()):
		_far.append(get_child(i) as Node3D)
	_build_dust(mv)
	# 주인공 앞면 채움빛: 노을이 등 뒤(화면 위)에서만 와서 앞이 까맣게 묻힌다
	_fill = OmniLight3D.new()
	_fill.light_color = Color(0.80, 0.86, 1.0)
	_fill.light_energy = 0.9
	_fill.omni_range = 6.5
	_fill.omni_attenuation = 0.8
	_fill.light_specular = 0.35
	_fill.set_meta("softened", true)
	add_child(_fill)


# ------------------------------------------------------------------ 재질

func _city_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CITY
	m.set_shader_parameter(&"noise_rg", NOISE)
	m.set_shader_parameter(&"core", CORE + Vector3(0, 60, 0))
	m.set_shader_parameter(&"origin", CHAIN_AT)
	return m


func _stone(sand := 0.5, tint := Color(0.36, 0.34, 0.33), slab := 3.2, flow := 0.0, occ := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STONE
	m.set_shader_parameter(&"albedo_tex", kit._tex("stone_block", "diff"))
	m.set_shader_parameter(&"normal_tex", kit._tex("stone_block", "nor"))
	m.set_shader_parameter(&"noise_rg", NOISE)
	m.set_shader_parameter(&"sand_amount", sand)
	m.set_shader_parameter(&"stone_tint", tint)
	m.set_shader_parameter(&"slab", slab)
	m.set_shader_parameter(&"flow", flow)
	m.set_shader_parameter(&"occ_on", 1.0 if occ else 0.0)
	m.set_shader_parameter(&"night_box", [Vector4(-2, 4, 45, 24), Vector4(0, 0, 0, 0)])
	m.set_shader_parameter(&"night_k", PackedFloat32Array([0.0, 0.0]))
	_mats.append(m)
	return m


func _put(b: AbyssMesh, mat: Material, at := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.done()
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## 바닥 네모(1.5m 칸). 가장자리 칸은 모래가 더 쌓인다(꼭짓점 색 R).
func _floor(b: AbyssMesh, x0: float, z0: float, x1: float, z1: float, y := 0.0, walls := "") -> void:
	var nx := maxi(ceili((x1 - x0) / 1.5), 1)
	var nz := maxi(ceili((z1 - z0) / 1.5), 1)
	var f := func(i: int, j: int) -> Array:
		var p := Vector3(lerpf(x0, x1, float(i) / nx), y, lerpf(z0, z1, float(j) / nz))
		var d := 99.0
		if walls.contains("n"): d = minf(d, p.z - z0)
		if walls.contains("s"): d = minf(d, z1 - p.z)
		if walls.contains("w"): d = minf(d, p.x - x0)
		if walls.contains("e"): d = minf(d, x1 - p.x)
		return [p, Color(clampf(1.0 - d / 2.2, 0.0, 1.0), 1, 0)]
	for i in nx:
		for j in nz:
			var a: Array = f.call(i, j)
			var c: Array = f.call(i + 1, j)
			var d: Array = f.call(i + 1, j + 1)
			var e: Array = f.call(i, j + 1)
			b._face([a[0], c[0], d[0], e[0]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [a[1], c[1], d[1], e[1]], Vector3.UP)


## 창 하나: 합금 테 + 원반. street = 함께 꺼지는 거리("" = 안 꺼짐), lit = 켜져 있나, light = 불빛을 놓나.
func _window(at: Vector3, r: float, nr: Vector3, lit: bool, street := "", light := 0.0, energy := 1.5) -> void:
	var ring := AbyssMesh.new()
	var up := Vector3.UP
	var u := up.cross(nr).normalized()
	ring.tube(AbyssMesh.circle(at + nr * 0.05, r + 0.16, u, up, 40), 0.17, 6, nr, Color(0, 1, 0), -1, 1.0)
	_put(ring, _alloy())
	var m := ShaderMaterial.new()
	m.shader = WINDOW
	m.set_shader_parameter(&"noise_rg", NOISE)
	m.set_shader_parameter(&"on", 1.0 if lit else 0.0)
	m.set_shader_parameter(&"energy", energy)
	m.set_shader_parameter(&"seed", fmod(absf(at.x * 0.37 + at.y * 0.61), 1.0))
	var d := AbyssMesh.new()
	d.disc(at + nr * 0.03, r + 0.03, nr)
	_put(d, m, Vector3.ZERO, false)
	var l: OmniLight3D = null
	if lit and light > 0.0:
		l = OmniLight3D.new()
		l.position = at + nr * 1.0
		l.light_color = GOLD
		l.light_energy = light
		l.omni_range = 5.0 + r * 5.0
		l.omni_attenuation = 1.2
		l.set_meta("softened", true)   # 불이 아니다 — 횃불용 색·세기 보정을 받지 않는다
		add_child(l)
	if lit:
		_windows.append({"mat": m, "light": l, "street": street, "at": at, "base": light, "gain": 0.0})


var _alloy_mat: StandardMaterial3D
func _alloy() -> StandardMaterial3D:
	if _alloy_mat == null:
		_alloy_mat = StandardMaterial3D.new()
		_alloy_mat.albedo_color = Color(0.46, 0.41, 0.34)
		_alloy_mat.metallic = 0.55
		_alloy_mat.roughness = 0.42
	return _alloy_mat


# ------------------------------------------------------------------ 닫힌 문 앞

func _build_gate() -> void:
	var fl := AbyssMesh.new()
	_floor(fl, 38, 36, 54, 44, 0.0, "nw")
	_put(fl, _stone(0.42), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	b.box(Vector3(33.5, LOW, 32), Vector3(38, 13, 48), 0.25)                # 문이 난 벽
	b.box(Vector3(37.6, -0.5, 34.4), Vector3(39.0, 0.32, 35.95), 0.08)      # 벽 밑 턱
	b.box(Vector3(38, -1.2, 35.3), Vector3(50.2, 0.95, 36), 0.12, Color(1, 1, 0))   # 난간(도시 쪽)
	b.box(Vector3(53.8, -1.2, 35.3), Vector3(54.8, 0.95, 36), 0.12, Color(1, 1, 0))
	b.box(Vector3(54, -1.2, 36), Vector3(54.8, 0.6, 44.8), 0.12, Color(1, 1, 0))
	b.box(Vector3(38, -1.2, 44), Vector3(54, 0.6, 44.8), 0.12, Color(1, 1, 0))
	b.box(Vector3(38, LOW, 36.05), Vector3(54, -0.02, 43.95), 0.02)         # 길을 받친 둑
	for k in 3:                                                            # 문 곁 버팀 기둥
		b.box(Vector3(37.4, 0, 32.2 + k * 0.0), Vector3(38.9, 13, 33.6), 0.18)
	b.box(Vector3(37.4, 0, 46.2), Vector3(38.9, 13, 47.8), 0.18)
	_put(b, _stone(0.45, Color(0.30, 0.285, 0.28), 4.0))
	# 둥근 문: 지름 7.4m. 닫힌 두 짝 사이로 쉼터 불빛이 실처럼 남아 있다
	var c := Vector3(38.0, 3.55, 40.0)
	var g := AbyssMesh.new()
	g.tube(AbyssMesh.circle(c, 3.75, Vector3.BACK, Vector3.UP, 56), 0.34, 8, Vector3.RIGHT)
	g.tube(AbyssMesh.circle(c + Vector3(0.05, 0, 0), 2.55, Vector3.BACK, Vector3.UP, 48), 0.11, 6, Vector3.RIGHT)
	g.tube(AbyssMesh.circle(c + Vector3(0.05, 0, 0), 1.15, Vector3.BACK, Vector3.UP, 40), 0.16, 6, Vector3.RIGHT)
	for a in 12:
		var t := TAU * a / 12.0 + PI / 12.0
		var dir := Vector3(0, sin(t), cos(t))
		var p0 := c + dir * 2.72
		var p1 := c + dir * 3.35
		g.box(Vector3(37.98, minf(p0.y, p1.y) - 0.06, minf(p0.z, p1.z) - 0.06), Vector3(38.12, maxf(p0.y, p1.y) + 0.06, maxf(p0.z, p1.z) + 0.06), 0.03)
	_put(g, _alloy())
	var seam := AbyssMesh.new()
	seam.box(Vector3(38.0, 0.05, 39.965), Vector3(38.04, 7.0, 40.035), 0.005)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.72, 0.42) * 1.5
	_put(seam, sm, Vector3.ZERO, false)
	var l := OmniLight3D.new()
	l.position = Vector3(38.9, 1.4, 40)
	l.light_color = Color(1.0, 0.66, 0.36)
	l.light_energy = 0.9
	l.omni_range = 5.0
	l.set_meta("softened", true)
	add_child(l)


# ------------------------------------------------------------------ 담 사이 계단

func _build_stair() -> void:
	var fl := AbyssMesh.new()
	# 넓은 디딤판이 이어진 내리막(규칙은 평평하다 — 단은 낮은 턱으로만 보인다)
	_floor(fl, 50.5, 20.4, 53.5, 36.0, 0.0, "we")
	_put(fl, _stone(0.46, Color(0.34, 0.32, 0.31), 2.0), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	for i in 8:
		var z := 34.6 - i * 1.9
		b.box(Vector3(50.5, -0.05, z), Vector3(53.5, 0.035, z + 0.16), 0.03)
	b.box(Vector3(47.8, LOW, 20.4), Vector3(50.5, 9.0, 35.6), 0.2)              # 왼쪽 큰 담
	b.box(Vector3(50.3, 1.62, 20.6), Vector3(50.72, 1.84, 35.4), 0.09)          # 난간: 내 머리 높이(이 나라 사람의 허리)
	for i in 6:
		b.box(Vector3(50.35, 1.2, 21.6 + i * 2.6), Vector3(50.6, 1.7, 21.9 + i * 2.6), 0.05)
	b.box(Vector3(47.6, 6.6, 20.4), Vector3(51.0, 7.1, 35.6), 0.12)             # 담 위 띠
	b.box(Vector3(53.5, LOW, 20.4), Vector3(54.9, 0.95, 35.4), 0.14, Color(1, 1, 0))
	b.box(Vector3(50.5, LOW, 20.4), Vector3(53.5, -0.04, 36.0), 0.02)
	_put(b, _stone(0.4, Color(0.31, 0.295, 0.29), 3.6))


# ------------------------------------------------------------------ 모래가 그치는 마당

func _build_court() -> void:
	var fl := AbyssMesh.new()
	_floor(fl, 44, 8, 56, 20.5, 0.004, "nw")
	_put(fl, _stone(0.62), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	b.box(Vector3(42.0, LOW, 3.0), Vector3(58.0, 15.0, 8.0), 0.25)               # 안쪽 큰 벽
	b.box(Vector3(42.0, -1, 17.6), Vector3(44.0, 9.0, 20.6), 0.2)
	b.box(Vector3(56, LOW, 8), Vector3(56.9, 0.75, 21.2), 0.14, Color(1, 1, 0))
	b.box(Vector3(44, LOW, 20.5), Vector3(47.8, 0.75, 21.3), 0.14, Color(1, 1, 0))
	b.box(Vector3(54.9, LOW, 20.5), Vector3(56, 0.75, 21.3), 0.14, Color(1, 1, 0))
	b.box(Vector3(44, LOW, 8), Vector3(56, -0.02, 20.5), 0.02)
	for x: float in [44.6, 49.3, 54.0]:                                         # 벽 기둥
		b.box(Vector3(x, -0.2, 7.4), Vector3(x + 1.1, 15.0, 8.5), 0.2)
	b.box(Vector3(42.0, 4.9, 7.6), Vector3(58.0, 5.35, 8.3), 0.12)
	_put(b, _stone(0.5, Color(0.31, 0.295, 0.29), 4.0))
	for x: float in [47.5, 52.2]:
		_window(Vector3(x, 2.85, 8.0), 1.35, Vector3.BACK, false)
	# 골목 어귀의 선 고리: 이 나라의 빈 해. 그 속으로 걸어 들어간다
	var r := AbyssMesh.new()
	r.tube(AbyssMesh.circle(Vector3(44.0, 3.1, 14.0), 4.35, Vector3.BACK, Vector3.UP, 64), 0.55, 10, Vector3.RIGHT, Color(0, 1, 0), -1, 1.25)
	_put(r, _stone(0.25, Color(0.40, 0.375, 0.35), 5.0))
	# 벽 위에서 내리는 모래 두 줄기
	_fall(Vector3(50.0, 14.8, 8.45), 1.5, 14.8, Vector3.BACK)
	_fall(Vector3(55.4, 14.8, 8.65), 0.7, 14.8, Vector3.BACK)


func _fall(top: Vector3, wid: float, h: float, nr: Vector3, k := 0.55) -> void:
	var m := ShaderMaterial.new()
	m.shader = FALL
	m.set_shader_parameter(&"noise_rg", NOISE)
	m.set_shader_parameter(&"height", h)
	m.set_shader_parameter(&"strength", k)
	var u := Vector3.UP.cross(nr).normalized() * wid * 0.5
	var b := AbyssMesh.new()
	b._face([top - u, top + u, top + u + Vector3(0, -h, 0), top - u + Vector3(0, -h, 0)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE], nr)
	_put(b, m, Vector3.ZERO, false)
	_falls.append(m)


# ------------------------------------------------------------------ 첫 골목

func _build_alley(mv: MapView) -> void:
	var fl := AbyssMesh.new()
	_floor(fl, 15, 10.5, 44.5, 17.5, 0.0, "ns")
	_put(fl, _stone(0.5), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	b.box(Vector3(14.5, LOW, 5.0), Vector3(42.2, 17.0, 10.5), 0.25)
	b.box(Vector3(14.5, -0.3, 10.2), Vector3(44.0, 0.42, 10.95), 0.12, Color(1, 1, 0))   # 벽 밑 턱
	b.box(Vector3(14.5, 4.35, 10.1), Vector3(44.0, 4.75, 11.0), 0.12)                    # 층 띠
	b.box(Vector3(14.5, 9.6, 10.1), Vector3(44.0, 10.0, 11.0), 0.12)
	for x: float in [16.0, 21.4, 26.8, 39.4]:
		b.box(Vector3(x, -0.2, 9.9), Vector3(x + 1.0, 17.0, 11.2), 0.18)
	b.box(Vector3(15, LOW, 17.5), Vector3(47.8, 0.85, 18.3), 0.14, Color(1, 1, 0))       # 카메라 쪽 낮은 담
	b.box(Vector3(15, LOW, 10.5), Vector3(44.5, -0.02, 17.5), 0.02)
	# 창 곁 돌의자
	for x: float in [30.6, 35.4]:
		b.box(Vector3(x, 0.38, 10.75), Vector3(x + 2.1, 0.56, 11.6), 0.05)
		b.box(Vector3(x + 0.15, 0, 10.85), Vector3(x + 0.45, 0.4, 11.5), 0.04)
		b.box(Vector3(x + 1.65, 0, 10.85), Vector3(x + 1.95, 0.4, 11.5), 0.04)
	_put(b, _stone(0.42, Color(0.32, 0.305, 0.30), 3.6))
	# 집 문: 높이 4.1m, 문고리가 내 머리 위
	for x: float in [18.9, 24.3]:
		var d := AbyssMesh.new()
		d.box(Vector3(x - 1.05, 0.3, 10.45), Vector3(x + 1.05, 4.0, 10.62), 0.05)
		_put(d, _stone(0.0, Color(0.17, 0.15, 0.14), 9.0))
		var k := AbyssMesh.new()
		k.tube(AbyssMesh.circle(Vector3(x + 0.62, 2.35, 10.74), 0.2, Vector3.RIGHT, Vector3.UP, 20), 0.035, 6, Vector3.BACK)
		k.tube(AbyssMesh.circle(Vector3(x, 2.15, 10.62), 1.4, Vector3.RIGHT, Vector3.UP, 40), 0.05, 6, Vector3.BACK)
		_put(k, _alloy())
	# 손 닿는 창 하나와 위층 창들. 모두 「골목」에 딸려 함께 꺼진다
	_window(Vector3(34.0, 1.75, 10.55), 1.1, Vector3.BACK, true, "alley", 3.0, 1.7)
	_window(Vector3(29.6, 7.1, 10.55), 1.35, Vector3.BACK, true, "alley", 1.9)
	_window(Vector3(36.2, 7.1, 10.55), 1.35, Vector3.BACK, true, "alley", 1.9)
	_window(Vector3(19.0, 7.1, 10.55), 1.35, Vector3.BACK, false)
	_window(Vector3(24.4, 7.1, 10.55), 1.35, Vector3.BACK, true, "alley", 1.9)
	for x: float in [19.0, 24.4, 33.0]:
		_window(Vector3(x, 12.4, 10.55), 1.5, Vector3.BACK, false)
	# 돌의자에 벌써 앉아 자고 있는 세 사람(모래로 굳음)
	for q: Array in [[31.2, 11.55, 8.0], [32.1, 11.6, -14.0], [36.4, 11.55, 4.0]]:
		_sand_person(mv, "ash_huddle", Vector2(q[0], q[1] - 0.25), float(q[2]), 1.0)


func _sand_person(mv: MapView, model: String, at: Vector2, yaw: float, h: float) -> void:
	var p := mv._model_node(model, at, -1.0, h, deg_to_rad(yaw), 0.0)
	for c: Node in p.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = _sand_body()
	p.position.y += 0.55   # 돌의자 위
	add_child(p)


var _body_mat: ShaderMaterial
func _sand_body() -> ShaderMaterial:
	if _body_mat == null:
		_body_mat = _stone(0.55, Color(0.62, 0.48, 0.33), 60.0)
	return _body_mat


# ------------------------------------------------------------------ 우물가

func _build_well() -> void:
	var c := Vector3(8, 0, 14)
	var fl := AbyssMesh.new()
	fl.lathe([Vector2(9.0, 0.006), Vector2(6.6, 0.006), Vector2(4.4, 0.006), Vector2(2.2, 0.006)], 48, c)
	_put(fl, _stone(0.5, Color(0.36, 0.34, 0.33), 40.0), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	for r: float in [4.4, 6.6]:                       # 바닥에 새긴 둥근 홈의 턱
		b.lathe([Vector2(r + 0.09, 0.0), Vector2(r + 0.06, 0.045), Vector2(r - 0.06, 0.045), Vector2(r - 0.09, 0.0)], 64, c)
	b.lathe([Vector2(9.0, LOW), Vector2(9.0, -0.02)], 48, c)
	b.lathe([Vector2(2.35, 0), Vector2(2.35, 0.9), Vector2(2.2, 1.02), Vector2(1.75, 1.02), Vector2(1.65, 0.9), Vector2(1.65, 0.45)], 40, c)
	b.lathe([Vector2(1.65, 0.5), Vector2(0.0, 0.62)], 40, c)
	_put(b, _stone(0.5, Color(0.38, 0.36, 0.34), 3.0))
	var w := AbyssMesh.new()
	var wall := func(a0: float, a1: float, h: float, seg: int) -> void:
		var r0 := deg_to_rad(a0)
		var r1 := deg_to_rad(a1)
		w.lathe([Vector2(9.0, 0.0), Vector2(9.0, h)], seg, c, [], r0, r1, true)
		w.lathe([Vector2(9.0, h), Vector2(11.6, h)], seg, c, [], r0, r1, true)
		w.lathe([Vector2(8.62, 0.0), Vector2(8.62, 0.42), Vector2(9.0, 0.5)], seg, c, [], r0, r1, true)
		if h > 4.0:
			w.lathe([Vector2(9.0, 4.3), Vector2(8.6, 4.4), Vector2(8.6, 4.75), Vector2(9.0, 4.85)], seg, c, [], r0, r1, true)
		for e: float in [r0, r1]:
			var dd := Vector3(cos(e), 0, sin(e))
			var tn := Vector3(-sin(e), 0, cos(e)) * (-1.0 if e == r0 else 1.0)
			w._face([c + dd * 9.0, c + dd * 11.6, c + dd * 11.6 + Vector3(0, h, 0), c + dd * 9.0 + Vector3(0, h, 0)],
				[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Color(0, 1, 0), Color(0, 1, 0), Color(0, 1, 0), Color(0, 1, 0)], tn)
	wall.call(150.0, 246.0, 11.0, 26)
	wall.call(268.0, 332.0, 11.0, 18)
	_put(w, _stone(0.4, Color(0.32, 0.305, 0.30), 3.6))
	var low := AbyssMesh.new()
	low.lathe([Vector2(9.0, 0.0), Vector2(9.0, 0.8), Vector2(9.8, 0.8), Vector2(9.8, LOW)], 40, c, [], deg_to_rad(24.0), deg_to_rad(150.0), false)
	low.lathe([Vector2(9.0, 0.8), Vector2(9.0, 0.0)], 40, c, [], deg_to_rad(24.0), deg_to_rad(150.0), false)
	_put(low, _stone(0.5, Color(0.32, 0.305, 0.30), 3.6))
	for a: float in [188.0, 222.0, 290.0]:
		var t := deg_to_rad(a)
		var dir := Vector3(cos(t), 0, sin(t))
		_window(c + dir * 8.97 + Vector3(0, 7.2, 0), 1.25, -dir, a == 222.0, "alley", 1.8)


# ------------------------------------------------------------------ 모래 물길

func _build_tunnel() -> void:
	var fl := AbyssMesh.new()
	_floor(fl, 4.5, -23.0, 7.5, 6.0, 0.008, "we")
	_put(fl, _stone(0.86, Color(0.34, 0.32, 0.31), 2.4, 0.55), Vector3.ZERO, false)
	var b := AbyssMesh.new()
	b.box(Vector3(1.6, LOW - 16.0, -22.6), Vector3(4.5, 9.5, 4.6), 0.2)
	b.box(Vector3(7.5, LOW, -22.6), Vector3(9.3, 0.95, 4.6), 0.14)
	b.box(Vector3(4.5, LOW, -23.0), Vector3(7.5, -0.02, 6.0), 0.02)
	# 벽 허리의 띠와 집채만 한 것이 스친 쇳자국
	b.box(Vector3(4.4, 3.1, -22.4), Vector3(4.72, 3.35, 4.6), 0.06)
	_put(b, _stone(0.4, Color(0.29, 0.275, 0.27), 3.0))
	var s := AbyssMesh.new()
	for q: Array in [[-19.0, -2.5, 1.9], [-17.5, -4.0, 2.15], [-20.5, -6.0, 2.42]]:
		s.box(Vector3(4.46, float(q[2]) - 0.05, float(q[0])), Vector3(4.515, float(q[2]) + 0.05, float(q[1])), 0.02)
	_put(s, _stone(0.0, Color(0.08, 0.07, 0.07), 50.0))
	# 굴을 두른 갈비
	var ribs := AbyssMesh.new()
	for i in 5:
		var z := -1.5 - i * 5.0
		ribs.arch(Vector3(6.0, 2.4, z), 1.72, 2.2, 0.34, 0.0, PI, 18)
		ribs.box(Vector3(3.9, 0, z - 0.4), Vector3(4.6, 2.5, z + 0.4), 0.1)
		ribs.box(Vector3(7.5, 0, z - 0.4), Vector3(8.2, 2.5, z + 0.4), 0.1)
	_put(ribs, _stone(0.2, Color(0.36, 0.34, 0.32), 6.0))


# ------------------------------------------------------------------ 발밑의 수도: 내가 선 난간

func _build_ledge() -> void:
	var pts := PackedVector2Array()
	for a in map.areas:
		if a.id == "ledge":
			pts = a.pts
	var b := AbyssMesh.new()
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var t: Array = []
		for k in 3:
			var p := pts[idx[i + k]]
			t.append(Vector3(p.x, 0.0, p.y))
		var g: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
		for k: int in ([0, 1, 2] if g.y < 0.0 else [0, 2, 1]):
			b._v(t[k], Vector3.UP, Vector2.ZERO, Color(0.15, 1, 0))
	_put(b, _stone(0.60, Color(0.36, 0.34, 0.33), 3.2), Vector3.ZERO, false)
	# 부서진 가장자리: 어긋난 판돌이 허공으로 내밀었다
	var r := AbyssMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 812
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		var mid := (p + q) * 0.5
		if mid.y > -26.0 and mid.x > -6.0 and mid.x < 15.0:
			continue   # 굴 쪽은 벽에 닿아 있다
		var out := (mid - Vector2(3, -30)).normalized()
		var steps := maxi(roundi(p.distance_to(q) / 2.3), 1)
		for s in steps:
			var c := p.lerp(q, (s + 0.5) / steps) - out * 0.4
			var w := rng.randf_range(1.2, 2.0)
			var d := rng.randf_range(1.0, 2.1)
			var y := rng.randf_range(-0.16, -0.03)
			r.box(Vector3(c.x - w, y - 1.7, c.y - d), Vector3(c.x + w, y, c.y + d), 0.12, Color(0.4, 1, 0))
	_put(r, _stone(0.52, Color(0.36, 0.34, 0.33), 3.2))
	# 사람 크기의 의자 하나
	var h := AbyssMesh.new()
	var at := Vector3(1.6, 0, -34.4)
	for k: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
		h.box(at + Vector3(k.x - 0.03, 0, k.y - 0.03), at + Vector3(k.x + 0.03, 1.0 if k.y > 0.0 else 0.45, k.y + 0.03), 0.01)
	h.box(at + Vector3(-0.25, 0.43, -0.25), at + Vector3(0.25, 0.49, 0.25), 0.015)
	h.box(at + Vector3(-0.23, 0.62, 0.185), at + Vector3(0.23, 0.72, 0.215), 0.01)
	h.box(at + Vector3(-0.23, 0.84, 0.185), at + Vector3(0.23, 0.97, 0.215), 0.01)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.36, 0.24, 0.15)
	hm.roughness = 0.85
	_put(h, hm)


# ------------------------------------------------------------------ 집 모양(도시·지붕이 같이 씀)

## 반지름 1·높이 1이 아니라 미터로 지은 몸 여덟. 창 크기가 그대로 남게 크기 조절은 조금만(0.8~1.25) 한다.
func _houses() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var mk := func(f: Callable) -> void:
		var b := AbyssMesh.new()
		f.call(b)
		out.append(b.done())
	# 지붕 dish: 테를 두르고 속이 꺼진 그릇(해를 받던 마당) — 위에서 보는 화면이라 지붕이 곧 얼굴이다
	var dish := func(r: float, y: float, deep := 2.6) -> Array:
		return [Vector2(r, y), Vector2(r, y + 0.9), Vector2(r - 0.8, y + 0.9), Vector3(r - 0.9, y - deep * 0.35, 0.5), Vector3(r * 0.66, y - deep * 0.35, 0.8),
			Vector3(r * 0.65, y - deep * 0.7, 0.42), Vector3(r * 0.42, y - deep * 0.7, 0.7), Vector3(r * 0.41, y - deep, 0.36), Vector3(0, y - deep, 0.6)]
	# 0 두 층 둥근 집
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(9, 0), Vector2(9, 15), Vector2(9.7, 15.3), Vector2(9.7, 16.4), Vector3(8.9, 16.4, 0.9), Vector3(8.7, 15.6, 0.5), Vector3(6.6, 15.6, 0.35), Vector2(6.6, 24)] + dish.call(7.1, 24.3), 24, Vector3.ZERO, [0, 6]))
	# 1 넓고 낮은 고리 집(가운데가 빈 마당)
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(13, 0), Vector2(13, 9), Vector2(13.6, 9.3), Vector2(13.6, 10.2), Vector3(12.6, 10.2, 1), Vector3(12.4, 9.5, 0.6), Vector3(9.2, 9.5, 0.6), Vector2(9.0, 10.2), Vector2(8.4, 10.2), Vector3(8.0, 3.0, 0.25), Vector3(3.0, 2.4, 0.5), Vector2(2.6, 6.5), Vector2(0, 7.0)], 28, Vector3.ZERO, [0]))
	# 2 높은 탑: 층마다 조금씩 물러남
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(7, 0), Vector2(7, 22.5), Vector2(7.7, 22.8), Vector2(7.7, 23.6), Vector3(7.0, 23.0, 0.6), Vector3(5.2, 23.0, 0.4), Vector2(5.2, 45), Vector2(5.9, 45.3), Vector2(5.9, 46.2), Vector3(5.2, 45.6, 0.6), Vector3(3.4, 45.6, 0.4), Vector2(3.0, 62)] + dish.call(3.9, 63.0, 1.6), 20, Vector3.ZERO, [0, 5]))
	# 3 반달 집: 마당을 안은 반원
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(14, 0), Vector2(14, 12), Vector2(14.6, 12.3), Vector2(14.6, 13.2), Vector3(13.6, 13.2, 1), Vector3(13.4, 12.4, 0.55), Vector3(8.2, 12.4, 0.55), Vector2(8.0, 13.2), Vector2(7, 13.2)], 20, Vector3.ZERO, [0], 0.0, PI)
		b.lathe([Vector2(7, 0), Vector2(7, 13.2)], 14, Vector3.ZERO, [0], 0.0, PI, true)
		for sg: float in [-1.0, 1.0]:
			b.box(Vector3(10.5 * sg - 3.6, 0, -1.6), Vector3(10.5 * sg + 3.6, 17, 0.6), 0.4)
		b.lathe([Vector2(2.4, 0), Vector2(2.4, 5), Vector2(0, 5.6)], 14))
	# 4 겹 지붕 신전(해를 받던 그릇): 동심 단이 가운데로 솟는다
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(10.5, 0), Vector2(10.5, 7.5), Vector2(11.2, 7.8), Vector2(11.2, 8.7), Vector3(8.6, 8.7, 0.55), Vector2(8.6, 11.4), Vector2(8.9, 11.6), Vector3(6.4, 11.8, 0.55), Vector2(6.4, 14.6), Vector2(6.7, 14.8), Vector3(4.2, 15.0, 0.55), Vector2(4.2, 18.0)] + dish.call(4.5, 18.2, 1.8), 26, Vector3.ZERO, [0]))
	# 5 빈 해를 인 기둥
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(8, 0), Vector2(8, 3), Vector3(5, 3, 0.6), Vector2(4.6, 7.5), Vector2(3.2, 8.5), Vector2(2.4, 36), Vector2(3.4, 37), Vector2(0, 37.5)], 16)
		b.tube(AbyssMesh.circle(Vector3(0, 47, 0), 10.0, Vector3.RIGHT, Vector3.UP, 36), 1.25, 8, Vector3.BACK, Color(0, 1, 0), -1)
		b.tube(AbyssMesh.circle(Vector3(0, 47, 0), 7.6, Vector3.RIGHT, Vector3.UP, 32), 0.3, 5, Vector3.BACK, Color(0, 1, 1), -1))
	# 6 겹친 세 집
	mk.call(func(b: AbyssMesh) -> void:
		b.lathe([Vector2(6, 0), Vector2(6, 15)] + dish.call(6.5, 15.3, 2.0), 18, Vector3(-6, 0, 2), [0])
		b.lathe([Vector2(7, 0), Vector2(7, 22.5)] + dish.call(7.6, 22.8), 20, Vector3(5, 0, 0), [0])
		b.lathe([Vector2(5, 0), Vector2(5, 7.5)] + dish.call(5.5, 7.8, 1.6), 16, Vector3(-1, 0, 9), [0]))
	# 7 모래에 반쯤 묻힌 판
	mk.call(func(b: AbyssMesh) -> void:
		b.box(Vector3(-11, 0, -5), Vector3(11, 9, 5), 0.6, Color(1, 1, 0), 0.5)
		b.box(Vector3(-8, 9, -3.6), Vector3(8, 14, 3.6), 0.5, Color(0, 1, 0)))
	return out


func _scatter(meshes: Array[ArrayMesh], list: Array, mat: Material, node_name: String) -> void:
	var by: Dictionary = {}
	for e: Array in list:
		if not by.has(e[0]):
			by[e[0]] = []
		(by[e[0]] as Array).append(e)
	for k: int in by:
		var arr: Array = by[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[k]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i][1])
			mm.set_instance_custom_data(i, Color(arr[i][2], 0, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%d" % [node_name, k]
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ------------------------------------------------------------------ 길 아래 지붕들(닫힌 문 앞·골목에서 난간 너머로 보인다)

func _build_roofs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70
	var g := AbyssMesh.new()
	_floor(g, -13, -22.6, 96, 92, LOW - 8.0)
	_put(g, _roofs, Vector3.ZERO, false)
	var hs := _houses()
	var list: Array = []
	var x := -8.0
	while x < 92.0:
		var z := -14.0
		while z < 90.0:
			var p := Vector2(x + rng.randf_range(-3, 3), z + rng.randf_range(-3, 3))
			z += 15.0
			if _near_walk(p, 13.0):
				continue
			var k: int = [0, 1, 4, 6, 7, 3][rng.randi() % 6]
			var top := meshes_top(hs[k])
			var sc := rng.randf_range(0.8, 1.05)
			var want := rng.randf_range(-9.0, -2.5)          # 지붕 끝이 길보다 낮게
			list.append([k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, want - top * sc, p.y)), rng.randf()])
		x += 15.0
	_scatter(hs, list, _roofs, "Roof")
	# 난간 바로 너머, 창이 모두 꺼진 큰 집. 창 하나만 켜져 있다(메인 이야기 마지막에 켜진 그 창)
	var b := AbyssMesh.new()
	b.box(Vector3(20, LOW - 8.0, 22.5), Vector3(47.6, 6.5, 31.0), 0.4, Color(0, 1, 0), 0.4)
	for i in 6:
		b.box(Vector3(20.6 + i * 5.2, LOW - 8.0, 30.6), Vector3(21.7 + i * 5.2, 6.5, 31.7), 0.2)
	b.box(Vector3(20, -7.1, 30.7), Vector3(47.6, -6.6, 31.5), 0.12)
	_put(b, _stone(0.4, Color(0.30, 0.285, 0.28), 4.0))
	for i in 5:
		for y: float in [-4.2, -9.6]:
			var lit := i == 2 and y > -5.0
			_window(Vector3(23.7 + i * 5.2, y, 31.0), 1.3, Vector3.BACK, lit, "", 2.4 if lit else 0.0, 1.8)


static func meshes_top(m: ArrayMesh) -> float:
	return m.get_aabb().end.y


func _near_walk(p: Vector2, r: float) -> bool:
	for a in map.areas:
		if a.bbox.grow(r).has_point(p):
			return true
	return Rect2(14, 0, 34, 33).has_point(p)


# ------------------------------------------------------------------ 발밑의 수도

## 층층이 내려가는 고리 땅: [바깥 반지름, 높이]. 가운데로 갈수록 깊다(40 · 120 · 300m 아래 세 겹이 한눈에 든다).
const TERRACES := [[640.0, -30.0], [330.0, -44.0], [286.0, -82.0], [246.0, -122.0], [202.0, -176.0], [152.0, -236.0], [98.0, -300.0]]


func _build_city() -> void:
	var c := Vector3(CORE.x, 0, CORE.z)
	var ground := AbyssMesh.new()
	var prof: Array = [Vector2(0.01, -300.0)]
	for i in range(TERRACES.size() - 1, -1, -1):
		var r: float = TERRACES[i][0]
		var y: float = TERRACES[i][1]
		if i < TERRACES.size() - 1:
			prof.append(Vector2(TERRACES[i + 1][0] + 3.0, y))
		prof.append(Vector2(r, y))
	ground.lathe(prof, 120, c, [], 0.0, TAU, true)
	_put(ground, _city, Vector3.ZERO, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 100_0000
	var hs := _houses()
	var list: Array = []
	for i in TERRACES.size():
		var r_out: float = TERRACES[i][0]
		var r_in: float = TERRACES[i + 1][0] if i + 1 < TERRACES.size() else 46.0
		var y: float = TERRACES[i][1]
		var r := r_in + 13.0
		var row := 0
		while r < r_out - (6.0 if i > 0 else 0.0):
			var gap := 27.0 if i > 0 else 34.0
			var n := int(TAU * r / gap)
			for k in n:
				var a := TAU * (k + 0.5 * (row % 2)) / n + rng.randf_range(-0.12, 0.12) * gap / r
				# 가운데로 곧게 난 큰길 여덟: 집을 비운다
				if absf(fposmod(a + 0.2, TAU / 8.0) - TAU / 16.0) * r < 7.5:
					continue
				var p := c + Vector3(cos(a) * r, y, sin(a) * r)
				if p.x > -30.0 and p.z > -62.0:
					continue   # 내가 선 벼랑 자리
				if i == 0 and (p - c).normalized().dot(DOWN) < -0.86 and Vector2(p.x, p.z).distance_to(Vector2(CHAIN_AT.x, CHAIN_AT.z)) < 90.0:
					continue
				var pick := rng.randf()
				var kind := 0
				if pick < 0.24: kind = 0
				elif pick < 0.38: kind = 1
				elif pick < 0.50: kind = 2
				elif pick < 0.64: kind = 3
				elif pick < 0.76: kind = 4
				elif pick < 0.80: kind = 5
				elif pick < 0.93: kind = 6
				else: kind = 7
				var sc := rng.randf_range(0.82, 1.22)
				var sink := rng.randf_range(0.0, 5.0) if rng.randf() < 0.5 else 0.0
				# 모래에 기운 집이 드문드문
				var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.10) if rng.randf() < 0.2 else 0.0)
				list.append([kind, Transform3D(tilt * Basis(Vector3.UP, -a + PI * 0.5).scaled(Vector3.ONE * sc), p - Vector3(0, sink, 0)), rng.randf()])
			r += gap * rng.randf_range(0.92, 1.12)
			row += 1
	_scatter(hs, list, _city, "City")
	# 고리 땅의 옹벽마다 창이 난 회랑
	var walls := AbyssMesh.new()
	for i in range(1, TERRACES.size()):
		var r: float = TERRACES[i][0]
		var y0: float = TERRACES[i][1]
		var y1: float = TERRACES[i - 1][1]
		walls.lathe([Vector2(r + 1.5, y0), Vector2(r + 1.5, y1 - 2.0), Vector2(r - 1.0, y1 - 1.4), Vector2(r - 1.0, y1 + 1.2), Vector2(r + 2.2, y1 + 1.2)], 120, c, [0], 0.0, TAU, true)
	_put(walls, _city, Vector3.ZERO, false)
	# 왕궁: 일곱 층 고리 탑과, 그 위에 선 빈 해(지름 74m). 사슬이 꿰뚫고 내려간다
	var p := AbyssMesh.new()
	var pr: Array = []
	var wins: Array = []
	var r := 44.0
	var y := -300.0
	for i in 7:
		var h := 15.0 if i < 5 else 7.5
		wins.append(pr.size())
		pr.append(Vector2(r, y))
		y += h
		pr.append(Vector2(r, y))
		pr.append(Vector2(r + 1.8, y + 0.7))
		pr.append(Vector2(r + 1.8, y + 2.4))
		y += 2.4
		r -= 5.2
	pr.append(Vector2(0, y))
	p.lathe(pr, 56, c, wins)
	var side := Vector3(0.7071, 0, -0.7071)
	p.tube(AbyssMesh.circle(c + Vector3(0, y + 34.0, 0), 34.0, side, Vector3.UP, 72), 3.6, 8, DOWN, Color(0, 1, 0), 3, 0.8)
	p.tube(AbyssMesh.circle(c + Vector3(0, y + 34.0, 0), 26.5, side, Vector3.UP, 64), 0.9, 6, DOWN, Color(0, 1, 1), -1, 0.8)
	_put(p, _city, Vector3.ZERO, false)
	# 큰길 여덟: 가장자리에서 왕궁까지 단을 가로질러 곧게 내려간다. 난간이 옅게 빛나 가운데로 눈을 끈다
	var ways := AbyssMesh.new()
	for k in 8:
		var a := TAU / 8.0 * k - 0.2 + TAU / 16.0
		var dir := Vector3(cos(a), 0, sin(a))
		for i in range(1, TERRACES.size()):
			var r0: float = TERRACES[i][0]
			var r1: float = TERRACES[i + 1][0] if i + 1 < TERRACES.size() else 46.0
			var y0: float = float(TERRACES[i - 1][1]) + 1.4
			var y1: float = float(TERRACES[i][1]) + 1.4
			var foot := c + dir * (r0 - minf((y0 - y1) * 0.75, r0 - r1 - 4.0)) + Vector3(0, y1, 0)
			ways.beam(c + dir * (r0 + 3.0) + Vector3(0, y0, 0), foot, 9.0, 9.0)
			ways.beam(foot, c + dir * r1 + Vector3(0, y1, 0), 9.0, 3.0)
	_put(ways, _city, Vector3.ZERO, false)
	# 단 위에 선 큰 빈 해 셋(지름 50~70m): 문이었는지 시계였는지 아무도 모른다
	var suns := AbyssMesh.new()
	for q: Array in [[2.62, 306.0, -44.0, 33.0], [5.05, 222.0, -122.0, 27.0], [3.55, 176.0, -176.0, 24.0]]:
		var dir := Vector3(cos(float(q[0])), 0, sin(float(q[0])))
		var at := c + dir * float(q[1]) + Vector3(0, float(q[2]) + float(q[3]) * 0.86, 0)
		var tang := dir.cross(Vector3.UP).normalized()
		suns.tube(AbyssMesh.circle(at, q[3], tang, Vector3.UP, 72), 3.0, 10, dir)
		suns.tube(AbyssMesh.circle(at, float(q[3]) * 0.82, tang, Vector3.UP, 64), 0.5, 6, dir, Color(0, 1, 1))
	_put(suns, _city, Vector3.ZERO, false)
	# 하늘 없는 천장에서 도시로 내리는 모래 줄기: 세로선이 깊이를 읽게 한다
	for q: Array in [[-34.0, -78.0, 5.0], [-98.0, -62.0, 7.0], [-88.0, -168.0, 8.0], [-190.0, -120.0, 11.0], [-140.0, -262.0, 12.0], [-300.0, -200.0, 15.0], [-12.0, -150.0, 7.0]]:
		_fall(Vector3(q[0], 60.0, q[1]), q[2], 330.0, Vector3(0.7071, 0, 0.7071), 0.34)


# ------------------------------------------------------------------ 땅을 꿰뚫은 사슬

func _build_chain() -> void:
	var b := AbyssMesh.new()
	b.chain_link(16.0, 9.4, 1.3)
	var mesh := b.done()
	var end := Vector3(CORE.x, -196.0, CORE.z)
	var flat := Vector2(end.x - CHAIN_AT.x, end.z - CHAIN_AT.z).length()
	var along := Vector3(end.x - CHAIN_AT.x, 0.0, end.z - CHAIN_AT.z).normalized()
	var f := func(s: float) -> Vector3:
		# 늘어진 줄: 처음은 난간 위에 눕고, 곧 가파르게 떨어졌다가 왕궁 쪽에서 느슨해진다
		var k := clampf((s - 7.0) / (flat - 7.0), 0.0, 1.0)
		var y := lerpf(CHAIN_AT.y, end.y, 1.0 - pow(1.0 - k, 2.3))
		return Vector3(CHAIN_AT.x, y, CHAIN_AT.z) + along * s
	var list: Array = []
	var s := -1.0
	var i := 0
	while s < flat - 4.0 and i < 60:
		var p: Vector3 = f.call(s)
		var q: Vector3 = f.call(s + 1.0)
		var dir := (q - p).normalized()
		var bas := Basis.looking_at(dir, Vector3.UP)
		if i % 2 == 1:
			bas = bas * Basis(Vector3.FORWARD, PI * 0.5)
		list.append([0, Transform3D(bas, p), fmod(i * 0.37, 1.0)])
		# 줄을 따라 13.2m 나아간 자리
		var left := 13.2
		while left > 0.0:
			var a: Vector3 = f.call(s)
			s += 0.5
			left -= a.distance_to(f.call(s))
		i += 1
	var m := _city_mat()
	m.set_shader_parameter(&"stone_col", Color(0.33, 0.30, 0.285))
	m.set_shader_parameter(&"dusk_top", Color(0.42, 0.44, 0.52))
	m.set_shader_parameter(&"haze_k", 0.0024)
	_scatter([mesh] as Array[ArrayMesh], list, m, "Chain")
	_chain_mat = m


var _chain_mat: ShaderMaterial


# ------------------------------------------------------------------ 떠 있는 모래알

func _build_dust(mv: MapView) -> void:
	for q: Array in [[50.0, 14.0, 6.0, 90], [30.0, 14.0, 8.0, 60], [8.0, 14.0, 8.0, 50], [2.0, -31.0, 12.0, 90]]:
		var p := mv._motes(Vector3(q[0], 3.0, q[1]), q[2], q[3], Color(1.0, 0.78, 0.48))
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(q[2], 3.0, q[2])
		p.direction = Vector3.DOWN
		p.gravity = Vector3(0, -0.12, 0)
		p.initial_velocity_min = 0.15
		p.initial_velocity_max = 0.4
		p.lifetime = 9.0
		p.preprocess = 9.0
		add_child(p)
		_dust.append(p)


# ------------------------------------------------------------------ 한 프레임

## 창을 껐다(규칙이 알려 줌). at = 손댄 자리. instant = 다시 들어온 지도(이미 꺼져 있음).
func window_off(street: String, at: Vector2, instant := false) -> void:
	if _off.has(street):
		return
	_off[street] = 99.0 if instant else 0.0
	_touch = Vector3(at.x, 1.7, at.y)


func tick(pos: Vector3, moving: bool, fighting: bool, delta: float) -> void:
	_t += delta
	_fill.position = pos + Vector3(2.6, 3.4, 2.6)
	_tick_windows(delta)
	_tick_still(pos, delta)
	if not stilled:
		_sand_t += delta
	for m in _falls:
		m.set_shader_parameter(&"t_pos", _sand_t)
	# 굴에 들어서면 노을이 앞에서 스며든다
	var want := clampf((10.0 - pos.z) / 34.0, 0.0, 1.0) if pos.x < 12.0 else 0.0
	dusk = move_toward(dusk, want, delta * 0.5)
	for n in _far:
		n.visible = dusk > 0.0
	_tick_vista(pos, moving, fighting, delta)
	# 긴 박자
	_breath_t = fmod(_breath_t + delta, BREATH_EVERY)
	_city.set_shader_parameter(&"breath", clampf(_breath_t / BREATH_TIME, 0.0, 1.0) if _wave > 500.0 else 0.0)


func _tick_vista(pos: Vector3, moving: bool, fighting: bool, delta: float) -> void:
	var inside := false
	for mk in map.markers_of("vista"):
		var at := MapDef.marker_pos(mk)
		if Vector2(pos.x, pos.z).distance_to(at) <= float(mk.get("r", 8.0)):
			inside = true
			vista_zoom = float(mk.get("zoom", 2.2))
	if inside and _wave < 0.0:
		_wave = 0.0   # 처음 보는 순간부터 창이 켜지기 시작한다
	if _wave >= 0.0 and _wave < 900.0:
		_wave += WAVE_SPEED * delta
		_city.set_shader_parameter(&"wave_r", _wave)
		_chain_mat.set_shader_parameter(&"wave_r", _wave)
	# 서 있으면 다 물러나고, 걸으면 조금만, 싸우면 바로 돌아온다
	var goal := 0.0
	if inside and not fighting:
		_linger = _linger + delta if not moving else 0.0
		goal = 0.55 if moving else 1.0
	else:
		_linger = 0.0
	_vista_raw = move_toward(_vista_raw, goal, delta / (2.5 if goal > _vista_raw else 0.6))
	vista = smoothstep(0.0, 1.0, _vista_raw)
	vista_shift = DOWN * 9.0
	calm = vista


func _tick_still(pos: Vector3, delta: float) -> void:
	if not _still_done:
		for mk in map.markers_of("still"):
			if Vector2(pos.x, pos.z).distance_to(MapDef.marker_pos(mk)) <= float(mk.get("r", 5.0)):
				_still_done = true
				_still_t = float(mk.get("sec", 5.0))
	stilled = _still_t > 0.0
	if _still_t > 0.0:
		_still_t -= delta
	for p in _dust:
		p.speed_scale = 0.0 if stilled else 1.0


func _tick_windows(delta: float) -> void:
	var night := 0.0
	for s: String in _off:
		_off[s] = float(_off[s]) + delta
		night = maxf(night, smoothstep(0.4, 4.5, float(_off[s])))
		# 도시에서도 이 거리 하나는 켜지지 않는다(어두운 줄 = 내가 지나온 길)
		var dir := Vector2(-0.52, -0.85).normalized()
		_city.set_shader_parameter(&"dark_line", Vector4(dir.x, dir.y, 28.0, 1.0))
	for m in _mats:
		m.set_shader_parameter(&"night_k", PackedFloat32Array([night, 0.0]))
	for w in _windows:
		var on := 1.0
		if _off.has(w["street"]):
			# 손댄 창부터 꺼지고, 먼 창은 늦게 따라 꺼진다
			var late := (w["at"] as Vector3).distance_to(_touch) * 0.07
			on = 1.0 - smoothstep(0.0, 1.3, float(_off[w["street"]]) - late)
		(w["mat"] as ShaderMaterial).set_shader_parameter(&"on", on)
		var l: OmniLight3D = w["light"]
		if l != null:
			if float(w["gain"]) == 0.0:
				w["gain"] = 1.0
				w["base"] = l.light_energy   # 그리기 방식 보정(WorldView._fp_gain)이 끝난 세기
			l.light_energy = float(w["base"]) * on
