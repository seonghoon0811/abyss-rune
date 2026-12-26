class_name VfxKit
extends Node3D
## 이펙트 도구(g1.3.130 — 성훈 님 12-21 「이펙트가 그림 갖다 붙인 것 같다」「스킬의 멋·투사체·잔상·효과 광원을 보여 줘야」).
## 참고작 다섯(D4·POE2·로아·라스트 에포크·드래곤킨) 타격·투사체 화면을 우리 화면과 나란히 놓고 찾은 빠진 층:
##   ① 얇고 아주 밝은(HDR — 빛 번짐이 걸리는) 흰 핵 + 색 가장자리 — 우리 것은 1을 넘지 않는 평평한 더하기 판이라 번지지 않았다
##   ② 날아가는 것 뒤의 잔상 띠(점 알갱이가 아니라 이어진 띠, 꼬리로 갈수록 가늘고 부서짐)
##   ③ 맞은 순간 네 갈래 빛살 번쩍 + 속도 방향으로 늘어난 불티 줄(점 불티 X)
##   ④ 그 자리를 실제로 밝히는 짧은 빛(땅·몸에 비침)
## 이 노드는 그 네 가지를 풀(pool)로 돌려 쓴다 — 싸우는 동안 노드·재질을 새로 만들지 않는다(CombatFx와 같은 규칙).

const RIBBON_SHADER: Shader = preload("res://src/view/shaders/fx_ribbon.gdshader")
const STREAK_SHADER: Shader = preload("res://src/view/shaders/fx_streak.gdshader")
const STAR_SHADER: Shader = preload("res://src/view/shaders/fx_star.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const N_RIBBON := 32
const N_SPARK := 10
const N_STAR := 12
const N_LIGHT := 6

var camera: Camera3D
var flame: Callable   ## (from, to, 색, 너비, 초) → 대신 그렸으면 true
var quality := 1   ## 0 = 가벼운 그래픽(불티 절반·빛 없음)

var _rib: Array[MeshInstance3D] = []
var _rib_pts: Array = []        ## 칸마다 [[위치, 시각], ...]
var _rib_live: Array[bool] = []  ## 아직 점을 더하는 중
var _rib_c: Array[Color] = []
var _rib_w: Array[float] = []
var _rib_life: Array[float] = []
var _rib_used: Array[bool] = []
var _rib_beam: Array[bool] = []  ## 한꺼번에 선 빛 줄기(beam)
var _sparks: Array[CPUParticles3D] = []
var _star: Array[MeshInstance3D] = []
var _star_t: Array[float] = []
var _star_life: Array[float] = []
var _lights: Array[OmniLight3D] = []
var _light_t: Array[float] = []
var _light_life: Array[float] = []
var _light_e: Array[float] = []
var _next := {}
var _now := 0.0


func _ready() -> void:
	var rm := ShaderMaterial.new()
	rm.shader = RIBBON_SHADER
	rm.set_shader_parameter(&"noise_tex", NOISE)
	for i in N_RIBBON:
		var mi := MeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
		mi.mesh = ImmediateMesh.new()
		mi.material_override = rm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 64.0
		add_child(mi)
		_rib.append(mi)
		_rib_pts.append([])
		_rib_live.append(false)
		_rib_c.append(Color.WHITE)
		_rib_w.append(0.2)
		_rib_life.append(0.3)
		_rib_used.append(false)
		_rib_beam.append(false)
	var sm := ShaderMaterial.new()
	sm.shader = STREAK_SHADER
	var cross := _cross_mesh()
	cross.surface_set_material(0, sm)
	for i in N_SPARK:
		var p := CPUParticles3D.new()
		p.layers = CharacterModel.ACTOR_LAYER
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.local_coords = false
		p.mesh = cross
		p.particle_flag_align_y = true
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.damping_min = 3.0
		p.damping_max = 7.0
		add_child(p)
		_sparks.append(p)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	for i in N_STAR:
		var mi := MeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = STAR_SHADER
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_star.append(mi)
		_star_t.append(-1.0)
		_star_life.append(0.12)
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.visible = false
		l.omni_attenuation = 1.6
		add_child(l)
		_lights.append(l)
		_light_t.append(-1.0)
		_light_life.append(0.2)
		_light_e.append(1.0)


## 셰이더 미리 그리기용 견본(ShaderWarmup).
func warm_nodes() -> Array[Node]:
	var out: Array[Node] = [_rib[0], _sparks[0], _star[0]]
	return out


## 속도 축(+Y)을 공유하는 십자 판 두 장(길이 1, 폭 0.06 — 입자 크기로 늘림).
func _cross_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var w := ax * 0.062   # 머리카락 같은 흰 줄로 보이지 않게 짧고 도톰한 쇳불 조각
		var quad := [[-w + Vector3(0, -0.27, 0), Vector2(0, 0)], [w + Vector3(0, -0.27, 0), Vector2(1, 0)],
			[w + Vector3(0, 0.27, 0), Vector2(1, 1)], [-w + Vector3(0, 0.27, 0), Vector2(0, 1)]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	return st.commit()


func _take(pool: String, n: int) -> int:
	var i := int(_next.get(pool, 0))
	_next[pool] = (i + 1) % n
	return i


# ------------------------------------------------------------------ 잔상 띠

## 새 띠를 연다. color.a = 세기(1 = 보통, 2~3 = 큰 기술). width = 머리 폭(m), life = 점 하나가 사라지는 초.
func ribbon_begin(color: Color, width: float, life: float) -> int:
	var best := -1
	for k in N_RIBBON:
		var i := (int(_next.get("rib", 0)) + k) % N_RIBBON
		if not _rib_used[i]:
			best = i
			break
	if best < 0:
		best = _take("rib", N_RIBBON)
	_next["rib"] = (best + 1) % N_RIBBON
	_rib_used[best] = true
	_rib_live[best] = true
	_rib_beam[best] = false
	_rib_pts[best] = []
	_rib_c[best] = color
	_rib_w[best] = width
	_rib_life[best] = life
	_rib[best].visible = true
	return best


func ribbon_add(id: int, at: Vector3) -> void:
	if id < 0 or not _rib_live[id]:
		return
	var pts: Array = _rib_pts[id]
	if not pts.is_empty() and (pts[-1][0] as Vector3).distance_squared_to(at) < 0.0009:
		pts[-1] = [at, _now]   # 거의 안 움직임 — 머리만 새로
		return
	pts.append([at, _now])
	if pts.size() > 48:
		pts.pop_front()


## 점 더하기를 멈춘다(남은 띠는 제 수명대로 사라짐).
func ribbon_end(id: int) -> void:
	if id >= 0:
		_rib_live[id] = false


func _draw_ribbon(i: int) -> void:
	var im := _rib[i].mesh as ImmediateMesh
	im.clear_surfaces()
	var pts: Array = _rib_pts[i]
	var life := _rib_life[i]
	while not pts.is_empty() and _now - float(pts[0][1]) > life:
		pts.pop_front()
	if pts.size() < 2:
		if not _rib_live[i] and pts.is_empty():
			_rib_used[i] = false
			_rib[i].visible = false
		return
	var cam_pos := camera.global_position if camera != null else Vector3(0, 30, 20)
	var c := _rib_c[i]
	var w := _rib_w[i]
	if not _rib_live[i] and life >= 0.3 and _rib_beam[i]:   # 오래 서 있는 빛 기둥은 0.08초에 걸쳐 굵어진다(한 프레임에 불쑥 X)
		w *= smoothstep(-0.02, 0.08, _now - float(pts[0][1]))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := pts.size()
	var whole := 0.0
	for k in range(1, n):
		whole += (pts[k][0] as Vector3).distance_to(pts[k - 1][0])
	var run := 0.0
	for k in range(n - 1, -1, -1):   # 머리(마지막 점)부터
		var p: Vector3 = pts[k][0]
		var age := clampf((_now - float(pts[k][1])) / life, 0.0, 1.0)
		var tan: Vector3 = (pts[mini(k + 1, n - 1)][0] as Vector3) - (pts[maxi(k - 1, 0)][0] as Vector3)
		if tan.length_squared() < 1e-8:
			tan = Vector3.RIGHT
		var side := tan.cross(cam_pos - p).normalized() * w * 0.5
		if k < n - 1:
			run += p.distance_to(pts[k + 1][0])
		var u2 := Vector2(run, run / maxf(whole, 0.01))
		im.surface_set_color(c)
		im.surface_set_uv2(u2)
		im.surface_set_uv(Vector2(age, 0.0))
		im.surface_add_vertex(p - side)
		im.surface_set_color(c)
		im.surface_set_uv2(u2)
		im.surface_set_uv(Vector2(age, 1.0))
		im.surface_add_vertex(p + side)
	im.surface_end()


# ------------------------------------------------------------------ 불티 줄 · 번쩍 · 빛

## 불티 줄: at에서 dir 쪽(spread° 안)으로 n개. color는 HDR(1 넘게) 가능. length = 줄 길이(m).
func sparks(at: Vector3, dir: Vector3, color: Color, n: int, speed: float, spread := 50.0, length := 0.45, life := 0.28, gravity := 9.0) -> void:
	var i := _take("spark", N_SPARK)
	var p := _sparks[i]
	p.position = at
	p.amount = maxi(1, n if quality > 0 else n / 2)
	p.lifetime = life
	p.direction = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = length * 0.35
	p.scale_amount_max = length
	var g := Gradient.new()
	g.set_color(0, Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, 1.0))
	g.set_color(1, Color(color.r, color.g * 0.6, color.b * 0.4, 0.0))
	p.color_ramp = g
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = sc
	p.restart()


## 네 갈래 빛살 번쩍(size m, life 초).
func star(at: Vector3, color: Color, size := 1.4, life := 0.12, energy := 4.0) -> void:
	var i := _take("star", N_STAR)
	var mi := _star[i]
	mi.position = at
	mi.scale = Vector3(size, size, 1)
	mi.visible = true
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"energy", energy)
	m.set_shader_parameter(&"spin", randf_range(-0.3, 0.3))
	m.set_shader_parameter(&"t", 0.0)
	_star_t[i] = 0.0
	_star_life[i] = life


## 그 자리를 실제로 밝히는 짧은 빛(땅·몸에 비친다).
func light(at: Vector3, color: Color, energy: float, rng: float, life: float) -> void:
	if quality <= 0:
		return
	var i := _take("light", N_LIGHT)
	var l := _lights[i]
	l.position = at
	l.light_color = color
	l.omni_range = rng
	l.light_energy = energy
	l.visible = true
	_light_t[i] = 0.0
	_light_life[i] = life
	_light_e[i] = energy


## 빛 줄기 하나(from → to, 한꺼번에 나타나 life초에 사라짐): 하늘에서 내리꽂는 빛·솟는 기둥·관통선.
## color.a = 세기(2~3이면 심이 하얗게 탄다). 띠 하나를 쓰고 곧 닫는다.
## 땅에서 곧게 선 더운 빛 줄기는 그린 막대로 보인다 → flame이 있으면 속이 찬 불길로 바꿔 그린다(RuneFx._blaze_beam).
func beam(from: Vector3, to: Vector3, color: Color, width: float, life: float) -> void:
	if flame.is_valid() and bool(flame.call(from, to, color, width, life)):
		return
	var id := ribbon_begin(color, width, life)
	var n := maxi(2, int(from.distance_to(to) / 0.8))
	for k in n + 1:
		ribbon_add(id, from.lerp(to, float(k) / float(n)))
	ribbon_end(id)
	_rib_beam[id] = true


## 들린 호 하나(from → to, 가운데가 lift m 솟음): 불길이 댕겨 건너가는 줄·튀는 사슬.
func arc(from: Vector3, to: Vector3, color: Color, width: float, life: float, lift := 1.5) -> void:
	var id := ribbon_begin(color, width, life)
	var n := maxi(6, int(from.distance_to(to) / 0.5))
	for k in n + 1:
		var f := float(k) / float(n)
		ribbon_add(id, from.lerp(to, f) + Vector3(0, lift * 4.0 * f * (1.0 - f), 0))
	ribbon_end(id)


## 땅에서 사방으로 튀는 불티 고리(큰 폭발).
func ring_burst(at: Vector3, color: Color, n: int, speed: float) -> void:
	sparks(at + Vector3(0, 0.2, 0), Vector3.UP, color, n, speed, 88.0, 0.7, 0.45, 14.0)


## 타격 한 번(모든 직업 공통 묶음): 번쩍 + 불티 줄 + 빛. big = 치명타·마지막 타·큰 기술.
func impact(at: Vector3, dir: Vector3, color: Color, big := false) -> void:
	var busy := false   # 여러 번 치는 기술(화살비·장판): 같은 몸에 번쩍임을 겹치면 하얀 별이 붙어 있는 것처럼 보인다
	for i in N_STAR:
		if _star_t[i] >= 0.0 and _star[i].position.distance_squared_to(at) < 0.6:
			busy = true
	if not busy:
		star(at, color, 1.5 if big else 1.0, 0.11 if big else 0.09, 3.6 if big else 3.0)
	sparks(at, dir + Vector3(0, 0.35, 0), color, (22 if big else 12) if not busy else 6, 11.0 if big else 8.0, 60.0, 0.6 if big else 0.42, 0.3)
	light(at + Vector3(0, 0.3, 0), color, 3.2 if big else 1.8, 5.0 if big else 3.5, 0.16 if big else 0.1)


func clear_all() -> void:
	for i in N_RIBBON:
		_rib_pts[i] = []
		_rib_live[i] = false
		_rib_used[i] = false
		(_rib[i].mesh as ImmediateMesh).clear_surfaces()
		_rib[i].visible = false
	for i in N_STAR:
		_star_t[i] = -1.0
		_star[i].visible = false
	for i in N_LIGHT:
		_light_t[i] = -1.0
		_lights[i].visible = false


func _process(delta: float) -> void:
	_now += delta
	if camera == null:
		camera = get_viewport().get_camera_3d()
	for i in N_RIBBON:
		if _rib_used[i]:
			_draw_ribbon(i)
	for i in N_STAR:
		if _star_t[i] < 0.0:
			continue
		_star_t[i] += delta
		var k := _star_t[i] / _star_life[i]
		if k >= 1.0:
			_star_t[i] = -1.0
			_star[i].visible = false
			continue
		(_star[i].material_override as ShaderMaterial).set_shader_parameter(&"t", k)
	for i in N_LIGHT:
		if _light_t[i] < 0.0:
			continue
		_light_t[i] += delta
		var f := _light_t[i] / _light_life[i]
		if f >= 1.0:
			_light_t[i] = -1.0
			_lights[i].visible = false
			continue
		_lights[i].light_energy = _light_e[i] * pow(1.0 - f, 2.0) * (smoothstep(-0.02, 0.06, _light_t[i]) if _light_life[i] >= 0.3 else 1.0)
