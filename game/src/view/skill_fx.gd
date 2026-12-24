class_name SkillFx
extends Node3D
## 스킬·자동 스킬 이펙트(g1.3.53). 규칙(World)이 낸 사건과 주인공의 지금 행동·칼 위치를 읽어 그린다 — 규칙은 바꾸지 않는다.
##
## 참고작에서 가져온 정답(디아블로4 야만용사·POE 대지 강타·로아 버서커·라스트 에포크 공허 기사):
##   ① 칼이 지나간 자리는 칼 자체가 남긴다(진짜 칼 궤적 띠 — 칼밑~칼끝 위치를 매 프레임 이어 붙임).
##   ② 땅을 치면 땅이 반응한다: 갈라진 틈이 달아올랐다 식고(바닥 그림), 돌 조각이 튀었다 굴러 멈추고, 흙먼지가 번진다.
##   ③ 빛이 순간 주변을 밝힌다(짧은 불빛) + 화면 흔들림은 무게에 비례.
##   ④ 큰 기술은 '모으기 → 터짐'의 두 박자(룬 해방: 룬 원이 그려지며 칼이 달아오름 → 내려찍기 → 늦게 큰 폭발).
## 색은 잿불·호박·금빛(주인공·룬). 붉은 #d8344c는 적 공격 전용이라 쓰지 않는다.
## 모든 조각은 미리 만든 풀에서 돌려 쓴다(새로 만들지 않음 → 끊김 없음). 셰이더는 warm_nodes()로 불러오는 화면에서 미리 그린다.

const TRAIL_SHADER: Shader = preload("res://src/view/shaders/sword_trail.gdshader")
const TRAIL_SMOKE_SHADER: Shader = preload("res://src/view/shaders/trail_smoke.gdshader")
const TRAIL_NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const GLYPH_SHADER: Shader = preload("res://src/view/shaders/ground_glyph.gdshader")
const PUFF_SHADER: Shader = preload("res://src/view/shaders/fx_puff.gdshader")
const GLOW_SHADER: Shader = preload("res://src/view/shaders/fx_glow.gdshader")
const DEBRIS_SHADER: Shader = preload("res://src/view/shaders/debris.gdshader")
const GHOST_SHADER: Shader = preload("res://src/view/shaders/ghost.gdshader")
const WAVE_SHADER: Shader = preload("res://src/view/shaders/wave.gdshader")
const WHIRL_SHADER: Shader = preload("res://src/view/shaders/whirl_wind.gdshader")
const TEX_RADIAL: Texture2D = preload("res://assets/fx/crack_radial.png")
const TEX_CONE: Texture2D = preload("res://assets/fx/crack_cone.png")
const TEX_RUNE: Texture2D = preload("res://assets/fx/rune_press.png")   ## 땅에 눌러 찍힌 룬 자국(4×3칸) — RUNE_SEAL_SHADER가 그린다
const RUNE_SEAL_SHADER: Shader = preload("res://src/view/shaders/rune_seal.gdshader")
const TEX_PUFF: Texture2D = preload("res://assets/fx/puff.png")
const GREATSWORD: PackedScene = preload("res://assets/weapons/greatsword.glb")

const AMBER := Color(1.0, 0.56, 0.2)
const GOLD := Color(1.0, 0.78, 0.38)
const DUST := Color(0.46, 0.41, 0.35)
const N_DEBRIS := 96
const N_PUFF := 120
const N_GLOW := 140
const N_DECAL := 8
const N_LIGHT := 2
const N_WAVE := 4
const GRAV := 24.0

## 스킬마다 판정 전 순간 연출(초 → 이름). 판정 순간(strikes[i].t)의 큰 연출은 사건(skill_strike)이 맡는다.
const CUES := {
	&"gareum": [[0.3, "windup"], [0.38, "step"], [0.42, "sweep"]],
	&"jat": [[0.0, "brace"]],   # 잿빛 방벽(g1.3.115): 버팀 시작 — 판정(받아치기)은 skill_strike
	&"salbyeol": [[0.1, "takeoff"]],
	&"sareum": [[0.22, "rune_charge"]],
	# 파수꾼 몸 기술 새 여섯(g1.3.181, 직업-기술-전체-목록-v1 2장)
	&"neoseol": [[0.27, "plunge"]],                 # 대지 분쇄: 칼을 땅에 박음 → 판정 셋이 박은 자리에서 앞으로 솟음
	&"chidaleum": [[0.06, "charge"]],               # 성문 돌파: 박차고 내달림(잿불 꼬리)
	&"paengi": [[0.08, "coil"]],                    # 선회검: 감으며 칼에 잿불이 감김
	&"kalbaram": [[0.05, "gale_draw"]],             # 검풍 일섬: 칼날에 바람이 감김
	&"me": [[0.3, "ram_raise"], [0.84, "ram_drop"]],  # 파성추: 들어 버티며 불씨를 모음 → 내리찍기 직전 번쩍
	&"dorikkae": [[0.02, "flurry_go"], [0.78, "flurry_wind"]],   # 잿불 난무: 박차고 → 마지막 휩쓸기 감기
}

var world: World
var player_view: ActorView
var rune_fx: RuneFx   ## 룬이 걸린 기술의 모습(WorldView가 넣음)
var _guard_seen := 0            ## 잿빛 방벽: 화면이 본 버틴 수(새로 맞으면 칼에서 불꽃)
var fx: CombatFx
var vfx: VfxKit                ## 빛 줄기·별빛·불티 고리(g1.3.154, WorldView가 넣음) — 파수꾼 E·R·F 큰 연출
var _comet: Array[int] = [-1, -1]   ## 낙성「살별」: 뛰어오른 몸을 따라 그리는 살별 꼬리 띠 둘(넓은 잿불 + 흰 심)
var quality := 1               ## 그래픽 단계(0 하 = 불빛 없음·조각 절반)
var shake_req := 0.0

var _trail: Trail
var _off_trail: Trail                        ## 왼손 날의 궤적(쌍도끼)
var _blade_trails: Array[Trail] = []
var _blades: Array[Node3D] = []
var _blade_mat: ShaderMaterial
var _blade_fade := 0.0
var _ghost: CharacterModel
var _ghost_mat: ShaderMaterial
var _ghost_t := -1.0
var _whirl: MeshInstance3D
var _whirl_fade := 0.0
var _clock := 0.0   ## 게임 시간(초) — 칼 궤적 나이
var _step_d := 0.0      ## 지난 발걸음 먼지 뒤로 걸은 거리(m)
var _step_side := 1.0
var _last_feet := Vector3.ZERO
var _was_dash := false
var _whirl_ang := 0.0   ## 지난 프레임 칼끝 각도(회오리 결이 칼을 따라 돎)
var _whirl_dir := 1.0
var _dust_acc := 0.0
var _spark_acc := 0.0
var _cue_key: StringName = &""
var _cue_last := -1.0
var _rune_decal := -1          ## 룬 해방 모으기 원(내려찍은 뒤 폭발 자리 원으로 넘어감)
var _dec_glyph: Array[ShaderMaterial] = []   ## 자리마다 갈라진 땅 그림 재질
var _dec_seal: Array[ShaderMaterial] = []    ## 자리마다 새기는 룬 원 재질(g1.3.64 — 그림 한 장 대신 셰이더가 홈을 그림)
var _ghost_trail: Trail                      ## 잔영 베기 잔상 칼의 궤적(g1.3.64 — 옛 판은 빛 부채 그림 fx.slash)
## 대시 연출(g1.3.108, 성훈 님 12-21 「스페이스(대쉬) 모션이나 이펙트가 너무 빈약」 — 옛 판 = 박차는 흙먼지·낮은 먼지 줄뿐):
## 잔상 몸 두 벌(박찬 순간·미끄러지는 중의 자세를 굳혀 잿불빛으로 남기고 0.3초에 사그라짐 — 로아 이동기 잔상),
## 몸 높이 바람 띠(허리~어깨를 잇는 칼 궤적 재질 띠가 지나간 길에 남음 = 몸의 움직임 흐림), 칼끝 불티, 멈출 때 앞발 흙 튐.
const N_DASH_GHOST := 2
var _dash_ghosts: Array[CharacterModel] = []
var _dash_gmat: Array[ShaderMaterial] = []
var _dash_gt := PackedFloat32Array()
var _dash_trail: Trail
var _dash_n := 0          ## 이번 대시에 남긴 잔상 수
var _blast_decal := -1

# 돌 조각(여러 개 묶음): 자리·속도·돌림 축·각·각속도·크기(xyz)·남은 시간·달궈짐·기다림
var _deb: MultiMesh
var _deb_mmi: MultiMeshInstance3D
var _deb_p := PackedVector3Array()
var _deb_v := PackedVector3Array()
var _deb_ax := PackedVector3Array()
var _deb_sz := PackedVector3Array()
var _deb_a := PackedFloat32Array()
var _deb_w := PackedFloat32Array()
var _deb_life := PackedFloat32Array()
var _deb_hot := PackedFloat32Array()
var _deb_wait := PackedFloat32Array()
var _deb_next := 0

# 먼지·불씨(빌보드 묶음 두 벌): 자리·속도·크기 처음/끝·나이/수명·색·떠오름·끌림·돌림·기다림
var _puff: Particles
var _glow: Particles

# 바닥 자국
var _dec: Array[MeshInstance3D] = []
var _dec_t := PackedFloat32Array()
var _dec_hold := PackedFloat32Array()     ## 달궈진 채 있는 시간
var _dec_cool := PackedFloat32Array()     ## 식는 시간
var _dec_stay := PackedFloat32Array()     ## 사라지기 시작하는 때
var _dec_reveal := PackedFloat32Array()   ## 룬 원 그려지는 시간(0 = 바로)
var _dec_base := PackedVector3Array()     ## 원래 크기(나타날 때 살짝 커지며 박힘)
var _dec_next := 0

# 짧은 불빛
var _lights: Array[OmniLight3D] = []
var _light_t := PackedFloat32Array()
var _light_life := PackedFloat32Array()
var _light_e := PackedFloat32Array()
var _light_rise := PackedFloat32Array()
var _light_next := 0

# 검기 파동
var _waves: Array[MeshInstance3D] = []
var _wave_dir: Array[Vector3] = []
var _wave_speed := PackedFloat32Array()
var _wave_left := PackedFloat32Array()
var _wave_t := PackedFloat32Array()
var _wave_dust := PackedFloat32Array()   ## 지난 흙먼지 뒤로 간 거리(m)
var _wave_next := 0
var _rng := RandomNumberGenerator.new()
var _impact: GroundImpact    ## 땅 충격 묶음(g1.3.56 이펙트 기준 — 패인 땅·식는 균열·솟는 돌판·흙먼지 플립북·충격파 일렁임)


## 칼 궤적 띠 하나: 칼밑·칼끝 위치를 쌓아 두고, Catmull-Rom으로 촘촘히 이어 그린다.
class Trail:
	var mi: MeshInstance3D
	var smoke_mi: MeshInstance3D   ## 연기 꼬리 겹(g1.3.58) — 같은 띠를 어두운 연기로 한 번 더(빛 겹을 쓰는 띠에만)
	var mesh: ImmediateMesh
	var mat: ShaderMaterial
	var smoke_mat: ShaderMaterial
	var life := 0.14            ## 띠 길이(초) — 연기 겹이 있으면 빛 겹은 앞 glow_frac만 빛남
	var sub := 4                ## 두 기록 사이를 몇 칸으로 쪼갤지
	var base: Array[Vector3] = []
	var tip: Array[Vector3] = []
	var at: Array[float] = []
	var k: Array[float] = []

	func _init(parent: Node3D, shader: Shader) -> void:
		mesh = ImmediateMesh.new()
		mi = MeshInstance3D.new()
		mi.mesh = mesh
		mat = ShaderMaterial.new()
		mat.shader = shader
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		if shader == TRAIL_SHADER:
			mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)
			mat.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
			mat.render_priority = 1
			smoke_mat = ShaderMaterial.new()
			smoke_mat.shader = TRAIL_SMOKE_SHADER
			smoke_mat.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
			smoke_mat.render_priority = -1
			smoke_mi = MeshInstance3D.new()
			smoke_mi.mesh = mesh
			smoke_mi.material_override = smoke_mat
			smoke_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(smoke_mi)

	func push(b: Vector3, t: Vector3, now: float, strength: float) -> void:
		base.append(b)
		tip.append(t)
		at.append(now)
		k.append(strength)
		while at.size() > 2 and now - at[1] > life:
			base.pop_front()
			tip.pop_front()
			at.pop_front()
			k.pop_front()

	func clear() -> void:
		base.clear()
		tip.clear()
		at.clear()
		k.clear()
		mesh.clear_surfaces()

	func build(now: float) -> void:
		mesh.clear_surfaces()
		var n := at.size()
		if n < 2:
			return
		var any := false
		for s: float in k:
			if s > 0.01:
				any = true
				break
		if not any:
			return
		var ps: Array[Vector3] = []
		var pt: Array[Vector3] = []
		var age: Array[float] = []
		var ks: Array[float] = []
		for i in n - 1:
			var i0 := maxi(i - 1, 0)
			var i3 := mini(i + 2, n - 1)
			for s in sub:
				var f := float(s) / float(sub)
				ps.append(_cr(base[i0], base[i], base[i + 1], base[i3], f))
				pt.append(_cr(tip[i0], tip[i], tip[i + 1], tip[i3], f))
				age.append(clampf((now - lerpf(at[i], at[i + 1], f)) / life, 0.0, 1.0))
				ks.append(lerpf(k[i], k[i + 1], f))
		ps.append(base[n - 1])
		pt.append(tip[n - 1])
		age.append(clampf((now - at[n - 1]) / life, 0.0, 1.0))
		ks.append(k[n - 1])
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		for j in ps.size() - 1:
			var a0 := age[j]
			var a1 := age[j + 1]
			var c0 := Color(1, 1, 1, ks[j])
			var c1 := Color(1, 1, 1, ks[j + 1])
			for v: Array in [[ps[j], a0, 0.0, c0], [pt[j], a0, 1.0, c0], [pt[j + 1], a1, 1.0, c1],
					[ps[j], a0, 0.0, c0], [pt[j + 1], a1, 1.0, c1], [ps[j + 1], a1, 0.0, c1]]:
				mesh.surface_set_color(v[3])
				mesh.surface_set_uv(Vector2(float(v[1]), float(v[2])))
				mesh.surface_add_vertex(v[0])
		mesh.surface_end()

	static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
		var t2 := t * t
		var t3 := t2 * t
		return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## 빌보드 알갱이 묶음(먼지 또는 불씨): 규칙 없이 화면만 — 자리·속도를 직접 굴린다.
class Particles:
	var mmi: MultiMeshInstance3D
	var mm: MultiMesh
	var n := 0
	var p := PackedVector3Array()
	var v := PackedVector3Array()
	var s0 := PackedFloat32Array()
	var s1 := PackedFloat32Array()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var col: Array[Color] = []
	var lift := PackedFloat32Array()    ## 위쪽 가속(+ 떠오름, − 떨어짐)
	var drag := PackedFloat32Array()
	var rot := PackedFloat32Array()
	var rot_w := PackedFloat32Array()
	var cell := PackedFloat32Array()
	var wait := PackedFloat32Array()
	var next := 0
	var live := 0
	var _new := false   ## 지난 tick 뒤에 새로 낸 것이 있나(없고 산 것도 없으면 훑지 않는다)

	func _init(parent: Node3D, count: int, mat: Material, size: float) -> void:
		n = count
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		mm.mesh = q
		mm.instance_count = n
		mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
		parent.add_child(mmi)
		for a: PackedFloat32Array in [s0, s1, age, life, lift, drag, rot, rot_w, cell, wait]:
			a.resize(n)
		p.resize(n)
		v.resize(n)
		col.resize(n)
		for i in n:
			life[i] = 0.0
			age[i] = 1.0
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			mm.set_instance_color(i, Color(0, 0, 0, 0))

	func emit(at: Vector3, vel: Vector3, size0: float, size1: float, lifetime: float, c: Color, up: float, dr: float,
			delay: float, rng: RandomNumberGenerator) -> void:
		_new = true
		var i := next
		next = (next + 1) % n
		p[i] = at
		v[i] = vel
		s0[i] = size0
		s1[i] = size1
		age[i] = 0.0
		life[i] = lifetime
		col[i] = c
		lift[i] = up
		drag[i] = dr
		rot[i] = rng.randf() * TAU
		rot_w[i] = rng.randf_range(-1.2, 1.2)
		cell[i] = float(rng.randi() % 4)
		wait[i] = delay

	func tick(dt: float) -> void:
		if live == 0 and not _new:
			return
		_new = false
		live = 0
		for i in n:
			if life[i] <= 0.0:
				continue
			if wait[i] > 0.0:
				wait[i] -= dt
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), p[i]))
				live += 1
				continue
			age[i] += dt
			var f := age[i] / life[i]
			if f >= 1.0:
				life[i] = 0.0
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
				mm.set_instance_color(i, Color(0, 0, 0, 0))
				continue
			live += 1
			var vv := v[i] * exp(-drag[i] * dt)
			vv.y += lift[i] * dt
			v[i] = vv
			var pp := p[i] + vv * dt
			if pp.y < 0.02:
				pp.y = 0.02
				v[i] = Vector3(vv.x * 0.6, absf(vv.y) * 0.25, vv.z * 0.6)
			p[i] = pp
			rot[i] += rot_w[i] * dt
			var g := 1.0 - (1.0 - f) * (1.0 - f)
			var sz := lerpf(s0[i], s1[i], g)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sz, sz, sz)), pp))
			var c := col[i]
			c.a *= smoothstep(0.0, 0.1, f) * pow(1.0 - f, 1.4)
			mm.set_instance_color(i, c)
			mm.set_instance_custom_data(i, Color(cell[i], rot[i], 0, 0))


func setup(w: World, pv: ActorView, combat_fx: CombatFx) -> void:
	world = w
	player_view = pv
	fx = combat_fx
	_rng.seed = 7
	_trail = Trail.new(self, TRAIL_SHADER)
	_off_trail = Trail.new(self, TRAIL_SHADER)
	_impact = GroundImpact.new()
	add_child(_impact)
	fx.impact = _impact   # 적이 재로 부서질 때 흙먼지(g1.3.60 적 이펙트 시범)도 같은 연기 묶음을 쓴다
	# 돌 조각
	_deb = MultiMesh.new()
	_deb.transform_format = MultiMesh.TRANSFORM_3D
	_deb.use_colors = true
	_deb.use_custom_data = true
	_deb.mesh = _rock_mesh()
	_deb.instance_count = N_DEBRIS
	var dmat := ShaderMaterial.new()
	dmat.shader = DEBRIS_SHADER
	dmat.set_shader_parameter(&"rock_tex", preload("res://assets/textures/ground_trail_diff.jpg"))
	_deb_mmi = MultiMeshInstance3D.new()
	_deb_mmi.multimesh = _deb
	_deb_mmi.material_override = dmat
	_deb_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_deb_mmi.layers = CharacterModel.ACTOR_LAYER   # 바닥 자국이 튀는 돌에 묻지 않게(g1.3.56)
	_deb_mmi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
	add_child(_deb_mmi)
	for a: PackedVector3Array in [_deb_p, _deb_v, _deb_ax, _deb_sz]:
		a.resize(N_DEBRIS)
	for a: PackedFloat32Array in [_deb_a, _deb_w, _deb_life, _deb_hot, _deb_wait]:
		a.resize(N_DEBRIS)
	for i in N_DEBRIS:
		_deb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	# 먼지(섞어 그리기)·불씨(덧그리기)
	var pm := ShaderMaterial.new()
	pm.shader = PUFF_SHADER
	pm.set_shader_parameter(&"tex", TEX_PUFF)
	_puff = Particles.new(self, N_PUFF, pm, 1.0)
	var gm := ShaderMaterial.new()
	gm.shader = GLOW_SHADER
	_glow = Particles.new(self, N_GLOW, gm, 1.0)
	# 바닥 자국
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	for i in N_DECAL:
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		var m := ShaderMaterial.new()
		m.shader = GLYPH_SHADER
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_dec.append(mi)
		_dec_glyph.append(m)
		var rm := ShaderMaterial.new()
		rm.shader = RUNE_SEAL_SHADER
		_dec_seal.append(rm)
	for a: PackedFloat32Array in [_dec_t, _dec_hold, _dec_cool, _dec_stay, _dec_reveal]:
		a.resize(N_DECAL)
	_dec_base.resize(N_DECAL)
	for i in N_DECAL:
		_dec_t[i] = -1.0
	# 짧은 불빛
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.visible = false
		l.light_specular = 0.3
		add_child(l)
		_lights.append(l)
	for a: PackedFloat32Array in [_light_t, _light_life, _light_e, _light_rise]:
		a.resize(N_LIGHT)
	for i in N_LIGHT:
		_light_t[i] = -1.0
	# 회오리 바람 고리
	_whirl = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(1, 1)
	_whirl.mesh = disc
	var wm := ShaderMaterial.new()
	wm.shader = WHIRL_SHADER
	wm.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
	_whirl.material_override = wm
	_whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whirl.visible = false
	add_child(_whirl)
	# 검기 파동
	var arc := _arc_mesh(0.55, 1.35, 120.0)
	for i in N_WAVE:
		var mi := MeshInstance3D.new()
		mi.mesh = arc
		var m := ShaderMaterial.new()
		m.shader = WAVE_SHADER
		m.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_waves.append(mi)
		_wave_dir.append(Vector3.RIGHT)
	for a: PackedFloat32Array in [_wave_speed, _wave_left, _wave_t]:
		a.resize(N_WAVE)
	_wave_dust.resize(N_WAVE)
	for i in N_WAVE:
		_wave_t[i] = -1.0
	# 룬 칼날 3자루(룬빛 잔상 재질의 작은 대검) + 칼마다 궤적
	_blade_mat = ShaderMaterial.new()
	_blade_mat.shader = GHOST_SHADER
	_blade_mat.set_shader_parameter(&"color", Color(1.0, 0.66, 0.26))
	_blade_mat.set_shader_parameter(&"core", 0.5)   # g1.3.53 캡처: 작은 단검처럼 묻혀 → 더 밝게
	var n_bl := 3
	if world.data.balance.has("auto"):
		n_bl = int(world.data.balance["auto"]["blades"]["count"])   # 파수꾼 칼날 수(직업을 바꿔도 같은 묶음)
	for k in n_bl:
		var sw := GREATSWORD.instantiate() as Node3D
		for c: Node in sw.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			mi.material_override = _blade_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sw.visible = false
		add_child(sw)
		_blades.append(sw)
		var tr := Trail.new(self, TRAIL_SHADER)
		tr.life = 0.24
		tr.sub = 3
		tr.mat.set_shader_parameter(&"glow_frac", 1.0)   # 룬 칼날은 연기 없이 빛 겹만(자동 스킬 판에서 다시 짬)
		tr.smoke_mi.visible = false
		tr.mat.set_shader_parameter(&"power", 1.1)
		_blade_trails.append(tr)
	# 잔영 베기: 주인공 몸을 한 벌 더(룬빛 잔상 재질) — 세 번째 타를 조금 늦게 똑같이 다시 벤다
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = GHOST_SHADER
	_ghost_mat.set_shader_parameter(&"color", Color(1.0, 0.7, 0.3))
	_ghost = CharacterModel.new()
	add_child(_ghost)
	_ghost.setup(true)
	for c: Node in _ghost.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		mi.material_overlay = null
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	_ghost.process_mode = Node.PROCESS_MODE_DISABLED
	_ghost_trail = Trail.new(self, TRAIL_SHADER)
	_ghost_trail.life = 0.36
	_ghost_trail.mat.set_shader_parameter(&"glow_frac", 0.22 / 0.36)
	_ghost_trail.mat.set_shader_parameter(&"edge", GOLD)
	_ghost_trail.mat.set_shader_parameter(&"power", 1.15)
	for i in N_DASH_GHOST:
		var dgm := ShaderMaterial.new()
		dgm.shader = GHOST_SHADER
		dgm.set_shader_parameter(&"color", Color(1.0, 0.6, 0.26))
		dgm.set_shader_parameter(&"core", 0.08)
		var g := CharacterModel.new()
		add_child(g)
		g.setup(true)
		for c: Node in g.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			mi.material_overlay = null
			mi.material_override = dgm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		g.process_mode = Node.PROCESS_MODE_DISABLED
		_dash_ghosts.append(g)
		_dash_gmat.append(dgm)
		_dash_gt.append(-1.0)
	_dash_trail = Trail.new(self, TRAIL_SHADER)
	_dash_trail.life = 0.3
	_dash_trail.sub = 3
	_dash_trail.mat.set_shader_parameter(&"glow_frac", 0.35)
	_dash_trail.mat.set_shader_parameter(&"edge", Color(1.0, 0.46, 0.16))
	_dash_trail.mat.set_shader_parameter(&"power", 0.35)


## 셰이더 미리 그리기 견본(보이게 켜서 돌려준다 — 끝나면 hide_warm()).
func warm_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var at := player_view.position + Vector3(-1.5, 0.0, 1.5)
	_trail.push(at, at + Vector3(0, 1.5, 0), 0.0, 1.0)
	_trail.push(at + Vector3(0.6, 0, 0), at + Vector3(0.8, 1.5, 0), 0.01, 1.0)
	_trail.build(0.01)
	out.append(_trail.mi)
	out.append(_trail.smoke_mi)
	_dec[0].visible = true
	_dec[0].position = at
	(_dec[0].material_override as ShaderMaterial).set_shader_parameter(&"tex", TEX_RADIAL)
	out.append(_dec[0])
	_whirl.visible = true
	_whirl.position = at
	out.append(_whirl)
	_waves[0].visible = true
	_waves[0].position = at
	out.append(_waves[0])
	_blades[0].visible = true
	_blades[0].position = at + Vector3(0, 1, 0)
	out.append(_blades[0])
	for pr: Particles in [_puff, _glow]:
		pr.mm.set_instance_transform(0, Transform3D(Basis(), at + Vector3(0, 1, 0)))
		pr.mm.set_instance_color(0, Color(1, 1, 1, 0.5))
		out.append(pr.mmi)
	_deb.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.3), at + Vector3(0, 0.3, 0)))
	out.append(_deb_mmi)
	out.append_array(_impact.warm_show(at))
	return out


## 잔상 몸(뼈대 메시 + 잔상 셰이더)은 ShaderWarmup이 건너뛰므로 따로 한 프레임 보인다.
func warm_ghost_on(at: Vector3) -> void:
	_ghost.visible = true
	_ghost.position = at
	_ghost.process_mode = Node.PROCESS_MODE_INHERIT


func hide_warm() -> void:
	_trail.clear()
	_dec[0].visible = false
	_whirl.visible = false
	_waves[0].visible = false
	_blades[0].visible = false
	_ghost.visible = false
	_ghost.process_mode = Node.PROCESS_MODE_DISABLED
	for pr: Particles in [_puff, _glow]:
		pr.mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		pr.mm.set_instance_color(0, Color(0, 0, 0, 0))
	_deb.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_impact.clear_all()


func take_shake() -> float:
	var s := shake_req
	shake_req = 0.0
	return s


## 지도가 바뀜: 남은 연출을 모두 걷는다.
func clear_all() -> void:
	_trail.clear()
	_off_trail.clear()
	_ghost_trail.clear()
	_dash_trail.clear()
	for i in N_DASH_GHOST:
		_dash_gt[i] = -1.0
		_dash_ghosts[i].visible = false
		_dash_ghosts[i].process_mode = Node.PROCESS_MODE_DISABLED
	for tr: Trail in _blade_trails:
		tr.clear()
	for i in N_DECAL:
		_dec_t[i] = -1.0
		_dec[i].visible = false
	for i in N_WAVE:
		_wave_t[i] = -1.0
		_waves[i].visible = false
	for i in N_DEBRIS:
		_deb_life[i] = 0.0
		_deb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	for pr: Particles in [_puff, _glow]:
		for i in pr.n:
			pr.life[i] = 0.0
		pr.tick(0.0)
	_rune_decal = -1
	_blast_decal = -1
	_comet = [-1, -1]
	_impact.clear_all()


# ------------------------------------------------------------------ 매 프레임
func render(alpha: float) -> void:
	var dt := get_process_delta_time()
	if dt <= 0.0:
		dt = 1.0 / 60.0
	# 칼 궤적 나이는 게임 시간으로 센다(g1.3.58): 벽시계(Time.get_ticks_msec)로 세면 프레임이 느린 캡처·끊김에서
	# 띠가 그리기도 전에 수명(0.3~0.42초)이 지나 사라졌다 — 캡처 그림에 칼 궤적이 안 보인 원인.
	_clock += dt
	var now := _clock
	var pl := world.player
	var sword := pl.class_id == "berserker"   # 대검 연출(칼 궤적·감기·회오리·대시 잔상)은 파수꾼만 — 활·지팡이는 ClassFx(g1.3.114)
	if sword:
		_tick_player_trail(pl, now, dt)
	_tick_steps(pl, dt)
	if sword:
		_tick_cues(pl, dt)
		_tick_whirl(pl, dt)
	_tick_blades(alpha, now, dt)
	_tick_ghost(dt)
	if sword:
		_tick_dash(pl, dt, now)
	_tick_debris(dt)
	_puff.tick(dt)
	_glow.tick(dt)
	_tick_decals(dt)
	_tick_lights(dt)
	_tick_waves(dt)
	_impact.quality = quality
	_impact.tick(dt)


func _blade_points(m: CharacterModel) -> Array[Vector3]:
	return m.blade_points()


func _tick_player_trail(pl: Player, now: float, dt: float) -> void:
	var m := player_view.model
	if m == null or m.weapon == null:
		return
	_tick_blade(pl, now, dt, _trail, m.weapon, m.blade_points())
	if m.has_off_blade():
		_tick_blade(pl, now, dt, _off_trail, m.weapon_off, m.blade_points(true))


func _tick_blade(pl: Player, now: float, dt: float, tr: Trail, w: Node3D, pts: Array[Vector3]) -> void:
	if not w.visible:   # 던져서 빈손(g1.3.181): 궤적을 새로 긋지 않음
		tr.build(now)
		return
	var swinging := pl.act == Player.Act.ATTACK or pl.act == Player.Act.SKILL
	var k := 0.0
	if swinging and tr.tip.size() > 0:
		var sp := pts[1].distance_to(tr.tip[tr.tip.size() - 1]) / maxf(dt, 0.001)
		k = clampf((sp - 3.0) / 9.0, 0.0, 1.0)
	var ult := pl.act == Player.Act.SKILL and pl.skill_key == &"ult"
	# g1.3.58 칼 궤적 4겹: 띠 수명을 연기 꼬리까지 늘리고 앞 glow_frac만 빛나게(빛 0.13·0.2초는 옛 판과 같음)
	var skill := pl.act == Player.Act.SKILL
	tr.life = 0.42 if skill else 0.3
	tr.mat.set_shader_parameter(&"glow_frac", (0.2 if skill else 0.13) / tr.life)
	tr.mat.set_shader_parameter(&"edge", GOLD if ult else AMBER)
	tr.mat.set_shader_parameter(&"power", 1.25 if skill else 1.0)
	if rune_fx != null and skill and rune_fx.burns_blade(pl.skill_key):
		k *= 0.25   # 불의 호가 궤적이다 — 흰 테 띠가 겹치면 그림처럼 보인다
	tr.push(pts[0], pts[1], now, k)
	tr.build(now)
	# 불티(L7): 칼끝이 빠르게 지날 때 칼날을 따라 떨어져 나감
	if k > 0.55 and tr.tip.size() > 1:
		var vel := (pts[1] - tr.tip[tr.tip.size() - 2]) / maxf(dt, 0.001)
		var n := 2 if skill else 1
		for i in n:
			if _rng.randf() > 36.0 * dt:
				continue
			var at := pts[0].lerp(pts[1], _rng.randf_range(0.7, 1.0))
			_glow.emit(at, vel * _rng.randf_range(0.12, 0.25) + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.4, 1.6), _rng.randf_range(-0.6, 0.6)),
				0.06, 0.02, _rng.randf_range(0.18, 0.35), GOLD if ult else Color(1.0, 0.62, 0.24), -9.0, 1.0, 0.0, _rng)


## 이동 이펙트(g1.3.60 시범 — 성훈 님 12-17 01:44 「이동이나 검 휘두를 때 이펙트」):
## 걷기·달리기 = 발이 땅을 디딜 때마다 작은 흙먼지(뒤로 끌림, 아주 옅게) · 구르기(Space) = 박차는 자리 흙 튐 + 지나간 길에 낮은 먼지 줄.
## 옛 판의 구르기 자국(빛나는 띠 한 장)은 '붙인 그림'이라 뺐다(ActorView).
func _tick_steps(pl: Player, dt: float) -> void:
	var feet := player_view.position
	var moved := Vector2(feet.x - _last_feet.x, feet.z - _last_feet.z)
	_last_feet = feet
	var dist := moved.length()
	if dist > 2.0 or dt <= 0.0:   # 순간 이동(지도 바뀜·되살아남)
		return
	var fwd := Vector3(moved.x, 0, moved.y) / maxf(dist, 0.0001)
	var dash := pl.act == Player.Act.DASH
	if dash and not _was_dash:
		# 박차는 자리: 뒤로 튀는 흙먼지 + 작은 돌
		_impact.dust(feet - fwd * 0.3, 5, 0.3, 2.6, 1.35, 0.62, -fwd)
		_debris_burst(feet, 3, -fwd, 50.0, 2.0, 4.0, 1.5, 3.0, 0.03, 0.06, 0.0)
		_step_d = 0.0
	if _was_dash and not dash:
		# 멈춤(g1.3.108): 앞발로 제동 — 앞쪽으로 흙이 밀려 튀고 작은 돌
		var df := Vector3(pl.dash_dir.x, 0, pl.dash_dir.y)
		_impact.dust(feet + df * 0.35, 4, 0.25, 2.2, 1.2, 0.55, df)
		_debris_burst(feet + df * 0.3, 3, df, 40.0, 1.5, 3.0, 1.0, 2.2, 0.03, 0.05, 0.0)
	_was_dash = dash
	if pl.act == Player.Act.DOWN or dist < 0.0005:
		return
	_step_d += dist
	var stride := 0.55 if dash else (1.25 if dist / dt > 4.0 else 0.95)
	if _step_d < stride:
		return
	_step_d = 0.0
	_step_side = -_step_side
	var side := Vector3(-fwd.z, 0, fwd.x) * 0.14 * _step_side
	if dash:
		_impact.dust(feet - fwd * 0.4 + side, 1, 0.1, 1.2, 1.15, 0.5, -fwd)
	elif dist / dt > 4.0:
		_impact.dust(feet - fwd * 0.2 + side, 1, 0.05, 0.8, 0.75, 0.36, -fwd * 0.7)   # 뛰기: 발꿈치 뒤로 차인 먼지(어두운 땅에서도 보이게, g1.3.60 캡처)
	else:
		_impact.dust(feet - fwd * 0.15 + side, 1, 0.03, 0.5, 0.55, 0.24, -fwd * 0.6)


## 평타 마지막 타(몸을 돌려 넓게 휩쓸기) 땅 자국 — 옛 납작한 충격 고리 대신 칼끝이 긁은 작은 호 + 흙먼지 + 작은 돌(기준서 §3-6).
func swing_kick(at: Vector3, dir: Vector2, reach: float, hit: bool) -> void:
	var fwd := Vector3(dir.x, 0, dir.y).normalized()
	_impact.scuff(at, dir, reach)
	for i in 5:
		var d := fwd.rotated(Vector3.UP, deg_to_rad(lerpf(-80.0, 80.0, (float(i) + _rng.randf()) / 5.0)))
		_impact.dust(at + d * reach * _rng.randf_range(0.7, 0.9), 1, 0.08, 2.2, 1.1, 0.36, d.rotated(Vector3.UP, -PI * 0.5) * 0.6 + d * 0.4)
	if hit:
		_debris_burst(at + fwd * reach * 0.6, 4, fwd, 70.0, 2.5, 5.0, 1.5, 3.5, 0.04, 0.08, 0.2)


## 스킬 판정 전 순간 연출(CUES) + 이어지는 연출(돌진 먼지, 가르기 끌기 불티, 룬 해방 모으기 불씨).
## 불꼬리를 띠 대신 속 찬 불로 그릴 수 있나.
func _fire_tail() -> bool:
	return rune_fx != null and rune_fx.solid()


func _tick_cues(pl: Player, dt: float) -> void:
	if pl.act != Player.Act.SKILL or (pl.skills.get(pl.skill_key, {}) as Dictionary).has("glyph"):   # 룬 문자는 RuneGlyphFx
		_cue_key = &""
		_cue_last = -1.0
		_comet_end()
		return
	if pl.look_id() != &"salbyeol" and pl.look_id() != &"chidaleum":
		_comet_end()
	var key := pl.look_id()   # 칸이 아니라 끼운 기술(g1.3.178)
	var t := pl.act_t
	if key != _cue_key or t < _cue_last:
		_cue_key = key
		_cue_last = -0.001
		if pl.burned > 0:   # 불씨를 태움(무거운 기술, g1.3.115): 몸 둘레 불씨가 한꺼번에 칼로 빨려 들며 타오른다 — 태운 수만큼
			var c := player_view.position + Vector3(0, 1.1, 0)
			for i in 6 * pl.burned:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_glow.emit(c + d * _rng.randf_range(0.8, 1.3), -d * _rng.randf_range(2.0, 3.5) + Vector3(0, _rng.randf_range(0.5, 2.0), 0),
					0.12, 0.04, _rng.randf_range(0.3, 0.5), Color(1.0, 0.55, 0.18), 0.0, 1.5, 0.0, _rng)
			_flash(c, AMBER, 1.6 + 0.35 * float(pl.burned), 6.0, 0.3, 0.03)
	for c: Array in CUES.get(key, []):
		var ct := float(c[0])
		if _cue_last < ct and t >= ct:
			_cue(str(c[1]), pl)
	_cue_last = t
	var feet := player_view.position
	var fwd := Vector3(pl.skill_dir.x, 0, pl.skill_dir.y)
	match key:
		&"jat":   # 잿빛 방벽 버팀: 몸 둘레로 잿가루·불씨가 감돌며 오르고, 버티며 맞을 때마다 칼에서 불꽃이 튄다
			if pl.guarding():
				_spark_acc += dt
				var n_hits := pl.guard_hits
				while _spark_acc > (0.03 if n_hits > 0 else 0.05):
					_spark_acc -= 0.03 if n_hits > 0 else 0.05
					var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
					var tang := d.rotated(Vector3.UP, PI * 0.5)
					_glow.emit(feet + d * _rng.randf_range(0.7, 1.1) + Vector3(0, _rng.randf_range(0.1, 1.2), 0), tang * 1.6 + Vector3(0, _rng.randf_range(0.6, 1.4), 0) - d * 0.3,
						0.07, 0.025, _rng.randf_range(0.35, 0.6), AMBER if n_hits > 0 else Color(0.85, 0.5, 0.3), 0.4, 1.6, 0.0, _rng)
				if n_hits > _guard_seen and player_view.model != null and player_view.model.weapon != null:
					var bp := _blade_points(player_view.model)
					var mid := bp[0].lerp(bp[1], 0.55)
					fx.spark(mid, pl.skill_dir, true)
					for i in 10:
						_glow.emit(mid, fwd * _rng.randf_range(1.0, 3.0) + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(1.0, 3.5), _rng.randf_range(-2, 2)),
							0.1, 0.03, _rng.randf_range(0.25, 0.45), Color(1.0, 0.62, 0.24), -12.0, 1.0, 0.0, _rng)
					_flash(mid, AMBER, 2.0, 5.0, 0.18, 0.02)
					shake_req = maxf(shake_req, 0.12)
				_guard_seen = n_hits
			else:
				_guard_seen = 0
		&"chidaleum":   # 성문 돌파: 내달리는 몸을 따라 잿불 꼬리 + 발밑에서 뒤로 튀는 흙(0.4m마다), 부딪힐 때(0.45) 끊김
			if t < 0.47 and (_comet[0] >= 0 or _fire_tail()):
				var body := feet + Vector3(0, 1.0, 0) + fwd * 0.3
				if _comet[0] >= 0:
					vfx.ribbon_add(_comet[0], body)
					vfx.ribbon_add(_comet[1], body)
				_dust_acc += pl.cur_speed * dt
				if _dust_acc > 0.45:
					_dust_acc = 0.0
					_impact.dust(feet - fwd * 0.3, 2, 0.25, 2.4, 0.9, 0.4, -fwd, 0.2)
					if _fire_tail():   # 지나온 땅에서 뒤늦게 솟는 불
						rune_fx.volume(RuneFx.Vol.RIFT, feet - fwd * 0.5, fwd, Vector3(0.75, 1.1, 0.5), 0.42, 0.75, 0.5)
					_glow.emit(feet + Vector3(0, 0.3, 0), -fwd * _rng.randf_range(2.0, 4.0) + Vector3(0, _rng.randf_range(0.5, 1.5), 0),
						0.1, 0.03, 0.3, Color(1.0, 0.55, 0.18), -6.0, 1.0, 0.0, _rng)
			elif t >= 0.47:
				_comet_end()
		&"me":   # 파성추: 들어 버티는 동안(0.35~0.84) 둘레 불씨가 나선으로 칼끝에 빨려 들어 칼이 달아오른다
			if t > 0.34 and t < 0.86 and player_view.model != null and player_view.model.weapon != null:
				var bp := _blade_points(player_view.model)
				_spark_acc += dt
				while _spark_acc > 0.018:
					_spark_acc -= 0.018
					var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
					var from := feet + d * _rng.randf_range(1.6, 3.0) + Vector3(0, _rng.randf_range(0.2, 1.0), 0)
					var to := bp[0].lerp(bp[1], _rng.randf_range(0.5, 1.0))
					var life := _rng.randf_range(0.3, 0.45)
					_glow.emit(from, (to - from) / life + d.rotated(Vector3.UP, PI * 0.5) * 1.5, 0.16, 0.07, life, Color(1.0, 0.5, 0.15), 0.0, 0.0, 0.0, _rng)
				if vfx != null and _rng.randf() < dt * 8.0:   # 달아오르는 칼끝에서 짧은 불꽃이 튐
					vfx.sparks(bp[1], Vector3.UP, Color(1.0, 0.62, 0.24), 3, 3.0, 120.0, 0.3, 0.25, 4.0)
		&"dorikkae":   # 잿불 난무: 밀고 나가는 동안 발밑 흙이 앞으로 갈려 나감
			if t < 0.8:
				_dust_acc += pl.cur_speed * dt
				if _dust_acc > 0.6:
					_dust_acc = 0.0
					_impact.dust(feet + fwd * 0.4, 2, 0.3, 1.6, 0.8, 0.32, fwd, 0.15)
		&"salbyeol":   # 낙성「살별」: 뛰어오른 몸(칼 손잡이 쪽)을 따라 살별 꼬리가 그려진다 — 내려찍는 순간 끊김
			if (_comet[0] >= 0 or (_fire_tail() and t > 0.12 and t < 0.54)) and player_view.model != null and player_view.model.weapon != null:
				var bp := _blade_points(player_view.model)
				var at := bp[0].lerp(bp[1], 0.3)
				if _comet[0] >= 0:
					vfx.ribbon_add(_comet[0], at)
					vfx.ribbon_add(_comet[1], at)
				elif _spark_acc < 0.001:   # 띠 대신, 지나간 자리마다 타다 식는 불덩이
					rune_fx.volume(RuneFx.Vol.BURST, at - Vector3(0, 0.4, 0), fwd, Vector3(0.6, 0.9, 0.6), 0.34, 0.85, 0.45)
				_spark_acc += dt
				while _spark_acc > 0.03:
					_spark_acc -= 0.03
					_glow.emit(at, Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.2, 0.8), _rng.randf_range(-0.6, 0.6)),
						0.12, 0.03, _rng.randf_range(0.3, 0.5), Color(1.0, 0.62, 0.24), -4.0, 1.0, 0.0, _rng)
		&"sareum":
			if t > 0.22 and t < 0.8 and player_view.model != null and player_view.model.weapon != null:
				_spark_acc += dt
				var bp := _blade_points(player_view.model)
				while _spark_acc > 0.025:
					_spark_acc -= 0.025
					var at := bp[0].lerp(bp[1], _rng.randf())
					_glow.emit(at, Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.6, 1.6), _rng.randf_range(-0.4, 0.4)),
						0.14, 0.04, _rng.randf_range(0.4, 0.7), GOLD, 1.5, 0.5, 0.0, _rng)
				if _rune_decal >= 0:
					_dec[_rune_decal].position = Vector3(feet.x, 0.035, feet.z)


func _cue(name: String, pl: Player) -> void:
	var feet := player_view.position
	var fwd := Vector3(pl.skill_dir.x, 0, pl.skill_dir.y)
	match name:
		"windup":      # 처형 베기 감기: 칼날에 잿불이 오르고 발밑 흙이 쓸린다
			if player_view.model.weapon == null:
				return
			var bp := _blade_points(player_view.model)
			for i in 10:
				_glow.emit(bp[0].lerp(bp[1], _rng.randf()), Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.5, 1.5), _rng.randf_range(-0.5, 0.5)),
					0.12, 0.04, _rng.randf_range(0.3, 0.5), AMBER, 1.0, 1.0, 0.0, _rng)
			_dust_ring(feet, 6, 0.3, 1.5, 0.4, 1.1, 0.35)
		"step":        # 내디딤: 앞발 쪽 흙먼지
			_impact.dust(feet + fwd * 0.5, 4, 0.3, 2.2, 1.2, 0.42, fwd)
		"sweep":       # 처형 베기 휘두름: 판정 때 설 자리(내디딤이 끝난 곳)를 중심으로 앞쪽 300° 칼 궤적 띠
			var sk: Dictionary = pl.skills.get(pl.skill_key, {})
			var st0: Dictionary = (sk.get("strikes", [{}]) as Array)[0]
			var t_hit := float(st0.get("t", 0.48))
			var d_from := float(sk.get("dash_from", 0.36))
			var d_to := float(sk.get("dash_to", t_hit))
			var left := float(sk.get("dash", 0.0)) * clampf((d_to - pl.act_t) / maxf(d_to - d_from, 0.01), 0.0, 1.0)
			var at := Vector3(feet.x, 0, feet.z) + fwd * left
			# g1.3.53 캡처: 흰 실선처럼 보였다 → 짙은 호박빛 + 덜 밝게(가산 혼합이라 밝으면 하얗게 날아감)
			if rune_fx != null and rune_fx.sweep(at, pl.skill_dir, float(st0.get("length", 4.4)), float(st0.get("angle", 300.0)), pl.skill_key):
				return
			fx.slash(at, pl.skill_dir, 3, float(st0.get("length", 4.4)), float(st0.get("angle", 300.0)), Color(1.0, 0.42, 0.12), 1.45, 0.3)
		"brace":       # 잿빛 방벽 세움: 발밑 잿가루가 둥글게 밀려나고 칼에 잿불이 오른다
			_dust_ring(feet, 10, 0.3, 2.2, 0.4, 1.2, 0.4)
			if vfx != null:   # 보루「잣」(g1.3.154): 몸 둘레에 잿불 말뚝 열 개가 성가퀴처럼 들쭉날쭉 솟아 버티는 동안 서 있다
				var guard := float((pl.skills.get(pl.skill_key, {}) as Dictionary).get("guard", 0.8))
				for i in 10:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(i) + 0.5) / 10.0)
					var base := Vector3(feet.x, 0.05, feet.z) + d * 1.35
					var h := 0.8 if i % 2 == 0 else 1.15
					vfx.beam(base, base + Vector3(0, h, 0), Color(AMBER, 1.15), 0.2, guard + 0.1)
					vfx.beam(base, base + Vector3(0, h * 0.7, 0), Color(DUST, 0.45), 0.5, guard + 0.1)
				vfx.light(feet + Vector3(0, 1.0, 0), AMBER, 2.4, 5.0, guard)
			if player_view.model.weapon != null:
				var bp := _blade_points(player_view.model)
				for i in 8:
					_glow.emit(bp[0].lerp(bp[1], _rng.randf()), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.4, 1.2), _rng.randf_range(-0.4, 0.4)),
						0.1, 0.03, _rng.randf_range(0.3, 0.5), AMBER, 1.0, 1.0, 0.0, _rng)
			_guard_seen = 0
		"plunge":      # 대지 분쇄: 두 손으로 칼을 땅에 박음 — 박힌 자리 불꽃·흙 튐·땅울림(찢어진 땅은 첫 판정에서)
			var tip := Vector3(feet.x, 0.05, feet.z) + fwd * 1.1
			if vfx != null:
				vfx.star(tip + Vector3(0, 0.3, 0), AMBER, 1.4, 0.1, 3.5)
				vfx.sparks(tip, Vector3.UP + fwd * 0.4, Color(1.0, 0.62, 0.24), 18, 10.0, 70.0, 0.5, 0.3, 14.0)
			_debris_burst(tip, 6, Vector3.ZERO, 0.0, 2.0, 4.0, 3.0, 5.5, 0.05, 0.1, 0.6)
			_dust_ring(tip, 10, 0.3, 2.6, 0.5, 1.3, 0.5)
			_flash(tip + Vector3(0, 0.6, 0), AMBER, 2.2, 6.0, 0.22, 0.04)
			shake_req = maxf(shake_req, 0.16)
		"charge":      # 성문 돌파 박참: 뒤로 흙이 터지고 몸에 잿불 꼬리(넓은 잿불 + 흰 심)가 붙는다
			_impact.dust(feet - fwd * 0.4, 6, 0.3, 3.5, 1.2, 0.5, -fwd, 0.2)
			_debris_burst(feet - fwd * 0.3, 5, -fwd, 70.0, 2.0, 4.5, 1.5, 3.0, 0.04, 0.08, 0.0)
			if vfx != null:
				_comet_end()
				if not _fire_tail():
					_comet[0] = vfx.ribbon_begin(Color(AMBER, 1.2), 1.1, 0.3)
				if not _fire_tail():
					_comet[1] = vfx.ribbon_begin(Color(GOLD, 2.0), 0.26, 0.2)
				vfx.star(feet + Vector3(0, 0.9, 0) - fwd * 0.3, AMBER, 1.0, 0.1, 3.0)
			_dust_acc = 0.0
			shake_req = maxf(shake_req, 0.08)
		"coil":        # 선회검 감기: 칼날을 따라 잿불이 감겨 오르고 발밑 흙이 몸을 따라 돈다
			if player_view.model.weapon != null:
				var bp := _blade_points(player_view.model)
				for i in 14:
					var at := bp[0].lerp(bp[1], _rng.randf())
					var tang := (at - feet).cross(Vector3.UP).normalized()
					_glow.emit(at, tang * _rng.randf_range(1.5, 3.0) + Vector3(0, _rng.randf_range(0.3, 1.0), 0),
						0.11, 0.03, _rng.randf_range(0.3, 0.5), Color(1.0, 0.55, 0.18), 0.5, 1.5, 0.0, _rng)
			_dust_ring(feet, 8, 0.4, 1.8, 0.4, 1.1, 0.35)
		"gale_draw":   # 검풍 일섬: 칼날에 바람이 감겨 잿불 가루가 앞으로 쏠림
			if player_view.model.weapon != null:
				var bp := _blade_points(player_view.model)
				for i in 10:
					_glow.emit(bp[0].lerp(bp[1], _rng.randf()), fwd * _rng.randf_range(1.0, 2.5) + Vector3(0, _rng.randf_range(0.2, 0.8), 0),
						0.09, 0.03, _rng.randf_range(0.25, 0.4), AMBER, 0.5, 1.5, 0.0, _rng)
		"ram_raise":   # 파성추 들어 올림: 발밑에 잿불 고리가 깔리고 몸 둘레 공기가 일렁(불빛이 점점 세짐)
			_dust_ring(feet, 14, 0.5, 1.2, 0.5, 1.4, 0.4)
			if vfx != null:
				vfx.light(feet + Vector3(0, 2.2, 0), AMBER, 2.2, 6.0, 0.6)
				for i in 8:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 8.0)
					vfx.sparks(Vector3(feet.x, 0.05, feet.z) + d * 2.2, Vector3.UP - d * 0.5, Color(1.0, 0.55, 0.18), 3, 4.0, 15.0, 0.4, 0.5, 0.0)
		"ram_drop":    # 내리찍기 직전: 달아오른 칼에서 별빛 번쩍(쇠메가 떨어진다)
			if player_view.model.weapon != null and vfx != null:
				var bp := _blade_points(player_view.model)
				vfx.star(bp[1], GOLD, 1.8, 0.12, 4.5)
				_flash(bp[1], AMBER, 2.6, 7.0, 0.16, 0.0)
		"flurry_go":   # 잿불 난무 박참
			_impact.dust(feet - fwd * 0.3, 4, 0.3, 2.6, 1.0, 0.42, -fwd, 0.2)
			_dust_acc = 0.0
		"flurry_wind": # 마지막 휩쓸기 감기: 몸 둘레 잿가루가 회오리처럼 감김
			_dust_ring(feet, 12, 0.6, 1.4, 0.5, 1.3, 0.45)
			for i in 16:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_glow.emit(feet + d * _rng.randf_range(0.8, 1.6) + Vector3(0, _rng.randf_range(0.3, 1.2), 0), d.rotated(Vector3.UP, -PI * 0.5) * 3.5 + Vector3(0, 0.8, 0),
					0.1, 0.03, _rng.randf_range(0.3, 0.45), Color(1.0, 0.55, 0.18), 0.3, 1.2, 0.0, _rng)
		"takeoff":     # 도약: 발밑 먼지 고리 + 작은 돌
			_dust_ring(feet, 12, 0.4, 3.5, 0.5, 1.5, 0.55)
			if vfx != null:   # 낙성「살별」(g1.3.154): 뛰어오르는 몸 뒤로 살별 꼬리(넓은 잿불 + 흰 심)
				_comet_end()
				if not _fire_tail():
					_comet[0] = vfx.ribbon_begin(Color(AMBER, 1.1), 0.9, 0.32)
				if not _fire_tail():
					_comet[1] = vfx.ribbon_begin(Color(GOLD, 2.2), 0.22, 0.22)
				vfx.star(feet + Vector3(0, 0.4, 0), AMBER, 1.0, 0.1, 3.0)
			_debris_burst(feet, 5, Vector3.ZERO, 0.0, 1.5, 3.0, 2.5, 4.0, 0.05, 0.1, 0.0)
			shake_req = maxf(shake_req, 0.06)
		"rune_charge": # 룬 해방 모으기: 발밑에 룬 원이 둘레를 따라 그려지고 칼이 달아오른다
			_rune_decal = _decal(TEX_RUNE, Vector3(feet.x, 0.035, feet.z), Vector2(1, 0), 4.6, 4.6, 0.55, 0.3, 0.75, 0.5, 1.0, GOLD)
			_flash(feet + Vector3(0, 1.6, 0), GOLD, 2.2, 7.0, 0.62, 0.85)
			if vfx != null:   # 멸각「사름」(g1.3.154): 룬 원 가장자리 여섯 꼭짓점에 불이 켜지며 금빛 불티가 솟는다
				for i in 6:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 6.0 + 0.3)
					var base := Vector3(feet.x, 0.05, feet.z) + d * 2.2
					vfx.beam(base, base + Vector3(0, 0.9, 0), Color(GOLD, 1.4), 0.14, 0.6)
					vfx.sparks(base, Vector3.UP, GOLD, 5, 5.0, 12.0, 0.5, 0.45, 0.0)


func _comet_end() -> void:
	if vfx != null:
		for k in 2:
			vfx.ribbon_end(_comet[k])
	_comet = [-1, -1]


func _tick_whirl(pl: Player, dt: float) -> void:
	var on := pl.act == Player.Act.SKILL and pl.look_id() == &"hoeri"
	_whirl_fade = move_toward(_whirl_fade, 1.0 if on else 0.0, dt / (0.12 if on else 0.25))
	_whirl.visible = _whirl_fade > 0.01
	if not _whirl.visible:
		return
	var r := 3.1
	var def: Dictionary = pl.skills.get(pl.skill_key, {}) if pl.look_id() == &"hoeri" else {}
	if def.has("strikes"):
		r = float((def["strikes"] as Array)[0].get("radius", 3.1))
	var feet := player_view.position
	_whirl.position = Vector3(feet.x, 0.55, feet.z)
	_whirl.scale = Vector3(r * 2.1, 1, r * 2.1)
	var m := _whirl.material_override as ShaderMaterial
	m.set_shader_parameter(&"fade", _whirl_fade)
	# 칼끝 각도를 따라 돈다(g1.3.58 기준서 §3-3): 도는 방향은 지난 프레임 각도와 비교해 부드럽게
	if player_view.model != null and player_view.model.weapon != null:
		var tip := _blade_points(player_view.model)[1]
		var a := atan2(tip.z - feet.z, tip.x - feet.x)
		var d := wrapf(a - _whirl_ang, -PI, PI)
		if absf(d) > 0.001:
			_whirl_dir = lerpf(_whirl_dir, signf(d), 1.0 - exp(-21.0 * dt))
		_whirl_ang = a
		m.set_shader_parameter(&"head_ang", a)
		m.set_shader_parameter(&"dirn", 1.0 if _whirl_dir >= 0.0 else -1.0)
		m.set_shader_parameter(&"blade_r", clampf(Vector2(tip.x - feet.x, tip.z - feet.z).length() / (r * 1.05), 0.3, 0.8))
	if on:
		_dust_acc += dt
		while _dust_acc > 0.035:
			_dust_acc -= 0.035
			var a := _rng.randf() * TAU
			var rr := _rng.randf_range(r * 0.45, r * 0.95)
			var radial := Vector3(cos(a), 0, sin(a))
			var tang := Vector3(-sin(a), 0, cos(a))
			if _rng.randf() < 0.5:   # 발밑 먼지 소용돌이(새 연기, g1.3.58 — 옛 흰 솜 뭉치 대신)
				_impact.dust(feet + radial * rr, 1, 0.05, 5.5, 1.5, 0.36, tang)
			if _rng.randf() < 0.5:
				_glow.emit(feet + radial * rr * 0.9 + Vector3(0, _rng.randf_range(0.4, 1.4), 0), tang * _rng.randf_range(5.0, 8.0),
					0.1, 0.04, 0.35, AMBER, 1.0, 2.0, 0.0, _rng)


func _tick_blades(alpha: float, now: float, dt: float) -> void:
	if _blades.is_empty() or not world.data.balance.has("auto"):
		return
	var auto_sec: Dictionary = world.data.section("auto")
	if not auto_sec.has("blades") or (auto_sec["blades"] as Dictionary).has("style"):   # 직업에 칼날 궤도가 없거나 등불 궤도(ClassFx)
		for k in _blades.size():
			_blades[k].visible = false
			if not _blade_trails[k].at.is_empty():
				_blade_trails[k].clear()
		return
	var st := world.blades_state()
	var on := world.auto_on and bool(st["active"]) and world.player.alive and world.quests.scene == ""   # 이야기하는 동안엔 칼을 거둔다(보이는 것만)
	_blade_fade = move_toward(_blade_fade, 1.0 if on else 0.0, dt / (0.2 if on else 0.3))
	var bl: Dictionary = world.data.section("auto")["blades"]
	var n := _blades.size()
	var R := float(bl["radius"])
	var spin := float(bl["spin"])
	var c := player_view.position
	var tt := world.time - (1.0 - alpha) * world.dt
	_blade_mat.set_shader_parameter(&"fade", _blade_fade)
	for k in n:
		var sw := _blades[k]
		var tr := _blade_trails[k]
		if _blade_fade <= 0.01:
			sw.visible = false
			if not tr.at.is_empty():
				tr.clear()
			continue
		sw.visible = true
		var a := tt * spin + TAU * float(k) / float(n)
		var radial := Vector3(cos(a), 0, sin(a))
		var tang := Vector3(-sin(a), 0, cos(a)) * signf(spin)
		var h := 1.05 + 0.1 * sin(tt * 3.0 + float(k) * 2.1)
		var pos := c + radial * R + Vector3(0, h, 0)
		# 칼끝이 앞(도는 쪽), 날 넓은 면이 위(카메라)를 보게 — 조금 안쪽으로 기울여 베는 느낌
		var y := tang
		var x := radial.rotated(y, deg_to_rad(-25.0))
		var z := x.cross(y).normalized()
		var sc := 0.66 * (0.6 + 0.4 * _blade_fade)   # 대검 1.6m × 0.66 ≈ 1m(0.48은 단검처럼 보였다)
		var b := Basis(x, y, z).scaled(Vector3(sc, sc, sc))
		sw.global_transform = Transform3D(b, pos - y * 0.9 * sc)
		# 궤적 띠는 도는 방향에 수직(안쪽 → 바깥)으로 — 칼이 도는 쪽을 향해 있어 칼밑~칼끝으로 이으면 띠 넓이가 0이 되어 안 보였다
		# 띠 머리는 손막이 뒤에 숨기고 날 폭만큼만(g1.3.282): 칼 앞쪽에 넓게 놓았더니 띠 머리가 흰 유리판처럼 칼 곁에 붙어 다녔다
		var mid := pos - y * 0.45 * sc
		tr.push(mid - radial * 0.09, mid + radial * 0.09, now, _blade_fade)
		tr.build(now)


func _tick_ghost(dt: float) -> void:
	if _ghost_t < 0.0:
		if not _ghost_trail.at.is_empty():
			_ghost_trail.build(_clock)   # 잔상이 사라진 뒤에도 궤적은 수명만큼 남아 식는다
		return
	if _ghost.weapon != null:
		var pts := _blade_points(_ghost)
		var k := 0.0
		if _ghost_trail.tip.size() > 0:
			var sp := pts[1].distance_to(_ghost_trail.tip[_ghost_trail.tip.size() - 1]) / maxf(dt, 0.001)
			k = clampf((sp - 3.0) / 9.0, 0.0, 1.0) * (1.0 - smoothstep(0.3, 0.5, _ghost_t))
		_ghost_trail.push(pts[0], pts[1], _clock, k)
		_ghost_trail.build(_clock)
	_ghost_t += dt
	var f := 1.0
	if _ghost_t < 0.06:
		f = _ghost_t / 0.06
	else:
		f = 1.0 - smoothstep(0.22, 0.5, _ghost_t)
	_ghost_mat.set_shader_parameter(&"fade", f * 0.85)
	if _ghost_t > 0.5:
		_ghost_t = -1.0
		_ghost.visible = false
		_ghost.process_mode = Node.PROCESS_MODE_DISABLED


## 대시 연출(g1.3.108): 잔상 두 벌 · 몸 바람 띠 · 칼끝 불티. 박차기·멈춤 흙은 _tick_steps.
func _tick_dash(pl: Player, dt: float, now: float) -> void:
	var dash := pl.act == Player.Act.DASH
	var feet := player_view.position
	if dash:
		if pl.act_t < 0.03:
			_dash_n = 0
		# 잔상: 박찬 직후(0.03초)·미끄러지는 가운데(0.12초)의 자세를 굳혀 남긴다
		var want := 1 if pl.act_t >= 0.03 else 0
		if pl.act_t >= 0.12:
			want = 2
		while _dash_n < mini(want, N_DASH_GHOST):
			var g := _dash_ghosts[_dash_n]
			g.visible = true
			g.process_mode = Node.PROCESS_MODE_INHERIT
			g.global_transform = player_view.global_transform
			var dc: Dictionary = ActorView.DASH_CLIP
			g.play_from(str(dc["anim"]), pl.act_t * float(dc["warp"][0][1]), 0.0, 0.0)
			g.set_one_hand(true)
			g.anim.speed_scale = 0.0
			g.reset_cloak()
			_dash_gt[_dash_n] = 0.0
			_dash_n += 1
		# 칼끝 불티: 끌리는 칼끝에서 뒤로 흩날림
		if player_view.model != null and player_view.model.weapon != null:
			var tip := _blade_points(player_view.model)[1]
			for i in 2:
				_glow.emit(tip + Vector3(_rng.randf_range(-0.1, 0.1), 0.05, _rng.randf_range(-0.1, 0.1)),
					Vector3(-pl.dash_dir.x, 0, -pl.dash_dir.y) * _rng.randf_range(1.0, 3.0) + Vector3(0, _rng.randf_range(0.3, 1.4), 0),
					0.07, 0.02, _rng.randf_range(0.2, 0.4), Color(1.0, 0.58, 0.22), -6.0, 1.5, 0.0, _rng)
	# 몸 바람 띠: 대시 동안만 쌓고, 끝난 뒤엔 남은 띠가 수명만큼 식는다
	var side := Vector3(-sin(player_view.rotation.y + PI * 0.5), 0, -cos(player_view.rotation.y + PI * 0.5))
	if dash:
		_dash_trail.push(feet + Vector3(0, 0.45, 0), feet + Vector3(0, 1.45, 0) + side * 0.05, now, clampf(pl.act_t / 0.04, 0.0, 1.0))
	if not _dash_trail.at.is_empty():
		if not dash and now - _dash_trail.at[_dash_trail.at.size() - 1] > _dash_trail.life:
			_dash_trail.clear()
		else:
			_dash_trail.build(now)
	for i in N_DASH_GHOST:
		if _dash_gt[i] < 0.0:
			continue
		_dash_gt[i] += dt
		var f := smoothstep(-0.02, 0.04, _dash_gt[i]) * (1.0 - smoothstep(0.04, 0.34, _dash_gt[i]))
		_dash_gmat[i].set_shader_parameter(&"fade", f * (0.5 if i == 0 else 0.38))   # 1차 캡처: 더 밝으면 하얀 덩어리
		if _dash_gt[i] > 0.34:
			_dash_gt[i] = -1.0
			_dash_ghosts[i].visible = false
			_dash_ghosts[i].process_mode = Node.PROCESS_MODE_DISABLED


func _tick_debris(dt: float) -> void:
	for i in N_DEBRIS:
		if _deb_life[i] <= 0.0:
			continue
		if _deb_wait[i] > 0.0:
			_deb_wait[i] -= dt
			continue
		_deb_life[i] -= dt
		if _deb_life[i] <= 0.0:
			_deb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		var v := _deb_v[i]
		var p := _deb_p[i]
		var sz := _deb_sz[i]
		var floor_y := sz.y * 0.4
		var resting := p.y <= floor_y + 0.001 and absf(v.y) < 0.01
		if not resting:
			v.y -= GRAV * dt
			p += v * dt
			if p.y < floor_y:
				p.y = floor_y
				if absf(v.y) < 1.6:
					v = Vector3(v.x * 0.5, 0.0, v.z * 0.5)
				else:
					v = Vector3(v.x * 0.55, -v.y * 0.3, v.z * 0.55)
				_deb_w[i] *= 0.55
		else:
			v *= exp(-6.0 * dt)
			p += v * dt
			_deb_w[i] *= exp(-6.0 * dt)
		_deb_v[i] = v
		_deb_p[i] = p
		_deb_a[i] += _deb_w[i] * dt
		_deb_hot[i] = maxf(_deb_hot[i] - dt * 0.9, 0.0)
		var shrink := clampf(_deb_life[i] / 0.4, 0.0, 1.0)
		var b := Basis(_deb_ax[i], _deb_a[i]).scaled(sz * shrink)
		_deb.set_instance_transform(i, Transform3D(b, p))
		_deb.set_instance_custom_data(i, Color(_deb_hot[i], 0, 0, 0))


func _tick_decals(dt: float) -> void:
	for i in N_DECAL:
		if _dec_t[i] < 0.0:
			continue
		_dec_t[i] += dt
		var t := _dec_t[i]
		var m := _dec[i].material_override as ShaderMaterial
		var heat := 1.0 - smoothstep(_dec_hold[i], _dec_hold[i] + _dec_cool[i], t)
		var fade := 1.0 - smoothstep(_dec_stay[i], _dec_stay[i] + 0.8, t)
		m.set_shader_parameter(&"heat", heat)
		m.set_shader_parameter(&"fade", fade)
		if _dec_reveal[i] > 0.0:
			m.set_shader_parameter(&"reveal", clampf(t / _dec_reveal[i], 0.0, 1.0))
		var pop := 0.86 + 0.14 * smoothstep(0.0, 0.08, t)
		_dec[i].scale = _dec_base[i] * Vector3(pop, 1.0, pop)
		if t > _dec_stay[i] + 0.8:
			_dec_t[i] = -1.0
			_dec[i].visible = false
			if i == _rune_decal:
				_rune_decal = -1
			if i == _blast_decal:
				_blast_decal = -1


func _tick_lights(dt: float) -> void:
	for i in N_LIGHT:
		if _light_t[i] < 0.0:
			continue
		_light_t[i] += dt
		var f := _light_t[i] / _light_life[i]
		if f >= 1.0:
			_light_t[i] = -1.0
			_lights[i].visible = false
			continue
		var r := _light_rise[i]
		var e := f / r if f < r and r > 0.0 else pow(1.0 - (f - r) / (1.0 - r), 2.0)
		_lights[i].light_energy = _light_e[i] * e


func _tick_waves(dt: float) -> void:
	for i in N_WAVE:
		if _wave_t[i] < 0.0:
			continue
		_wave_t[i] += dt
		var step := minf(_wave_speed[i] * dt, _wave_left[i])
		_wave_left[i] -= step
		var mi := _waves[i]
		mi.position += _wave_dir[i] * step
		var f := smoothstep(0.0, 0.05, _wave_t[i]) * clampf(_wave_left[i] / 1.2, 0.0, 1.0)
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"fade", f)
		var grow := 0.75 + 0.35 * smoothstep(0.0, 0.25, _wave_t[i])
		mi.scale = Vector3(grow, 1.0, grow)
		if _rng.randf() < 36.0 * dt:
			var side := Vector3(-_wave_dir[i].z, 0, _wave_dir[i].x) * _rng.randf_range(-1.0, 1.0)
			_glow.emit(mi.position + side + Vector3(0, -0.2, 0), -_wave_dir[i] * 2.0 + Vector3(0, 1.0, 0), 0.1, 0.04, 0.3,
				AMBER, 0.5, 2.0, 0.0, _rng)
		# g1.3.64: 칼바람이 땅을 쓸고 지나간 자리 — 0.7m마다 낮은 흙먼지가 양옆으로 갈라진다(기준서 §2-2 L6 같은 연기)
		_wave_dust[i] += step
		if _wave_dust[i] >= 0.7 and quality > 0:
			_wave_dust[i] -= 0.7
			var gp := Vector3(mi.position.x, 0.0, mi.position.z) - _wave_dir[i] * 0.4
			_impact.dust(gp, 2, 0.5, 1.3, 0.95, 0.3, -_wave_dir[i] * 0.5, 0.25)
		if _wave_left[i] <= 0.0:
			_wave_t[i] = -1.0
			mi.visible = false


# ------------------------------------------------------------------ 사건
## 스킬 판정 순간(규칙 사건 skill_strike). 돌려줌 없음 — 흔들림은 shake_req.
func on_skill_strike(e: Dictionary) -> void:
	var key: StringName = e["key"]
	if (world.player.skills.get(key, {}) as Dictionary).has("glyph"):
		_glyph_strike(e)
		return
	var pos: Vector2 = e["pos"]
	var dir: Vector2 = e["dir"]
	var at := Vector3(pos.x, 0, pos.y)
	var fwd := Vector3(dir.x, 0, dir.y)
	var hit := int(e["hits"]) > 0
	var sk: Dictionary = world.player.skills.get(key, {})
	var strikes: Array = sk.get("strikes", [{}])
	var p: Dictionary = strikes[clampi(int(e["i"]), 0, strikes.size() - 1)]
	match StringName(str(sk.get("id", key))):   # 칸이 아니라 끼운 기술(g1.3.178)
		&"hoeri":   # 회오리 한 바퀴 판정: 맞으면 작은 돌(g1.3.58: 납작한 충격 고리는 뺌 — 기준서 §3-3, 결이 칼을 따라 도는 것으로 충분)
			var r := float(p.get("radius", 3.1))
			if hit:   # 판정마다 흔들면 0.2초 박자로 화면이 들썩였다(g1.3.109) — 흔들림은 _tick_whirl의 낮은 떨림 하나로
				_debris_burst(at, 3, Vector3.ZERO, 0.0, 3.0, 6.0, 1.5, 3.0, 0.04, 0.08, 0.0, r * 0.6)
		&"gareum":   # 처형 베기: 앞쪽 300°를 한 번에 휩쓰는 큰 칼 궤적 + 땅을 쓸고 간 먼지 + 맞은 수만큼 묵직하게
			var length := float(p.get("length", 4.4))
			var arc := float(p.get("angle", 300.0))
			# g1.3.53 캡처: 흰 실선처럼 보였다 → 짙은 호박빛 + 덜 밝게(가산 혼합이라 밝으면 하얗게 날아감), 땅 고리도 옅게
			# 칼 궤적 띠는 칼이 휘두르기 시작할 때(_cue "sweep", 0.42초) 띄운다 — 판정(0.48초)에 띄우면 칼이 이미 다 지나간 뒤라 띠가 반 바퀴 늦게 따라왔다(g1.3.53 연속 장면 확인)
			# g1.3.58 기준서 v1 §3-2: 납작한 충격 고리·흰 솜 먼지 대신 칼끝이 긁고 간 호(땅 자국) + 호를 따라 쓸려 나가는 낮은 먼지 막
			_impact.scuff(at, dir, length)
			for i in 12:
				var a := deg_to_rad(lerpf(-arc * 0.5, arc * 0.5, (float(i) + _rng.randf()) / 12.0))
				var d := fwd.rotated(Vector3.UP, a)
				var tang := d.rotated(Vector3.UP, -PI * 0.5)
				_impact.dust(at + d * length * _rng.randf_range(0.75, 0.95), 1, 0.1, 3.2, 1.5, 0.45, (tang + d * 0.4).normalized())
			if hit:
				_debris_burst(at, 6, Vector3.ZERO, 0.0, 3.0, 6.0, 2.0, 4.0, 0.05, 0.1, 0.4, length * 0.6)
			_flash(at + fwd * 1.5 + Vector3(0, 1.2, 0), AMBER, 2.6, 8.0, 0.3, 0.08)
			shake_req = maxf(shake_req, 0.28 if hit else 0.12)
			if bool(e.get("reset", false)):   # 쓰러뜨려 재사용 대기가 풀림: 몸 둘레 금빛 고리 + 칼에서 금빛 불씨
				fx.shock(at, 1.6, 0.4, GOLD, 0.08)
				for i in 16:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 16.0)
					_glow.emit(at + d * 0.6 + Vector3(0, 1.0, 0), d * 2.5 + Vector3(0, 2.0, 0), 0.14, 0.05, 0.45, GOLD, -3.0, 2.0, 0.1, _rng)
		&"jat":   # 잿빛 방벽 받아치기(g1.3.115): 대검을 두 손으로 넓게 휩쓸어 둘레를 밀어냄 — 잿불 호 + 밀려나는 잿가루 고리 + 불씨.
			# 버티며 맞았으면(guard_hits) 불씨가 가득 차 금빛으로 더 크게 터진다(받아치기 1.6배와 맞춤)
			var r := float(p.get("radius", 3.4))
			var strong := world.player.guard_hits > 0
			var col := GOLD if strong else AMBER
			fx.slash(at, dir, 3, r, 340.0, Color(1.0, 0.48, 0.14) if not strong else Color(1.0, 0.7, 0.25), 1.6 if strong else 1.3, 0.32)
			fx.shock(at, r, 0.35, col, 0.06)
			_dust_ring(at, 18, r * 0.4, r * 1.6, 0.8, 2.2, 0.6)
			for i in (30 if strong else 16):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_glow.emit(at + d * _rng.randf_range(0.5, 1.2) + Vector3(0, _rng.randf_range(0.4, 1.3), 0), d * _rng.randf_range(4.0, 8.0) + Vector3(0, _rng.randf_range(0.5, 2.5), 0),
					0.1, 0.03, _rng.randf_range(0.35, 0.6), col, -8.0, 1.2, 0.0, _rng)
			if hit:
				_debris_burst(at, 8, Vector3.ZERO, 0.0, 3.0, 6.0, 1.5, 3.5, 0.04, 0.09, 0.3, r * 0.6)
			_flash(at + Vector3(0, 1.2, 0), col, 3.4 if strong else 2.6, 9.0, 0.32, 0.05)
			if vfx != null:   # 보루「잣」가 무너지며 밖으로 터짐(g1.3.154): 별빛 + 불티 고리, 버텼으면 금빛 기둥이 솟는다
				vfx.star(at + Vector3(0, 1.1, 0), col, 2.0 if strong else 1.4, 0.14, 4.5 if strong else 3.5)
				vfx.ring_burst(at, col, 36 if strong else 22, r * (3.0 if strong else 2.2))
				if strong:
					vfx.beam(at + Vector3(0, 0.1, 0), at + Vector3(0, 7.0, 0), Color(GOLD, 2.2), 0.5, 0.3)
			shake_req = maxf(shake_req, (0.4 if strong else 0.28) if hit else 0.16)
		&"salbyeol":   # 도약 내려찍기(g1.3.56 시범 — 이펙트 기준의 '땅 충격' 묶음): 패인 땅·식는 균열·솟는 돌판·흙먼지·충격파 일렁임
			# 옛 g1.3.53: 빛나는 선 그림 한 장 + 밝은 고리 두 겹 → "이미지로만 대충 만들어 붙인 것 같다"(성훈 님 12-16 18:00)
			var r := float(p.get("radius", 3.6))
			_impact.slam(at, dir, r)
			# 돌 조각: 큰 것 몇 개는 높이·멀리, 잔돌은 많이 낮게(땅을 긁고 굴러감). 가운데 것은 달궈져 있음
			_debris_burst(at, 10, Vector3.ZERO, 0.0, 4.0, 9.0, 5.0, 9.5, 0.1, 0.2, 0.45, r * 0.25)
			_debris_burst(at, 26, Vector3.ZERO, 0.0, 5.0, 11.0, 1.5, 4.5, 0.035, 0.07, 0.2, r * 0.35)
			# 불티: 빠르게 튀고(중력) 짧게 식음 + 느리게 떠오르는 불씨
			for i in 26:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_glow.emit(at + d * _rng.randf_range(0.2, 1.0) + Vector3(0, 0.25, 0), d * _rng.randf_range(5.0, 11.0) + Vector3(0, _rng.randf_range(3.0, 8.0), 0),
					0.09, 0.03, _rng.randf_range(0.35, 0.65), Color(1.0, 0.62, 0.24), -16.0, 1.2, 0.0, _rng)
			for i in 12:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.2, r * 0.5)
				_glow.emit(at + d + Vector3(0, 0.2, 0), Vector3(d.x * 0.2, _rng.randf_range(0.8, 1.8), d.z * 0.2),
					0.08, 0.03, _rng.randf_range(1.2, 2.2), AMBER, 0.6, 0.8, _rng.randf_range(0.1, 0.9), _rng)
			_flash(at + Vector3(0, 1.0, 0), Color(1.0, 0.72, 0.4), 4.2, 11.0, 0.3, 0.05)
			if vfx != null:   # 살별이 떨어진다(g1.3.154): 꼬리를 끊고, 하늘에서 비스듬히 내리꽂는 빛 줄기 + 별빛 + 불티 고리
				_comet_end()
				var sky := at + Vector3(-2.0, 15.0, -3.5)   # 화면 위쪽 하늘에서(+z는 화면 아래라 -z로 기울임 — g1.3.150 교훈)
				vfx.beam(sky, at, Color(GOLD, 1.8), 0.36, 0.26)
				vfx.beam(sky, at, Color(AMBER, 0.8), 1.1, 0.36)
				vfx.star(at + Vector3(0, 0.9, 0), GOLD, 1.8, 0.14, 4.0)
				vfx.ring_burst(at, AMBER, 30, r * 3.0)
			shake_req = maxf(shake_req, 0.48 if hit else 0.36)
		&"neoseol":   # 대지 분쇄: 박은 칼끝에서 앞으로 땅이 0.2초에 걸쳐 찢어지고(첫 판정), 판정마다 그 자리에 바위가 솟구쳐 적을 띄운다
			var i := int(e["i"])
			var center := at + fwd * float(p.get("at", 2.0))
			var r := float(p.get("radius", 1.6))
			if i == 0:
				_impact.rip(at + fwd * 1.0, dir, 6.6, deg_to_rad(18.0))
			_debris_burst(center, 5 + i * 3, Vector3.ZERO, 0.0, 1.0, 3.0, 6.0, 10.0 + 1.5 * i, 0.18, 0.34, 0.7, r * 0.5)
			_debris_burst(center, 8, Vector3.ZERO, 0.0, 2.0, 5.0, 2.0, 5.0, 0.04, 0.08, 0.4, r * 0.7)
			_dust_ring(center, 8 + i * 2, r * 0.4, 3.0 + i, 0.6, 1.4 + 0.3 * i, 0.5)
			if vfx != null:
				vfx.sparks(center, Vector3.UP, Color(1.0, 0.58, 0.2), 10 + i * 4, 9.0 + 2.0 * i, 35.0, 0.55, 0.35, 10.0)
				# 터진 틈에서 불이 치솟는다(판정마다 더 높고 넓게 — 땅이 앞으로 차례로 터져 나간다)
				if rune_fx != null:
					rune_fx.volume(RuneFx.Vol.RIFT if i < 2 else RuneFx.Vol.BURST, center, fwd, Vector3(r * 1.15, 1.7 + 0.9 * i, r * (0.75 + 0.15 * i)), 0.6 + 0.08 * i, 0.8, 0.8)
				if i == 2:
					vfx.star(center + Vector3(0, 0.8, 0), AMBER, 1.6, 0.12, 3.5)
					vfx.light(center + Vector3(0, 0.6, 0), AMBER, 2.4, 6.0, 0.35)
			shake_req = maxf(shake_req, (0.14 + 0.06 * i) * (1.4 if hit else 1.0))
		&"chidaleum":   # 성문 돌파: 0.45 부딪힘(앞에 충격·흙 튐·불꽃) → 0.6 아래에서 위로 올려 베어 띄움(잿불 호 + 솟구치는 돌·불티)
			if int(e["i"]) == 0:
				_comet_end()
				var front := at + fwd * 1.2
				fx.shock(front + Vector3(0, 0.08, 0), 2.2, 0.3, AMBER)
				_impact.dust(front, 8, 0.4, 4.0, 1.2, 0.5, fwd, 0.25)
				if rune_fx != null:   # 부딪힌 힘이 앞으로 뚫고 나간다
					rune_fx.volume(RuneFx.Vol.JET, front + fwd * 1.3, fwd, Vector3(2.7, 2.1, 1.5), 0.5, 0.85, 0.7)
				if vfx != null:
					vfx.star(front + Vector3(0, 1.0, 0), AMBER, 1.6 if hit else 1.1, 0.12, 4.0)
					vfx.sparks(front + Vector3(0, 0.9, 0), fwd, Color(1.0, 0.62, 0.24), 18 if hit else 8, 12.0, 90.0, 0.5, 0.28, 6.0)
				if hit:
					_debris_burst(front, 6, fwd, 90.0, 3.0, 6.0, 2.0, 4.5, 0.05, 0.1, 0.3)
				_flash(front + Vector3(0, 1.0, 0), AMBER, 2.2, 7.0, 0.2, 0.05)
				shake_req = maxf(shake_req, 0.3 if hit else 0.16)
			else:
				var length := float(p.get("length", 3.4))
				fx.slash(at, dir, 2, length, float(p.get("angle", 150.0)), Color(1.0, 0.45, 0.14), 1.7, 0.3)
				_debris_cone(at, fwd, length, deg_to_rad(50.0), 10, 0.06)
				if vfx != null:
					vfx.sparks(at + fwd * 1.5 + Vector3(0, 0.6, 0), Vector3.UP + fwd * 0.3, Color(1.0, 0.62, 0.24), 20, 11.0, 50.0, 0.6, 0.35, 8.0)
					vfx.star(at + fwd * 1.4 + Vector3(0, 1.6, 0), GOLD, 1.4, 0.1, 3.5)
				_flash(at + fwd * 1.5 + Vector3(0, 1.4, 0), AMBER, 2.4, 7.0, 0.22, 0.1)
				shake_req = maxf(shake_req, 0.32 if hit else 0.18)
		&"paengi":   # 선회검 놓음: 칼은 ClassFx가 그린다 — 몸을 푼 자리에 흙먼지 고리 + 던진 쪽으로 쓸린 먼지
			_dust_ring(at, 12, 0.5, 2.6, 0.5, 1.2, 0.45)
			_impact.dust(at + fwd * 0.6, 3, 0.3, 3.0, 1.0, 0.4, fwd, 0.2)
			if rune_fx != null:
				rune_fx._blaze_arc(at + Vector3(0, 0.9, 0), dir, 2.6, 3.6, 0.8, 0.32, 0.0, 0.0)
			shake_req = maxf(shake_req, 0.1)
		&"kalbaram":   # 검풍 일섬: 칼바람이 떠날 때마다 휘두른 쪽으로 흙이 쓸림, 세 번째는 땅을 긁고 크게 흔들림
			var i := int(e["i"])
			var side := fwd.rotated(Vector3.UP, PI * 0.5 if i == 0 else -PI * 0.5)
			_impact.dust(at + fwd * 1.0, 4 + i * 2, 0.4, 3.0 + i, 1.0 + 0.2 * i, 0.4, (fwd + side * 0.6).normalized(), 0.2)
			if i == 2:
				_impact.scuff(at, dir, 3.2)
				_dust_ring(at, 14, 0.6, 3.5, 0.6, 1.6, 0.5)
				_flash(at + fwd * 1.2 + Vector3(0, 1.0, 0), AMBER, 2.6, 8.0, 0.24, 0.06)
			shake_req = maxf(shake_req, 0.28 if i == 2 else 0.1)
		&"me":   # 파성추: 모은 불씨로 달군 칼을 쇠메처럼 — 패인 땅·식는 틈·솟는 돌판 + 잿불 기둥 + 사방 불티 고리 (흩어지는 둘째 고리는 then)
			var center := at + fwd * float(p.get("at", 1.6))
			var r := float(p.get("radius", 3.2))
			var burned := world.player.burned
			_impact.slam(center, dir, r)
			_debris_burst(center, 12, Vector3.ZERO, 0.0, 4.0, 9.0, 6.0, 11.0, 0.1, 0.22, 0.8, r * 0.25)
			_debris_burst(center, 24, Vector3.ZERO, 0.0, 5.0, 11.0, 1.5, 4.5, 0.035, 0.07, 0.3, r * 0.35)
			for k in 24 + 6 * burned:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_glow.emit(center + d * _rng.randf_range(0.2, 1.0) + Vector3(0, 0.25, 0), d * _rng.randf_range(5.0, 12.0) + Vector3(0, _rng.randf_range(3.0, 8.0), 0),
					0.1, 0.03, _rng.randf_range(0.35, 0.65), Color(1.0, 0.55, 0.18), -16.0, 1.2, 0.0, _rng)
			if vfx != null:
				vfx.beam(center + Vector3(0, 0.1, 0), center + Vector3(0, 6.0 + 0.8 * burned, 0), Color(AMBER, 1.6), 0.45, 0.3)
				vfx.beam(center + Vector3(0, 0.1, 0), center + Vector3(0, 4.0, 0), Color(Color(1.0, 0.45, 0.12), 0.7), 1.3, 0.4)
				vfx.star(center + Vector3(0, 0.9, 0), GOLD, 2.0, 0.14, 4.5)
				vfx.ring_burst(center, AMBER, 34 + 4 * burned, r * 3.0)
			_flash(center + Vector3(0, 1.0, 0), Color(1.0, 0.68, 0.35), 4.4, 12.0, 0.32, 0.05)
			shake_req = maxf(shake_req, 0.55 if hit else 0.42)
		&"dorikkae":   # 잿불 난무: 네 번 좌우로 내리치는 짧은 잿불 호(번갈아) → 다섯째 한 바퀴 휩쓸기(둘레 잿불 고리·흙 고리)
			var i := int(e["i"])
			if i < 4:
				fx.slash(at, dir, i % 2, float(p.get("length", 3.2)), float(p.get("angle", 150.0)), Color(1.0, 0.45, 0.14), 1.9, 0.28)
				if hit:
					for k in 8:
						_glow.emit(at + fwd * 1.6 + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.6, 1.3), _rng.randf_range(-0.6, 0.6)),
							fwd * _rng.randf_range(2.0, 4.0) + Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(0.5, 2.0), _rng.randf_range(-1.5, 1.5)),
							0.08, 0.03, _rng.randf_range(0.25, 0.4), Color(1.0, 0.62, 0.25), -10.0, 1.0, 0.0, _rng)
				shake_req = maxf(shake_req, 0.1 if hit else 0.04)
			else:
				var r := float(p.get("radius", 3.4))
				var c := at + fwd * float(p.get("at", 1.0))
				fx.slash(c, dir, 3, r, 360.0, Color(1.0, 0.45, 0.14), 1.7, 0.32)
				_impact.scuff(c, dir, r)
				_dust_ring(c, 16, r * 0.4, r * 1.6, 0.6, 1.8, 0.55)
				if vfx != null:
					vfx.ring_burst(c, AMBER, 26, r * 2.4)
					vfx.star(c + Vector3(0, 1.1, 0), AMBER, 1.6, 0.12, 4.0)
				if hit:
					_debris_burst(c, 8, Vector3.ZERO, 0.0, 3.0, 6.0, 1.5, 3.5, 0.04, 0.09, 0.3, r * 0.6)
				_flash(c + Vector3(0, 1.1, 0), AMBER, 3.0, 9.0, 0.28, 0.05)
				shake_req = maxf(shake_req, 0.36 if hit else 0.2)
		&"sareum":       # 룬 해방 1박: 금빛 가르기 + 앞에 큰 룬 원(곧 터질 자리)이 그려진다
			var length := float(p.get("length", 6.5))
			var half := deg_to_rad(float(p.get("angle", 70.0)) * 0.5)
			# g1.3.64: 빛 부채 그림(fx.slash)·갈라진 부채꼴 그림(TEX_CONE) 뺌 — 금빛 칼 궤적(4겹)이 가르기를 그리고,
			# 땅은 칼끝이 지난 부채꼴을 따라 쓸려 나가는 낮은 먼지 + 돌 조각
			for i in 10:
				var a := lerpf(-half, half, (float(i) + _rng.randf()) / 10.0)
				var d := fwd.rotated(Vector3.UP, a)
				_impact.dust(at + d * length * _rng.randf_range(0.55, 0.9), 1, 0.1, 2.6, 1.3, 0.4, d, 0.25)
			_debris_cone(at, fwd, length, half, 12, 0.12)
			var then: Dictionary = p.get("then", {})
			var ahead := float(then.get("at", 3.4))
			var br := float(then.get("radius", 4.4))
			if _rune_decal >= 0:   # 발밑 모으기 원은 곧 사라지게
				_dec_stay[_rune_decal] = _dec_t[_rune_decal]
			_blast_decal = _decal(TEX_RUNE, at + fwd * ahead, dir, br * 2.15, br * 2.15, 0.6, 0.5, 1.6, 0.32, 1.0, GOLD)
			_flash(at + fwd * 2.0 + Vector3(0, 1.4, 0), GOLD, 3.0, 9.0, 0.35, 0.08)
			shake_req = maxf(shake_req, 0.3)


## 룬 문자 한 획(베기)이 맞힘(g1.3.125): 칼날이 지나간 앞 둘레에 칼 불꽃만 — 땅은 터뜨리지 않는다(글자는 RuneGlyphFx).
func _glyph_strike(e: Dictionary) -> void:
	if str(e.get("shape", "")) == "proj":
		return
	var pos: Vector2 = e["pos"]
	var dir: Vector2 = e["dir"]
	var at := Vector3(pos.x, 0, pos.y) + Vector3(dir.x, 0, dir.y) * 1.6
	if int(e["hits"]) > 0:
		for i in 10:
			_glow.emit(at + Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(0.7, 1.4), _rng.randf_range(-0.8, 0.8)),
				Vector3(dir.x, 0, dir.y) * _rng.randf_range(2.0, 4.0) + Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(0.5, 2.5), _rng.randf_range(-1.5, 1.5)),
				0.08, 0.03, _rng.randf_range(0.25, 0.4), Color(1.0, 0.62, 0.25), -10.0, 1.0, 0.0, _rng)
		shake_req = maxf(shake_req, 0.18)


## 늦게 터지는 판정(룬 해방 2박·잔영 베기·룬 파열).
func on_delayed_strike(e: Dictionary) -> void:
	var kind := str(e["sub"])   # 늦은 판정 종류(then·afterimage·burst)
	var c2: Vector2 = e["center"]
	var center := Vector3(c2.x, 0, c2.y)
	var dir: Vector2 = e["dir"]
	var r := float(e["radius"])
	var hit := int(e["hits"]) > 0
	var dkey := StringName(str((world.player.skills.get(e["key"], {}) as Dictionary).get("id", e["key"])))
	if kind == "then" and dkey == &"me":   # 파성추 둘째 고리(g1.3.181): 박힌 자리에서 잿불 충격파가 바깥으로 퍼지며 흙 고리를 민다
		fx.shock(center + Vector3(0, 0.1, 0), r, 0.45, AMBER)
		fx.shock(center + Vector3(0, 0.1, 0), r * 0.6, 0.35, GOLD, 0.05)
		_dust_ring(center, 22, r * 0.35, r * 1.7, 0.8, 2.4, 0.6)
		if vfx != null:
			vfx.ring_burst(center, Color(1.0, 0.5, 0.15), 30, r * 2.2)
		shake_req = maxf(shake_req, 0.3 if hit else 0.2)
		return
	match kind:
		"then":        # 룬 해방 폭발(g1.3.64): 새겨진 룬 원이 타오르다 터짐 → 패인 땅·식는 틈·솟는 돌판(땅 충격 묶음) + 금빛 불씨 기둥
			# 옛 판: 갈라진 원 그림(TEX_RADIAL) + 납작한 고리 세 겹 + 불꽃 부채 그림 → "이미지로 붙인 것 같다"
			if _blast_decal >= 0:
				_dec_hold[_blast_decal] = _dec_t[_blast_decal] + 0.15
				_dec_stay[_blast_decal] = _dec_t[_blast_decal] + 0.9
			_impact.slam(center, dir, r * 0.8)
			_debris_burst(center, 26, Vector3.ZERO, 0.0, 4.0, 10.0, 5.0, 10.0, 0.06, 0.17, 1.0, 1.0)
			_dust_ring(center, 18, 1.0, 7.5, 1.0, 2.8, 0.65)
			for i in 30:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.6)
				_glow.emit(center + d + Vector3(0, 0.2, 0), Vector3(d.x * 0.6, _rng.randf_range(4.0, 9.0), d.z * 0.6),
					0.22, 0.06, _rng.randf_range(0.5, 0.9), GOLD, -5.0, 0.8, 0.0, _rng)
			_flash(center + Vector3(0, 1.6, 0), GOLD, 4.5, 12.0, 0.55, 0.05)
			if vfx != null:   # 사름(g1.3.154): 룬 원 한가운데에서 하늘로 치솟는 금빛 기둥 + 가장자리 여덟 줄기 + 별빛 + 큰 불티 고리
				vfx.beam(center + Vector3(0, 0.1, 0), center + Vector3(0, 14.0, 0), Color(GOLD, 1.7), r * 0.08, 0.3)
				vfx.beam(center + Vector3(0, 0.1, 0), center + Vector3(0, 9.0, 0), Color(AMBER, 0.6), r * 0.24, 0.42)
				for i in 8:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 8.0)
					var base := center + d * r * 0.85 + Vector3(0, 0.1, 0)
					vfx.beam(base, base + Vector3(0, 5.0, 0), Color(GOLD, 1.6), 0.14, 0.3)
				vfx.star(center + Vector3(0, 1.2, 0), GOLD, 2.2, 0.15, 4.0)
				vfx.ring_burst(center, GOLD, 40, r * 3.0)
			shake_req = maxf(shake_req, 0.5 if hit else 0.36)
		"afterimage":  # 잔영 베기가 벤다: 금빛 칼 궤적
			var p2: Vector2 = e["pos"]
			var sk_len := maxf(r, 2.5)
			# g1.3.64: 빛 부채 그림(fx.slash) 대신 잔상 칼이 그린 금빛 궤적(_ghost_trail) + 칼끝이 스친 자리 먼지
			var gf := Vector3(dir.x, 0, dir.y)
			for i in 5:
				var d := gf.rotated(Vector3.UP, deg_to_rad(lerpf(-70.0, 70.0, float(i) / 4.0)))
				_impact.dust(Vector3(p2.x, 0, p2.y) + d * sk_len * 0.8, 1, 0.08, 1.6, 0.9, 0.32, d, 0.3)
			shake_req = maxf(shake_req, 0.05 if hit else 0.0)
		"unique":      # 고대 유물 효과가 그 자리를 터뜨림(측량대의 추·꺼진 별의 조각): 잿불 주황 룬 원 + 고리 + 불씨(룬 파열보다 크게)
			_decal(TEX_RUNE, center, dir, r * 1.8, r * 1.8, 0.1, 0.35, 0.8, 0.14, 1.0, Gear.grade_color(4))
			_impact.dust(center, 8, 0.4, r * 1.2, 1.1, 0.42, Vector3.ZERO, 0.35)
			for i in 20:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 20.0)
				_glow.emit(center + d * 0.3 + Vector3(0, 0.6, 0), d * _rng.randf_range(4.0, 8.0) + Vector3(0, 2.0, 0),
					0.18, 0.05, 0.45, Gear.grade_color(4), -6.0, 2.0, 0.0, _rng)
			_flash(center + Vector3(0, 1.0, 0), Gear.grade_color(4), 2.6, 7.0, 0.28, 0.08)
			shake_req = maxf(shake_req, 0.1 if hit else 0.04)
		"burst":       # 룬 파열: 쓰러진 자리에서 작은 룬 원이 번쩍 + 고리 + 불씨
			# g1.3.64: 룬 원은 셰이더가 새김(그림 아님), 납작한 충격 고리 대신 바닥을 밀고 나가는 먼지
			_decal(TEX_RUNE, center, dir, r * 1.6, r * 1.6, 0.12, 0.35, 0.7, 0.12, 1.0, AMBER)
			_impact.dust(center, 6, 0.4, 3.2, 1.1, 0.42, Vector3.ZERO, 0.35)
			for i in 14:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 14.0)
				_glow.emit(center + d * 0.3 + Vector3(0, 0.6, 0), d * _rng.randf_range(4.0, 7.0) + Vector3(0, 1.5, 0),
					0.16, 0.05, 0.4, AMBER, -6.0, 2.0, 0.0, _rng)
			_debris_burst(center, 5, Vector3.ZERO, 0.0, 2.0, 5.0, 2.5, 5.0, 0.05, 0.1, 0.8)
			_flash(center + Vector3(0, 1.0, 0), AMBER, 2.2, 6.0, 0.25, 0.08)
			shake_req = maxf(shake_req, 0.06)


## 잔영 베기 시작: 룬빛 잔상이 세 번째 타를 delay초 늦게 똑같이 벤다(평타 3타 열쇠 자세를 판정 조금 앞부터, g1.3.107).
func on_afterimage(e: Dictionary, clip: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var dir: Vector2 = e["dir"]
	var delay := float(e["delay"])
	_ghost.visible = true
	_ghost.process_mode = Node.PROCESS_MODE_INHERIT
	_ghost.position = Vector3(p.x, 0, p.y) - Vector3(dir.x, 0, dir.y) * 0.25
	_ghost.rotation.y = -dir.angle()
	var hit_t := float(clip["hit"])
	_ghost.play_from(str(clip["anim"]), maxf(hit_t - delay, float(clip["from"])), 1.0, 0.0)   # 잔상 칼이 판정(delay초 뒤)에 앞을 지나게
	_ghost.set_one_hand(bool(clip["one_hand"]))
	_ghost_t = 0.0


## 검기 파동 출발.
func on_wave(e: Dictionary) -> void:
	var i := _wave_next
	_wave_next = (_wave_next + 1) % N_WAVE
	var p: Vector2 = e["pos"]
	var d: Vector2 = e["dir"]
	var mi := _waves[i]
	mi.position = Vector3(p.x, 0.5, p.y)   # g1.3.64: 0.75 → 0.5 — 땅을 스치듯(먼지와 붙어 보이게)
	mi.rotation = Vector3(0, -d.angle(), 0)
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"seed", _rng.randf() * 10.0)
	_wave_dust[i] = 0.35
	mi.scale = Vector3.ONE
	_wave_dir[i] = Vector3(d.x, 0, d.y)
	_wave_speed[i] = float(e["speed"])
	_wave_left[i] = float(e["range"])
	_wave_t[i] = 0.0
	mi.visible = true


# ------------------------------------------------------------------ 조각 만들기
func _dust(a: float) -> Color:
	var k := _rng.randf_range(0.85, 1.1)
	return Color(DUST.r * k, DUST.g * k, DUST.b * k, a)


## 바닥 자국 하나: tex, 자리(at = 그림 가운데, 부채꼴은 꽂은 자리), 방향, 크기(길이·폭 m),
## hold(달궈진 채) → cool(식음) → stay(사라지기 시작), reveal(룬 원 그려지는 시간), rune(룬 선 세기), 색.
func _decal(tex: Texture2D, at: Vector3, dir: Vector2, length: float, width: float, hold: float, cool: float, stay: float,
		reveal: float, rune: float, color: Color) -> int:
	var i := _dec_next
	_dec_next = (_dec_next + 1) % N_DECAL
	if i == _rune_decal:
		_rune_decal = -1
	if i == _blast_decal:
		_blast_decal = -1
	var mi := _dec[i]
	var fwd := Vector3(dir.x, 0, dir.y)
	var center := at
	if tex == TEX_CONE:
		center = at + fwd * length * 0.5
	mi.position = Vector3(center.x, 0.03 + 0.002 * float(i), center.z)
	mi.rotation = Vector3(0, -dir.angle(), 0)
	_dec_base[i] = Vector3(length, 1.0, width)
	mi.scale = _dec_base[i]
	mi.material_override = _dec_seal[i] if tex == TEX_RUNE else _dec_glyph[i]
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(&"press" if tex == TEX_RUNE else &"tex", tex)
	if tex == TEX_RUNE:
		m.set_shader_parameter(&"seed", _rng.randf() * 10.0)
	m.set_shader_parameter(&"hot", color)
	m.set_shader_parameter(&"rune", rune)
	m.set_shader_parameter(&"reveal", 0.0 if reveal > 0.0 else 1.0)
	m.set_shader_parameter(&"heat", 1.0)
	m.set_shader_parameter(&"fade", 1.0)
	m.set_shader_parameter(&"scorch", 0.75 if tex == TEX_RUNE else 0.85)
	mi.visible = true
	_dec_t[i] = 0.0
	_dec_hold[i] = hold
	_dec_cool[i] = cool
	_dec_stay[i] = stay
	_dec_reveal[i] = reveal
	return i


## 짧은 불빛: rise = 밝아지는 데 쓰는 몫(0~1), 나머지는 제곱으로 꺼짐. 그래픽 '하'에서는 생략.
func _flash(at: Vector3, color: Color, energy: float, rng: float, life: float, rise: float) -> void:
	if quality <= 0:
		return
	var i := _light_next
	_light_next = (_light_next + 1) % N_LIGHT
	var l := _lights[i]
	l.position = at
	l.light_color = color
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.visible = true
	_light_t[i] = 0.0
	_light_life[i] = life
	_light_e[i] = energy
	_light_rise[i] = clampf(rise, 0.0, 0.95)


## 돌 조각 n개: dir가 0이면 사방, 아니면 dir 둘레 spread도. ring = 가운데에서 이만큼 떨어진 곳에서 튀어나옴.
func _debris_burst(at: Vector3, n: int, dir: Vector3, spread: float, sp0: float, sp1: float, up0: float, up1: float,
		sz0: float, sz1: float, hot: float, ring := 0.0) -> void:
	if quality <= 0:
		n = (n + 1) / 2
	for j in n:
		var d: Vector3
		if dir.length_squared() < 0.01:
			d = Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		else:
			d = dir.normalized().rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-spread, spread) * 0.5))
		var start := at + d * (ring * _rng.randf_range(0.5, 1.0)) + Vector3(0, 0.15, 0)
		_debris_one(start, d * _rng.randf_range(sp0, sp1) + Vector3(0, _rng.randf_range(up0, up1), 0),
			_rng.randf_range(sz0, sz1), hot * _rng.randf_range(0.5, 1.0), 0.0)


## 부채꼴 안 곳곳에서 바위가 솟구친다(꽂은 자리에서 멀수록 늦게 — 땅이 찢어져 나가는 물결).
func _debris_cone(at: Vector3, fwd: Vector3, length: float, half: float, n: int, sweep: float) -> void:
	if quality <= 0:
		n = (n + 1) / 2
	for j in n:
		var d := _rng.randf_range(0.8, length * 0.95)
		var dd := fwd.rotated(Vector3.UP, _rng.randf_range(-half, half) * 0.85)
		var big := _rng.randf() < 0.3
		_debris_one(at + dd * d + Vector3(0, 0.1, 0), dd * _rng.randf_range(0.5, 2.5) + Vector3(0, _rng.randf_range(5.0, 9.5), 0),
			_rng.randf_range(0.14, 0.24) if big else _rng.randf_range(0.06, 0.13), _rng.randf_range(0.4, 1.0), d / length * sweep)


func _debris_one(p: Vector3, v: Vector3, size: float, hot: float, wait: float) -> void:
	var i := _deb_next
	_deb_next = (_deb_next + 1) % N_DEBRIS
	_deb_p[i] = p
	_deb_v[i] = v
	_deb_ax[i] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	if _deb_ax[i].length_squared() < 0.5:
		_deb_ax[i] = Vector3.UP
	_deb_a[i] = _rng.randf() * TAU
	_deb_w[i] = _rng.randf_range(-14.0, 14.0)
	size *= 1.4
	_deb_sz[i] = Vector3(size * _rng.randf_range(0.8, 1.4), size * _rng.randf_range(0.6, 1.0), size * _rng.randf_range(0.8, 1.3))
	_deb_life[i] = _rng.randf_range(1.6, 2.6)
	_deb_hot[i] = hot
	_deb_wait[i] = wait
	var k := _rng.randf_range(0.75, 1.15)
	_deb.set_instance_color(i, Color(0.36 * k, 0.33 * k, 0.3 * k))
	_deb.set_instance_custom_data(i, Color(hot, 0, 0, 0))
	_deb.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), p))


## 발밑에서 바깥으로 퍼지는 흙먼지 고리.
## 바닥 먼지 고리(g1.3.58: 옛 흰 솜 뭉치 fx_puff 대신 GroundImpact의 부피 렌더 연기 — 기준서 v1 §2-2 L6, size0은 이제 안 씀).
func _dust_ring(at: Vector3, n: int, r0: float, speed: float, _size0: float, size1: float, a: float) -> void:
	if quality <= 0:
		n = (n + 1) / 2
	_impact.dust(at, n, r0, speed, size1 * 0.9, a * 0.85)


## 바위 조각 메시: 정이십면체 꼭짓점을 무작위로 밀고 당겨 각진 돌(면마다 평평한 그늘).
static func _rock_mesh() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vs: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6],
		[7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in vs.size():
		vs[i] = vs[i].normalized() * r.randf_range(0.72, 1.12) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in fs:
		var a := vs[int(f[0])]
		var b := vs[int(f[1])]
		var c := vs[int(f[2])]
		var nrm := (b - a).cross(c - a).normalized()
		for p: Vector3 in [a, b, c]:
			st.set_normal(nrm)
			st.add_vertex(p)
	return st.commit()


## 검기 초승달 메시(땅과 나란한 판): 앞 +X 기준 ±arc/2, UV.x = 호 따라 0→1, UV.y = 안 0 → 바깥 1.
static func _arc_mesh(r0: float, r1: float, arc_deg: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var half := deg_to_rad(arc_deg) * 0.5
	for s in segs:
		var u0 := float(s) / segs
		var u1 := float(s + 1) / segs
		var a0 := lerpf(half, -half, u0)
		var a1 := lerpf(half, -half, u1)
		# 가운데가 앞으로 나온 초승달(바깥 호는 원, 안쪽 호는 덜 휜 원 — 가운데가 두껍고 끝이 뾰족)
		var k0 := sin(PI * u0)
		var k1 := sin(PI * u1)
		var i0 := r1 - (r1 - r0) * k0
		var i1 := r1 - (r1 - r0) * k1
		var p00 := Vector3(cos(a0) * i0, 0, sin(a0) * i0)
		var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * i1, 0, sin(a1) * i1)
		var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		for v: Array in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)],
				[p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()
