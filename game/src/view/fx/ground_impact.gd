class_name GroundImpact
extends Node3D
## 땅을 내려찍는 큰 일격(g1.3.56 이펙트 기준 '땅 충격' 묶음) — 첫 적용: R 도약 내려찍기.
## 성훈 님 12-16 18:00 지적("이미지로만 대충 만들어 붙인 것 같다")에 대한 답: 그림 한 장 대신 여러 겹의 '진짜 재료'.
##   ① 충격파 일렁임 — 공기가 휘어 뒤 화면이 바깥으로 밀림(색 없음)
##   ② 패인 땅 — 높이에서 만든 법선·가림 + 실사 불탄 땅 질감(Forward+는 Decal로 바닥·돌길에 투영, 웹은 빛 받는 판)
##   ③ 틈 속 열 — 흑체 색 단계로 바깥 가는 틈부터 식고 가운데가 가장 오래 빨갛게 남음 + 식어 가는 불빛
##   ④ 솟구친 돌판 — 둘레 땅이 판째로 들려 솟았다가(땅속이던 면은 달궈짐) 몇 초 뒤 가라앉음
##   ⑤ 흙먼지 뭉치 — 3D 부피로 렌더한 64장 플립북. 바닥을 따라 밀려 나가는 고리 + 가운데 달아오른 연기 기둥 + 틈에서 오르는 실연기
## g1.3.58: 같은 묶음에 '찢어지는 땅'(rip — E 대지 가르기, 이펙트 기준서 v1 §3-1)을 더함. 칼 박은 자리에서 앞으로
##   틈이 0.2초에 걸쳐 열리고(열·돌판·먼지가 앞쪽으로 차례로), 골 양옆 판이 골 쪽으로 들리고, 끝에서 큰 바위가 솟는다.
## 돌 조각·불씨·순간 불빛·화면 흔들림은 SkillFx가 함께 낸다. 색은 주인공 쪽 잿불·호박·금빛(#d8344c는 적 전용이라 안 씀).

const DIRT := Color(0.5, 0.42, 0.34)   ## 패인 땅의 빛깔: 구운 그림은 허연 석회처럼 떠 보여 흙빛으로 눌러 준다
const ALBEDO: Texture2D = preload("res://assets/fx/crater_albedo.png")
const NORMAL: Texture2D = preload("res://assets/fx/crater_normal.png")
const ORM: Texture2D = preload("res://assets/fx/crater_orm.png")
const HEAT: Texture2D = preload("res://assets/fx/crater_heat.png")
const SMOKE: Texture2D = preload("res://assets/fx/smoke_puff.png")
const ROCK_ALB: Texture2D = preload("res://assets/textures/ground_trail_diff.jpg")
const ROCK_NOR: Texture2D = preload("res://assets/textures/ground_trail_nor.jpg")
const HEAT_SHADER: Shader = preload("res://src/view/shaders/crater_heat.gdshader")
const SURF_SHADER: Shader = preload("res://src/view/shaders/crater_surface.gdshader")
const DISTORT_SHADER: Shader = preload("res://src/view/shaders/shock_distort.gdshader")
const SLAB_SHADER: Shader = preload("res://src/view/shaders/slab_rock.gdshader")
const SMOKE_SHADER: Shader = preload("res://src/view/shaders/fx_smoke.gdshader")
const SMOKE_PLAIN: Shader = preload("res://src/view/shaders/fx_smoke_plain.gdshader")   ## 화면을 읽지 않는 가벼운 갈래(그래픽 하·최하)
const CHUNKS: PackedScene = preload("res://assets/fx/slab_chunks.glb")   ## 깨진 땅 덩어리 4종(tools/fx/build_slabs.py)
const RIP_ALBEDO: Texture2D = preload("res://assets/fx/rip_albedo.png")
const RIP_NORMAL: Texture2D = preload("res://assets/fx/rip_normal.png")
const RIP_ORM: Texture2D = preload("res://assets/fx/rip_orm.png")
const RIP_HEAT: Texture2D = preload("res://assets/fx/rip_heat.png")
const SCUFF_ALBEDO: Texture2D = preload("res://assets/fx/scuff_albedo.png")
const SCUFF_NORMAL: Texture2D = preload("res://assets/fx/scuff_normal.png")
const SCUFF_ORM: Texture2D = preload("res://assets/fx/scuff_orm.png")

const TEX_M := 8.4            ## 패인 땅 그림 한 변(m) — tools/fx/build_crater.py --meters와 같아야 함
const N_SLOT := 3            ## 패인 땅(slam) 자리 수
const N_RIP := 2             ## 찢어진 땅(rip) 자리 수 — 자리 번호 N_SLOT부터
const RIP_W := 6.4           ## 찢어진 땅 그림 옆 너비(m) — tools/fx/build_rip.py --width와 같아야 함
const RIP_L := 8.0           ## 앞 길이(m) — --length
const RIP_BACK := 0.5        ## 칼 박은 자리 뒤로 남긴 길이(m) — --back
const RIP_REF := 7.0         ## 그림을 구운 기준 판정 길이(m, balance skill_e length)
const RIP_PROP := 0.2        ## 틈이 끝까지 열리는 시간(초)
const N_SCUFF := 2           ## 긁힌 호(scuff — W 처형 베기, g1.3.58) 자리 수 — 자리 번호 N_SLOT + N_RIP부터
const SCUFF_M := 10.4        ## 긁힌 호 그림 한 변(m) — tools/fx/build_scuff.py --meters
const SCUFF_REF := 4.4       ## 그림을 구운 칼끝 반지름(m) — --reach
const SCUFF_HOLD := 3.0
const N_SLAB := 12            ## 한 번에 솟는 돌판 수
const N_SMOKE := 96
const HOLD := 5.5             ## 패인 땅이 그대로 있는 시간
const GONE := 2.0             ## 사라지는 시간
const SLAB_UP := 0.09         ## 돌판이 솟는 시간
const SLAB_STAY := 3.4
const SLAB_DOWN := 1.0
const RING_T := 0.26          ## 충격파 일렁임이 다 퍼지는 시간
const DISTORT_ON := false

var quality := 1
static var _puffs := {}       ## 이름 → 먼지 재질
static var _plain := false
const COLD_CRACK := Color(0.075, 0.055, 0.042)   ## 달아오르지 않은 틈 속
var fissure := Callable()   ## 쪼개진 땅(PathFx._fissure). 구운 틈 그림은 한 점에서 뻗는 주황 거미줄로 보여, 이것이 있으면 그림 대신 진짜 틈을 낸다
var _decal_ok := false        ## Forward+·Mobile = Decal, 웹(Compatibility) = 빛 받는 판
var _rng := RandomNumberGenerator.new()

# 자리(슬롯)마다
var _kind := PackedInt32Array()          ## 0 패인 땅 · 1 찢어진 땅 · 2 긁힌 호
var _fwd: Array[Vector3] = []            ## 찢어진 땅: 앞 방향
var _origin: Array[Vector3] = []         ## 찢어진 땅: 칼 박은 자리
var _surf: Array[Node3D] = []            ## Decal 또는 MeshInstance3D
var _heat: Array[MeshInstance3D] = []
var _ring: Array[MeshInstance3D] = []
var _light: Array[OmniLight3D] = []
var _slab_mat: Array[ShaderMaterial] = []
var _age := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _scale := PackedFloat32Array()
var _hot := PackedFloat32Array()     ## 1 = 틈이 달아오른다, 0 = 그냥 깨진 땅
var _next := 0
var _rnext := 0
var _cnext := 0

# 돌판(자리마다 N_SLAB)
var _slabs: Array[MeshInstance3D] = []
var _slab_final: Array[Transform3D] = []
var _slab_delay := PackedFloat32Array()   ## 돌판마다 솟기 시작하는 때(초) — 찢어진 땅은 앞쪽일수록 늦게
var _slab_meshes: Array[ArrayMesh] = []

# 흙먼지
var _sm: MultiMesh
var _sm_mi: MultiMeshInstance3D
var _sp := PackedVector3Array()
var _sv := PackedVector3Array()
var _s0 := PackedFloat32Array()
var _s1 := PackedFloat32Array()
var _sage := PackedFloat32Array()
var _slife := PackedFloat32Array()
var _sdrag := PackedFloat32Array()
var _slift := PackedFloat32Array()
var _sglow := PackedFloat32Array()
var _srot := PackedFloat32Array()
var _srw := PackedFloat32Array()
var _sflip := PackedFloat32Array()
var _swait := PackedFloat32Array()
var _salpha := PackedFloat32Array()
var _snext := 0


func _ready() -> void:
	_rng.seed = 41
	var method := RenderingServer.get_current_rendering_method()
	_decal_ok = method == "forward_plus" or method == "mobile"
	var chunks := CHUNKS.instantiate()
	for c: Node in chunks.find_children("*", "MeshInstance3D", true, false):
		_slab_meshes.append((c as MeshInstance3D).mesh as ArrayMesh)
	chunks.free()
	if _slab_meshes.is_empty():
		for k in 4:
			_slab_meshes.append(_slab_mesh(100 + k * 7))
	var plane := PlaneMesh.new()
	plane.size = Vector2(TEX_M, TEX_M)
	var rip_plane := PlaneMesh.new()
	rip_plane.size = Vector2(RIP_W, RIP_L)
	var scuff_plane := PlaneMesh.new()
	scuff_plane.size = Vector2(SCUFF_M, SCUFF_M)
	var ring := _ring_mesh(0.0, 1.0)
	for i in N_SLOT + N_RIP + N_SCUFF:
		var kind := 0 if i < N_SLOT else (1 if i < N_SLOT + N_RIP else 2)
		_kind.append(kind)
		_fwd.append(Vector3.BACK)
		_origin.append(Vector3.ZERO)
		_make_slot(kind, [plane, rip_plane, scuff_plane][kind], ring)
	_age.resize(N_SLOT + N_RIP + N_SCUFF)
	_radius.resize(N_SLOT + N_RIP + N_SCUFF)
	_scale.resize(N_SLOT + N_RIP + N_SCUFF)
	_hot.resize(N_SLOT + N_RIP + N_SCUFF)
	_hot.fill(1.0)
	_slab_delay.resize(_slabs.size())
	_age.fill(-1.0)
	# 흙먼지 묶음
	_sm = MultiMesh.new()
	_sm.transform_format = MultiMesh.TRANSFORM_3D
	_sm.use_colors = true
	_sm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_sm.mesh = q
	_sm.instance_count = N_SMOKE
	var smat := puff_mat("dust")
	smat.set_shader_parameter(&"atlas", SMOKE)
	smat.set_shader_parameter(&"wisp_tex", RelicLook.NOISE)
	_sm_mi = MultiMeshInstance3D.new()
	_sm_mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
	_sm_mi.multimesh = _sm
	_sm_mi.material_override = smat
	_sm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sm_mi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
	add_child(_sm_mi)
	for a: PackedVector3Array in [_sp, _sv]:
		a.resize(N_SMOKE)
	for a: PackedFloat32Array in [_s0, _s1, _sage, _slife, _sdrag, _slift, _sglow, _srot, _srw, _sflip, _swait, _salpha]:
		a.resize(N_SMOKE)
	_slife.fill(0.0)
	for i in N_SMOKE:
		_sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


## 먼지(dust)와 김(steam)이 저마다 함께 쓰는 재질. 그래픽 단계가 바뀌면 plain_dust가 셰이더를 한꺼번에 갈아 끼운다.
static func puff_mat(what: String) -> ShaderMaterial:
	if not _puffs.has(what):
		var m := ShaderMaterial.new()
		m.shader = SMOKE_PLAIN if _plain else SMOKE_SHADER
		_puffs[what] = m
	return _puffs[what]


static func plain_dust(on: bool) -> void:
	_plain = on
	for m: ShaderMaterial in _puffs.values():
		m.shader = SMOKE_PLAIN if on else SMOKE_SHADER


func _make_slot(kind: int, mesh: PlaneMesh, ring: ArrayMesh) -> void:
	var rip := kind == 1
	var alb: Texture2D = [ALBEDO, RIP_ALBEDO, SCUFF_ALBEDO][kind]
	var nor: Texture2D = [NORMAL, RIP_NORMAL, SCUFF_NORMAL][kind]
	var orm: Texture2D = [ORM, RIP_ORM, SCUFF_ORM][kind]
	# 긁힌 호(kind 2)는 고급 그래픽에서도 빛 받는 판으로(g1.3.67): Decal로 그리면 평타 3타 자국 위에 대지 가르기를 쓴 뒤
	# 화면 32px 칸 단위로 자국 상자 일부가 밝은 네모로 떴다(소프트웨어 그리기 캡처, Forward+ 칸 나눔 쪽 문제로 좁힘 — 원인 미확정).
	# 긁힌 자국은 평평한 땅에만 남는 옅은 자국이라 판으로도 충분하다. 패인 땅·찢어진 땅은 그대로 Decal.
	if _decal_ok and kind != 2:
		var d := Decal.new()
		d.size = Vector3(mesh.size.x, 1.6, mesh.size.y)
		d.texture_albedo = alb
		d.texture_normal = nor
		d.texture_orm = orm
		d.albedo_mix = 0.92
		d.normal_fade = 0.35       # 옆을 향한 면(벽·통나무 옆면)에는 덜 묻게
		d.cull_mask = 0xFFFFF & ~(CharacterModel.ACTOR_LAYER | CharacterModel.HERO_LAYER)   # 몸·솟은 돌판·튀는 돌에는 안 묻게
		d.upper_fade = 0.25
		d.lower_fade = 0.25
		d.visible = false
		add_child(d)
		_surf.append(d)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var sm := ShaderMaterial.new()
		sm.shader = SURF_SHADER
		sm.set_shader_parameter(&"albedo_tex", alb)
		sm.set_shader_parameter(&"normal_tex", nor)
		sm.set_shader_parameter(&"orm_tex", orm)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_surf.append(mi)
	var hm := MeshInstance3D.new()
	hm.mesh = mesh
	var hmat := ShaderMaterial.new()
	hmat.shader = HEAT_SHADER
	hmat.set_shader_parameter(&"heat_tex", RIP_HEAT if rip else HEAT)
	# 웹(Compatibility)은 빛 번짐·톤 매핑이 달라 같은 세기면 틈이 새빨간 네온처럼 날아간다(g1.3.56 캡처) → 낮춤
	hmat.set_shader_parameter(&"energy", 4.0 if _decal_ok else 1.6)
	hmat.set_shader_parameter(&"prop", RIP_PROP if rip else 0.0)
	hm.material_override = hmat
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hm.visible = false
	add_child(hm)
	_heat.append(hm)
	var rm := MeshInstance3D.new()
	rm.mesh = ring
	var rmat := ShaderMaterial.new()
	rmat.shader = DISTORT_SHADER
	rm.material_override = rmat
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rm.visible = false
	add_child(rm)
	_ring.append(rm)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.14)
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	l.light_specular = 0.2
	l.visible = false
	add_child(l)
	_light.append(l)
	var slm := ShaderMaterial.new()
	slm.shader = SLAB_SHADER
	slm.set_shader_parameter(&"albedo_tex", ROCK_ALB)
	slm.set_shader_parameter(&"normal_tex", ROCK_NOR)
	_slab_mat.append(slm)
	for j in N_SLAB:
		var sl := MeshInstance3D.new()
		sl.mesh = _slab_meshes[j % _slab_meshes.size()]
		sl.material_override = slm
		sl.layers = CharacterModel.ACTOR_LAYER
		sl.visible = false
		add_child(sl)
		_slabs.append(sl)
		_slab_final.append(Transform3D())


## 셰이더 미리 그리기용: 조각마다 하나씩 at 둘레에 보이게 켜서 돌려준다(불러오는 화면에서 — 끝나면 clear_all()).
func warm_show(at: Vector3) -> Array[Node]:
	_surf[0].position = at
	_surf[0].visible = true
	_heat[0].position = at + Vector3(0, 0.04, 0)
	_heat[0].visible = true
	_ring[0].position = at + Vector3(0, 0.35, 0)
	_ring[0].visible = true
	_slabs[0].position = at
	_slabs[0].visible = true
	_sm.set_instance_transform(0, Transform3D(Basis(), at + Vector3(0, 1, 0)))
	_sm.set_instance_color(0, Color(1, 1, 1, 0.5))
	var out: Array[Node] = [_surf[0], _heat[0], _ring[0], _slabs[0], _sm_mi]
	var r := N_SLOT
	_surf[r].position = at + Vector3(0.5, 0, 0)
	_surf[r].visible = true
	_heat[r].position = at + Vector3(0.5, 0.04, 0)
	_heat[r].visible = true
	out.append_array([_surf[r], _heat[r]])
	return out


func clear_all() -> void:
	for i in N_SLOT + N_RIP + N_SCUFF:
		_age[i] = -1.0
		_surf[i].visible = false
		_heat[i].visible = false
		_ring[i].visible = false
		_light[i].visible = false
	for s in _slabs:
		s.visible = false
	_slife.fill(0.0)
	for i in N_SMOKE:
		_sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


## 내려찍음. at = 땅 위 자리, dir = 바라보는 방향, radius = 판정 반지름(m).
## hot = false면 틈이 달아오르지 않는다: 무거운 것으로 찍은 적의 자리(g1.3.833 — 주인공의 잿불 틈을 그대로 써서 화살 꽂힌 자리까지 용암처럼 보였다).
func slam(at: Vector3, dir: Vector2, radius: float, hot := true) -> void:
	var i := _next
	_next = (_next + 1) % N_SLOT
	for j in N_SLOT:   # 같은 자리를 거듭 치면 앞 자국은 곧 스러진다(겹치면 허연 원판이 됨)
		if j != i and _age[j] >= 0.0 and _surf[j].position.distance_to(at) < (radius + _radius[j]) * 0.6:
			_age[j] = maxf(_age[j], HOLD + GONE * 0.7)
	var k := radius / 3.6                   # 그림은 R 3.6m 기준으로 구웠다
	_age[i] = 0.0
	_hot[i] = 1.0 if hot else 0.0
	_radius[i] = radius
	_scale[i] = k
	var yaw := _rng.randf() * TAU            # 매번 다른 틈 모양처럼 보이게 돌림
	var surf := _surf[i]
	surf.position = Vector3(at.x, 0.0, at.z)
	surf.rotation = Vector3(0, yaw, 0)
	surf.scale = Vector3(k, 1.0, k) * 0.9
	surf.visible = true
	if surf is Decal:
		(surf as Decal).modulate = Color(DIRT, 1)
	else:
		surf.position.y = 0.1   # 돌길(포장 돌)보다 위 — 비스듬히 내려다봐서 10cm 뜬 차이는 안 보인다
		((surf as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"fade", 1.0)
	var hm := _heat[i]
	hm.position = Vector3(at.x, 0.12, at.z)   # 돌길 위로(낮으면 포장 돌에 가려 틈 빛이 안 보였다 — g1.3.56 첫 캡처)
	hm.rotation = surf.rotation
	hm.scale = Vector3(k, 1.0, k)
	hm.visible = hot
	var hmat := hm.material_override as ShaderMaterial
	hmat.set_shader_parameter(&"age", 0.0)
	hmat.set_shader_parameter(&"fade", 1.0)
	if quality > 0 and fissure.is_valid():
		fissure.call(at, radius * 0.95, Color(1.0, 0.42, 0.1) if hot else COLD_CRACK, 3.6, 1.0, 0.0)
		surf.visible = false
		hm.visible = false
	var rm := _ring[i]
	rm.position = Vector3(at.x, 0.35, at.z)
	rm.scale = Vector3.ONE * 0.2
	# g1.3.56 시범 캡처(Forward+): 일렁임 띠가 둘레보다 밝은 원판으로 보였다(화면 복사 색 차이) → 원인 잡을 때까지 끔
	rm.visible = DISTORT_ON
	var l := _light[i]
	l.position = at + Vector3(0, 0.35, 0)   # 틈 가까이 낮게 — 높으면 가운데 선 주인공을 하얗게 비춤
	l.omni_range = radius * 2.0
	l.light_energy = 0.0
	l.visible = quality > 0 and hot
	_place_slabs(i, at, radius)
	_slab_mat[i].set_shader_parameter(&"heat", _hot[i])
	_emit_smoke(at, radius)


## 땅을 앞으로 찢음(E 대지 가르기). at = 칼을 박은 자리, dir = 앞, length = 판정 길이(m), half = 부채꼴 반각(라디안).
## 틈은 박은 자리에서 끝까지 RIP_PROP초에 걸쳐 열린다(열·돌판·먼지가 앞쪽으로 차례로).
func rip(at: Vector3, dir: Vector2, length: float, half: float) -> void:
	var i := N_SLOT + _rnext
	_rnext = (_rnext + 1) % N_RIP
	var fwd := Vector3(dir.x, 0, dir.y).normalized()
	var k := length / RIP_REF
	_age[i] = 0.0
	_radius[i] = length
	_scale[i] = k
	_fwd[i] = fwd
	_origin[i] = Vector3(at.x, 0.0, at.z)
	var b := Basis(Vector3.UP.cross(fwd), Vector3.UP, fwd)   # 그림 아래(+Z) = 앞
	var side := clampf(tan(half) / tan(deg_to_rad(28.0)), 0.8, 1.25) * clampf(k, 0.85, 1.2)
	var surf := _surf[i]
	surf.basis = b
	surf.scale = Vector3(side, 1.0, k * 0.15)
	surf.position = _rip_center(i, 0.15)
	surf.visible = true
	if surf is Decal:
		(surf as Decal).modulate = Color(DIRT, 1)
	else:
		surf.position.y = 0.1
		((surf as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"fade", 1.0)
	var hm := _heat[i]
	hm.basis = b
	hm.scale = Vector3(side, 1.0, k)
	hm.position = _rip_center(i, 1.0) + Vector3(0, 0.12, 0)
	hm.visible = true
	var hmat := hm.material_override as ShaderMaterial
	hmat.set_shader_parameter(&"age", 0.0)
	hmat.set_shader_parameter(&"fade", 1.0)
	_ring[i].visible = false
	var l := _light[i]
	l.position = _origin[i] + fwd * length * 0.55 + Vector3(0, 0.4, 0)
	l.omni_range = length * 0.8
	l.light_energy = 0.0
	l.visible = quality > 0
	_place_rip_slabs(i, _origin[i], fwd, length)
	_slab_mat[i].set_shader_parameter(&"heat", 1.0)
	_emit_rip_smoke(_origin[i], fwd, length)


## 칼끝이 긁고 간 호(W 처형 베기, g1.3.58 기준서 v1 §3-2 L4). at = 휘두른 몸 자리, dir = 앞, reach = 칼끝 반지름(m).
## 열·돌판·불빛 없이 땅 자국만(칼이 긁은 자국이지 터진 땅이 아님).
func scuff(at: Vector3, dir: Vector2, reach: float) -> void:
	var i := N_SLOT + N_RIP + _cnext
	_cnext = (_cnext + 1) % N_SCUFF
	var fwd := Vector3(dir.x, 0, dir.y).normalized()
	var k := reach / SCUFF_REF
	_age[i] = 0.0
	_radius[i] = reach
	_scale[i] = k
	_fwd[i] = fwd
	_origin[i] = Vector3(at.x, 0.0, at.z)
	var surf := _surf[i]
	surf.basis = Basis(Vector3.UP.cross(fwd), Vector3.UP, fwd)
	surf.scale = Vector3(k, 1.0, k)
	surf.position = _origin[i]
	surf.visible = true
	if surf is Decal:
		(surf as Decal).modulate = Color(DIRT, 0)
	else:
		surf.position.y = 0.08
		((surf as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"fade", 0.0)


## 찢어진 땅 그림의 가운데 자리. open = 앞으로 열린 정도(0~1) — 박은 쪽 끝은 그대로 두고 앞으로만 늘어난다.
func _rip_center(i: int, open: float) -> Vector3:
	var k := _scale[i]
	return _origin[i] + _fwd[i] * ((RIP_L * open * 0.5 - RIP_BACK) * k)


func tick(dt: float) -> void:
	for i in N_SLOT + N_RIP + N_SCUFF:
		if _age[i] < 0.0:
			continue
		_age[i] += dt
		var a := _age[i]
		var r := _radius[i]
		var k := _scale[i]
		# 패인 땅: 박히는 순간 살짝 커지며 자리 잡음 → 그대로 → 흐려짐
		var surf := _surf[i]
		if _kind[i] == 2:   # 긁힌 호: 0.06초에 나타나 SCUFF_HOLD 뒤 흐려짐
			var f2 := smoothstep(0.0, 0.06, a) * (1.0 - clampf((a - SCUFF_HOLD) / GONE, 0.0, 1.0))
			if surf is Decal:
				(surf as Decal).modulate = Color(DIRT, f2)
			else:
				((surf as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"fade", f2)
			if a > SCUFF_HOLD + GONE:
				_age[i] = -1.0
				surf.visible = false
			continue
		if _kind[i] == 0:
			var grow := 0.9 + 0.1 * (1.0 - pow(1.0 - clampf(a / 0.07, 0.0, 1.0), 3.0))
			surf.scale = Vector3(k * grow, 1.0, k * grow)
		elif a <= RIP_PROP + dt:
			var open := lerpf(0.15, 1.0, 1.0 - pow(1.0 - clampf(a / RIP_PROP, 0.0, 1.0), 2.0))
			surf.scale = Vector3(surf.scale.x, 1.0, k * open)
			surf.position = _rip_center(i, open) + Vector3(0, surf.position.y - _origin[i].y, 0)
		var fade := 1.0 - clampf((a - HOLD) / GONE, 0.0, 1.0)
		if surf is Decal:
			(surf as Decal).modulate = Color(DIRT, fade)
		else:
			((surf as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"fade", fade)
		var hmat := _heat[i].material_override as ShaderMaterial
		hmat.set_shader_parameter(&"age", a)
		hmat.set_shader_parameter(&"fade", fade)
		# 충격파 일렁임
		var rm := _ring[i]
		if a < RING_T:
			var u := a / RING_T
			var rr := lerpf(0.4, r * 1.35, 1.0 - pow(1.0 - u, 2.4))
			rm.scale = Vector3(rr, 1.0, rr)
			var rmat := rm.material_override as ShaderMaterial
			rmat.set_shader_parameter(&"strength", 0.03 * (1.0 - u) * (1.0 - u))
			rmat.set_shader_parameter(&"width", lerpf(0.55, 0.18, u))
		elif rm.visible:
			rm.visible = false
		# 식어 가는 불빛(틈 속 열과 같이)
		var l := _light[i]
		if l.visible:
			var e := (2.4 if _kind[i] == 0 else 2.1) * exp(-a * 1.1) * smoothstep(0.0, 0.05 if _kind[i] == 0 else RIP_PROP, a)
			l.light_energy = e
			l.light_color = Color(1.0, lerpf(0.62, 0.32, clampf(a / 1.5, 0.0, 1.0)), lerpf(0.3, 0.08, clampf(a / 1.5, 0.0, 1.0)))
			if a > 4.0:
				l.visible = false
		# 돌판
		_slab_mat[i].set_shader_parameter(&"heat", clampf(1.0 - a / 2.4, 0.0, 1.0) * _hot[i])
		for j in N_SLAB:
			var s := _slabs[i * N_SLAB + j]
			if not s.visible:
				continue
			var fin := _slab_final[i * N_SLAB + j]
			var off := 0.0
			var ua := a - _slab_delay[i * N_SLAB + j]
			if ua < SLAB_UP:
				var u := clampf(ua / SLAB_UP, 0.0, 1.0)
				# 뒤로 살짝 넘쳤다 자리 잡음(back-out)
				var c1 := 1.9
				var e := 1.0 + (c1 + 1.0) * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)
				off = lerpf(-0.9, 0.0, e)
			elif ua > SLAB_STAY:
				var u := clampf((ua - SLAB_STAY) / SLAB_DOWN, 0.0, 1.0)
				off = -0.95 * u * u
				if u >= 1.0:
					s.visible = false
			s.transform = Transform3D(fin.basis, fin.origin + Vector3(0, off, 0))
		if a > HOLD + GONE:
			_age[i] = -1.0
			surf.visible = false
			_heat[i].visible = false
			rm.visible = false
			l.visible = false
	_tick_smoke(dt)


# ------------------------------------------------------------------ 돌판
func _place_slabs(i: int, at: Vector3, radius: float) -> void:
	var n := N_SLAB if quality > 0 else N_SLAB / 2
	var off := _rng.randf() * TAU
	for j in N_SLAB:
		var s := _slabs[i * N_SLAB + j]
		if j >= n:
			s.visible = false
			continue
		var a := off + TAU * (float(j) + _rng.randf_range(-0.3, 0.3)) / float(n)
		var outv := Vector3(cos(a), 0, sin(a))
		var tang := Vector3(-sin(a), 0, cos(a))
		var dist := radius * _rng.randf_range(0.3, 0.72)
		var b := Basis(tang, Vector3.UP, outv)
		b = b * Basis(Vector3.RIGHT, -deg_to_rad(_rng.randf_range(16.0, 42.0)))
		b = b * Basis(Vector3.BACK, deg_to_rad(_rng.randf_range(-12.0, 12.0)))
		var sc := (_rng.randf_range(0.75, 1.05) if j % 3 == 0 else _rng.randf_range(0.45, 0.75)) * clampf(radius / 3.6, 0.7, 1.4)
		b = b.scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.2), sc))
		var pos := at + outv * dist + Vector3(0, _rng.randf_range(-0.04, 0.1), 0)
		_slab_final[i * N_SLAB + j] = Transform3D(b, pos)
		_slab_delay[i * N_SLAB + j] = float(j % 3) * 0.015
		s.transform = Transform3D(b, pos + Vector3(0, -0.9, 0))
		s.visible = true


## 찢어진 땅의 돌판: 골 양옆에 골 쪽 모서리가 들린 판(앞으로 갈수록 크게 — 디아블로4 업히벌), 끝에 큰 바위 둘.
## 앞쪽일수록 늦게 솟는다(틈이 열리는 속도 RIP_PROP).
func _place_rip_slabs(i: int, at: Vector3, fwd: Vector3, length: float) -> void:
	var right := Vector3.UP.cross(fwd)
	var n_side := 10 if quality > 0 else 6
	for j in N_SLAB:
		var s := _slabs[i * N_SLAB + j]
		var v: float
		var lat: float
		var toward: Vector3
		var sc: float
		var tilt: float
		if j < n_side:
			var u := (float(j / 2) + _rng.randf_range(0.1, 0.9)) / float(n_side / 2)
			v = lerpf(1.0, length * 0.8, u)
			var sgn := -1.0 if j % 2 == 0 else 1.0
			var tw := 0.05 + 0.055 * v
			lat = sgn * (tw + _rng.randf_range(0.2, 0.5) * (0.6 + 0.4 * u))
			toward = -right * sgn                          # 골 쪽
			toward = (toward + fwd * _rng.randf_range(-0.25, 0.35)).normalized()
			sc = lerpf(0.5, 1.08, u) * _rng.randf_range(0.85, 1.15)
			tilt = _rng.randf_range(26.0, 50.0)
		elif j < n_side + 2:
			v = length * (0.89 if j == n_side else 0.83)    # 끝에서 터진 자리
			lat = _rng.randf_range(-0.35, 0.35) if j == n_side else _rng.randf_range(0.6, 0.9) * (1.0 if _rng.randf() < 0.5 else -1.0)
			toward = (-fwd + right * _rng.randf_range(-0.4, 0.4)).normalized()   # 박은 쪽을 향해 들림(뒤에서 밀어 올린 바위)
			# g1.3.58 첫 캡처: 1.3~1.6배·38~58°는 비석처럼 곧게 선 기둥으로 보였다 → 낮고 넓게 들린 바위
			sc = (_rng.randf_range(1.05, 1.25) if j == n_side else _rng.randf_range(0.75, 0.95))
			tilt = _rng.randf_range(28.0, 42.0)
		else:
			s.visible = false
			continue
		var outv := toward
		var tang := Vector3.UP.cross(outv).normalized()
		var b := Basis(tang, Vector3.UP, outv)
		b = b * Basis(Vector3.RIGHT, -deg_to_rad(tilt))
		b = b * Basis(Vector3.BACK, deg_to_rad(_rng.randf_range(-14.0, 14.0)))
		b = b.scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.2), sc))
		var pos := at + fwd * v + right * lat + Vector3(0, _rng.randf_range(-0.05, 0.08), 0)
		_slab_final[i * N_SLAB + j] = Transform3D(b, pos)
		_slab_delay[i * N_SLAB + j] = clampf(v / length, 0.0, 1.0) * RIP_PROP + _rng.randf_range(0.0, 0.02)
		s.transform = Transform3D(b, pos + Vector3(0, -0.9, 0))
		s.visible = true


## 돌판 하나: 길쭉한 볼록 다각형(위 = 원래 땅 겉, y 0)을 두께만큼 아래로 민 덩어리. 면마다 평평한 그늘(깨진 돌).
## 위 겉면은 조금 울퉁불퉁, 아래는 더 들쭉날쭉(땅속에서 뜯겨 나온 쪽).
static func _slab_mesh(seed: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var n := r.randi_range(6, 8)
	var top: Array[Vector3] = []
	var bot: Array[Vector3] = []
	var thick := r.randf_range(0.24, 0.34)
	for i in n:
		var a := TAU * (float(i) + r.randf_range(-0.28, 0.28)) / float(n)
		var rad := r.randf_range(0.72, 1.0)
		var p := Vector2(cos(a) * rad * 0.7, sin(a) * rad * 0.42)
		top.append(Vector3(p.x, r.randf_range(-0.025, 0.02), p.y))
		var shrink := r.randf_range(0.7, 0.92)
		bot.append(Vector3(p.x * shrink, -thick * r.randf_range(0.75, 1.25), p.y * shrink))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ct := Vector3(0, 0.01, 0)
	var cb := Vector3(0, -thick * 1.1, 0)
	for i in n:
		var j := (i + 1) % n
		_tri(st, ct, top[j], top[i])        # 위(바깥에서 볼 때 시계 반대 → 앞면이 위)
		_tri(st, cb, bot[i], bot[j])        # 아래
		_tri(st, top[i], top[j], bot[j])    # 옆
		_tri(st, top[i], bot[j], bot[i])
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	for p: Vector3 in [a, b, c]:
		st.set_normal(nrm)
		st.add_vertex(p)


## 고리 판(땅과 나란히): 안 반지름 r0, 바깥 r1. UV.x = 둘레 0→1, UV.y = 안 0 → 바깥 1.
static func _ring_mesh(r0: float, r1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 48
	for s in segs:
		var u0 := float(s) / segs
		var u1 := float(s + 1) / segs
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		for v: Array in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)],
				[p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


# ------------------------------------------------------------------ 흙먼지
func _emit_smoke(at: Vector3, radius: float) -> void:
	var q := 1.0 if quality > 0 else 0.6
	# 바닥을 따라 밀려 나가는 고리(땅에 부딪힌 공기가 먼지를 쓸어 냄)
	var n_ring := int(11 * q)
	var off := _rng.randf() * TAU
	for j in n_ring:
		var a := off + TAU * (float(j) + _rng.randf_range(-0.35, 0.35)) / float(n_ring)
		var d := Vector3(cos(a), 0, sin(a))
		var sp := radius * _rng.randf_range(2.0, 2.8)
		_puff(at + d * radius * 0.22 + Vector3(0, 0.35, 0), d * sp + Vector3(0, _rng.randf_range(0.2, 0.9), 0),
			_rng.randf_range(1.0, 1.4), _rng.randf_range(2.2, 3.0) * radius / 3.6, _rng.randf_range(1.2, 1.8), 3.0, 0.1,
			_rng.randf_range(1.0, 1.4), 0.0, _rng.randf_range(0.22, 0.34))
	# 가운데 달아오른 연기 기둥(아래 불빛을 받음)
	var back := Vector3(-0.7, 0, -0.7)    # 화면 위쪽(카메라 반대) — 가운데 선 주인공을 연기가 덮지 않게
	for j in int(3 * q):
		var o := back * _rng.randf_range(0.6, 1.4) + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
		_puff(at + o + Vector3(0, 0.5, 0), Vector3(o.x * 0.5, _rng.randf_range(1.2, 2.0), o.z * 0.5),
			_rng.randf_range(1.2, 1.6), _rng.randf_range(2.4, 3.2), _rng.randf_range(2.0, 2.8), 0.9, 0.4,
			_rng.randf_range(1.2, 1.6), _rng.randf_range(0.04, 0.18), _rng.randf_range(0.38, 0.5))
	# 식어 가는 틈에서 늦게 오르는 실연기
	for j in int(6 * q):
		var a := _rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * radius * _rng.randf_range(0.1, 0.55)
		_puff(at + o + Vector3(0, 0.3, 0), Vector3(0, _rng.randf_range(0.7, 1.2), 0),
			_rng.randf_range(0.5, 0.8), _rng.randf_range(1.4, 2.0), _rng.randf_range(2.2, 3.0), 0.5, 0.25,
			_rng.randf_range(0.8, 1.2), _rng.randf_range(0.5, 1.6), _rng.randf_range(0.25, 0.38))


## 찢어진 땅 먼지: 틈을 따라 옆으로 밀려 나가는 낮은 먼지 벽(앞쪽일수록 늦게) + 끝에서 터진 덩어리 + 늦은 실연기.
func _emit_rip_smoke(at: Vector3, fwd: Vector3, length: float) -> void:
	var q := 1.0 if quality > 0 else 0.6
	var right := Vector3.UP.cross(fwd)
	var n_wall := int(14 * q)
	for j in n_wall:
		var v := lerpf(0.4, length * 0.85, (float(j) + _rng.randf_range(0.0, 1.0)) / float(n_wall))
		var sgn := -1.0 if j % 2 == 0 else 1.0
		var u := v / length
		_puff(at + fwd * v + right * sgn * _rng.randf_range(0.1, 0.35) + Vector3(0, 0.3, 0),
			right * sgn * _rng.randf_range(1.6, 3.2) + fwd * _rng.randf_range(0.3, 1.2) + Vector3(0, _rng.randf_range(0.5, 1.3), 0),
			_rng.randf_range(0.6, 0.9), _rng.randf_range(1.5, 2.2) * (0.7 + 0.5 * u), _rng.randf_range(1.1, 1.6), 2.6, 0.15,
			_rng.randf_range(0.7, 1.1), u * RIP_PROP, _rng.randf_range(0.42, 0.58))
	var tip := at + fwd * length * 0.88
	for j in int(4 * q):
		var o := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
		_puff(tip + o + Vector3(0, 0.5, 0), o * 1.6 + fwd * _rng.randf_range(0.5, 1.5) + Vector3(0, _rng.randf_range(1.2, 2.2), 0),
			_rng.randf_range(1.0, 1.4), _rng.randf_range(2.2, 3.0), _rng.randf_range(1.6, 2.4), 1.4, 0.3,
			_rng.randf_range(1.1, 1.5), RIP_PROP * 0.9, _rng.randf_range(0.45, 0.6))
	for j in int(5 * q):
		var v := _rng.randf_range(0.8, length * 0.85)
		_puff(at + fwd * v + right * _rng.randf_range(-0.2, 0.2) + Vector3(0, 0.25, 0), Vector3(0, _rng.randf_range(0.6, 1.1), 0),
			_rng.randf_range(0.45, 0.7), _rng.randf_range(1.2, 1.8), _rng.randf_range(2.0, 2.8), 0.5, 0.25,
			_rng.randf_range(0.8, 1.1), _rng.randf_range(0.5, 1.4), _rng.randf_range(0.22, 0.34))


## 작은 흙먼지(칼 박음·발 디딤·도약 등): 같은 부피 렌더 연기로 — 옛 흰 솜 뭉치(fx_puff)를 대신한다(기준서 v1 §2-2 L6).
## n개를 at 둘레에 퍼지게. dir가 있으면 그쪽으로 치우침. size = 다 퍼졌을 때 크기(m).
func dust(at: Vector3, n: int, spread: float, speed: float, size: float, alpha: float, dir := Vector3.ZERO, glow := 0.0) -> void:
	var off := _rng.randf() * TAU
	for j in n:
		var a := off + TAU * (float(j) + _rng.randf_range(-0.35, 0.35)) / float(maxi(n, 1))
		var d := Vector3(cos(a), 0, sin(a))
		if dir != Vector3.ZERO:
			d = (d * 0.6 + dir).normalized()
		_puff(at + d * spread * _rng.randf_range(0.2, 1.0) + Vector3(0, 0.25, 0),
			d * speed * _rng.randf_range(0.6, 1.2) + Vector3(0, _rng.randf_range(0.3, 0.9), 0),
			size * 0.4, size * _rng.randf_range(0.85, 1.15), _rng.randf_range(0.9, 1.4), 3.0, 0.15,
			glow, 0.0, alpha * _rng.randf_range(0.8, 1.1))


func _puff(at: Vector3, vel: Vector3, size0: float, size1: float, life: float, drag: float, lift: float,
		glow: float, wait: float, alpha: float) -> void:
	var i := _snext
	_snext = (_snext + 1) % N_SMOKE
	_sp[i] = at
	_sv[i] = vel
	_s0[i] = size0
	_s1[i] = size1
	_sage[i] = 0.0
	_slife[i] = life
	_sdrag[i] = drag
	_slift[i] = lift
	_sglow[i] = glow
	_srot[i] = _rng.randf_range(-0.6, 0.6)
	_srw[i] = _rng.randf_range(-0.35, 0.35)
	_sflip[i] = 1.0 if _rng.randf() < 0.5 else -1.0
	_swait[i] = wait
	_salpha[i] = alpha


func _tick_smoke(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam != null else Vector3.ZERO
	var live: Array[Vector2] = []    # (거리, 번호) — 먼 것부터 그리게 정렬
	for i in N_SMOKE:
		if _slife[i] <= 0.0:
			continue
		if _swait[i] > 0.0:
			_swait[i] -= dt
			continue
		_sage[i] += dt
		if _sage[i] >= _slife[i]:
			_slife[i] = 0.0
			continue
		var v := _sv[i] * exp(-_sdrag[i] * dt)
		v.y += _slift[i] * dt
		_sv[i] = v
		_sp[i] += v * dt
		_srot[i] += _srw[i] * dt
		live.append(Vector2(-_sp[i].distance_squared_to(cam_pos), float(i)))
	live.sort()
	var k := 0
	for e: Vector2 in live:
		var i := int(e.y)
		var f := _sage[i] / _slife[i]
		var g := 1.0 - pow(1.0 - f, 2.2)
		var sz := lerpf(_s0[i], _s1[i], g)
		_sm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(sz, sz, sz)), _sp[i]))
		var a := _salpha[i] * smoothstep(0.0, 0.06, f) * (1.0 - smoothstep(0.75, 1.0, f))
		_sm.set_instance_color(k, Color(0.95, 0.92, 0.88, a))
		_sm.set_instance_custom_data(k, Color(f, _srot[i], _sglow[i] * pow(maxf(1.0 - f * 1.6, 0.0), 2.0), _sflip[i]))
		k += 1
	for i in range(k, N_SMOKE):
		_sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
