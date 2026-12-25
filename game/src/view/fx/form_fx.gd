class_name FormFx
extends Node3D
## 「다른 기술」이 되는 변화의 모습(성훈 님 12-23 21:49 「이펙트가 커지냐 작아지냐 느낌으로밖에 안 보여, 스킬 컨셉 자체가 바뀌는 게」).
## 진화 줄(evo.<키>.def)에 form이 있으면 바탕 기술의 이펙트를 아예 쓰지 않고(SkillFx·ClassFx·ModFx·RuneFx가 비켜 줌) 여기서 새로 그린다.
## 몸동작도 form으로 고른다(ActorView.FORM_CLIPS). 번개·불티·불덩이 부품은 RuneFx 것을 빌려 쓴다.
##   tornado  떠도는 불회오리   회오리가 몸에서 떨어져 나가 적을 찾아다닌다
##   sky_sword 떨어지는 심판    하늘에서 대검이 내리꽂혀 땅에 박힌다
##   rain     화살비            하늘로 쏜 화살이 커서 자리에 쏟아져 땅에 꽂힌다
##   fence    벼락 우리         화살 말뚝 셋 사이로 번개 벽이 서고 끝에 벼락이 친다
##   jet      불 뿜기           등불 끝에서 불줄기를 뿜으며 커서 쪽으로 휘두른다
##   ice      얼음 이랑         땅에서 얼음 송곳이 앞으로 줄지어 솟았다가 깨진다
##   orbit    몸을 도는 대검    빛으로 벼린 대검 셋이 내 둘레를 돌며 벤다(걸어 다니며 싸움)
##   wave     달리는 불의 성벽  땅에 박은 칼에서 불의 벽이 앞으로 달려 나간다
##   lava     녹은 강           갈라진 땅으로 쇳물 같은 강이 흘러 남는다
##   quake    세 번 우는 땅     뛰어 내려찍으면 바위 고리가 세 번 퍼져 나간다
##   bomb     폭발 화살         땅에 박힌 화살이 달아오르다 크게 터진다
##   stars    도는 별           별 여덟이 몸을 돌다 하나씩 날아가 꽂힌다
##   cloud    먹구름 화살       커서 자리에 먹구름이 떠 벼락을 떨어뜨린다
##   comet    떨어지는 해       타오르는 큰 덩어리가 하늘에서 떨어져 땅을 태운다
##   orb      서리 구슬         천천히 굴러가는 얼음 구슬이 사방으로 얼음살을 쏜다

const TWIST: Shader = preload("res://src/view/shaders/fx_twister.gdshader")
const ICE: Shader = preload("res://src/view/shaders/fx_ice.gdshader")
const LAVA: Shader = preload("res://src/view/shaders/fx_lava.gdshader")
const CLOUD: Shader = preload("res://src/view/shaders/fx_cloud.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const N_SHAFT := 120
const SWORD_K := 2.6

var world: World
var player_view: ActorView
var rune: RuneFx
var quality := 1

var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _zones: Dictionary = {}          ## 장판 id → 그리는 것
var _swords: Array[Dictionary] = []
var _ice: Array[Dictionary] = []
var _shafts: MultiMesh
var _shaft_d: Array[Dictionary] = []
var _shaft_i := 0
var _funnel: ArrayMesh
var _tail: ArrayMesh
var _spike: ArrayMesh
static var _crags: Array[ArrayMesh] = []
var _ice_mat: ShaderMaterial
var _rock_mat: StandardMaterial3D
var _wall: ArrayMesh
var _ember: ArrayMesh
var _projs: Dictionary = {}          ## 날아가는 것 id → 그리는 것(style이 form_으로 시작)
var _quakes: Array[Dictionary] = []


## 이 기술 칸이 「다른 기술」로 바뀌어 있으면 그 이름, 아니면 빈 글.
static func form_of(w: World, key: Variant) -> String:
	return str((w.player.skills.get(key, {}) as Dictionary).get("form", ""))


func setup(w: World, pv: ActorView, rf: RuneFx) -> void:
	world = w
	player_view = pv
	rune = rf
	_rng.seed = 417
	_funnel = _funnel_mesh()
	_tail = _tail_mesh()
	_spike = _spike_mesh()
	_ice_mat = ShaderMaterial.new()
	_ice_mat.shader = ICE
	_ice_mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.albedo_color = Color(0.44, 0.5, 0.6)   # 갓 뜯긴 검은 바위(흙 질감을 쓰면 황토색 찰흙으로 보인다)
	_rock_mat.albedo_texture = preload("res://assets/textures/cliff_rock_diff.jpg")
	_rock_mat.normal_enabled = true
	_rock_mat.normal_texture = preload("res://assets/textures/cliff_rock_nor.jpg")
	_rock_mat.normal_scale = 2.4
	_rock_mat.uv1_triplanar = true
	_rock_mat.metallic_specular = 0.2
	_rock_mat.uv1_scale = Vector3.ONE * 0.9
	_rock_mat.roughness = 0.95
	_wall = _wall_mesh()
	_ember = BoomFx.rock_mesh()
	_shafts = MultiMesh.new()
	_shafts.transform_format = MultiMesh.TRANSFORM_3D
	_shafts.mesh = _arrow_mesh()
	_shafts.instance_count = N_SHAFT
	for i in N_SHAFT:
		_shafts.set_instance_transform(i, _hidden())
		_shaft_d.append({"t": -1.0})
	var mi := MultiMeshInstance3D.new()
	mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
	mi.multimesh = _shafts
	mi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
	add_child(mi)


static func _hidden() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -40, 0))


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## 깔때기(아래 0.28 → 위 1.0, 높이 1): 위로 벌어지는 곡선.
static func _funnel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	var rows := 26
	for j in rows + 1:
		var h := float(j) / float(rows)
		var rad := 0.26 + 0.74 * pow(h, 1.35)
		for i in seg + 1:
			var a := TAU * float(i) / float(seg)
			st.set_uv(Vector2(float(i) / float(seg), h))
			st.set_normal(Vector3(cos(a), -0.35, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * rad, h, sin(a) * rad))
	for j in rows:
		for i in seg:
			var b := j * (seg + 1) + i
			for k: int in [b, b + 1, b + seg + 1, b + 1, b + seg + 2, b + seg + 1]:
				st.add_index(k)
	return st.commit()


## 운석 꼬리(뿌리에서 공을 감싸고 뒤로 가며 좁아짐, 높이 1).
static func _tail_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 21:
		var h := float(j) / 20.0
		var rad := sqrt(clampf(1.0 - pow(1.0 - h / 0.16, 2.0), 0.0, 1.0)) if h < 0.16 else lerpf(1.0, 0.45, pow((h - 0.16) / 0.84, 0.8))
		for i in 33:
			var a := TAU * float(i) / 32.0
			st.set_uv(Vector2(float(i) / 32.0, h))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a) * rad, h, sin(a) * rad))
	for j in 20:
		for i in 32:
			var b := j * 33 + i
			for k: int in [b, b + 1, b + 33, b + 1, b + 34, b + 33]:
				st.add_index(k)
	return st.commit()


## 땅에 꽂힌 화살(길이 0.95, 아래가 촉): 검은 자루 + 잿빛 깃 셋 + 오늬 끝에 남은 불빛.
static func _arrow_mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.013
	cy.bottom_radius = 0.013
	cy.height = 0.95
	cy.radial_segments = 5
	cy.rings = 1
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cy.get_mesh_arrays())
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.13, 0.09, 0.06)
	m.surface_set_material(0, wood)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var o := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		st.set_normal(o.cross(Vector3.UP))
		for p: Vector3 in [Vector3(0, 0.18, 0), o * 0.075 + Vector3(0, 0.3, 0), o * 0.06 + Vector3(0, 0.48, 0), Vector3(0, 0.18, 0), o * 0.06 + Vector3(0, 0.48, 0), Vector3(0, 0.42, 0)]:
			st.add_vertex(p)
	st.commit(m)
	var fin := StandardMaterial3D.new()
	fin.albedo_color = Color(0.5, 0.44, 0.36)
	fin.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(1, fin)
	var nk := CylinderMesh.new()
	nk.top_radius = 0.02
	nk.bottom_radius = 0.02
	nk.height = 0.07
	nk.radial_segments = 5
	nk.rings = 1
	var arr := nk.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		vs[i].y += 0.49
	arr[Mesh.ARRAY_VERTEX] = vs
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.3, 0.14, 0.05)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.5, 0.15)
	em.emission_energy_multiplier = 2.2
	m.surface_set_material(2, em)
	return m


## 땅에서 뜯겨 솟은 바위(높이 1, 네 가지): 덩어리를 여러 면으로 쪼아 낸 모양이라 송곳·종이처럼 반듯하지 않다.
func crag() -> ArrayMesh:
	return crag_at(_rng.randi())


static func crag_at(i: int) -> ArrayMesh:
	if _crags.is_empty():
		for k in 4:
			_crags.append(_crag_mesh(300 + k * 11))
	return _crags[i % 4]


static func _crag_mesh(from: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	var cuts: Array[Plane] = []
	for i in 26:
		var y := rng.randf_range(-0.6, 0.9)
		var a := TAU * (i * 0.382 + rng.randf_range(-0.08, 0.08))
		cuts.append(Plane(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)), rng.randf_range(0.55, 0.95)))
	cuts.append(Plane(Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(-0.6, 0.6)).normalized(), 0.62))   # 부러진 꼭대기
	var tilt := Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))
	var spot := func(i: int, j: int) -> Vector3:
		var v := PI * j / 12.0
		var u := TAU * (i % 18) / 18.0
		var o := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
		var r := 1.2
		for c: Plane in cuts:
			var f := o.dot(c.normal)
			if f > 0.05:
				r = minf(r, c.d / f)
		var p := o * r
		var h := 0.42 + p.y * 0.85   # 아래는 땅에 묻힌다
		var slim := lerpf(0.42, 0.34, clampf(h, 0.0, 1.0)) * (1.0 + 0.16 * sin(h * 19.0 + u * 3.0 + from) * sin(u * 5.0 + from))
		return Vector3(p.x * slim, h, p.z * slim * 0.8) + tilt * maxf(h, 0.0) * 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j in 12:
		for i in 18:
			for q: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]:
				st.set_color(Color(0, 0.5, 0, 0))   # 룬 판 셰이더에서 홈·쇠 없는 맨돌
				st.add_vertex(spot.call(q.x, q.y))
	st.generate_normals()
	return st.commit()


## 얼음 송곳(높이 1): 모난 여섯 면 기둥이 비스듬히 뾰족해진다. 면마다 빛이 달리 튀게 면을 나눠 세움.
static func _spike_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad := [0.2, 0.15, 0.19, 0.14, 0.21, 0.16]
	var top := Vector3(0.05, 1.0, -0.03)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var b := TAU * float(i + 1) / 6.0
		var p0 := Vector3(cos(a) * rad[i], -0.1, sin(a) * rad[i])
		var p1 := Vector3(cos(b) * rad[(i + 1) % 6], -0.1, sin(b) * rad[(i + 1) % 6])
		var q0 := p0 * Vector3(0.78, 0, 0.78) + Vector3(0, 0.55 + 0.1 * float(i % 2), 0)
		var q1 := p1 * Vector3(0.78, 0, 0.78) + Vector3(0, 0.55 + 0.1 * float((i + 1) % 2), 0)
		for tri: Array in [[p0, q0, p1], [p1, q0, q1], [q0, top, q1]]:
			var n := ((tri[2] as Vector3) - (tri[0] as Vector3)).cross((tri[1] as Vector3) - (tri[0] as Vector3)).normalized()
			if n.dot((tri[0] as Vector3) * Vector3(1, 0, 1)) < 0.0:
				n = -n
			var flip := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).dot(n) > 0.0   # 앞면 = 시계 방향
			var o := [0, 2, 1] if flip else [0, 1, 2]
			for k in 3:
				var p: Vector3 = tri[o[k]]
				st.set_normal(n)
				var bc := Color(float(k == 0), float(k == 1), float(k == 2))
				st.set_color(bc)
				st.set_uv(Vector2(0, clampf(p.y, 0.0, 1.0)))
				st.add_vertex(p)
	return st.commit()


## 앞으로 휜 벽(너비 -1~1, 높이 1): 가운데가 앞(+Z)으로 나오고 양 끝은 뒤로 처지며 낮아진다.
static func _wall_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 26
	var rows := 8
	for j in rows + 1:
		var h := float(j) / float(rows)
		for i in seg + 1:
			var x := lerpf(-1.0, 1.0, float(i) / float(seg))
			st.set_uv(Vector2(float(i) / float(seg), h))
			st.set_normal(Vector3(x * 0.5, 0.0, 1.0).normalized())
			st.add_vertex(Vector3(x, h * (1.0 - 0.4 * pow(absf(x), 3.0)), -0.34 * x * x + 0.1 * h * h))
	for j in rows:
		for i in seg:
			var b := j * (seg + 1) + i
			for k: int in [b, b + 1, b + seg + 1, b + 1, b + seg + 2, b + seg + 1]:
				st.add_index(k)
	return st.commit()


## 빛으로 벼린 대검(진짜 칼 모델에 달아오른 빛을 덧씌움).
func _ghost_sword() -> Node3D:
	var sw := CharacterModel.GREATSWORD.instantiate() as Node3D
	var glow := ShaderMaterial.new()   # 쇠는 그대로 보이고 날을 따라 불이 핥는다
	glow.shader = CharacterModel.OVERLAY_SHADER
	glow.set_shader_parameter(&"flash_color", Color(1.0, 0.45, 0.12))
	glow.set_shader_parameter(&"burn", 0.8)
	glow.set_shader_parameter(&"flash", 0.55)
	for n: Node in sw.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_overlay = glow
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sw


func _mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"noise", NOISE)
	m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	return m


## 불 겉면 한 겹(fx_twister): 돌기·감김·흐름·성김·가닥 가늘기.
func _flame(spin: float, twist: float, flow: float, thin: float, fine: float, sway := 0.05, lumps := 0.16) -> ShaderMaterial:
	var m := _mat(TWIST)
	for q: Array in [[&"spin", spin], [&"twist", twist], [&"flow", flow], [&"thin", thin], [&"fine", fine], [&"sway", sway], [&"lumps", lumps], [&"seed", _rng.randf() * 9.0]]:
		m.set_shader_parameter(q[0], q[1])
	return m


func _mesh(parent: Node3D, mesh: Mesh, m: Material, order := 40.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.layers = CharacterModel.ACTOR_LAYER
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = order
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ 사건

## 바뀐 기술의 사건이면 그리고 참(다른 이펙트는 쉬게 함).
func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var f := form_of(world, e["key"])
			if f == "":
				return false
			_strike(f, e)
			return true
		&"sky_pillars":
			if str(e["look"]) == "sky_sword" or str(e["look"]) == "sky_sword_big":
				for j in (e["spots"] as Array).size():
					var ids: Array = e["ids"]
					_drop_sword(e["spots"][j], int(ids[j]) if j < ids.size() else -1, float(e["step"]) * j, float(e.get("fall", 0.3)),
						1.7 if str(e["look"]) == "sky_sword_big" else 1.0)
				return true
		&"melt_burst":
			if form_of(world, e.get("key", e.get("skey", &""))) != "jet":
				return false
			for d: Vector2 in e["dirs"]:   # 용암 숨결: 훑은 줄마다 불기둥이 솟음
				for f: float in [0.25, 0.5, 0.75, 0.98]:
					rune._wait(f * 0.25, rune.blast.bind(_v3((e["pos"] as Vector2) + d * float(e["length"]) * f), 1.2, 0.8))
			return true
		&"ring_wave":
			if form_of(world, e.get("skey", &"")) != "quake":
				return false
			_quakes.append({"at": _v3(e["pos"]), "r": float(e["r0"]), "r1": float(e["r1"]), "v": float(e["speed"]), "wait": float(e["delay"]), "next": 0.0, "first": true})
			return true
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			var one: Vector2 = e.get("one", Vector2.INF)
			if one != Vector2.INF:
				_zone_shot(_zones[int(e["id"])], _v3(one))
			return true
		&"proj_fire", &"proj_end":
			return str(e.get("style", "")).begins_with("form_")
		&"delayed_strike":
			var lk := str(e.get("look", ""))
			if lk == "bomb" or lk == "bomb_small" or lk == "comet":
				_big_blast(_v3(e["center"]), float(e["radius"]), lk)
				return true
			if lk == "orbit_out":
				_orbit_out(_v3(e["center"]), float(e["radius"]))
				return true
			if lk == "orb_pop":
				_ice_burst(_v3(e["center"]), float(e["radius"]) * 0.62, Vector3.ZERO, 4)
				return true
			if lk == "lava_end":
				for f: float in [0.1, 0.28, 0.46, 0.64, 0.82, 1.0]:
					rune._wait(f * 0.3, rune.blast.bind(_v3(e["a"]).lerp(_v3(e["b"]), f), 1.7, 0.9))
				return true
			if lk == "cloud_bolt":
				rune.sky_bolt(_v3(e["center"]), float(e["radius"]), 1.6)
				return true
			if lk == "stars_end":
				for i in 24:
					rune.fling(_v3(e["center"], 1.2), _flat(TAU * i / 24.0) * 16.0, 0.09, 0.35, Color(1.0, 0.82, 0.45, 2.4), 0.0, 1.5, 0.1)
				return true
			if lk.begins_with("sky_sword"):
				_sword_hit(_v3(e["center"]), float(e["radius"]))
				return true
			if lk == "cage_bolt":
				rune.sky_bolt(_v3(e["center"]), float(e["radius"]), 1.5)
				return true
			if lk == "twist_pop":
				rune.blast(_v3(e["center"]), float(e["radius"]) * 0.6, 1.2)
				return true
			if lk == "rain_spear":
				rune.blast(_v3(e["center"]), float(e["radius"]) * 0.55, 1.0)
				return true
	return false


func _strike(form: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var dir: Vector2 = e["dir"]
	var fwd := _v3(dir)
	match form:
		"tornado":
			if int(e["i"]) == 0:   # 휘두른 칼에서 불이 떨어져 나가는 순간
				rune.light(at + fwd * 1.6 + Vector3(0, 1.4, 0), RuneFx.FIRE_L, 6.0, 7.0, 0.35, 0.3)
				rune._shake(0.14)
		"sky_sword":   # 칼을 땅에 꽂아 부름
			_crack(at + fwd * 0.9, 1.4, RuneFx.FIRE, 0.7, 0.0)
			rune._shake(0.2)
		"rain":   # 하늘로 떠나는 화살 다발
			var tip := player_view.model.bow_tip()
			for i in 12:
				rune.fling(tip, Vector3(_r(-3.0, 3.0), _r(26.0, 34.0), _r(-3.0, 3.0)) + fwd * _r(2.0, 7.0), 0.09, 0.5, Color(1.0, 0.72, 0.36, 2.2), 2.0, 0.0, 0.055, 0.012 * i)
			rune.light(tip, RuneFx.FIRE_L, 3.0, 5.0, 0.2)
		"orbit":
			rune.light(at + Vector3(0, 1.4, 0), RuneFx.FIRE_L, 5.0, 7.0, 0.4)
			rune._shake(0.12)
		"wave":
			_crack(at + fwd * 1.4, 2.2, RuneFx.FIRE, 1.0, 0.0)
			rune._shake(0.2)
		"lava":
			_crack(at + fwd * 1.4, 2.0, RuneFx.FIRE, 1.0, 0.0)
			rune._shake(0.22)
		"quake":
			if int(e["i"]) == 0:
				_crack(at + fwd * 1.0, 3.6)
				rune._shake(0.35)
		"bomb", "cloud":
			var bt := player_view.model.bow_tip()
			var to := _v3(e["center"])
			rune.vfx.star(bt, Color(1.0, 0.7, 0.35) if form == "bomb" else Color(0.6, 0.8, 1.0), 1.4, 0.12, 3.5)
			if form == "bomb":
				_shot(bt, to + Vector3(0, 0.3, 0), Color(1.0, 0.56, 0.2))
			else:
				_shot(bt, to + Vector3(0, 3.7, 0), Color(0.55, 0.78, 1.0))
		"stars":
			rune.vfx.star(at + Vector3(0, 1.6, 0), Color(1.0, 0.85, 0.5), 2.2, 0.2, 4.0)
		"comet":
			rune.light(at + Vector3(0, 2.4, 0), RuneFx.FIRE_L, 4.0, 6.0, 0.6)
		"orb":
			rune.light(at + fwd + Vector3(0, 1.4, 0), Color(0.5, 0.78, 1.0), 4.0, 6.0, 0.4)
		"ice":
			if str(e["shape"]) == "circle":
				_ice_burst(_v3(e["center"]), float(e["radius"]), fwd, int(e["i"]))


# ------------------------------------------------------------------ 떨어지는 심판

func _drop_sword(spot: Vector2, id: int, wait: float, fall: float, k: float) -> void:
	var sw := CharacterModel.GREATSWORD.instantiate() as Node3D
	add_child(sw)
	sw.visible = false
	var glow := ShaderMaterial.new()   # 쇠는 그대로 보이고 날을 따라 불이 핥는다
	glow.shader = CharacterModel.OVERLAY_SHADER
	glow.set_shader_parameter(&"flash_color", Color(1.0, 0.45, 0.12))
	glow.set_shader_parameter(&"burn", 0.8)
	glow.set_shader_parameter(&"flash", 0.55)
	for n: Node in sw.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_overlay = glow
	_swords.append({"n": sw, "at": _v3(spot), "id": id, "t": -wait, "fall": fall, "k": k, "glow": glow, "yaw": _rng.randf() * TAU,
		"lean": Vector3(_r(-0.16, 0.16), 0, _r(-0.16, 0.16)), "acc": 0.0})


## 땅이 깨짐: 달아오른 금이 뻗고 흙이 찢어지며 솟고 돌이 튄다(불덩이는 없음).
func _crack(at: Vector3, r: float, c := RuneFx.FIRE, k := 1.0, web := 0.95) -> void:
	if quality <= 0:
		rune.sfx._impact.slam(at, Vector2.from_angle(_rng.randf() * TAU), r * 0.7)
		return
	if web > 0.0:   # 금이 뻗는 것은 땅을 깨는 기술만(기술마다 같은 거미줄이 남지 않게)
		rune.boom.vein(at, r * web, c, 0.1, 2.2, 0.75 * k, 2.6)
	for i in (7 if quality > 0 else 3):   # 솟는 흙먼지: 덩이가 부풀며 옆으로 깔린다
		var u := _flat(_rng.randf() * TAU)
		rune.sfx._impact.dust(at + u * r * _r(0.1, 0.45), 1, 0.2, _r(1.5, 3.5), _r(1.6, 2.4), 0.5, u, 0.5)
	for i in int(5.0 + r * 3.5):
		var o := _flat(_rng.randf() * TAU)
		rune.boom.chunk(at + o * r * _r(0.1, 0.55), o * _r(0.8, 3.6) + Vector3(0, _r(3.5, 8.0), 0), _r(0.2, 0.34) if i % 5 == 0 else _r(0.07, 0.17), _r(1.3, 2.2), c, k)


func _sword_hit(at: Vector3, r: float) -> void:
	_crack(at, r * 1.05, RuneFx.FIRE, 1.0, 0.62)
	rune.boom.shell(at, r * 0.62, RuneFx.FIRE, 0.34, 0.12, 1.2, 1.3, 1.2, 0.8, 0.2)
	rune._streaks(at + Vector3(0, 0.2, 0), r, RuneFx.FIRE, 0.7)
	rune.burn_bodies(at, r, 1.0)
	rune.light(at + Vector3(0, 1.2, 0), RuneFx.FIRE_L, 8.0, r * 2.0 + 4.0, 0.4, 0.2)
	rune._shake(0.2)


func _tick_swords(dt: float) -> void:
	var i := 0
	while i < _swords.size():
		var s := _swords[i]
		s["t"] = float(s["t"]) + dt
		var t := float(s["t"])
		var fall := float(s["fall"])
		var n := s["n"] as Node3D
		if t > fall + 1.9:
			n.queue_free()
			_swords.remove_at(i)
			continue
		i += 1
		if t < 0.0:
			continue
		if t < fall and int(s["id"]) >= 0 and rune.enemy_at.is_valid():
			var q: Vector3 = rune.enemy_at.call(int(s["id"]))
			if q != Vector3.INF:
				s["at"] = Vector3(q.x, 0, q.z)
		n.visible = true
		var k := SWORD_K * float(s["k"])
		var u := clampf(t / fall, 0.0, 1.0)
		var y := lerpf(13.0, 0.0, u * u)
		var out := smoothstep(fall + 1.4, fall + 1.9, t)   # 땅속으로 가라앉으며 꺼짐
		var up := (Vector3.UP + (s["lean"] as Vector3)).normalized()
		# 칼 모델은 +Y가 날 끝(날 길이 약 1.6m) → 뒤집어 끝을 땅으로
		var b := Basis(Quaternion(Vector3.DOWN, up)) * Basis(Vector3.UP, float(s["yaw"]))
		var at: Vector3 = s["at"]
		n.global_transform = Transform3D(b.scaled(Vector3.ONE * k), at + up * (1.6 * k * 0.8 + y - out * 3.6 * float(s["k"])))
		var g := 1.0 if t < fall else maxf(0.0, 1.0 - (t - fall) / 1.2)
		(s["glow"] as ShaderMaterial).set_shader_parameter(&"burn", g)
		(s["glow"] as ShaderMaterial).set_shader_parameter(&"flash", 0.9 * g * g)
		if t < fall:
			s["acc"] = float(s["acc"]) + dt
			while float(s["acc"]) > 0.012:
				s["acc"] = float(s["acc"]) - 0.012
				rune.fling(n.global_position + Vector3(_r(-0.3, 0.3), _r(-1.0, 2.0), _r(-0.3, 0.3)), Vector3(0, _r(-6.0, 1.0), 0), _r(0.08, 0.2), _r(0.18, 0.4),
					Color(1.0, 0.55, 0.18, 1.8), 0.0, 1.0, 0.12, 0.0, 0.05, 0.7)


# ------------------------------------------------------------------ 얼음 이랑

func _ice_burst(at: Vector3, r: float, fwd: Vector3, i: int) -> void:
	var n := 7 if quality > 0 else 4
	for j in n:
		var a := TAU * float(j) / float(n) + _r(-0.3, 0.3)
		var out := _flat(a)
		var far := 0.0 if j == 0 else r * _r(0.35, 0.72)
		var m := MeshInstance3D.new()
		m.layers = CharacterModel.ACTOR_LAYER
		m.mesh = _spike
		m.material_override = _ice_mat
		add_child(m)
		var h := r * (_r(1.5, 1.8) if j == 0 else _r(0.7, 1.2))
		var up := (Vector3.UP + fwd * 0.35 + out * (0.0 if j == 0 else _r(0.25, 0.6))).normalized()
		_ice.append({"n": m, "at": at + out * far, "h": h, "w": h * _r(0.75, 1.0), "up": up, "yaw": _rng.randf() * TAU, "t": -_r(0.0, 0.05), "life": 1.0 + 0.05 * i + _r(0.0, 0.1), "c": Color(0.6, 0.84, 1.0, 1.6)})
	for j in 16:
		var d := _flat(_rng.randf() * TAU)
		rune.fling(at + d * r * 0.4, d * _r(2.0, 7.0) + Vector3(0, _r(3.0, 8.0), 0), _r(0.04, 0.09), _r(0.3, 0.7), Color(0.55, 0.8, 1.0, 1.8), 15.0, 0.8, 0.06)
	rune.light(at + Vector3(0, 1.0, 0), Color(0.5, 0.78, 1.0), 3.6, r * 2.0 + 3.0, 0.45)
	rune.sfx._impact.dust(at, 6, r * 0.5, 2.6, 1.3, 0.35, Vector3.ZERO, 0.0)
	rune.sfx._debris_burst(at, 5, Vector3.ZERO, 0.0, 2.0, 5.0, 2.0, 5.0, 0.04, 0.1, 0.0, r * 0.4)
	rune._shake(0.07 + 0.03 * i)


func _tick_ice(dt: float) -> void:
	var i := 0
	while i < _ice.size():
		var s := _ice[i]
		s["t"] = float(s["t"]) + dt
		var t := float(s["t"])
		var n := s["n"] as MeshInstance3D
		if t >= float(s["life"]):   # 깨져 흩어짐
			var top: Vector3 = (s["at"] as Vector3) + (s["up"] as Vector3) * float(s["h"]) * 0.5
			for j in 5:
				rune.fling(top + Vector3(_r(-0.2, 0.2), _r(-0.5, 0.5), _r(-0.2, 0.2)), _flat(_rng.randf() * TAU) * _r(1.5, 5.0) + Vector3(0, _r(1.0, 5.0), 0), _r(0.05, 0.12), _r(0.35, 0.7),
					s["c"], 16.0, 0.5, 0.05)
			n.queue_free()
			_ice.remove_at(i)
			continue
		i += 1
		var g := 0.001
		if t > 0.0:   # 0.09초에 치솟아 살짝 넘쳤다 자리 잡음
			g = smoothstep(0.0, 0.09, t) * (1.0 + 0.14 * exp(-pow((t - 0.1) / 0.05, 2.0)))
		var b := Basis(Quaternion(Vector3.UP, s["up"])) * Basis(Vector3.UP, float(s["yaw"]))
		n.global_transform = Transform3D(b * Basis.from_scale(Vector3(float(s["w"]) * lerpf(0.6, 1.0, g), float(s["h"]) * g, float(s["w"]) * lerpf(0.6, 1.0, g))), s["at"])


# ------------------------------------------------------------------ 장판(살아 있는 것)

func _add_zone(z: Dictionary) -> Dictionary:
	var rec := {"form": str(z["form"]), "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "end": -1.0, "pos": _v3(z["pos"]), "r": float(z["r"])}
	var at: Vector3 = rec["pos"]
	match str(z["form"]):
		"tornado":
			var n := Node3D.new()
			add_child(n)
			n.position = at
			var mats: Array = []
			for k in 4:   # 속심 → 겉: 겹마다 다른 빠르기로 감긴다
				var m := _flame([2.6, 1.9, 1.45, 1.1][k], [1.5, 1.25, 1.0, 0.8][k], [0.9, 0.7, 0.55, 0.45][k], [0.0, 0.05, 0.1, 0.15][k], [1.0, 1.0, 1.0, 2.0][k], 0.22, 0.2)
				var mi := _mesh(n, _funnel, m, 40.0 + k)
				m.set_shader_parameter(&"heat", [1.0, 0.75, 0.45, 0.2][k])
				var w: float = float(z["r"]) * [0.42, 0.72, 1.0, 1.28][k]
				mi.scale = Vector3(w, float(z["r"]) * [2.0, 2.3, 2.2, 1.7][k], w)
				mats.append(m)
			rec["node"] = n
			rec["mats"] = mats
			rec["light"] = rune.light(at + Vector3(0, 1.6, 0), RuneFx.FIRE_L, 6.0, float(z["r"]) * 2.0 + 4.0, 99.0, 0.3)
		"rain":
			rec["light"] = rune.light(at + Vector3(0, 2.5, 0), RuneFx.FIRE_L, 2.2, float(z["r"]) + 4.0, 99.0, 0.2)
		"fence":
			rec["a"] = at
			rec["b"] = at + _v3(z["dir"]) * float(z["length"])
			_stake(rec["a"], float(z["time"]))
			rec["light"] = rune.light(((rec["a"] as Vector3) + (rec["b"] as Vector3)) * 0.5 + Vector3(0, 1.2, 0), RuneFx.BOLT_L, 3.6, 6.0, 99.0, 0.6)
		"orbit":
			var on := Node3D.new()
			add_child(on)
			on.position = at
			var sw: Array = []
			for k in 3:
				var g := _ghost_sword()
				on.add_child(g)
				sw.append(g)
			rec.merge({"node": on, "mats": [], "sw": sw})
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), RuneFx.FIRE_L, 4.5, 8.0, 99.0, 0.25)
		"lava":
			var ln := Node3D.new()
			add_child(ln)
			ln.position = at + Vector3(0, 0.07, 0)
			var ld := _v3(z["dir"]).normalized()
			ln.rotation.y = atan2(ld.x, ld.z)
			var pm := PlaneMesh.new()   # 너비 x, 길이 z — 앞(+Z)이 UV.y 1
			pm.size = Vector2(float(z["r"]) * 2.9, float(z["length"]))
			pm.center_offset = Vector3(0, 0, float(z["length"]) * 0.5)
			var lm := _mat(LAVA)
			lm.set_shader_parameter(&"span", pm.size)
			lm.set_shader_parameter(&"grow", 0.0)
			_mesh(ln, pm, lm, -20.0)
			rec.merge({"node": ln, "mats": [lm], "d": ld, "len": float(z["length"])})
			rec["light"] = rune.light(at + ld * float(z["length"]) * 0.5 + Vector3(0, 1.4, 0), RuneFx.FIRE_L, 6.0, float(z["length"]) * 0.75, 99.0, 0.3)
		"bomb":
			_shaft(at, Vector3(-0.35, 1, -0.2), 3.0 if float(z["r"]) > 1.5 else 1.6, float(z["time"]))
			rune.mark("scorch", at, 1.7 if float(z["r"]) > 1.5 else 0.9, float(z["time"]) + 0.3, Color(1.0, 0.45, 0.1), 3.0)
			rec["light"] = rune.light(at + Vector3(0, 0.9, 0), RuneFx.FIRE_L, 3.0, 5.0, 99.0, 0.7)
		"stars":
			var sn := Node3D.new()
			add_child(sn)
			var sm := _mat(LAVA)   # 별 = 떨어진 해의 조각: 검은 껍질 틈으로 속불이 보인다
			sm.set_shader_parameter(&"band", 0.0)
			var ss: Array = []
			for k in 8:
				ss.append(_mesh(sn, _ember, sm))
			rec.merge({"node": sn, "mats": [sm], "sw": ss, "shot": 0, "gone": [-9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0]})
			rec["light"] = rune.light(at + Vector3(0, 1.6, 0), Color(1.0, 0.8, 0.45), 3.0, 7.0, 99.0, 0.1)
		"cloud":
			var cn := Node3D.new()
			add_child(cn)
			cn.position = at
			var cm: Array = []
			for k in 9:
				var m := _mat(CLOUD)
				m.set_shader_parameter(&"seed", _rng.randf() * 7.0)
				var qm := QuadMesh.new()
				var mi := _mesh(cn, qm, m, 60.0 + k)
				var o := _flat(TAU * k / 8.0) * float(z["r"]) * (0.0 if k == 8 else 0.55)
				mi.position = o * Vector3(1.0, 1.0, 0.7) + Vector3(0, 3.7 + _r(-0.3, 0.3), 0)
				var w := float(z["r"]) * _r(0.95, 1.25) * (1.3 if k == 8 else 1.0)
				mi.scale = Vector3(w, w * 0.62, 1.0)
				cm.append(m)
			rec.merge({"node": cn, "mats": cm, "flash": 0.0})
			rec["light"] = rune.light(at + Vector3(0, 3.2, 0), RuneFx.BOLT_L, 2.0, float(z["r"]) * 2.0 + 3.0, 99.0, 0.8)
		"comet":
			var kn := Node3D.new()
			add_child(kn)
			var sp := SphereMesh.new()
			sp.radius = 1.0
			sp.height = 2.0
			sp.radial_segments = 28
			sp.rings = 14
			var km := _mat(LAVA)
			km.set_shader_parameter(&"band", 0.0)
			var kb := _mesh(kn, sp, km)
			var big := 1.5 if float(z["r"]) > 1.0 else 0.8
			kb.scale = Vector3(1.0, 0.92, 1.06) * big
			var back := Vector3(-0.42, 1.0, -0.36).normalized()
			var tms: Array = [km]
			for k in 3:   # 뒤로 끌리는 불꼬리 세 겹
				var tm := _flame([0.6, -0.4, 0.3][k], 0.4, [3.0, 2.4, 1.9][k], [-0.06, 0.03, 0.1][k], [1.0, 1.0, 2.0][k], 0.05, 0.25)
				var tail := _mesh(kn, _tail, tm, 30.0 + k)
				tail.basis = Basis(Quaternion(Vector3.UP, back)) * Basis.from_scale(Vector3(big * [0.95, 1.12, 1.35][k], big * [6.0, 4.6, 3.2][k], big * [0.95, 1.12, 1.35][k]))
				tail.position = -back * big * 0.75
				tms.append(tm)
			rec.merge({"node": kn, "mats": tms, "back": back, "big": big, "ball": kb})
			rec["light"] = rune.light(at + Vector3(0, 3.0, 0), RuneFx.FIRE_L, 7.0, 12.0, 99.0, 0.2)
			rune.mark("scorch", at, big * 1.6, float(z["time"]), Color(1.0, 0.35, 0.08), 2.0)
		"orb":
			var bn := Node3D.new()
			add_child(bn)
			var core := SphereMesh.new()
			core.radius = 0.3
			core.height = 0.6
			var cmat := StandardMaterial3D.new()
			cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cmat.albedo_color = Color(0.3, 0.62, 0.95)
			_mesh(bn, core, cmat)
			for k in 20:   # 가운데에서 사방으로 뻗은 얼음 가시(밤송이)
				var f := (float(k) + 0.5) / 20.0
				var th := PI * (1.0 + sqrt(5.0)) * k
				var u := Vector3(cos(th) * sqrt(1.0 - pow(1.0 - 2.0 * f, 2.0)), 1.0 - 2.0 * f, sin(th) * sqrt(1.0 - pow(1.0 - 2.0 * f, 2.0)))
				var mi := _mesh(bn, _spike, _ice_mat, 0.0)
				var h := _r(1.3, 1.75) if k % 3 == 0 else _r(0.75, 1.1)   # 긴 가시와 짧은 가시가 섞인 얼음덩이
				mi.basis = Basis(Quaternion(Vector3.UP, u) if u.y > -0.999 else Quaternion(Vector3.RIGHT, PI)) * Basis.from_scale(Vector3(h * 0.95, h, h * 0.95))
			rec.merge({"node": bn, "mats": []})
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), Color(0.5, 0.78, 1.0), 5.0, 8.0, 99.0, 0.1)
		"jet":
			var jn := Node3D.new()   # 등불 끝에서 앞으로 벌어지는 불 깔때기(눕힌 회오리 껍질, 결은 앞으로 빠르게 흐름)
			add_child(jn)
			var jm: Array = []
			for k in 4:
				var m := _flame([0.5, -0.35, 0.25, -0.2][k], [0.5, -0.3, 0.25, -0.2][k], [3.4, 2.9, 2.5, 2.1][k], [-0.1, -0.03, 0.04, 0.12][k], [1.0, 1.0, 1.0, 2.0][k], 0.05, 0.3)
				var w: float = [0.42, 0.78, 1.15, 1.5][k]
				var mi := _mesh(jn, _funnel, m, 40.0 + k)
				mi.scale = Vector3(w, float(z["length"]) * [0.9, 1.05, 1.0, 0.86][k], w)
				jm.append(m)
			rec["node"] = jn
			rec["mats"] = jm
			rec["light"] = rune.light(at + Vector3(0, 1.5, 0), RuneFx.FIRE_L, 7.0, 10.0, 99.0, 0.35)
	_add_solid(rec, z, at)
	return rec


## 속이 찬 불·구름을 그릴 수 있으면(고급 그리기) 껍질 메시와 그림판을 끄고 RuneFx의 부피로 대신한다. 못 하면 그대로 둔다.
func _add_solid(rec: Dictionary, z: Dictionary, at: Vector3) -> void:
	if not rune.solid():
		return
	var r := float(z["r"])
	var i := -1
	match str(rec["form"]):
		"tornado":   # 겹친 깔때기 껍질은 빗은 머리카락 뭉치로 보였다
			i = rune.volume(RuneFx.Vol.TORNADO, at, Vector3.RIGHT, Vector3(r * 1.15, r * 2.1, r * 1.15), 1.0, 1.0, 1.2, 0.0, 0.0, true)
		"jet":
			i = rune.volume(RuneFx.Vol.BREATH, at, _v3(z["dir"]).normalized(), Vector3(float(z["length"]) * 0.56, 2.6, 1.8), 1.0, 1.0, 1.0, 0.0, 0.0, true)
		"comet":
			var hx := float(rec["big"]) / 0.56
			i = rune.volume(RuneFx.Vol.METEOR, at + (rec["back"] as Vector3) * 10.0, Vector3.RIGHT, Vector3(hx, hx * 3.6, hx), 1.0, 1.0, 0.8, 0.0, 0.0, true)
		"orbit":   # 칼 셋의 불꼬리: b = 도는 빠르기, a = 칼 자리 반지름(_tick_more와 같은 값)
			i = rune.volume(RuneFx.Vol.RING, at, Vector3.RIGHT, Vector3(r * 1.25, 2.4, r * 1.25), 1.0, 0.9, 0.6, 7.4, r * 0.72 + 0.6, true)
		"cloud":
			i = rune.volume(RuneFx.Vol.CLOUD, at + Vector3(0, 2.5, 0), Vector3.RIGHT, Vector3(r * 1.3, 2.3, r * 1.2), 1.0, 0.5, 0.6, 0.0, 0.0, true)
	if i < 0:
		return
	rec["vol"] = i
	if str(rec["form"]) in ["tornado", "jet", "cloud", "comet"]:
		(rec["node"] as Node3D).visible = false


## 말뚝이 된 큰 화살: 하늘에서 내리꽂히고, 끝날 때까지 서 있다.
func _stake(at: Vector3, life: float) -> void:
	rune.bolt(at + Vector3(_r(-1.0, 1.0), 12.0, -1.5), at, 0.5, 0.2, 3, 1, 1.0, 0.0, 0.5, 0.02)
	rune.ground_forks(at, 1.3, 5)
	rune.mark("bolt", at, 1.3, life + 0.6, Color(0.5, 0.75, 1.0), 4.0)
	_shaft(at, Vector3(_r(-0.16, 0.16), 1, _r(-0.16, 0.16)), 2.6, life)


func _shaft(at: Vector3, up: Vector3, k: float, life: float) -> void:
	var i := _shaft_i
	_shaft_i = (_shaft_i + 1) % N_SHAFT
	_shaft_d[i] = {"t": 0.0, "life": life, "at": at, "up": up.normalized(), "k": k}


func _tick_shafts(dt: float) -> void:
	for i in N_SHAFT:
		var s := _shaft_d[i]
		if float(s["t"]) < 0.0:
			continue
		s["t"] = float(s["t"]) + dt
		var left := float(s["life"]) - float(s["t"])
		if left <= 0.0:
			s["t"] = -1.0
			_shafts.set_instance_transform(i, _hidden())
			continue
		var k := float(s["k"]) * smoothstep(0.0, 0.25, left)
		var up: Vector3 = s["up"]
		_shafts.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * maxf(k, 0.001)), (s["at"] as Vector3) + up * 0.42 * k))


func _sync_zones(dt: float) -> void:
	var seen := {}
	if world.combat != null:
		for z: Dictionary in world.combat.zones:
			if str(z.get("form", "")) == "":
				continue
			var id := int(z["id"])
			seen[id] = true
			if not _zones.has(id):
				_zones[id] = _add_zone(z)
			_tick_zone(_zones[id], z, dt)
	for id: int in _zones.keys():
		if seen.has(id):
			continue
		var rec: Dictionary = _zones[id]
		if float(rec["end"]) < 0.0:
			rec["end"] = 0.0
			var l := int(rec["light"])
			if l >= 0:
				rune._light_d[l]["life"] = float(rune._light_d[l]["t"]) + 0.4
		rec["end"] = float(rec["end"]) + dt
		if rec.has("vol"):
			rune._vol_end(int(rec["vol"]), 0.1 if str(rec["form"]) == "comet" else 0.55)
			rec.erase("vol")
		if rec.has("rib"):
			for q: int in rec["rib"]:
				rune.vfx.ribbon_end(q)
			rec.erase("rib")
		if rec["form"] in ["orbit", "stars", "orb", "comet"]:   # 끝나면 바로 사라짐(터짐·날아감이 이어 그림)
			(rec["node"] as Node3D).visible = false
		if rec.has("node"):
			for m: ShaderMaterial in rec["mats"]:
				m.set_shader_parameter(&"gain", maxf(0.0, 1.0 - float(rec["end"]) / 0.4))
				m.set_shader_parameter(&"clock", _now)
		if float(rec["end"]) > 0.4:
			if rec.has("node"):
				(rec["node"] as Node3D).queue_free()
			_zones.erase(id)


func _tick_zone(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	rec["acc"] = float(rec["acc"]) + dt
	rec["acc2"] = float(rec["acc2"]) + dt
	var at := _v3(z["pos"])
	rec["pos"] = at
	var r := float(z["r"])
	var li := int(rec["light"])
	match str(rec["form"]):
		"tornado":
			(rec["node"] as Node3D).position = at
			rune.vol_move(int(rec.get("vol", -1)), at + Vector3(0, -0.03, 0))
			for m: ShaderMaterial in rec["mats"]:
				m.set_shader_parameter(&"clock", _now)
				m.set_shader_parameter(&"grow", smoothstep(0.0, 0.35, float(rec["t"])))
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.6, 0)
			while float(rec["acc"]) > 0.022:   # 감겨 도는 불티
				rec["acc"] = float(rec["acc"]) - 0.022
				var a := _rng.randf() * TAU
				var h := _rng.randf()
				var rad := r * (0.3 + 0.6 * h)
				var o := _flat(a)
				rune.fling(at + o * rad + Vector3(0, 0.1 + h * r * 1.6, 0), Vector3(-o.z, 0, o.x) * _r(7.0, 11.0) + Vector3(0, _r(1.5, 4.0), 0), _r(0.05, 0.13), _r(0.2, 0.45),
					Color(1.0, 0.55, 0.16, 2.0), -2.0, 1.5, 0.1, 0.0, 0.0, 0.6)
			if float(rec["acc2"]) > 0.16:   # 지나간 땅: 그을음과 말려 오르는 흙먼지
				rec["acc2"] = 0.0
				if not rec.has("vol"):
					rune._puff(at + Vector3(_r(-0.4, 0.4), 0.35, _r(-0.4, 0.4)), r * 0.95, 0.5, 0.0, 0.75, 0.55, 0.8)
				rune.sfx._impact.dust(at, 1, r * 0.5, 2.6, 1.1, 0.35, Vector3.ZERO, 0.4)
				if at.distance_to(rec.get("mk", Vector3.INF)) > r * 0.8:
					rec["mk"] = at
					rune.mark("scorch", at, r * 0.7, 2.2, Color(1.0, 0.3, 0.05), 1.6)
		"rain":
			var every := 0.012 if quality > 0 else 0.03
			while float(rec["acc"]) > every:
				rec["acc"] = float(rec["acc"]) - every
				var p := at + _flat(_rng.randf() * TAU) * sqrt(_rng.randf()) * r
				var v := Vector3(9.0 + _r(-11.0, 11.0), -44.0, 7.0 + _r(-11.0, 11.0))
				var tt := 9.0 / 44.0
				rune.arrow_fall(p, v, _r(1.1, 1.5), tt, minf(float(z["left"]) * 0.6 + 0.9, 2.2), Color(1.0, 0.66, 0.32), 2.2)
				rune.fling(p - v * tt, v, 0.16, tt, Color(1.0, 0.5, 0.15, 2.0), 0.0, 0.0, 0.05, 0.0, 0.0, 0.5)   # 불붙은 촉이 끄는 꼬리
				rune._wait(tt, _land.bind(p))
		"fence":
			while float(rec["acc"]) > 0.06:
				rec["acc"] = float(rec["acc"]) - 0.06
				var y := _r(0.25, 1.7)
				rune.bolt((rec["a"] as Vector3) + Vector3(0, y, 0), (rec["b"] as Vector3) + Vector3(0, y + _r(-0.2, 0.2), 0), _r(0.22, 0.42), 0.13, 2, 1, 0.75, 0.0, 0.6, 0.0)
				if _rng.randf() < 0.35:
					var q := (rec["a"] as Vector3).lerp(rec["b"], _rng.randf())
					rune.ground_forks(q, 0.7, 2)
		"jet":
			_tick_jet(rec, z, dt)
		_:
			_tick_more(rec, z, at, r, li, dt)


func _tick_more(rec: Dictionary, z: Dictionary, at: Vector3, r: float, li: int, dt: float) -> void:
	var t := float(rec["t"])
	for m: ShaderMaterial in rec.get("mats", []):
		m.set_shader_parameter(&"clock", _now)
	match str(rec["form"]):
		"orbit":
			(rec["node"] as Node3D).position = at
			rune.vol_move(int(rec.get("vol", -1)), at)
			var rad := r * 0.72 * smoothstep(0.0, 0.3, t)
			for k in 3:
				var a := TAU * float(k) / 3.0 + t * 7.4
				var o := _flat(a)
				var tan := Vector3(-o.z, 0, o.x)
				var sw := rec["sw"][k] as Node3D
				# 칼 +Y = 날 끝. 바깥으로 뻗고 도는 쪽으로 끝이 앞섬
				var up := (o + tan * 0.25 + Vector3(0, 0.08, 0)).normalized()
				var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, a)
				var p := o * rad + Vector3(0, 1.05 + 0.12 * sin(t * 3.0 + k * 2.1), 0)
				sw.transform = Transform3D(b.scaled(Vector3.ONE * 1.5), p - up * 0.7)
			if float(rec["acc2"]) > 0.1:   # 날이 지나간 자리: 칼마다 짧은 칼자국이 이어 붙는다
				rec["acc2"] = 0.0
				for k in 3:
					var a3 := TAU * float(k) / 3.0 + t * 7.4 - 0.1
					rune.boom.arc(at + Vector3(0, 1.0, 0), Vector2.from_angle(a3 + 0.1), rad + 1.02, rad + 0.66, 1.15, Color(1.0, 0.42, 0.1), 0.1, 0.2, 0.7, 0.25)
			while float(rec["acc"]) > 0.0035:   # 날 끝에서 뜯겨 뒤로 흩날리는 불티
				rec["acc"] = float(rec["acc"]) - 0.0035
				var a2 := TAU * float(_rng.randi() % 3) / 3.0 + t * 7.4
				var o2 := _flat(a2)
				rune.fling(at + o2 * (rad + _r(-0.5, 1.0)) + Vector3(0, 1.05 + _r(-0.15, 0.25), 0), Vector3(-o2.z, 0, o2.x) * _r(2.0, 8.0) + o2 * _r(-0.5, 2.0) + Vector3(0, _r(0.0, 2.4), 0), _r(0.05, 0.15), _r(0.18, 0.42), Color(1.0, 0.5, 0.16, 1.9), 3.0, 1.4, 0.15, 0.0, 0.06, 0.7)
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.4, 0)
		"lava":
			var g := smoothstep(0.0, 0.55, t)
			var left := float(z["left"])
			(rec["mats"][0] as ShaderMaterial).set_shader_parameter(&"grow", g)
			(rec["mats"][0] as ShaderMaterial).set_shader_parameter(&"gain", clampf(left / 0.8, 0.25, 1.0))
			var d: Vector3 = rec["d"]
			var side := d.cross(Vector3.UP)
			var len := float(rec["len"])
			if t < 0.6 and float(rec["acc2"]) > 0.05:   # 갈라지는 앞머리: 돌이 튀고 쇳물이 솟음
				rec["acc2"] = 0.0
				var f := at + d * len * g
				rune.sfx._debris_burst(f, 4, d * 2.0, 0.0, 1.5, 4.0, 3.0, 6.0, 0.06, 0.16, 0.6, r * 0.6)
				rune.sfx._impact.dust(f, 2, r * 0.6, 2.0, 1.2, 0.4, Vector3.ZERO, 0.5)
				rune._shake(0.12)
				for i in 8:
					rune.fling(f + side * _r(-r, r), Vector3(_r(-2, 2), _r(4.0, 9.0), _r(-2, 2)) + d * 3.0, _r(0.08, 0.2), _r(0.4, 0.8), Color(1.0, 0.48, 0.12, 2.0), 17.0, 0.5, 0.1, 0.0, 0.0, 0.7)
			while float(rec["acc"]) > 0.035:   # 흐르는 동안: 거품처럼 튀는 쇳물과 아지랑이 불티
				rec["acc"] = float(rec["acc"]) - 0.035
				var p := at + d * len * _rng.randf() * g + side * _r(-r, r) * 0.8
				if _rng.randf() < 0.35:
					rune.fling(p, Vector3(_r(-1, 1), _r(2.5, 5.0), _r(-1, 1)), _r(0.08, 0.16), _r(0.3, 0.6), Color(1.0, 0.5, 0.13, 2.0), 14.0, 0.3, 0.07, 0.0, 0.0, 0.7)
				else:
					rune.fling(p, Vector3(_r(-0.4, 0.4), _r(1.2, 2.6), _r(-0.4, 0.4)), 0.045, _r(0.6, 1.2), Color(1.0, 0.45, 0.1, 1.8), -0.5, 0.4, 0.03, 0.0, 0.25, 0.6)
		"bomb":   # 불티가 화살로 빨려 들며 점점 빨리 깜박임
			var u := clampf(t / float(z["time"]), 0.0, 1.0)
			if li >= 0:
				rune._light_d[li]["e"] = 2.0 + 9.0 * u * u * (0.45 + 0.55 * absf(sin(t * lerpf(8.0, 46.0, u))))
			while float(rec["acc"]) > lerpf(0.05, 0.012, u):
				rec["acc"] = float(rec["acc"]) - lerpf(0.05, 0.012, u)
				var o := _flat(_rng.randf() * TAU)
				var R := _r(1.2, 2.6)
				rune.fling(at + o * R + Vector3(0, _r(0.2, 1.8), 0), -o * R / 0.3 + Vector3(0, 0.6, 0), _r(0.05, 0.1), 0.28, Color(1.0, 0.55, 0.18, 2.2), 0.0, 0.0, 0.09)
			if float(rec["acc2"]) > lerpf(0.32, 0.1, u):
				rec["acc2"] = 0.0
				rune.vfx.star(at + Vector3(0, 0.9, 0), Color(1.0, 0.6, 0.22), 0.7 + 1.5 * u, 0.1, 3.5)
		"stars":
			for k in 8:
				var a := TAU * float(k) / 8.0 + t * 3.3
				var o := _flat(a)
				var wide := 1.75 + 0.45 * sin(k * 2.4 + t * 1.3)   # 저마다 다른 길로 돈다
				var p := at + o * wide * smoothstep(0.0, 0.35, t) + Vector3(0, 1.35 + 0.5 * sin(a * 1.0 + k * 1.9), 0)
				var s := rec["sw"][k] as MeshInstance3D
				var back := clampf((t - float(rec["gone"][k]) - 0.25) / 0.2, 0.0, 1.0)   # 날아간 별은 곧 다시 돋음
				s.global_transform = Transform3D(Basis(Vector3(0.5, 0.7, 0.5).normalized(), t * 5.0 + k).scaled(Vector3(1.0, 0.75, 1.25) * maxf(back, 0.001) * (0.21 + 0.045 * (k % 3))), p)
				var tan := Vector3(-o.z, 0, o.x)
				if back > 0.3 and rec["acc"] > 0.016:   # 꼬리: 뜯겨 나온 불티가 길을 따라 흩어진다
					for i in 3:
						rune.fling(p + Vector3(_r(-0.1, 0.1), _r(-0.1, 0.1), _r(-0.1, 0.1)), tan * _r(1.0, 4.5) + o * _r(-0.4, 1.0) + Vector3(0, _r(-0.4, 1.2), 0), _r(0.03, 0.12), _r(0.14, 0.34), Color(1.0, 0.58, 0.2, 1.9), 1.0, 1.0, 0.13, 0.0, 0.05, 0.6)
			if float(rec["acc"]) > 0.016:
				rec["acc"] = 0.0
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.6, 0)
		"cloud":
			(rec["node"] as Node3D).position = at
			if rec.has("vol"):
				rune.vol_move(int(rec["vol"]), at + Vector3(0, 2.5, 0))
				rune.vol_color(int(rec["vol"]), Color(0.35 + 0.9 * float(rec["flash"]), 0.6, 0.0, 0.0))
			rec["flash"] = maxf(0.0, float(rec["flash"]) - dt * 7.0)
			for m: ShaderMaterial in rec["mats"]:
				m.set_shader_parameter(&"gain", smoothstep(0.0, 0.3, t) * clampf(float(z["left"]) / 0.4, 0.0, 1.0))
				m.set_shader_parameter(&"flash", float(rec["flash"]))
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 3.2, 0)
			if float(rec["acc"]) > 0.11:   # 구름 속을 달리는 번개
				rec["acc"] = 0.0
				if _rng.randf() < 0.5:
					rec["flash"] = maxf(float(rec["flash"]), 0.5)
					var o := _flat(_rng.randf() * TAU) * r * 0.6
					rune.bolt(at + o + Vector3(0, 3.7, 0), at - o * _r(0.2, 0.9) + Vector3(0, 3.6 + _r(-0.4, 0.4), 0), 0.24, 0.12, 2, 0, 0.8, 0.0, 1.0, 0.01)
		"comet":
			var u := clampf(t / float(z["time"]), 0.0, 1.0)
			var pos := at + (rec["back"] as Vector3) * 10.0 * (1.0 - u) + Vector3(0, float(rec["big"]) * 0.4, 0)
			(rec["node"] as Node3D).position = pos
			if rec.has("vol"):   # 불덩이 가운데가 pos에 오게, 날아온 쪽으로 기울여 놓는다
				var up: Vector3 = rec["back"]
				var sx := up.cross(Vector3(0.2, 0.1, 1.0)).normalized()
				var hx := float(rec["big"]) / 0.56
				rune.vol_place(int(rec["vol"]), Transform3D(Basis(sx * hx, up * hx * 3.6, sx.cross(up) * hx), pos - up * hx * 0.78))
			(rec["ball"] as Node3D).rotate_x(dt * 5.0)
			if li >= 0:
				rune._lights[li].position = pos + Vector3(0, -1.5, 0)
			while float(rec["acc"]) > 0.012:
				rec["acc"] = float(rec["acc"]) - 0.012
				rune.fling(pos + Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)) * float(rec["big"]) * 0.8, (rec["back"] as Vector3) * _r(2.0, 8.0) + Vector3(_r(-1, 1), 0, _r(-1, 1)), _r(0.12, 0.3), _r(0.3, 0.6), Color(1.0, 0.5, 0.14, 1.8), 2.0, 0.6, 0.12, 0.0, 0.1, 0.8)
		"orb":
			var bob := at + Vector3(0, 1.35 + 0.1 * sin(t * 4.0), 0)
			var n := rec["node"] as Node3D
			n.global_transform = Transform3D(Basis(Vector3(0.3, 1.0, 0.2).normalized(), t * 6.5).scaled(Vector3.ONE * smoothstep(0.0, 0.25, t)), bob)
			if li >= 0:
				rune._lights[li].position = bob
			while float(rec["acc"]) > 0.02:   # 흩날리는 서릿발(적이 없는 쪽으로도 얼음살이 튐)
				rec["acc"] = float(rec["acc"]) - 0.02
				var o := _flat(t * 11.0 + _r(-0.4, 0.4))
				rune.fling(bob + o * 0.7, o * _r(9.0, 14.0), _r(0.05, 0.09), _r(0.22, 0.38), Color(0.6, 0.85, 1.0, 1.9), 1.0, 0.5, 0.11)
			if float(rec["acc2"]) > 0.12:
				rec["acc2"] = 0.0
				rune.sfx._impact.dust(at, 1, 0.6, 1.0, 1.3, 0.3, Vector3.ZERO, 0.0)


## 장판이 적 하나를 골라 친 순간: 먹구름 = 벼락, 도는 별 = 별 하나가 휘어 날아감, 서리 구슬 = 얼음살이 꽂힘.
func _zone_shot(rec: Dictionary, to: Vector3) -> void:
	var at: Vector3 = rec["pos"]
	match str(rec["form"]):
		"cloud":
			rec["flash"] = 1.4
			var top := at + (to - at) * 0.4 + Vector3(0, 3.5, 0)
			rune.bolt(top, to + Vector3(0, 0.1, 0), 0.6, 0.22, 5, 1, 1.0, 0.0, 0.7, 0.03)
			rune.ground_forks(to, 1.3, 5)
			rune.bolt_node(to + Vector3(0, 0.6, 0), 1.1)
			rune.light(to + Vector3(0, 1.4, 0), RuneFx.BOLT_L, 6.0, 7.0, 0.22, 0.6)
			rune.mark("bolt", to, 1.2, 1.6, Color(0.5, 0.75, 1.0), 4.0)
			rune._shake(0.08)
		"stars":
			var k := int(rec["shot"]) % 8
			rec["shot"] = k + 1
			var from := (rec["sw"][k] as Node3D).global_position
			rec["gone"][k] = float(rec["t"])
			_shot(from, to + Vector3(0, 0.9, 0), Color(1.0, 0.6, 0.22))
			rune.boom.shell(to + Vector3(0, 0.3, 0), 0.95, RuneFx.FIRE, 0.28, 0.1, 0.8, 1.0, 1.6, 0.0, 0.2)
			rune.light(to + Vector3(0, 1.2, 0), RuneFx.FIRE_L, 6.0, 5.0, 0.25)
			for i in 9:
				rune.fling(to + Vector3(0, 0.9, 0), (_flat(_rng.randf() * TAU) + Vector3(0, _r(0.0, 0.9), 0)) * _r(4.0, 9.0), 0.05, _r(0.2, 0.4), Color(1.0, 0.8, 0.42, 2.4), 12.0, 1.0, 0.05)
		"orb":
			var from := at + Vector3(0, 1.35, 0)
			var v := (to + Vector3(0, 0.8, 0) - from) / 0.14
			for i in 3:
				rune.fling(from, v * _r(0.92, 1.08) + _flat(_rng.randf() * TAU) * 0.8, 0.12, 0.14, Color(0.62, 0.87, 1.0, 2.2), 0.0, 0.0, 0.13)
			rune._wait(0.12, _shard.bind(to))


## 꽂힌 얼음살 하나.
func _shard(to: Vector3) -> void:
	var m := _mesh(self, _spike, _ice_mat, 0.0)
	var o := _flat(_rng.randf() * TAU)
	var h := _r(0.9, 1.4)
	_ice.append({"n": m, "at": to + o * 0.25, "h": h, "w": h * 0.7, "up": (Vector3.UP + o * _r(0.2, 0.6)).normalized(), "yaw": _rng.randf() * TAU, "t": 0.0, "life": _r(0.3, 0.5), "c": Color(0.6, 0.84, 1.0, 1.6)})


func _big_blast(at: Vector3, r: float, look: String) -> void:
	if look == "bomb_small":
		rune.blast(at, r * 0.55, 0.8)
		return
	rune.blast(at, r * 0.52, 1.3)   # 불덩이는 판정보다 작게 — 화면을 덮으면 적이 안 보인다. 넓이는 땅의 금과 튀는 불씨로 읽힘
	for i in 3:
		rune._wait(0.05 + 0.06 * i, rune.blast.bind(at + _flat(TAU * i / 3.0 + 0.3) * r * 0.62, r * 0.24, 0.5))
	for i in (40 if quality > 0 else 14):
		var d := _flat(_rng.randf() * TAU)
		rune.fling(at + Vector3(0, 0.4, 0), d * _r(9.0, 20.0) + Vector3(0, _r(2.0, 12.0), 0), _r(0.06, 0.18), _r(0.4, 0.9), Color(1.0, 0.56, 0.18, 2.3), 18.0, 1.2, 0.09, 0.0, 0.0, 0.7)
	rune.light(at + Vector3(0, 2.0, 0), RuneFx.FIRE_L, 13.0, r * 3.0 + 6.0, 0.7, 0.2)
	rune._shake(0.5)


## 날아가는 화살 한 대: 막대 빛이 아니라, 앞서 달리는 뜨거운 촉 몇 가닥과 길에 남아 흩어지는 불티.
func _shot(from: Vector3, to: Vector3, c: Color) -> void:
	var d := to - from
	var life := clampf(d.length() / 75.0, 0.05, 0.2)
	var hot := Color(lerpf(c.r, 1.0, 0.6), lerpf(c.g, 1.0, 0.6), lerpf(c.b, 1.0, 0.6), 2.6)
	for i in 4:
		rune.fling(from + Vector3(_r(-0.06, 0.06), _r(-0.06, 0.06), _r(-0.06, 0.06)), d / life, 0.13 if i == 0 else _r(0.03, 0.07), life, hot if i == 0 else Color(c.r, c.g, c.b, 2.0), 0.0, 0.0, 0.05, 0.01 * i)
	for i in int(d.length() * (2.4 if quality > 0 else 0.8)):
		var u := _rng.randf()
		rune.fling(from + d * u, d.normalized() * _r(1.0, 7.0) + Vector3(_r(-1.2, 1.2), _r(-0.6, 1.6), _r(-1.2, 1.2)), _r(0.02, 0.06), _r(0.15, 0.45), Color(c.r, c.g, c.b, 1.7), 1.5, 1.6, 0.1, life * u, 0.08, 0.5)


## 돌던 대검 셋이 밖으로 흩어져 날아감.
func _orbit_out(at: Vector3, r: float) -> void:
	for k in 3:
		var o := _flat(TAU * k / 3.0 + _rng.randf())
		_crack(at + o * r * 0.7, 1.8, RuneFx.FIRE, 1.0, 0.0)
		rune.vfx.arc(at + o + Vector3(0, 1.0, 0), at + o * r, Color(1.0, 0.55, 0.18, 2.6), 0.9, 0.35, 0.4)
	for i in 36:
		var d := _flat(TAU * i / 36.0)
		rune.fling(at + d + Vector3(0, 0.9, 0), d * _r(12.0, 20.0), _r(0.06, 0.13), _r(0.2, 0.4), Color(1.0, 0.55, 0.18, 2.3), 4.0, 1.5, 0.1)
	rune._shake(0.25)


# ------------------------------------------------------------------ 세 번 우는 땅

func _tick_quakes(dt: float) -> void:
	var i := 0
	while i < _quakes.size():
		var q := _quakes[i]
		q["wait"] = float(q["wait"]) - dt
		if float(q["wait"]) > 0.0:
			i += 1
			continue
		if bool(q["first"]):
			q["first"] = false
			q["next"] = float(q["r"])
			rune._shake(0.26)
			if float(q["r1"]) < 4.5:   # 고리마다 그으면 다섯 겹이 그물이 된다 — 처음 하나만
				rune.boom.vein(q["at"], float(q["r1"]) * 1.05, RuneFx.FIRE, float(q["r1"]) / maxf(float(q["v"]), 1.0), 3.0, 1.0, 1.4)
		q["r"] = float(q["r"]) + float(q["v"]) * dt
		while float(q["next"]) <= minf(float(q["r"]), float(q["r1"])):   # 고리가 닿는 자리마다 바위가 솟았다 가라앉음
			_rock_ring(q["at"], float(q["next"]))
			q["next"] = float(q["next"]) + 1.25
		if float(q["r"]) >= float(q["r1"]):
			_quakes.remove_at(i)
			continue
		i += 1


func _rock_ring(at: Vector3, r: float) -> void:
	var n := int(clampf(r * (3.2 if quality > 0 else 1.6), 6.0, 26.0))
	var a0 := _rng.randf() * TAU
	for j in n:
		var o := _flat(a0 + TAU * (float(j) + _r(-0.3, 0.3)) / float(n))
		var p := at + o * (r + _r(-0.25, 0.25))
		if world.nav != null and not world.nav.walkable(Vector2(p.x, p.z)):
			continue
		var h := _r(0.8, 1.5) + r * 0.05
		var m := _mesh(self, crag(), _rock_mat, 0.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_ice.append({"n": m, "at": p, "h": h, "w": h * _r(1.2, 1.7), "up": (Vector3.UP + o * _r(0.3, 0.7)).normalized(), "yaw": _rng.randf() * TAU, "t": -_r(0.0, 0.04), "life": _r(0.4, 0.6), "c": Color(0.5, 0.3, 0.16, 0.5)})
		if j % 2 == 0:
			rune.fling(p, o * _r(1.0, 4.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.06, 0.14), _r(0.3, 0.6), Color(1.0, 0.5, 0.15, 1.9), 16.0, 0.6, 0.07, 0.0, 0.0, 0.7)
		if j % 3 == 0:
			rune.sfx._impact.dust(p, 1, 0.4, 2.4, 1.3, 0.4, o, 0.2)


# ------------------------------------------------------------------ 달리는 불의 성벽(날아가는 판정)

func _sync_projs(dt: float) -> void:
	if world.combat == null:
		return
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		if str(pr["style"]) != "form_wave":
			continue
		var id := int(pr["id"])
		seen[id] = true
		if not _projs.has(id):
			var nn := Node3D.new()
			add_child(nn)
			var ms: Array = []
			for k in 4:
				var m := _flame(0.1 * (k - 1.5), 0.12 * (k - 1.5), [1.3, 1.6, 1.9, 2.3][k], [0.1, 0.04, 0.0, -0.05][k], [3.0, 2.0, 3.0, 3.0][k], 0.05, 0.1)
				m.set_shader_parameter(&"base", [0.42, 0.3, 0.22, 0.3][k])
				m.set_shader_parameter(&"heat", [0.0, 0.1, 0.26, 0.34][k])
				m.set_shader_parameter(&"edge", 1.0)
				m.set_shader_parameter(&"ink", [0.55, 0.0, 0.0, 0.0][k])   # 맨 뒤 겹은 그을음 섞인 어두운 불
				var mi := _mesh(nn, _wall, m, 40.0 + k)
				mi.scale = Vector3(float(pr["width"]) * 0.5 * (1.04 - 0.05 * k), [2.6, 3.6, 3.0, 1.9][k], 2.4)
				mi.position.z = [-1.1, -0.6, -0.2, 0.15][k]
				ms.append(m)
			_projs[id] = {"node": nn, "mats": ms, "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": rune.light(_v3(pr["pos"], 1.6), RuneFx.FIRE_L, 8.0, 11.0, 99.0, 0.3), "end": -1.0}
		var rec: Dictionary = _projs[id]
		rec["t"] = float(rec["t"]) + dt
		var d := _v3(pr["dir"]).normalized()
		var side := d.cross(Vector3.UP)
		var at := _v3(pr["pos"])
		var n := rec["node"] as Node3D
		n.position = at
		n.rotation.y = atan2(d.x, d.z)
		rune.vol_move(int(rec.get("vol", -1)), at - d * 1.2, d)
		for m: ShaderMaterial in rec["mats"]:
			m.set_shader_parameter(&"clock", _now)
			m.set_shader_parameter(&"grow", smoothstep(0.0, 0.18, float(rec["t"])))
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = at + Vector3(0, 1.6, 0)
		rec["acc"] = float(rec["acc"]) + dt
		rec["acc2"] = float(rec["acc2"]) + dt
		var hw := float(pr["width"]) * 0.5
		while float(rec["acc"]) > 0.008:
			rec["acc"] = float(rec["acc"]) - 0.008
			var x := _r(-1.0, 1.0)
			rune.fling(at + side * x * hw - d * 0.8 * x * x + Vector3(0, _r(0.0, 1.6), 0), d * _r(2.0, 9.0) + Vector3(0, _r(2.0, 7.0), 0), _r(0.07, 0.2), _r(0.25, 0.55), Color(1.0, 0.52, 0.15, 2.0), 6.0, 0.8, 0.1, 0.0, 0.05, 0.7)
		if float(rec["acc2"]) > 0.07:
			rec["acc2"] = 0.0
			for x: float in [-0.7, 0.0, 0.7]:
				var p := at + side * x * hw
				rune.mark("scorch", p, 1.3, 2.4, Color(1.0, 0.3, 0.05), 1.7)
				rune.sfx._impact.dust(p, 1, 0.5, 2.0, 1.2, 0.35, d, 0.4)
			rune._shake(0.1)
	for id: int in _projs.keys():
		if seen.has(id):
			continue
		var rec: Dictionary = _projs[id]
		if float(rec["end"]) < 0.0:
			rec["end"] = 0.0
			rune._vol_end(int(rec.get("vol", -1)), 0.5)
			if int(rec["light"]) >= 0:
				rune._light_d[int(rec["light"])]["life"] = float(rune._light_d[int(rec["light"])]["t"]) + 0.4
		rec["end"] = float(rec["end"]) + dt
		for m: ShaderMaterial in rec["mats"]:
			m.set_shader_parameter(&"clock", _now)
			m.set_shader_parameter(&"gain", maxf(0.0, 1.0 - float(rec["end"]) / 0.3))
		if float(rec["end"]) > 0.3:
			(rec["node"] as Node3D).queue_free()
			_projs.erase(id)


func _land(p: Vector3) -> void:
	for i in 3:
		rune.fling(p + Vector3(0, 0.05, 0), _flat(_rng.randf() * TAU) * _r(1.0, 4.0) + Vector3(0, _r(2.0, 5.0), 0), 0.045, _r(0.15, 0.35), Color(1.0, 0.66, 0.3, 2.0), 16.0, 0.6, 0.05)
	if _rng.randf() < 0.3:
		rune.sfx._impact.dust(p, 1, 0.2, 2.0, 0.8, 0.35, Vector3.ZERO, 0.0)
	if _rng.randf() < 0.22:   # 몇 대는 깊이 박혀 땅을 터뜨린다
		rune.boom.shell(p, _r(0.7, 1.1), RuneFx.FIRE, 0.3, 0.1, 0.8, 0.9, 1.6, 0.2, 0.4)
		rune.boom.chunk(p, _flat(_rng.randf() * TAU) * _r(1.0, 4.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.08, 0.2), 1.4, RuneFx.FIRE, 0.9)
		rune.burn_bodies(p, 1.0, 0.7)
	if _rng.randf() < 0.05:
		rune.light(p + Vector3(0, 1.0, 0), RuneFx.FIRE_L, 5.0, 5.0, 0.25)


func _tick_jet(rec: Dictionary, z: Dictionary, _dt: float) -> void:
	var d := _v3(z["dir"]).normalized()
	var side := d.cross(Vector3.UP)
	var len := float(z["length"])
	var from := (rec["pos"] as Vector3) + d * 1.0 + Vector3(0, 1.25, 0)
	var wp := player_view.model.weapon if player_view.model != null else null
	if wp != null and wp.is_inside_tree():   # 등불 끝에서 나온다
		from = wp.global_transform * Vector3(0, 0.5, 0)
	var to := (rec["pos"] as Vector3) + d * len + Vector3(0, 0.7, 0)
	var spd := 20.0
	var jd := (to - from).normalized()
	(rec["node"] as Node3D).global_transform = Transform3D(Basis(Quaternion(Vector3.UP, jd)), from - jd * 0.15)
	var solid := rec.has("vol")
	if solid:   # 불줄기의 나오는 끝(상자 높이의 0.42)을 등불에 맞춘다. 끝은 조금 처진다
		var hf := Vector3(from.distance_to(to) * 0.56, 2.6, 1.8)
		var x := jd * hf.x
		var sz := Vector3(jd.x, 0, jd.z).normalized().cross(Vector3.UP) * hf.z
		var hy := Vector3.UP * hf.y
		rune.vol_place(int(rec["vol"]), Transform3D(Basis(x, hy, sz), from + x - hy * 0.42))
	for m: ShaderMaterial in rec["mats"]:
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"grow", smoothstep(0.0, 0.3, float(rec["t"])))
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = from.lerp(to, 0.45) + Vector3(0, 0.6, 0)
	while float(rec["acc"]) > (0.045 if solid else 0.02):   # 굵은 불꼬리(부피가 있으면 튀는 불씨만)
		rec["acc"] = float(rec["acc"]) - (0.045 if solid else 0.02)
		var aim := (to - from).normalized() + side * _r(-0.2, 0.2) + Vector3(0, _r(-0.08, 0.12), 0)
		rune.fling(from, aim * spd * _r(0.8, 1.15), _r(0.16, 0.42) * (0.3 if solid else 1.0), len / spd * _r(0.7, 1.05), Color(1.0, 0.5, 0.12, 1.7), -3.0, 0.5, 0.13, 0.0, 0.12, 0.8)
	while not solid and float(rec["acc2"]) > 0.04:   # 부풀며 흘러가는 불덩이(차례로 켜지는 장)
		rec["acc2"] = float(rec["acc2"]) - 0.04
		for f: float in [0.14, 0.3, 0.46, 0.64, 0.82, 0.98]:
			var p := from.lerp(to, f + _r(-0.06, 0.06)) + side * _r(-0.75, 0.75) * f
			rune._puff(p, 1.0 + 2.4 * f, 0.34 + 0.16 * f, f * len / spd, 0.85, 0.2 + 0.35 * f, 0.7 * f, 0.9)
	if fposmod(float(rec["t"]), 0.3) < _dt:
		rune.mark("scorch", (rec["pos"] as Vector3) + d * len * _r(0.45, 0.95), 1.3, 1.8, Color(1.0, 0.3, 0.05), 1.7)


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	_sync_zones(dt)
	_sync_projs(dt)
	_tick_quakes(dt)
	_tick_swords(dt)
	_tick_ice(dt)
	_tick_shafts(dt)


func clear_all() -> void:
	for id: int in _zones.keys():
		if (_zones[id] as Dictionary).has("node"):
			(_zones[id]["node"] as Node3D).queue_free()
		for q: int in (_zones[id] as Dictionary).get("rib", []):
			rune.vfx.ribbon_end(q)
	_zones.clear()
	for id: int in _projs.keys():
		(_projs[id]["node"] as Node3D).queue_free()
	_projs.clear()
	_quakes.clear()
	for s in _swords:
		(s["n"] as Node3D).queue_free()
	_swords.clear()
	for s in _ice:
		(s["n"] as Node3D).queue_free()
	_ice.clear()
	for i in N_SHAFT:
		_shaft_d[i]["t"] = -1.0
		_shafts.set_instance_transform(i, _hidden())
