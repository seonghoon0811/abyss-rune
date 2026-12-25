class_name RuneFx
extends Node3D
## 룬과 엮은 기술 이펙트(연쇄 = 번개 · 폭발 = 불덩이 · 숨등 = 타는 땅). 성훈 님 12-23 「룬이랑 엮어서 쓰는거지」「스킬 모습들도 달라지고 더 화려하고 멋있는거지」.
## 룬 돌이 기술의 규칙(mech link·pop·leave, 속성 bolt·ember)을 바꾸면 그 사건을 받아 여기서 그린다. 무엇을 겨루는지는
## work/growth-v4/rune-skill/룬-기술-엮기-1판.md, 참고 화면(POE2 번개 창·폭발 · D4 연쇄 번개 · TQ2 · 언디셈버)과 견준 글은 커밋에.
##
## 부품은 모두 셰이더가 움직인다: 여기서는 「언제 어디서 어디로」만 넣고(MultiMesh 칸 돌려 쓰기), 꺾인 길·포물선·불덩이 장 넘김은 GPU가 한다.
##   fx_volume  속이 찬 불·연기·번개·먼지(상자 안을 걸으며 쌓음)   fx_shaft  하늘에서 꽂히는 진짜 화살
##   fx_bolt    꺾이고 갈라지는 번개   fx_blast  부피를 구운 불덩이+연기   fx_fling  튀는 불덩이·불티·재
##   FireFx     연소 시뮬레이션 불꽃   Decal     번개 화상·그을음(잉걸 금)  OmniLight 땅·적·벽을 실제로 밝히는 빛(8개, 깜빡임)
## 화면 예산(표의 「한 번에 터짐 열둘·번개 열여섯」): 0.3초 안에 새로 그리는 수를 세어 넘으면 작은 것으로 바꾼다.

const BOLT_SHADER: Shader = preload("res://src/view/shaders/fx_bolt.gdshader")
const FLING_SHADER: Shader = preload("res://src/view/shaders/fx_fling.gdshader")
const VOLUME_SHADER: Shader = preload("res://src/view/shaders/fx_volume.gdshader")
const NOISE3: Texture3D = preload("res://assets/fx/noise3d.png")
const SHAFT_SHADER: Shader = preload("res://src/view/shaders/fx_shaft.gdshader")
const ICE_SHADER: Shader = preload("res://src/view/shaders/fx_crystal.gdshader")
const BLAST_SHADER: Shader = preload("res://src/view/shaders/fx_blast.gdshader")
const BLAST_A: Texture2D = preload("res://assets/fx/blast_a.png")
const BLAST_B: Texture2D = preload("res://assets/fx/blast_b.png")
const MARKS := {
	"bolt": [preload("res://assets/fx/mark_bolt_a.png"), preload("res://assets/fx/mark_bolt_e.png")],
	"scorch": [preload("res://assets/fx/mark_scorch_a.png"), preload("res://assets/fx/mark_scorch_e.png")],
}
const BOLT := Color(0.13, 0.36, 1.0)         ## 번개 둘레(심은 흰빛)
const BOLT_L := Color(0.45, 0.68, 1.0)       ## 번개 불빛
const VOLT := Color(0.2, 0.48, 1.0)          ## 번개 껍질·칼자국·금
const FIRE := Color(1.0, 0.5, 0.14)
const FIRE_L := Color(1.0, 0.56, 0.24)
const N_BOLT := 360
const N_FLING := 900
const N_SHAFT := 560                         ## 화살비로 땅에 꽂힌 화살
const N_ICE := 360                           ## 얼음 송곳
const N_PILLAR := 16                         ## 기둥만 한 화살
const N_BLAST := 128
const N_FLAME := 110                         ## 묶음(큰 불·작은 불)마다
const N_VOL := 24                            ## 속이 찬 불(한 화면에 함께)
const N_LIGHT := 8
const N_MARK := 14
const BLASTS_MAX := 12
const BOLTS_MAX := 16
const VOLTS_MAX := 5                         ## 속이 찬 번개(부피가 커서 따로 묶음)
const POP_WIDE := 5.0                        ## 이보다 넓은 터짐은 여러 곳으로 나눈다(m)
const BUDGET_T := 0.3
const GLINT := Color(1.0, 0.8, 0.46)         ## 룬이 없는 빛 화살
const FIRE_KINDS := ["fire", "ember"]

var world: World
var player_view: ActorView
var sfx: SkillFx
var vfx: VfxKit
var sign_fx: RuneSign                        ## 건 룬 아홉의 제 몸짓(WorldView가 넣음)
var lantern_fx: LanternFx                    ## 등불에서 켠 룬의 효과(WorldView가 넣음)
var enemy_at := Callable()                   ## 적 번호 → 그려진 몸 자리
var enemy_model: Callable              ## (id) → CharacterModel: 몸에 붙는 불
var boom: BoomFx                       ## 터지는 순간의 뼈대(껍질·금·돌)
var relic: RelicFx                         ## 기술의 룬이 입체로 솟는 자리
var _blazes: Array[Dictionary] = []
var _sig: Dictionary = {}                  ## 기술 칸 → 마지막으로 땅에 룬이 찍힌 때
var _sig_key: Variant = null               ## 이번 쓰기에서 룬을 이미 맺은 기술
var _sig_t := 0.0
var quality := 1

var _rng := RandomNumberGenerator.new()
var _now := 1.0
var _bolt: MultiMesh
var _fling: MultiMesh
var _blast: MultiMesh
var _shaft: MultiMesh
var _pillar: MultiMesh
var _ice: MultiMesh
var _flame: Array[MultiMesh] = []
var _vol: MultiMesh                          ## 웹(Compatibility)이면 없음 → 그림 묶음으로 그린다
var _vol_d: Array[Dictionary] = []           ## {kind, t, life, seed, held, out}
var _mats: Array[ShaderMaterial] = []
var _nodes: Array[Node] = []                 ## 미리 그리기에 넘길 것
var _next := {"bolt": 0, "fling": 0, "blast": 0, "mark": 0, "shaft": 0, "pillar": 0, "ice": 0}
var _lights: Array[OmniLight3D] = []
var _light_d: Array[Dictionary] = []         ## {t, life, e, flick}
var _marks: Array[Decal] = []
var _mark_d: Array[Dictionary] = []
var _later: Array[Dictionary] = []           ## 차례로 터질 것 {t, f}
var _crawl: Array[Dictionary] = []           ## 몸을 타고 도는 번개 {id, pos, t, life, acc, h}
var _fire_low := 1.0                 ## 다음에 붙일 땅불의 높이 배
var _fires: Dictionary = {}                  ## 장판 id → 타는 땅
var _fields: Dictionary = {}                 ## 장판 id → 번개 깔린 땅
var _flame_free: Array = [[], []]
var _spent := {"line_bolt": [], "line_fire": [], "blast": [], "bolt": [], "volt": []}      ## 요즘 그린 때
var _pairs: Dictionary = {}                  ## 방금 이은 두 자리(같은 곳을 겹쳐 긋지 않게)
var _weapon_acc := 0.0
var _hop := 0
var _hop_t := -1.0


func setup(w: World, pv: ActorView, skill_fx: SkillFx, kit: VfxKit) -> void:
	world = w
	player_view = pv
	sfx = skill_fx
	vfx = kit
	_rng.seed = 91
	_bolt = _batch(BOLT_SHADER, _strip(40), N_BOLT)
	_fling = _batch(FLING_SHADER, _strip(10), N_FLING)
	boom = BoomFx.new()
	add_child(boom)
	boom.build()
	boom.blaze = _blaze
	boom.blaze_arc = _blaze_arc
	kit.flame = _blaze_beam
	skill_fx.fx.blade = _blaze_slash
	skill_fx.fx.swing = _blaze_swing
	relic = RelicFx.new()
	add_child(relic)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_blast = _batch(BLAST_SHADER, q, N_BLAST)
	_mats[2].set_shader_parameter(&"flip_a", BLAST_A)
	_mats[2].set_shader_parameter(&"flip_b", BLAST_B)
	_shaft = _batch(SHAFT_SHADER, arrow_mesh(1.0), N_SHAFT)
	_pillar = _batch(SHAFT_SHADER, lance_mesh(), N_PILLAR)
	(_nodes[-1] as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_ice = _batch(ICE_SHADER, crystal_mesh(), N_ICE)
	(_nodes[-1] as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(_mats[-1] as ShaderMaterial).set_shader_parameter(&"noise3", NOISE3)
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_vol = _batch(VOLUME_SHADER, volume_box(), N_VOL)
		(_mats[-1] as ShaderMaterial).set_shader_parameter(&"noise3", NOISE3)
		for i in N_VOL:
			_vol_d.append({"t": -1.0})
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = FireFx.quad()
		mm.instance_count = N_FLAME
		var mi := MultiMeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
		mi.multimesh = mm
		mi.material_override = FireFx.material("ember", "field", [0.62, 0.8][i])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
		mi.sorting_offset = 58.0
		add_child(mi)
		_nodes.append(mi)
		_flame.append(mm)
		for k in N_FLAME:
			mm.set_instance_transform(k, _hidden())
			(_flame_free[i] as Array).append(k)
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = 1.15
		l.light_specular = 0.7
		add_child(l)
		_lights.append(l)
		_light_d.append({"t": -1.0})
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		for i in N_MARK:
			var d := Decal.new()
			d.visible = false
			d.cull_mask = 0xFFFFF & ~(CharacterModel.ACTOR_LAYER | CharacterModel.HERO_LAYER)
			d.normal_fade = 0.35
			d.upper_fade = 0.25
			d.lower_fade = 0.25
			add_child(d)
			var held: Array = MARKS["scorch" if i % 2 == 0 else "bolt"]   # 싸움 도중 처음 물리면 데칼 그림판이 다시 짜이며 엉뚱한 자리가 비칠 수 있어 미리 물려 둔다
			d.texture_albedo = held[0]
			d.texture_emission = held[1]
			_marks.append(d)
			_mark_d.append({"t": -1.0})


static func _hidden() -> Transform3D:
	return Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -40, 0))


func _batch(sh: Shader, mesh: Mesh, n: int) -> MultiMesh:
	var m := ShaderMaterial.new()
	m.shader = sh
	_mats.append(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, _hidden())
	var mi := MultiMeshInstance3D.new()
	mi.layers = CharacterModel.ACTOR_LAYER
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
	mi.sorting_offset = 60.0   # 바닥 무늬(투명) 위에 그린다 — 상자가 지도만 해서 순서가 뒤로 밀렸다
	add_child(mi)
	_nodes.append(mi)
	return mm


## 입체 이펙트 상자: x·z ±1, y 0~1(밑면이 땅).
static func volume_box() -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = Vector3(2, 1, 2)
	var a := b.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y += 0.5
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## 화살 하나(길이 1, x = -1 깃 ~ 0 촉 끝): 여섯 모 살 + 네 날 촉 + 깃 셋. UV = (촉까지 0~1, 부분). fat = 굵기 배.
static func arrow_mesh(fat: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, part: float) -> void:
		st.set_uv(Vector2(p.x + 1.0, part))
		st.add_vertex(p)
	var ring := func(x: float, r: float, i: int, n: int) -> Vector3:
		return Vector3(x, cos(TAU * i / n) * r, sin(TAU * i / n) * r)
	for i in 6:   # 살
		var r := 0.017 * fat
		var q: Array[Vector3] = [ring.call(-1.0, r, i, 6), ring.call(-0.18, r, i, 6), ring.call(-0.18, r, i + 1, 6), ring.call(-1.0, r, i + 1, 6)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			put.call(q[k], 0.0)
	for i in 4:   # 촉: 살보다 조금 넓은 버들잎 날(화살표 기호로 읽히지 않게 좁고 길다)
		var wide: float = 0.034 if i % 2 == 0 else 0.015
		var next: float = 0.015 if i % 2 == 0 else 0.034
		var a: Vector3 = ring.call(-0.13, wide * fat, i, 4)
		var b: Vector3 = ring.call(-0.13, next * fat, i + 1, 4)
		var a2: Vector3 = ring.call(-0.2, 0.016 * fat, i, 4)
		var b2: Vector3 = ring.call(-0.2, 0.016 * fat, i + 1, 4)
		for v: Vector3 in [a, Vector3.ZERO, b, b, b2, a, a, b2, a2]:
			put.call(v, 1.0)
	for i in 3:   # 깃: 살에 비스듬히 붙은 두툼한 깃 셋. 뒤가 높고 앞으로 낮아지며 끝이 층져 있다
		var o: Vector3 = ring.call(0.0, 1.0, i, 3)
		var t := Vector3(0, -o.z, o.y) * 0.006 * fat
		var row := [[-0.99, 0.052], [-0.96, 0.058], [-0.93, 0.05], [-0.9, 0.047], [-0.86, 0.036], [-0.82, 0.016]]
		for k in row.size() - 1:
			var h0: float = float(row[k][1]) * fat
			var h1: float = float(row[k + 1][1]) * fat
			var x0: float = row[k][0]
			var x1: float = row[k + 1][0]
			for s: float in [-1.0, 1.0]:   # 밑동은 두껍고 끝은 얇다
				var q: Array[Vector3] = [Vector3(x0, 0, 0) + t * s, Vector3(x0 - 0.012, 0, 0) + o * h0 + t * s * 0.25, Vector3(x1 - 0.012, 0, 0) + o * h1 + t * s * 0.25, Vector3(x1, 0, 0) + t * s]
				for j: int in [0, 1, 2, 0, 2, 3]:
					put.call(q[j], 2.0)
	st.generate_normals()
	return st.commit()


## 하늘에서 꽂히는 기둥 화살: 깃 달린 큰 화살이 아니라 고대 돌을 깎은 창. 세 가닥 깊은 홈이 비틀려 내려가고 쇠 테 둘이 물고 있다(부분 3 돌 · 4 홈 · 5 쇠 테).
static func lance_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rows := [[-1.0, 0.026], [-0.985, 0.05], [-0.8, 0.058], [-0.79, 0.071], [-0.75, 0.071], [-0.74, 0.056], [-0.55, 0.062], [-0.36, 0.076], [-0.35, 0.092], [-0.3, 0.092],
		[-0.29, 0.082], [-0.2, 0.088], [-0.1, 0.05], [0.0, 0.0]]
	var arcs := [0.0, 0.3, 0.62, 0.8, 0.86, 0.96]   # 한 가닥(120도) 안: 돌 면 셋 뒤에 홈
	var pt := func(k: int, j: int) -> Vector3:
		var x: float = rows[k][0]
		var r: float = rows[k][1]
		var sector := j / arcs.size()
		var f: float = arcs[j % arcs.size()]
		var a := (float(sector) + f) * TAU / 3.0 + x * 1.7
		if f > 0.82:
			r *= 0.66
		else:
			r *= 0.93 + 0.13 * sin(float(j * 7 + k * 5))
		if k == 0:
			x += 0.05 * sin(float(j) * 2.3)
		return Vector3(x, cos(a) * r, sin(a) * r)
	var n := arcs.size() * 3
	for k in rows.size() - 1:
		for j in n:
			var part := 5.0 if k in [3, 8] else (4.0 if j % arcs.size() in [3, 4, 5] else 3.0)
			for c: Array in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j], [k + 1, j + 1], [k, j + 1]]:
				var v: Vector3 = pt.call(int(c[0]), int(c[1]) % n)
				st.set_uv(Vector2(v.x + 1.0, part))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## 얼음 결정 하나(y 0~1): 여섯 모 기둥, 면마다 다른 높이에서 비스듬히 깎여 끝이 한쪽으로 쏠린 뾰족.
static func crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.12, 1.0, 0.07)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for i in 6:
		var a: float = TAU * (float(i) + [0.0, 0.18, -0.12, 0.1, -0.2, 0.06][i]) / 6.0
		var w: float = [0.5, 0.42, 0.54, 0.46, 0.5, 0.38][i]
		lo.append(Vector3(cos(a) * w * 0.86, 0.0, sin(a) * w * 0.86))
		hi.append(Vector3(cos(a) * w * 0.8, [0.56, 0.7, 0.62, 0.78, 0.5, 0.66][i], sin(a) * w * 0.8))
	for i in 6:
		var j := (i + 1) % 6
		for v: Vector3 in [lo[i], hi[j], hi[i], lo[i], lo[j], hi[j], hi[i], hi[j], tip]:
			st.set_uv(Vector2(0, v.y))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## 길이 1 띠(마디 seg개): 꼭짓점 x = 띠를 따라 0~1, UV.y = 가로.
static func _strip(seg: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var f := float(i) / float(seg)
		for s in 2:
			v.append(Vector3(f, 0, 0))
			uv.append(Vector2(f, float(s)))
		if i < seg:
			var b := i * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _slot(pool: String, n: int) -> int:
	var i := int(_next[pool])
	_next[pool] = (i + 1) % n
	return i


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat(a := 0.0) -> Vector3:   ## 아무 쪽(수평) 길이 1
	return Vector3.RIGHT.rotated(Vector3.UP, a if a != 0.0 else _rng.randf() * TAU)


func _wait(t: float, f: Callable) -> void:
	if t <= 0.001:
		f.call()
	else:
		_later.append({"t": t, "f": f})


## 요즘 그린 수가 한도 안이면 하나 쓰고 참.
func _budget(kind: String, cap: int) -> bool:
	var a: Array = _spent[kind]
	while not a.is_empty() and _now - float(a[0]) > BUDGET_T:
		a.pop_front()
	if a.size() >= (cap if quality > 0 else cap / 2):
		return false
	a.append(_now)
	return true


# ------------------------------------------------------------------ 부품: 번개

func _one_bolt(a: Vector3, b: Vector3, width: float, jag: float, seed_v: float, delay: float, life: float, grow: float, c: Color, br := Color(0, 0, 0, 0)) -> void:
	if a.distance_squared_to(b) < 0.0025:
		return
	var i := _slot("bolt", N_BOLT)
	_bolt.set_instance_transform(i, Transform3D(Basis(b - a, Vector3(width, jag, seed_v), Vector3(_now + delay, life, grow)), a))
	_bolt.set_instance_color(i, c)
	_bolt.set_instance_custom_data(i, br)


## 번개 한 다발: 굵은 줄기 하나 + 얽히는 가는 줄기 strands개 + 옆으로 새는 가지 forks개.
func bolt(a: Vector3, b: Vector3, width := 0.55, life := 0.3, forks := 4, strands := 1, power := 1.0, delay := 0.0, jag := 1.0, grow := 0.05) -> void:
	var s := _r(1.0, 90.0)
	var c := Color(BOLT, power)
	_one_bolt(a, b, width, jag, s, delay, life, grow, c)
	if quality <= 0:
		return
	for k in strands:
		_one_bolt(a, b, width * 0.5, jag * _r(1.3, 1.9), s + 7.0 + k * 3.3, delay, life * _r(0.6, 1.1), grow, Color(BOLT, power * 0.55))
	for k in forks:
		var f := (float(k) + _r(0.2, 0.9)) / float(forks)
		_one_bolt(a, b, width * _r(0.35, 0.6), jag, s, delay, life * _r(0.5, 0.95), grow, Color(BOLT, power * 0.7),
			Color(clampf(f, 0.08, 0.92), _r(0.14, 0.34), _r(0.45, 1.0), 1.0))


## 번개가 닿은 마디: 사방으로 짧은 가지가 터지고 불티가 튄다(언디셈버 사슬 마디·POE2 번개 창 끝).
func bolt_node(at: Vector3, k := 1.0) -> void:
	for i in (7 if quality > 0 else 3):
		var d := (_flat() + Vector3(0, _r(-0.35, 0.9), 0)).normalized()
		_one_bolt(at, at + d * _r(0.5, 1.15) * k, 0.2 * k, 1.5, _r(1, 90), _r(0.0, 0.04), _r(0.1, 0.24), 0.025, Color(BOLT, 0.7))
	for i in (9 if quality > 0 else 4):
		var d := (_flat() + Vector3(0, _r(0.0, 1.0), 0)).normalized()
		fling(at, d * _r(4.0, 10.0) * k, 0.045, _r(0.2, 0.45), Color(0.55, 0.75, 1.0, 2.2), 14.0, 2.0, 0.045)
	vfx.star(at, Color(0.7, 0.85, 1.0), 0.8 * k, 0.08, 2.0)


## 맞은 몸을 번개가 잠깐 타고 돈다(D4 연쇄 번개처럼 적이 감긴다). id가 0보다 작으면 그 자리.
func wrap_body(id: int, at: Vector3, life := 0.55, h := 1.75) -> void:
	for c in _crawl:
		if (id >= 0 and int(c["id"]) == id) or (id < 0 and (c["pos"] as Vector3).distance_to(at) < 0.5):
			c["life"] = maxf(float(c["life"]), float(c["t"]) + life)
			return
	_crawl.append({"id": id, "pos": Vector3(at.x, 0, at.z), "t": 0.0, "life": life, "acc": 1.0, "h": h})


func _tick_crawl(dt: float) -> void:
	var k := 0
	while k < _crawl.size():
		var c := _crawl[k]
		c["t"] = float(c["t"]) + dt
		if float(c["t"]) >= float(c["life"]):
			_crawl.remove_at(k)
			continue
		k += 1
		c["acc"] = float(c["acc"]) + dt
		if float(c["acc"]) < 0.06:
			continue
		c["acc"] = 0.0
		var p: Vector3 = c["pos"]
		if int(c["id"]) >= 0 and enemy_at.is_valid():
			var q: Vector3 = enemy_at.call(int(c["id"]))
			if q != Vector3.INF:
				p = q
				c["pos"] = q
		var pw := 1.0 - 0.6 * float(c["t"]) / float(c["life"])
		var h := float(c["h"])
		for i in (2 if quality > 0 else 1):
			var a0 := _rng.randf() * TAU
			var a := p + _flat(a0) * 0.42 + Vector3(0, _r(0.1, 0.95) * h, 0)
			var b := p + _flat(a0 + _r(0.9, 2.2)) * 0.45 + Vector3(0, _r(0.05, 1.0) * h, 0)
			_one_bolt(a, b, 0.2, 1.7, _r(1, 90), 0.0, _r(0.07, 0.13), 0.0, Color(BOLT, 1.0 * pw))
		if _rng.randf() < 0.35:   # 발밑 땅으로 새어 나감
			var g := p + Vector3(0, 0.08, 0)
			_one_bolt(g, g + _flat() * _r(0.6, 1.3), 0.2, 1.6, _r(1, 90), 0.0, 0.12, 0.03, Color(BOLT, 0.8 * pw))


## 하늘에서 내리꽂히는 벼락: 굵은 줄기가 두 번 치고, 닿은 땅에서 번개가 기어 퍼지며 나뭇가지 화상이 남는다.
func sky_bolt(at: Vector3, r: float, k := 1.0) -> void:
	var top := at + Vector3(_r(-2.5, 0.5), 15.0, _r(-3.0, -0.5))
	bolt(top, at + Vector3(0, 0.05, 0), 0.8 * k, 0.28, 7, 2, 1.0, 0.0, 0.55, 0.04)
	bolt(top + Vector3(0.6, 0, 0.2), at + Vector3(0, 0.05, 0), 0.7 * k, 0.24, 5, 1, 1.0, 0.13, 0.65, 0.02)
	ground_forks(at, r, 9)
	burn_bodies(at, r, 0.8, VOLT)
	if quality > 0:
		boom.vein(at, r * 1.3, VOLT, 0.08, 2.6, 1.0, 1.7)
		boom.shell(at, minf(r * 0.45, 1.3), VOLT, 0.2, 0.07, 0.55 * k, 0.7, 1.7, 0.6, 0.25)   # 크게 부풀리면 번개가 아니라 푸른 공이 된다
		for i in 9:
			boom.chunk(at + _flat() * r * _r(0.1, 0.4), _flat() * _r(1.0, 4.0) + Vector3(0, _r(4.0, 8.5), 0), _r(0.07, 0.24), _r(1.3, 2.2), VOLT, 0.8)
	bolt_node(at + Vector3(0, 0.35, 0), 1.5 * k)
	ground_forks(at, r * 0.8, 6, 0.13)
	light(at + Vector3(0, 1.6, 0), BOLT_L, 9.0 * k, r * 2.6 + 6.0, 0.42, 0.8)
	for i in 14:
		fling(at + _flat() * _r(0, r * 0.4) + Vector3(0, 0.2, 0), _flat() * _r(2.0, 7.0) + Vector3(0, _r(3.0, 9.0), 0), 0.05, _r(0.35, 0.8),
			Color(0.6, 0.8, 1.0, 2.2), 16.0, 1.0, 0.05)
	if sfx != null and quality > 0:
		sfx._impact.dust(at, 7, r * 0.35, 3.2, 1.3, 0.4, Vector3.ZERO, 0.4)
	_shake(0.24 * k)


## 땅을 기어 퍼지는 번개 n가닥.
func ground_forks(at: Vector3, r: float, n: int, delay := 0.0) -> void:
	if quality <= 0:
		n = n / 2
	var a0 := _rng.randf() * TAU
	var g := Vector3(at.x, 0.09, at.z)
	for i in n:
		var d := _flat(a0 + TAU * (float(i) + _r(-0.3, 0.3)) / float(n) + 0.001)
		bolt(g, g + d * r * _r(0.75, 1.45), 0.26, _r(0.16, 0.34), 2, 0, 0.9, delay + _r(0.0, 0.05), 1.3, 0.07)


# ------------------------------------------------------------------ 부품: 불

## 튀는 것 하나(불덩이·불티·재·번개 불티).
func fling(at: Vector3, v: Vector3, width: float, life: float, c: Color, grav := 12.0, drag := 0.6, tail := 0.09, delay := 0.0, wob := 0.0, cool := 0.0) -> void:
	var i := _slot("fling", N_FLING)
	_fling.set_instance_transform(i, Transform3D(Basis(v, Vector3(grav, drag, tail), Vector3(_now + delay, life, width)), at))
	_fling.set_instance_color(i, c)
	_fling.set_instance_custom_data(i, Color(wob, cool, _rng.randf(), 0))


func _puff(at: Vector3, size: float, life: float, delay: float, heat := 1.0, smoke := 1.0, rise := 0.5, pull := 0.6) -> void:
	var i := _slot("blast", N_BLAST)
	_blast.set_instance_transform(i, Transform3D(Basis(Vector3(size, 0, 0), Vector3(_r(-0.5, 0.5), 1.0 if _rng.randf() < 0.5 else -1.0, pull),
		Vector3(_now + delay, life, rise)), at))
	_blast.set_instance_color(i, Color.WHITE)
	_blast.set_instance_custom_data(i, Color(float(_rng.randi() % 2), heat, smoke, 0))


enum Vol { BURST, JET, RIFT, GROUND, BLADE, TORNADO, BREATH, METEOR, CLOUD, WALL, RING, SPREAD }   ## fx_volume.gdshader의 종류


## 속이 찬 불을 그릴 수 있나(고급 그리기 + 그래픽 중 이상).
## 불 껍질 대신 속이 찬 불. 같은 자리에 겹쳐 부른 것은 한 덩이로 친다.
func _blaze(at: Vector3, r: float, power: float, tall: float, life: float, to: Vector3, lean: float, smoke: float, delay: float) -> bool:
	if not solid():
		return false
	var t := _now + delay
	for i in range(_blazes.size() - 1, -1, -1):
		var b := _blazes[i]
		if t - float(b["t"]) > 0.3:
			_blazes.remove_at(i)
		elif absf(t - float(b["t"])) < 0.09 and (b["at"] as Vector3).distance_to(at) < 0.6 * maxf(r, float(b["r"])):
			return true
	_blazes.append({"t": t, "at": at, "r": r})
	var jet := lean > 0.45 and Vector2(to.x, to.z).length() > 0.3
	var half := Vector3(r * 1.5, clampf(r * (0.9 + 0.7 * tall), 0.9, 4.2), r * 1.5)
	var fire := clampf(0.62 + 0.3 * power, 0.7, 1.15)
	if smoke >= 9.0:   # 흙먼지: 키를 낮추고 짧게 — 적을 덮지 않는다
		smoke = minf(smoke - 9.0, 0.35)
		fire = 2.2
		half = Vector3(r * 1.2, minf(half.y, 1.1), r * 1.2)
		life *= 0.75
	_wait(delay, volume.bind(Vol.JET if jet else Vol.BURST, Vector3(at.x, maxf(at.y - r * 0.4, 0.0), at.z), to if jet else _flat(), half, clampf(life * 1.75, 0.5, 1.0), fire, 0.35 + smoke))
	return true


## 곧게 선 더운 빛 줄기(땅에서 솟거나 땅으로 내리꽂힘) → 땅에서 치솟는 불길. 막대로 그린 빛은 쓰지 않는다.
func _blaze_beam(from: Vector3, to: Vector3, c: Color, width: float, life: float) -> bool:
	var len := from.distance_to(to)
	if not solid() or len < 0.8:
		return false
	if absf(to.y - from.y) < len * 0.6:
		return _blaze_line(from, to, c, width, life)
	if c.r < c.b * 1.1 or c.a < 0.3:
		return false
	var foot := from if from.y < to.y else to
	if foot.y > 1.2:
		return false
	var tall := clampf(len * 0.5, 1.2, 4.6)
	var r := clampf(width * 1.1 + tall * 0.26, 0.6, 2.4)
	return _blaze(foot, r, clampf(c.a * 0.4, 0.4, 0.95), tall / r, life, Vector3.ZERO, 0.0, 0.5, 0.0)


## 가로로 그은 빛 줄 → 막대 대신 재료가 지나간다: 푸른 것은 튀는 번개, 더운 것·보랏빛은 줄을 따라 뿜는 불과 흩날리는 불티.
func _blaze_line(from: Vector3, to: Vector3, c: Color, width: float, life: float) -> bool:
	var top := maxf(c.r, maxf(c.g, c.b))
	if top < 0.05 or from.y > 2.6 or to.y > 2.6:
		return false
	var h := c.b / top - c.r / top
	if h > 0.35:   # 번개
		if _budget("line_bolt", 6):
			bolt(from, to, clampf(width * 1.6, 0.22, 0.6), clampf(life, 0.14, 0.4), 3, 1, 0.9)
		return true
	var deep := c.b > c.g * 1.12
	var d := to - from
	var len := d.length()
	if width >= 0.2 and _budget("line_fire", 3):
		volume(Vol.JET, (from + d * 0.5) * Vector3(1, 0, 1) + Vector3(0, maxf(minf(from.y, to.y) - 0.7, 0.0), 0), d, Vector3(len * 0.55, clampf(0.8 + width * 1.6, 1.0, 2.0), clampf(width * 1.8, 0.45, 1.1)), clampf(life * 1.8, 0.35, 0.7), 0.75, 0.5 + (3.0 if deep else 0.0))
	var n := clampi(int(len * 1.6), 3, 14)
	for i in n:
		fling(from + d * (i + _rng.randf()) / n, d / len * _r(1.0, 6.0) + _flat() * 1.2 + Vector3(0, _r(0.2, 2.4), 0), _r(0.03, 0.07), _r(0.18, 0.4), Color(0.7, 0.34, 0.62, 1.1) if deep else Color(1.0, 0.58, 0.24, 1.3), 5.0, 1.4, 0.05)
	return true


func _blaze_slash(at: Vector3, dir: Vector2, combo: int, reach: float, deg: float, c: Color, power: float) -> bool:
	if c.r < c.b * 1.5:
		return false
	return _blaze_arc(at + Vector3(0, 0.9, 0), dir, reach, deg_to_rad(clampf(deg, 60.0, 330.0)) * (-1.0 if combo % 2 == 1 else 1.0), power * 0.6, 0.34, 0.0, 0.0)


## 평타: 칼날의 잿불이 날을 따라 얇게 흩날린다. 기술보다 훨씬 여리게, 마지막 타만 조금 세게.
func _blaze_swing(at: Vector3, dir: Vector2, combo: int, reach: float, deg: float) -> bool:
	if not solid():
		return false
	var last := combo >= 2
	volume(Vol.BLADE, at, Vector3(dir.x, 0, dir.y), Vector3(reach * 1.2, 1.7, reach * 1.2), 0.4 if last else 0.3, 0.62 if last else 0.42, 0.3,
		deg_to_rad(clampf(deg, 60.0, 200.0)) * (-1.0 if combo % 2 == 1 else 1.0), reach * 0.9)
	return true


## 칼이 그은 불. 눕힌 호는 고리 띠를 따라 머리가 달리고 꼬리가 밖으로 찢기고, 내려찍은 호는 앞으로 뿜는다.
func _blaze_arc(at: Vector3, dir: Vector2, reach: float, ang: float, power: float, life: float, tilt: float, delay: float) -> bool:
	if not solid():
		return false
	var fire := clampf(0.55 + 0.25 * power, 0.6, 1.0)
	var d := Vector3(dir.x, 0, dir.y)
	var g := Vector3(at.x, maxf(at.y - 1.0, 0.0), at.z)
	if absf(tilt) > 0.5:
		_wait(delay, volume.bind(Vol.JET, g + d * reach * 0.45, d, Vector3(reach * 0.55, 2.4, reach * 0.3), clampf(life * 1.6, 0.4, 0.8), fire, 0.4))
	else:
		_wait(delay, volume.bind(Vol.BLADE, g, d, Vector3(reach * 1.3, 2.0, reach * 1.3), clampf(life * 1.5, 0.4, 0.62), fire, 0.6, ang, reach))
	return true


# ------------------------------------------------------------------ 바탕 룬: 기술마다 한 번 또렷이

## 이 기술의 룬: 건 룬이 있으면 그 룬, 없으면 기술의 바탕 룬.
func rune_of(key: Variant) -> String:
	var id := str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))
	var hung: Array = world.player.growth.lantern.hung_on(id) if id != "" and world.player.growth != null else []
	return str(hung[0]) if not hung.is_empty() else str(RelicFx.BASE.get(id, ""))


## 등불에서 이 기술에 걸어 둔 룬들(바탕 룬은 빼고).
func hung_runes(key: Variant) -> Array:
	var id := str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))
	return world.player.growth.lantern.hung_on(id) if id != "" and sign_fx != null and world.player.growth != null else []


## 으뜸 타격(가장 센 것, 같으면 마지막)의 차례.
func _top_hit(key: Variant) -> int:
	var hits: Array = (world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("strikes", [])
	var top := 0
	for i in hits.size():
		if float((hits[i] as Dictionary).get("dmg", 0.0)) >= float((hits[top] as Dictionary).get("dmg", 0.0)):
			top = i
	return top


## 힘을 모으는 끝에 그 기술의 룬이 주인공 앞에 맺혀 켜진다. 타격이 그것을 깨뜨리는 것으로 읽히게 때리기 0.3초쯤 전부터.
func _tick_sigil() -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL:
		_sig_key = null
		return
	if _sig_key != null and str(_sig_key) == str(pl.skill_key) and pl.act_t >= _sig_t:
		_sig_t = pl.act_t
		return
	var hits: Array = (pl.skills.get(StringName(str(pl.skill_key)), {}) as Dictionary).get("strikes", [])
	var id := rune_of(pl.skill_key)
	if hits.is_empty() or id == "":
		return
	var h: Dictionary = hits[_top_hit(pl.skill_key)]
	var left := float(h.get("t", 0.0)) - pl.act_t
	if left > 0.3:
		return
	_sig_key = pl.skill_key
	_sig_t = pl.act_t
	var r := maxf(float(h.get("radius", h.get("reach", h.get("length", 2.0)))), 2.0)
	var size := clampf(r * 0.3, 0.8, 1.45)
	var d := _v3(pl.skill_dir).normalized()
	if quality > 0:
		var rec := relic.show_rune(id, _clear_of_hero(d, size), size, maxf(left, 0.0) + 0.05, 1.0, size + 0.75)
		if not rec.is_empty():
			rec["follow"] = _clear_of_hero.bind(d, size)
			light(_v3(pl.pos) + d * 2.4 + Vector3(0, 0.5, 0), FIRE_L, 2.2, 4.0, maxf(left, 0.0) + 0.3, 0.12)


## 화면에서 주인공 몸과 겹치지 않는 룬 자리(땅): 앞쪽으로 두되, 겹치면 더 멀리 민다(카메라 쪽을 볼 때·뛰어오를 때 몸을 가리던 것).
func _clear_of_hero(d: Vector3, size: float) -> Vector3:
	var at := _v3(world.player.pos)
	var cam := get_viewport().get_camera_3d()
	var far := 1.6 + size
	if cam == null:
		return at + d * far
	var chest := player_view.position + Vector3(0, 1.0, 0)
	for i in 8:
		var o := at + d * far + Vector3(0, size + 0.75, 0) - chest
		if Vector2(o.dot(cam.global_basis.x), o.dot(cam.global_basis.y)).length() > size + 0.9:
			break
		far += 0.4
	return at + d * far


## 기술의 으뜸 타격이 닿은 땅에 룬 꼴로 눌린 자국이 남는다.
func sigil(e: Dictionary) -> void:
	var key: Variant = e["key"]
	var id := rune_of(key)
	var r := float(e.get("radius", 0.0))
	if id == "" or r < 1.5 or bool(e.get("split", false)) or int(e.get("i", 0)) != _top_hit(key) or _now - float(_sig.get(key, -9.0)) < 0.4:
		return
	_sig[key] = _now
	relic.press(id, _v3(e.get("center", e["pos"])), clampf(r * 0.36, 1.1, 2.1), 2.6)
	for hung: String in hung_runes(key):   # 기술에 건 룬은 제 몸짓을 하나 더 남긴다
		sign_fx.strike(hung, _v3(e.get("center", e["pos"])), _v3(world.player.pos), _v3(e["dir"]), r)


func solid() -> bool:
	return _vol != null and quality > 0


## 속이 찬 불 하나. at = 땅에 닿는 가운데, dir = 뻗는 쪽, half = (뻗는 쪽 반길이, 높이, 반너비) m. 자리가 없으면 -1.
## held면 _vol_end를 부를 때까지 탄다.
func volume(kind: Vol, at: Vector3, dir: Vector3, half: Vector3, life: float, fire := 1.0, smoke := 1.0, b := 0.0, a := 0.0, held := false) -> int:
	if not solid():
		return -1
	if kind == Vol.BURST and half.x > 4.2 and not held:   # 상자 하나를 옆으로 늘이면 납작한 불판·연기판이 된다 → 크기 다른 덩이 다섯이 조금씩 늦게 터진다
		var ax := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.01 else Vector3.RIGHT
		var tone := floorf(smoke / 3.0) * 3.0
		var thin := tone + (smoke - tone) * 0.5
		var turn := _r(0.0, TAU)
		for i in 5:
			var o := Vector3.ZERO if i == 0 else Vector3(cos(turn + TAU * i / 4.0), 0, sin(turn + TAU * i / 4.0)) * _r(0.42, 0.62)
			var w := clampf(half.x * (0.46 if i == 0 else _r(0.28, 0.42)), 1.3, 4.1)
			_wait(0.0 if i == 0 else _r(0.03, 0.16), volume.bind(kind, at + ax * o.x * half.x + ax.cross(Vector3.UP) * o.z * half.z, _flat(), Vector3(w, half.y * (1.0 if i == 0 else _r(0.6, 0.95)), w), life * _r(0.85, 1.05), fire, thin, b, a))
		return -1
	if kind == Vol.JET and half.z > 2.6 and not held:   # 넓은 부채로 뿜는 것도 한 상자로 늘이면 잿빛 판이 된다 → 세 줄기가 갈라져 뿜는다
		var ahead := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.01 else Vector3.RIGHT
		var root := at - ahead * half.x * 0.9
		var tone2 := floorf(smoke / 3.0) * 3.0
		for i in 3:
			var o := ahead.rotated(Vector3.UP, (i - 1) * _r(0.38, 0.55))
			var far := half.x * (1.0 if i == 1 else _r(0.7, 0.88))
			_wait(0.0 if i == 1 else _r(0.02, 0.09), volume.bind(kind, root + o * far * 0.9, o, Vector3(far, half.y * _r(0.75, 1.0), clampf(half.z * 0.42, 0.9, 2.5)), life * _r(0.85, 1.05), fire, tone2 + (smoke - tone2) * 0.4, b, a))
		return -1
	var slot := -1
	var old := -1.0
	for i in N_VOL:
		var d := _vol_d[i]
		if float(d["t"]) < 0.0:
			slot = i
			break
		if not bool(d["held"]) and float(d["t"]) / float(d["life"]) > old:   # 꽉 찼으면 가장 많이 사그라진 것을 바꾼다
			old = float(d["t"]) / float(d["life"])
			slot = i
	if slot < 0:
		return -1
	if kind == Vol.SPREAD and b <= 0.0:   # 퍼지는 빠르기를 안 주면 제때 끝까지 닿게
		b = half.x / maxf(life * 0.7, 0.1)
	var x := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.01 else Vector3.RIGHT
	_vol.set_instance_transform(slot, Transform3D(Basis(x * half.x, Vector3.UP * half.y, x.cross(Vector3.UP) * half.z), Vector3(at.x, at.y - 0.03, at.z)))
	_vol.set_instance_color(slot, Color(fire, smoke, b, a))
	_vol_d[slot] = {"kind": kind, "t": 0.0, "life": life, "seed": _rng.randf(), "held": held, "out": 0.0}
	_vol_push(slot)
	return slot


func _vol_push(i: int) -> void:
	var d := _vol_d[i]
	var x := float(d["t"]) / float(d["life"])
	if int(d["kind"]) in [Vol.GROUND, Vol.TORNADO, Vol.BREATH, Vol.METEOR, Vol.CLOUD, Vol.WALL, Vol.RING, Vol.SPREAD]:   # 머무는 것: 끝 반 초에만 사그라진다
		x = float(d["out"]) if bool(d["held"]) or d.has("end") else (float(d["t"]) - float(d["life"]) + 0.5) / 0.5
	_vol.set_instance_custom_data(i, Color(float(d["kind"]), float(d["t"]), clampf(x, 0.0, 1.0), float(d["seed"])))


## 떠다니는 것(불회오리·불줄기·불덩이)을 옮긴다. dir·half를 안 주면 놓을 때 그대로.
func vol_move(i: int, at: Vector3, dir := Vector3.ZERO, half := Vector3.ZERO) -> void:
	if i < 0 or float(_vol_d[i]["t"]) < 0.0:
		return
	var tf := _vol.get_instance_transform(i)
	if dir != Vector3.ZERO:
		var h := half if half != Vector3.ZERO else tf.basis.get_scale()
		var x := Vector3(dir.x, 0, dir.z).normalized()
		tf.basis = Basis(x * h.x, Vector3.UP * h.y, x.cross(Vector3.UP) * h.z)
	tf.origin = at
	_vol.set_instance_transform(i, tf)


## 기울여 놓기(비스듬히 떨어지는 해처럼 곧게 서지 않는 것).
func vol_place(i: int, tf: Transform3D) -> void:
	if i >= 0 and float(_vol_d[i]["t"]) >= 0.0:
		_vol.set_instance_transform(i, tf)


## 밝기·연기·종류 값 바꾸기(먹구름이 번쩍일 때).
func vol_color(i: int, c: Color) -> void:
	if i >= 0 and float(_vol_d[i]["t"]) >= 0.0:
		_vol.set_instance_color(i, c)


func _vol_end(i: int, life: float) -> void:
	if i >= 0 and float(_vol_d[i]["t"]) >= 0.0 and bool(_vol_d[i]["held"]):
		_vol_d[i]["held"] = false
		_vol_d[i]["life"] = life
		_vol_d[i]["end"] = _now


func _tick_vols(dt: float) -> void:
	for i in _vol_d.size():
		var d := _vol_d[i]
		if float(d["t"]) < 0.0:
			continue
		d["t"] = float(d["t"]) + dt
		var gone: bool
		if d.has("end"):
			d["out"] = (_now - float(d["end"])) / float(d["life"])
			gone = float(d["out"]) >= 1.0
		else:
			gone = not bool(d["held"]) and float(d["t"]) >= float(d["life"])
		if gone:
			d["t"] = -1.0
			_vol.set_instance_transform(i, _hidden())
		else:
			_vol_push(i)


## 몸에 붙은 불: 그 자리 둘레 적의 몸을 타고 불길이 오르다 꺼진다.
func burn_bodies(at: Vector3, r: float, life := 1.1, c := FIRE) -> void:
	if quality <= 0:
		return
	var n := 0
	for en: Enemy in world.enemies:
		if n >= 14 or not enemy_at.is_valid():
			return
		var q: Vector3 = enemy_at.call(en.id)
		if q == Vector3.INF or Vector2(q.x - at.x, q.z - at.z).length() > r + 0.4:
			continue
		n += 1
		_burn[en.id] = {"t": life * _r(0.8, 1.25), "life": life, "acc": 0.0, "pos": q, "c": c, "lick": n <= 6}


var _burn: Dictionary = {}


## 몸에 붙은 불: 살갗을 기어오르는 불 조각(CharacterModel.burn) + 어깨·등에서 떨어져 나오는 불티.
func _tick_burn(dt: float) -> void:
	for id: int in _burn.keys():
		var b: Dictionary = _burn[id]
		b["t"] = float(b["t"]) - dt
		var body: CharacterModel = enemy_model.call(id) if enemy_model.is_valid() else null
		if float(b["t"]) <= 0.0:
			if body != null:
				body.burn = 0.0
			_burn.erase(id)
			continue
		var x := float(b["t"]) / float(b["life"])
		var c: Color = b["c"]
		if body != null:
			body.burn = clampf(x * 1.6, 0.0, 1.0)
			body.burn_color = c
		var q: Vector3 = enemy_at.call(id)
		if q != Vector3.INF:
			b["pos"] = q
		if not b["lick"]:
			continue
		b["acc"] = float(b["acc"]) + dt * 16.0 * minf(x * 1.6, 1.0)
		while float(b["acc"]) > 1.0:
			b["acc"] = float(b["acc"]) - 1.0
			var d := _flat()
			fling((b["pos"] as Vector3) + d * _r(0.12, 0.34) + Vector3(0, _r(0.35, 1.6), 0), d * _r(0.0, 0.6) + Vector3(0, _r(1.0, 2.6), 0), _r(0.03, 0.06), _r(0.4, 0.9),
				Color(c.r, c.g, c.b, _r(1.2, 2.2)), -1.0, 0.8, 0.05, 0.0, 0.2, 0.8)


## 폭발 한 번: 흰 번쩍 → 부푸는 불덩이 → 구르는 연기 + 튀는 불덩이·불티·돌, 땅에 잉걸 금이 남는다.
## kind·dir = 기술의 모양: 화살은 날던 쪽으로 뿜고(JET), 칼은 벤 길을 따라 땅이 갈라지며 솟는다(RIFT).
func blast(at: Vector3, r: float, k := 1.0, kind := Vol.BURST, dir := Vector3.ZERO) -> void:
	if r > POP_WIDE:
		_pop_wide(at, r)
		return
	if not _budget("blast", BLASTS_MAX):
		_puff(at + Vector3(0, 0.5, 0), r * 1.6, 0.5, 0.0, 1.0, 0.5)
		return
	var c := at + Vector3(0, r * 0.3, 0)
	var to := dir if kind == Vol.JET else Vector3.ZERO
	burn_bodies(at, r)
	if quality > 0:
		boom.burst(at, r, FIRE, k, to)
		_streaks(at + Vector3(0, 0.25, 0), r, FIRE, k, to)
	else:
		_puff(c, r * 2.5, 0.66 + 0.1 * r, 0.0, 1.05, 0.55, r * 0.35, r * 1.3)
	var q := 1.0 if quality > 0 else 0.4
	for i in int(16.0 * q):   # 천천히 떠오르는 재 불티
		fling(at + _flat() * _r(0.1, 0.9) * r + Vector3(0, _r(0.1, 0.8), 0), Vector3(_r(-0.6, 0.6), _r(0.8, 2.4), _r(-0.6, 0.6)), _r(0.025, 0.045), _r(1.0, 2.2),
			Color(1.0, 0.48, 0.12, 2.0), -0.3, 0.5, 0.03, _r(0.1, 0.45), 0.28, 0.6)
	light(c + Vector3(0, 0.7, 0), FIRE_L, 11.0 * minf(k, 1.5), r * 2.8 + 4.0, 0.5, 0.25)
	_wait(0.12, mark.bind("scorch", at, r * 1.1, 4.0, Color(1.0, 0.3, 0.05), 0.5))
	if sfx != null and quality > 0:
		sfx._impact.dust(at, 4, r * 0.6, 3.4, 1.2, 0.4, Vector3.ZERO, 0.25)
	_shake(0.13 * k + 0.05 * r)


## 사방으로 뻗는 불줄기: 둘씩 셋씩 나란히 짝지어 날아가다 가늘게 끊긴다(참고작 운석의 갈래 불티).
func _streaks(at: Vector3, r: float, c: Color, k: float, to := Vector3.ZERO) -> void:
	for i in int(6.0 + 4.0 * k):
		var d := (_flat() + Vector3(0, _r(0.05, 0.95), 0)).normalized()
		if to != Vector3.ZERO:
			d = (d * 0.7 + to).normalized()
		var side := d.cross(Vector3.UP).normalized() * _r(0.1, 0.18)
		var v := d * _r(9.0, 17.0) * sqrt(r * 0.5)
		var life := _r(0.2, 0.42)
		for j in _rng.randi_range(2, 3):
			fling(at + side * float(j) + d * r * 0.3, v * _r(0.9, 1.08), _r(0.04, 0.075), life * _r(0.8, 1.1), Color(c.r, c.g, c.b, 2.6), 9.0, 3.0, 0.075, _r(0.0, 0.03), 0.0, 0.5)


## 타는 땅: 가운데에서 밖으로 번지며 불꽃이 돋고, 땅에는 잉걸 금, 위로 재 불티. 끝나면 가장자리부터 사그라짐.
## to가 at과 다르면 띠(돌진한 길): 달린 차례대로 불이 붙어 나간다.
func _fire_on(id: int, at: Vector3, r: float, to: Vector3) -> void:
	var run := to - at
	var len := run.length()
	var rec := {"pos": at, "run": run, "r": r, "t": 0.0, "end": -1.0, "flames": [], "light": -1, "marks": [], "acc": 0.0, "roll": 0.0}
	var n := clampi(int((PI * r * r + 2.0 * r * len) * 1.35), 9, 52 if quality > 0 else 14)
	var mid := at + run * 0.5
	var hv := Vector3(r * 1.12 + len * 0.5, clampf(1.5 + r * 0.42, 1.8, 3.2) * _fire_low, r * 1.12)
	_fire_low = 1.0
	rec["vol"] = volume(Vol.GROUND, mid, run, hv, 1.0, 0.8, 1.0, 1.0 if len > 0.5 else 0.0, 0.0, true)
	if int(rec["vol"]) >= 0:
		n = 0   # 속이 찬 불이 있으면 그림판 불꽃은 안 세운다
	for i in n:
		var big := i % 3 == 0
		var pool := 0 if big else 1
		var free: Array = _flame_free[pool]
		if free.is_empty():
			continue
		var f := pow((float(i) + 0.5) / float(n), 0.68)   # 고르게(0.5)보다 가운데가 빽빽하게
		var d := _flat(float(i) * 2.4 + _r(-0.4, 0.4) + 0.001) * f * r * _r(0.86, 1.06)
		var u := 0.0
		if len > 0.5:   # 띠를 따라 고르게, 옆으로만 흩음
			u = (float(i) + _r(0.0, 1.0)) / float(n)
			var side := Vector3(-run.z, 0, run.x) / len
			f = absf(_r(-1.0, 1.0))
			d = run * u + side * r * f * (1.0 if i % 2 == 0 else -1.0)
		# 가운데는 사람 키보다 높게, 가장자리는 무릎까지 — 높이가 다 비슷하면 위에서 볼 때 바닥 무늬로 읽힌다
		var h := (_r(1.7, 2.5) if big else _r(0.9, 1.6)) * (1.4 - 0.75 * f)
		(rec["flames"] as Array).append({"pool": pool, "slot": free.pop_back(), "at": at + d + Vector3(0, 0.02, 0), "h": h,
			"w": h * _r(0.62, 0.9), "born": (f * 0.45 if len <= 0.5 else u * minf(len * 0.05, 0.6)) + _r(0.0, 0.08), "f": f})
	rec["marks"] = []
	for j in maxi(1, int(ceilf(len / (r * 1.5)))):
		var c := at + (run * (float(j) + 0.5) / ceilf(len / (r * 1.5)) if len > 0.5 else Vector3.ZERO)
		(rec["marks"] as Array).append(mark("scorch", c, r * 1.18, 99.0, Color(1.0, 0.3, 0.05), 1.7))
	rec["light"] = light(at + run * 0.5 + Vector3(0, 1.3, 0), FIRE_L, 6.5, r * 2.0 + len * 0.6 + 3.0, 99.0, 0.35)
	_fires[id] = rec


func _tick_fires(dt: float) -> void:
	for id: int in _fires.keys():
		var f: Dictionary = _fires[id]
		f["t"] = float(f["t"]) + dt
		var t := float(f["t"])
		var e := float(f["end"])
		if e >= 0.0:
			e += dt
			f["end"] = e
		if t < 3.2 or e >= 0.0:
			var low := lerpf(1.0, 0.5, smoothstep(0.9, 3.0, t))   # 처음엔 치솟고, 땅에 태울 것이 줄며 낮아진다
			for fl: Dictionary in f["flames"]:
				var g := smoothstep(float(fl["born"]), float(fl["born"]) + 0.22, t) * (1.0 + 0.5 * exp(-pow((t - float(fl["born"]) - 0.2) / 0.12, 2.0)))
				g *= low
				if e >= 0.0:
					g *= 1.0 - smoothstep((1.0 - float(fl["f"])) * 0.45, (1.0 - float(fl["f"])) * 0.45 + 0.4, e)
				var fit: Vector2 = FireFx.FIT["field"]
				var mm := _flame[int(fl["pool"])]
				mm.set_instance_transform(int(fl["slot"]), Transform3D(Basis.from_scale(Vector3(maxf(float(fl["w"]) * 0.3 * fit.x * (0.4 + 0.6 * g), 0.001),
					maxf(float(fl["h"]) * fit.y * g, 0.001), 0.001)), fl["at"]) if g > 0.01 else _hidden())
		f["acc"] = float(f["acc"]) + dt * float(f["r"]) * (7.0 if quality > 0 else 2.0) * (1.0 if e < 0.0 else 0.4)
		while float(f["acc"]) > 1.0:
			f["acc"] = float(f["acc"]) - 1.0
			fling((f["pos"] as Vector3) + (f["run"] as Vector3) * _rng.randf() + _flat() * sqrt(_rng.randf()) * float(f["r"]) + Vector3(0, _r(0.1, 0.7), 0), Vector3(_r(-0.4, 0.4), _r(1.2, 3.0), _r(-0.4, 0.4)),
				_r(0.028, 0.055), _r(0.8, 1.7), Color(1.0, 0.5, 0.13, 2.0), -0.2, 0.4, 0.035, 0.0, 0.25, 0.6)
		if int(f["vol"]) < 0 and quality > 0 and e < 0.25:   # 불 사이로 구르며 솟는 불덩이와 검은 연기: 불길에 부피를 준다
			f["roll"] = float(f["roll"]) + dt * minf(2.0 + float(f["r"]) * 1.6 + (f["run"] as Vector3).length() * 0.5, 9.0)
			while float(f["roll"]) > 1.0:
				f["roll"] = float(f["roll"]) - 1.0
				var reach := float(f["r"]) * minf(t / 0.5, 1.0) * 0.75
				var at := (f["pos"] as Vector3) + (f["run"] as Vector3) * _rng.randf() + _flat() * sqrt(_rng.randf()) * reach
				if _rng.randf() < 0.65:
					_puff(at + Vector3(0, 0.45, 0), _r(1.1, 1.8), _r(0.6, 0.9), 0.0, 0.72, 0.4, _r(0.9, 1.5), 0.3)
				else:
					_puff(at + Vector3(0, 1.5, 0), _r(1.6, 2.4), _r(1.1, 1.6), 0.0, 0.05, 0.42, _r(1.6, 2.4), 0.2)
		if e >= 1.0:
			for fl: Dictionary in f["flames"]:
				_flame[int(fl["pool"])].set_instance_transform(int(fl["slot"]), _hidden())
				(_flame_free[int(fl["pool"])] as Array).append(fl["slot"])
			_fires.erase(id)


func _fire_off(id: int) -> void:
	var f: Dictionary = _fires[id]
	if float(f["end"]) >= 0.0:
		return
	f["end"] = 0.0
	_vol_end(int(f["vol"]), 0.95)
	var l := int(f["light"])
	if l >= 0:
		_light_d[l]["life"] = float(_light_d[l]["t"]) + 0.9
		_light_d[l]["hold"] = false
	for m: int in f["marks"]:
		if m >= 0:
			_mark_d[m]["life"] = float(_mark_d[m]["t"]) + 2.6


# ------------------------------------------------------------------ 부품: 하늘에서 오는 화살

## 화살 하나가 lead초 뒤 at에 꽂힌다. 살은 진짜 물체, 떨어지는 동안만 빛 꼬리를 끈다. big = 기둥 화살.
func arrow_fall(at: Vector3, v: Vector3, size: float, lead: float, stay: float, c: Color, e: float, big := false) -> void:
	var mm := _pillar if big else _shaft
	var i := _slot("pillar", N_PILLAR) if big else _slot("shaft", N_SHAFT)
	mm.set_instance_transform(i, Transform3D(Basis(v, Vector3(_now + lead, stay, size), Vector3(_rng.randf() * TAU, _r(0, 50), _r(0.9, 1.15))), at))
	mm.set_instance_color(i, Color(c.r, c.g, c.b, e))
	mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	fling(at - v * lead, v, size * (0.11 if big else 0.075), lead, Color(c.r, c.g, c.b, 0.9 if not big else 1.8), 0.0, 0.0, minf(lead * 0.7, 0.05 if not big else 0.09))


## 화살비 한 번을 쏘아 올림: 활에서 다발이 부채처럼 벌어지며 하늘로 사라진다.
func _volley(key: Variant) -> void:
	if player_view == null or player_view.model == null:
		return
	var at := player_view.model.bow_launch_point()
	var c := _rain_color(key)
	var d := _v3(world.player.skill_dir)
	for i in (34 if quality > 0 else 9):
		var out := (Vector3.UP * 2.6 + d * _r(0.1, 1.0) + _flat() * _r(0.0, 0.8)).normalized()
		fling(at, out * _r(34.0, 52.0), _r(0.09, 0.2), _r(0.3, 0.45), Color(c.r, c.g, c.b, 1.9), 0.0, 0.0, _r(0.03, 0.06), _r(0.0, 0.09))
	light(at + Vector3(0, 0.6, 0), c, 5.0, 8.0, 0.35, 0.2)
	vfx.star(at, c, 0.9, 0.09, 2.5)
	if sfx != null and quality > 0:   # 쏘는 힘에 발밑 먼지가 눌려 퍼진다
		sfx._impact.dust(_v3(world.player.pos), 7, 0.4, 3.6, 1.1, 0.4, Vector3.ZERO, 0.2)


func _rain_color(key: Variant) -> Color:
	var lk := look(key)
	if float(lk["bolt"]) > 0.0:
		return BOLT_L
	return FIRE if float(lk["fire"]) + float(lk["ground"]) > 0.0 else GLINT


## 물결 한 번: from m → to m로 speed m/s. 판정 줄이 지나는 바로 그때 그 줄에 화살이 꽂힌다(0.05초마다 한 줄).
func _wave(e: Dictionary) -> void:
	var o := _v3(e["pos"])
	var d := _v3(e["dir"])
	var side := Vector3(-d.z, 0, d.x)
	var a := float(e["from"])
	var b := float(e["to"])
	var half := float(e["half"])
	var step := 0.05
	var n := int(ceilf(absf(a - b) / (float(e["speed"]) * step)))
	var lead := 0.2
	for j in n + 1:
		var c := o + d * lerpf(a, b, float(j) / float(n))
		_wait(float(e["delay"]) + step * j - lead, _wave_row.bind(c, d, side, half, e["skey"], lead, j))


func _wave_row(c: Vector3, d: Vector3, side: Vector3, half: float, key: StringName, lead: float, j: int) -> void:
	var col := _rain_color(key)
	var lk := look(key)
	var fire := float(lk["fire"]) + float(lk["ground"]) > 0.0
	var volt := float(lk["bolt"]) > 0.0
	var v := (Vector3.DOWN * 1.0 - d * 0.42).normalized() * 46.0   # 앞에서 뒤로 비스듬히 때린다
	var n := 15 if quality > 0 else 6
	var last := Vector3.INF
	for i in n:
		var u := (float(i) + _rng.randf()) / float(n) * 2.0 - 1.0
		u += 0.09 * sin(u * 17.0 + j * 0.9)   # 고르게 줄 맞춘 살은 무늬로 보인다: 뭉친 데와 빈 데를 만든다
		var p := c + side * u * half + d * _r(-1.6, 1.6)
		var late := lead + _r(0.0, 0.07)
		arrow_fall(p, v + _flat() * _r(0.0, 11.0), _r(0.75, 1.0) if i % 3 else _r(1.35, 1.8), late, _r(1.1, 2.6), col, 1.7)
		if quality <= 0 or p.distance_to(_v3(world.player.pos)) > 14.0:
			continue
		for k in 2:   # 꽂힐 때 튀는 흙과 불티
			fling(p, _flat() * _r(0.8, 2.6) + Vector3(0, _r(1.5, 4.5), 0), _r(0.04, 0.09), _r(0.2, 0.42), Color(col.r, col.g, col.b, 1.5), 14.0, 1.0, 0.05, late, 0.0, 0.8)
		if volt and last != Vector3.INF and i % 2 == 0:   # 번개 비: 막 꽂힌 살끼리 전기가 건너뛴다
			bolt(p + Vector3(0, 0.55, 0), last + Vector3(0, 0.55, 0), 0.34, _r(0.18, 0.34), 1, 0, 0.9, late, 1.1, 0.03)
		if fire and i % 3 == 0:   # 불비: 꽂힌 살에서 불길이 오른다
			for k in 5:
				fling(p + _flat() * _r(0.0, 0.18) + Vector3(0, _r(0.05, 0.7), 0), Vector3(_r(-0.3, 0.3), _r(1.2, 2.4), _r(-0.3, 0.3)), _r(0.12, 0.26), _r(0.2, 0.36),
					Color(1.0, 0.5, 0.13, 1.4), -2.0, 0.6, 0.1, late + _r(0.0, 0.9), 0.08, 0.8)
		last = p
	if quality <= 0:
		return
	_wait(lead, func() -> void:
		if sfx != null:
			for i in 3:
				sfx._impact.dust(c + side * _r(-0.55, 0.55) * half, 1, 1.6, 1.4, 1.3, 0.2, -d, 0.15)
		if j % 5 == 0:   # 물결 앞머리를 따라 빛이 함께 훑는다
			light(c + Vector3(0, 1.6, 0), col, 4.2, 11.0, 0.4, 0.3)
		_shake(0.05))


## 기둥만 한 화살이 내리꽂힘: 땅이 깨져 솟고, 흙먼지 기둥이 서고, 살은 한동안 박혀 있다가 부서진다.
func pillar(at: Vector3, r: float, key: Variant, giant := false) -> void:
	var lk := look(key)
	var c := _rain_color(key)
	var size := r * (2.3 if giant else 2.9)
	var v := Vector3(_r(-0.12, 0.2), -1.0, -0.3).normalized() * 150.0
	arrow_fall(at, v, size, 0.06, 1.7 if not giant else 2.6, c, 3.4, true)
	_wait(0.06, func() -> void:
		var fire := float(lk["fire"]) + float(lk["ground"])
		if float(lk["bolt"]) > 0.0:
			sky_bolt(at, r * 1.1, 0.9)
		elif fire > 0.0:
			blast(at, r * 1.15, 1.2)
		else:
			volume(Vol.BURST, at, Vector3.RIGHT, Vector3(1.35, 1.7, 1.35) * r, 0.8, 2.55, 0.3)
			light(at + Vector3(0, 1.4, 0), c, 7.0, r * 2.4 + 5.0, 0.5, 0.2)
			vfx.star(at + Vector3(0, 0.3, 0), c, r * 0.9, 0.09, 3.0)
			for i in 16:
				fling(at + Vector3(0, 0.2, 0), _flat() * _r(3.0, 9.0) + Vector3(0, _r(2.0, 8.0), 0), _r(0.04, 0.09), _r(0.3, 0.7), Color(c.r, c.g, c.b, 2.0), 14.0, 1.4, 0.05, 0.0, 0.0, 0.7)
		if sfx != null and quality > 0:
			sfx._impact.slam(at, Vector2(0, 1), r * 0.45)
			sfx._debris_burst(at, 9 if not giant else 26, Vector3.ZERO, 0.0, 2.0, 5.5 * sqrt(r / 1.8), 3.5, 8.0, 0.05, 0.13, 0.5, r * 0.4)
		_shake(0.2 if not giant else 0.6))


## 얼음 송곳 하나가 솟는다. lean = 기울 쪽(길이 = 기운 정도), 곁에 작은 결정 둘이 붙는다.
func ice(at: Vector3, tall: float, lean := Vector3.ZERO, delay := 0.0, stay := 1.4, bits := true) -> void:
	for k in (3 if quality > 0 and bits else 1):
		var h := tall * (1.0 if k == 0 else _r(0.3, 0.55))
		var off := Vector3.ZERO if k == 0 else _flat() * tall * _r(0.14, 0.24)
		var g := (Vector3.UP + lean + (_flat() * 0.12 if k == 0 else off.normalized() * _r(0.35, 0.7))).normalized() * h
		var i := _slot("ice", N_ICE)
		_ice.set_instance_transform(i, Transform3D(Basis(g, Vector3(_now + delay + 0.03 * k, stay + _r(0.0, 0.25), h * _r(0.26, 0.36)), Vector3(_r(0, 30), _rng.randf() * TAU, _r(0.12, 0.2))), at + off))
		_ice.set_instance_color(i, Color(0.4, 0.75, 1.0, 1.0))
		_ice.set_instance_custom_data(i, Color(0, 0, 0, 0))
	if not bits:   # 잔얼음: 송곳 하나뿐, 가루는 없다
		return
	for k in (6 if quality > 0 else 2):   # 솟으며 튀는 얼음 가루, 부서지며 떨어지는 조각
		fling(at + Vector3(0, 0.1, 0), _flat() * _r(0.8, 3.0) + lean * 2.0 + Vector3(0, _r(2.0, 5.5), 0), _r(0.03, 0.07), _r(0.3, 0.6), Color(0.6, 0.85, 1.0, 1.4), 13.0, 1.2, 0.04, delay)
		fling(at + _flat() * tall * 0.15 + Vector3(0, tall * _r(0.2, 0.9), 0), _flat() * _r(0.6, 2.4) + Vector3(0, _r(0.0, 2.0), 0), _r(0.04, 0.09), _r(0.3, 0.55), Color(0.55, 0.8, 1.0, 1.1), 12.0, 0.6, 0.035, delay + stay - 0.1)


## 하늘이 어두운 만큼(0~1): WorldView가 하늘빛·바탕빛에서 뺀다.
var gloom := 0.0
var _gloom_t := 0.0


# ------------------------------------------------------------------ 부품: 빛·땅 자국

## 실제 불빛 하나(땅·적·벽을 밝힘). flick = 깜빡이는 폭. 돌려주는 번호로 끌 수 있다.
func light(at: Vector3, c: Color, e: float, rng: float, life: float, flick := 0.0) -> int:
	if quality <= 0:
		return -1
	var best := -1
	var low := INF
	for i in N_LIGHT:   # 빈 칸, 없으면 가장 어두운 것을 넘겨받음(타는 땅은 마지막에)
		var d := _light_d[i]
		var v := -1.0 if float(d["t"]) < 0.0 else _lights[i].light_energy + (50.0 if bool(d.get("hold", false)) else 0.0)
		if v < low:
			low = v
			best = i
	_lights[best].position = at
	_lights[best].light_color = c
	_lights[best].omni_range = rng
	_lights[best].light_energy = 0.0
	_lights[best].visible = true
	_light_d[best] = {"t": 0.0, "life": life, "e": e, "flick": flick, "hold": life > 50.0, "n": _r(0, 50)}
	return best


## 기술을 쓰는 동안 주인공 몸을 비추는 불빛(어두운 곳에서 몸짓이 묻히지 않게): 무기 앞, 보는 쪽으로 비켜 둔다.
var _body_l: OmniLight3D
var _body_e := 0.0


func _tick_body_light(dt: float) -> void:
	if quality <= 0 or player_view == null or world.player == null:
		return
	var pl := world.player
	var on := pl.act == Player.Act.SKILL and pl.alive
	_body_e = lerpf(_body_e, 2.6 if on else 0.0, 1.0 - exp(-dt * (16.0 if on else 5.0)))
	if _body_l == null:
		_body_l = OmniLight3D.new()
		_body_l.omni_range = 4.2
		_body_l.omni_attenuation = 1.3
		_body_l.shadow_enabled = false
		_body_l.light_specular = 0.6
		add_child(_body_l)
	_body_l.visible = _body_e > 0.03
	if not _body_l.visible:
		return
	var cam := get_viewport().get_camera_3d()
	var to_cam := Vector3.ZERO
	if cam != null:
		to_cam = cam.global_transform.basis.z
	to_cam.y = 0.0
	_body_l.light_color = Color(1.0, 0.62, 0.3) if pl.class_id != "hunter" else Color(1.0, 0.8, 0.55)
	_body_l.light_energy = _body_e * (0.88 + 0.12 * sin(_now * 31.0) * sin(_now * 17.0))
	_body_l.position = player_view.position + _v3(pl.skill_dir) * 1.0 + to_cam.normalized() * 1.1 + Vector3(0, 1.5, 0)


func _tick_lights(dt: float) -> void:
	for i in N_LIGHT:
		var d := _light_d[i]
		if float(d["t"]) < 0.0:
			continue
		var t := float(d["t"]) + dt
		d["t"] = t
		var life := float(d["life"])
		if t >= life:
			d["t"] = -1.0
			_lights[i].visible = false
			continue
		var fl := 1.0
		if bool(d["hold"]):   # 불: 느리게 일렁임
			var n := float(d["n"])
			fl = smoothstep(0.0, 0.5, t) * (1.0 + float(d["flick"]) * (0.5 * sin(t * 9.1 + n) + 0.3 * sin(t * 17.3 + n * 2.0) + 0.2 * sin(t * 31.0 + n)))
		else:                 # 번쩍: 칸칸이 튀며 꺼짐
			var step := floorf(t * 24.0)
			var h := fposmod(sin(step * 12.9 + float(d["n"])) * 437.5, 1.0)
			fl = pow(1.0 - t / life, 1.7) * (1.0 - float(d["flick"]) * h * smoothstep(0.02, 0.06, t))
		_lights[i].light_energy = float(d["e"]) * fl


func mark(kind: String, at: Vector3, r: float, life: float, glow: Color, e: float) -> int:
	if _marks.is_empty() or quality <= 0:
		return -1
	var i := _slot("mark", N_MARK)
	for _k in N_MARK:   # 타는 땅의 자국은 건너뜀
		if float(_mark_d[i]["t"]) < 0.0 or float(_mark_d[i]["life"]) < 50.0:
			break
		i = _slot("mark", N_MARK)
	var d := _marks[i]
	d.texture_albedo = MARKS[kind][0]
	d.texture_emission = MARKS[kind][1]
	d.position = Vector3(at.x, 0.0, at.z)
	d.rotation.y = _rng.randf() * TAU
	d.size = Vector3(r * 2.0, 1.6, r * 2.0)
	d.modulate = Color(glow.r, glow.g, glow.b, 1.0) if kind == "" else Color(1, 1, 1, 1)
	d.visible = true
	_mark_d[i] = {"t": 0.0, "life": life, "e": e, "c": glow, "kind": kind, "r": r}
	return i


func _tick_marks(dt: float) -> void:
	for i in _marks.size():
		var m := _mark_d[i]
		if float(m["t"]) < 0.0:
			continue
		var t := float(m["t"]) + dt
		m["t"] = t
		var life := float(m["life"])
		var d := _marks[i]
		if t >= life:
			m["t"] = -1.0
			d.visible = false
			continue
		var out := 1.0 - smoothstep(life - 1.0, life, t)
		var c: Color = m["c"]
		var heat := 1.0
		if life < 50.0:   # 식는다: 번개 자국은 빨리, 잉걸 금은 천천히
			heat = exp(-t * (3.6 if str(m["kind"]) == "bolt" else 1.7))
		else:
			heat = smoothstep(0.0, 0.5, t) * (0.8 + 0.2 * sin(t * 5.0) * sin(t * 2.3))
			if str(m["kind"]) == "bolt":
				heat = 0.35 + 0.65 * fposmod(sin(floorf(t * 15.0) * 12.9 + float(i)) * 437.5, 1.0)
			var g := smoothstep(0.0, 0.5, t) * 0.55 + 0.45
			d.size = Vector3(float(m["r"]) * 2.0 * g, 1.6, float(m["r"]) * 2.0 * g)
		# 데칼의 빛나는 결은 흑백이라 modulate로 물들인다(그을음은 거의 검정이라 물들어도 티가 안 남)
		d.modulate = Color(c.r, c.g, c.b, out)
		d.emission_energy = float(m["e"]) * heat * out


func _shake(k: float) -> void:
	if sfx != null:
		sfx.shake_req = maxf(sfx.shake_req, k)


# ------------------------------------------------------------------ 기술과 룬

## 그 기술에 낀 룬 돌이 켜는 모습의 세기 0~3: bolt(연쇄) · fire(폭발) · ground(숨등 — 타는 땅).
func look(key: Variant) -> Dictionary:
	var sd: Dictionary = world.player.skills.get(key, {})
	var mech: Dictionary = sd.get("mech", {})
	var el := str(sd.get("elem", ""))
	return {
		"bolt": clampf(float(mech.get("link", 0.0)) * 0.75, 0.0, 3.0) if mech.has("link") else (1.0 if el == "bolt" else 0.0),
		"fire": clampf(1.0 + float(mech.get("pop", 0.0)), 1.0, 3.0) if mech.has("pop") else (0.6 if el == "ember" else 0.0),
		"ground": 1.0 if mech.has("leave") and (el == "ember" or world.player.class_id == "berserker") else 0.0,
	}


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## 적에서 적으로 옮겨 붙는 번개. 한 번에 여럿이 와도 차례로 뛰게(한 마디 0.04초) 늦춘다.
func hop(from: Vector2, to: Vector2, id := -1) -> void:
	var pk := Vector4i((from * 4.0).round().x, (from * 4.0).round().y, (to * 4.0).round().x, (to * 4.0).round().y)
	if float(_pairs.get(pk, -1.0)) > _now or not _budget("bolt", BOLTS_MAX):
		return
	_pairs[pk] = _now + 0.12
	_pairs[Vector4i(pk.z, pk.w, pk.x, pk.y)] = _now + 0.12
	if _hop_t != _now:
		_hop_t = _now
		_hop = 0
	var dl := minf(0.04 * float(_hop), 0.3)
	_hop += 1
	_wait(dl, func() -> void:
		var a := _v3(from, _r(0.8, 1.25))
		var b := _v3(to, _r(0.8, 1.25))
		match world.player.class_id:
			"berserker":   # 칼로 내리친 번개: 굵고 거칠게 땅을 핥고 가서, 닿은 자리의 땅이 갈라진다
				a.y = _r(0.25, 0.6)
				bolt(a, b, 0.56, _r(0.24, 0.34), 5, 1, 0.95, 0.0, 1.5, 0.05)
				ground_forks(b, 0.9, 4, 0.03)
				var run := Vector3(b.x - a.x, 0, b.z - a.z)
				if _budget("volt", VOLTS_MAX):   # 번개가 지나간 땅이 갈라져 푸른 전기가 솟는다
					volume(Vol.RIFT, Vector3(a.x, 0, a.z) + run * 0.55, run, Vector3(run.length() * 0.6 + 0.4, 1.5, 0.9), 0.5, -0.7, 1.0)
				if sfx != null and quality > 0:
					sfx._debris_burst(Vector3(b.x, 0, b.z), 3, Vector3.ZERO, 0.0, 1.5, 4.0, 2.5, 5.0, 0.04, 0.09, 0.8, 0.3)
			"hunter":   # 번개가 된 화살: 팽팽하게 곧은 줄이 꿰뚫고 지나가 등 뒤로 살촉 빛이 튄다
				var d := (b - a).normalized()
				if _budget("volt", VOLTS_MAX):   # 꿰뚫린 등 뒤로 뿜는 전기
					volume(Vol.JET, Vector3(b.x, 0, b.z) + Vector3(d.x, 0, d.z) * 0.7, d, Vector3(1.5, 2.5, 0.8), 0.42, -0.75, 1.0)
				bolt(a, b + d * 0.9, 0.36, _r(0.34, 0.46), 2, 1, 1.25, 0.0, 0.34, 0.03)
				for i in 7:
					fling(b, (d + _flat() * 0.35 + Vector3(0, _r(-0.1, 0.35), 0)).normalized() * _r(6.0, 14.0), _r(0.04, 0.09), _r(0.12, 0.26), Color(0.4, 0.66, 1.0, 2.4), 6.0, 2.0, 0.05)
			_:   # 점등사: 얽힌 줄기 여럿
				bolt(a, b, 0.46, _r(0.26, 0.38), 3, 2, 1.0, 0.0, 1.0, 0.045)
		bolt_node(b)
		wrap_body(id, b)
		if _hop_light <= _now:
			_hop_light = _now + 0.05
			light((a + b) * 0.5 + Vector3(0, 0.8, 0), BOLT_L, 4.6, a.distance_to(b) + 4.5, 0.32, 0.7)
		if _rng.randf() < 0.4:
			mark("bolt", b, _r(0.8, 1.2), 2.0, Color(0.5, 0.75, 1.0), 4.0))


var _hop_light := 0.0


## 참이면 옛 그림(금빛 호·얇은 고리)을 그리지 않는다.
func on_event(e: Dictionary) -> bool:
	if lantern_fx != null and lantern_fx.on_event(e):
		return true
	match e["kind"]:
		&"skill_link":
			if str(e["how"]) == "burn":
				return false
			hop(e["from"], e["to"])
			return true
		&"proj_burst":
			var style := str(e["style"])
			if not style.begins_with("arrow") and not style.begins_with("bolt"):
				return false
			var at := _v3(e["pos"])
			var r := float(e["r"])
			var d := at - _v3(world.player.pos)
			_wait(_r(0.0, 0.07), blast.bind(at, r * 0.76, 0.8, Vol.JET if style.begins_with("arrow") else Vol.BURST, Vector3(d.x, 0, d.z).normalized()))
			return true
		&"glyph_jolt":
			var from: Vector2 = e["pos"]
			var n := 0
			for id: int in e["ids"]:
				var q: Vector3 = enemy_at.call(id) if enemy_at.is_valid() else Vector3.INF
				if q != Vector3.INF:
					n += 1
					_wait(0.03 * n, _jolt_one.bind(_v3(from, 0.1), id))
			return true
		&"skill_strike":
			_on_strike(e)
		&"delayed_strike":
			match str(e["sub"]):
				"pop":
					var pc := _v3(e["center"])
					var out := pc - _v3(world.player.pos)
					out = Vector3(out.x, 0, out.z).normalized()
					var blade: bool = world.player.class_id == "berserker" and out != Vector3.ZERO
					blast(pc, float(e["radius"]), 1.3 * maxf(float(look(e["key"])["fire"]) * 0.7, 1.0), Vol.RIFT if blade else Vol.BURST, out.cross(Vector3.UP) if blade else out)
					return true
				"sky_pillar", "sky_fall":
					pillar(_v3(e["center"]), float(e["radius"]), e["key"], str(e["sub"]) == "sky_fall")
					return true
				"arrow_wave":
					return true
				"bolt_drop":
					sky_bolt(_v3(e["center"]), maxf(float(e["radius"]), 1.4), 0.8)
					return true
				"bolt_line":
					bolt(_v3(e["a"], 0.7), _v3(e["b"], 0.7), 0.6, 0.3, 4, 1, 1.0)
					return true
				_:
					if str(e.get("look", "")) == "rune_pop":   # 문자가 사라지며 터짐
						blast(_v3(e["center"]), float(e["radius"]), 1.4)
						return true
		&"proj_stick":
			_stick(e)
			return true
		&"sky_wave":
			_wave(e)
			_gloom_t = maxf(_gloom_t, float(e["delay"]) + absf(float(e["from"]) - float(e["to"])) / float(e["speed"]) + 0.5)
			return true
		&"end_bolt":
			sky_bolt(_v3(e["pos"]), float(e["r"]) * 0.8, 0.7)
			return true
	return false


## 둘레 전체가 터지는 판정(화살비 16m): 한 덩이로 그리면 화면을 다 덮는다 → 맞은 적과 그 사이 땅에서 작은 폭발이 잇달아 터진다.
func _pop_wide(at: Vector3, r: float) -> void:
	var spots: Array[Vector3] = []
	for en: Enemy in world.enemies:
		if spots.size() >= 6:
			break
		var q: Vector3 = enemy_at.call(en.id) if enemy_at.is_valid() else Vector3.INF
		if q == Vector3.INF or Vector2(q.x - at.x, q.z - at.z).length() > r:
			continue
		if spots.all(func(o: Vector3) -> bool: return o.distance_to(q) > 2.2):
			spots.append(q)
	while spots.size() < 8:
		spots.append(at + _flat() * minf(r, 9.0) * _r(0.35, 1.0))
	for i in spots.size():
		var d := spots[i] - at
		_wait(0.075 * i + _r(0.0, 0.05), blast.bind(Vector3(spots[i].x, 0, spots[i].z), _r(1.3, 1.9), 0.9, Vol.BURST, d.normalized()))


func _jolt_one(from: Vector3, id: int) -> void:
	var q: Vector3 = enemy_at.call(id)
	if q == Vector3.INF:
		return
	var b := q + Vector3(0, _r(0.7, 1.2), 0)
	bolt(from, b, 0.42, _r(0.26, 0.4), 4, 1, 0.9, 0.0, 1.1, 0.05)
	bolt_node(b)
	wrap_body(id, q, 0.7)


func _on_strike(e: Dictionary) -> void:
	var key: StringName = e["key"]
	var lk := look(key)
	var at := _v3(e["pos"])
	var dir: Vector2 = e["dir"]
	var r := float(e["radius"])
	var shp := str(e["shape"])
	if str(e.get("look", "")) == "bolt_strike":
		sky_bolt(_v3(e["center"]), maxf(r, 1.8), 1.0 + 0.12 * float(lk["bolt"]))
		return
	if shp == "storm":
		_volley(key)
		return
	if not shp in ["cone", "spin", "circle"] or r < 1.5:
		return
	var sweep := deg_to_rad(float(_strike_def(key, int(e["i"])).get("angle", 360.0)))
	var n := clampi(int(r * 1.5), 4, 8)
	var c := at if shp != "circle" else _v3(e["center"])
	for i in n:   # 칼이 지나간 호를 따라 차례로
		var f := (float(i) + 0.5) / float(n)
		var a := -dir.angle() + (0.5 - f) * sweep   # 몸 왼쪽 → 오른쪽(칼끝이 지나간 길 = World.pop_spots 차례)
		var p := c + _flat(a + 0.0001) * r * _r(0.68, 0.85)
		var t := f * 0.17
		if float(lk["fire"]) >= 1.0:   # 날이 지난 자리에 불씨가 흩뿌려지고, 이어 호 위 세 자리가 터진다(delayed_strike pop)
			for j in 5:
				fling(p + Vector3(0, _r(0.3, 1.2), 0), (p - c).normalized() * _r(1.5, 6.0) + Vector3(0, _r(0.5, 4.0), 0), _r(0.05, 0.14), _r(0.35, 0.8),
					Color(1.0, 0.5, 0.14, 2.0), 9.0, 1.4, 0.1, t, 0.05, 0.7)
		if float(lk["bolt"]) > 0.0 and i < n - 1:
			var a2 := a - sweep / float(n)
			var p2 := c + _flat(a2 + 0.0001) * r * _r(0.68, 0.85)
			_wait(t, bolt.bind(p + Vector3(0, 0.7, 0), p2 + Vector3(0, 0.7, 0), 0.6, 0.32, 2, 1, 1.1, 0.0, 1.0, 0.03))


## 룬이 걸린 베기는 옛 빛 띠(흰 테 부채) 대신 이것: 칼이 지나는 차례로 불꽃 결 또는 번개가 호를 그린다. 룬이 없으면 거짓.
func sweep(at: Vector3, dir: Vector2, reach: float, arc_deg: float, key: Variant, time := 0.12) -> bool:
	var lk := look(key)
	var hot := float(lk["fire"]) + float(lk["ground"]) > 0.0
	if hot or float(lk["bolt"]) > 0.0:
		var c := FIRE if hot else VOLT
		var ang := deg_to_rad(arc_deg)
		var h := at + Vector3(0, 0.95, 0)
		if quality > 0:   # 겉날 하나 + 그 밑에서 늦게 꺼지는 속불 하나
			boom.arc(h, dir, reach * 1.04, reach * 0.72, ang, c, time, 0.3, 1.15, 0.3, 0.12)
			boom.arc(h - Vector3(0, 0.25, 0), dir, reach * 0.96, reach * 0.5, ang * 0.94, c, time, 0.46, 0.7, 0.6, 0.12, 0.015)
			_wait(time * 0.6, burn_bodies.bind(at, reach, 0.9, c))
		else:
			volume(Vol.BLADE, at, Vector3(dir.x, 0, dir.y), Vector3(reach * 1.3, 2.0, reach * 1.3), 0.5, 0.75 if hot else -0.36, 1.0, ang, reach)
		for i in (34 if quality > 0 else 14):   # 날에서 뿌려지는 불티: 칼이 가는 쪽으로
			var f := _rng.randf()
			var d := _flat(-dir.angle() + (0.5 - f) * ang + 0.0001)
			var tang := d.rotated(Vector3.UP, -PI * 0.5)
			fling(at + d * reach * _r(0.8, 1.0) + Vector3(0, _r(0.75, 1.1), 0), tang * _r(6.0, 15.0) + d * _r(1.0, 6.0) + Vector3(0, _r(-0.5, 3.0), 0),
				_r(0.03, 0.065), _r(0.2, 0.55), Color(c.r, c.g, c.b, _r(1.6, 2.6)), 9.0, 2.6, 0.06, f * time, 0.0, 0.6)
		if hot:
			light(at + Vector3(0, 1.2, 0), FIRE_L, 3.4, reach + 4.0, 0.3, 0.3)
		return true
	return false


func burns_blade(key: Variant) -> bool:
	var lk := look(key)
	return solid() and float(lk["fire"]) + float(lk["ground"]) + float(lk["bolt"]) > 0.0


func _strike_def(key: Variant, i: int) -> Dictionary:
	var st: Array = (world.player.skills.get(key, {}) as Dictionary).get("strikes", [])
	return st[clampi(i, 0, st.size() - 1)] if not st.is_empty() else {}


## 박힌 화살이 불씨를 머금음(폭발 룬): 불티가 화살로 빨려 들고, 살이 달아오르다 터진다(ClassCombat proj_stick → proj_burst).
func _stick(e: Dictionary) -> void:
	var id := int(e["follow"])
	var at := _v3(e["pos"], 1.1)
	var life := float(e["t"])
	_sticks.append({"id": id, "pos": at, "t": 0.0, "life": life, "acc": 0.0, "a": _rng.randf() * TAU})
	light(at, FIRE_L, 3.5, 4.0, life + 0.05, 0.5)


func _tick_sticks(dt: float) -> void:
	var k := 0
	while k < _sticks.size():
		var s := _sticks[k]
		s["t"] = float(s["t"]) + dt
		if float(s["t"]) >= float(s["life"]):
			_sticks.remove_at(k)
			continue
		k += 1
		if int(s["id"]) >= 0 and enemy_at.is_valid():
			var q: Vector3 = enemy_at.call(int(s["id"]))
			if q != Vector3.INF:
				s["pos"] = q + Vector3(0, 1.1, 0)
		s["acc"] = float(s["acc"]) + dt
		if float(s["acc"]) < 0.02:
			continue
		s["acc"] = 0.0
		var f := float(s["t"]) / float(s["life"])
		var p: Vector3 = s["pos"]
		var out := Vector3(cos(float(s["a"])), 0.7, sin(float(s["a"])))
		fling(p, out * 6.0, 0.35 + 0.5 * f, 0.09, Color(1.0, 0.45 + 0.3 * f, 0.12 + 0.3 * f, 1.4 + 2.2 * f), 0.0, 0.0, 0.05)   # 달아오르는 살
		for i in 3:   # 빨려 드는 불티
			var d := (_flat() + Vector3(0, _r(-0.4, 0.9), 0)).normalized() * _r(0.7, 1.3)
			fling(p + d, -d / 0.14, 0.07, 0.13, Color(1.0, 0.6, 0.2, 3.0), 0.0, 0.0, 0.04)


var _sticks: Array[Dictionary] = []


## 싸울 때 무기에 룬이 드러난다: 연쇄 = 날을 타는 번개, 폭발·숨등 = 날에서 떨어지는 불티.
func _tick_weapon(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or player_view == null or player_view.model == null or player_view.model.weapon == null:
		return
	var w := player_view.model.weapon
	if not w.is_inside_tree() or not w.visible:
		return
	_weapon_acc += dt
	if _weapon_acc < 0.03:
		return
	_weapon_acc = 0.0
	var lk := look(pl.skill_key)
	var a := w.global_transform * Vector3(0, 0.5, 0)
	var b := w.global_transform * Vector3(0, 1.7, 0)
	if KitView.ready(player_view.model.weapon_kind):   # 새 무기는 제 날 길이로(쌍도끼는 두 날을 번갈아)
		var e := player_view.model.blade_points(player_view.model.has_off_blade() and _rng.randf() < 0.5)
		a = e[0]
		b = e[1]
	if player_view.model.weapon_kind == "bow":
		a = player_view.model.bow_launch_point()
		b = player_view.model.bow_tip()
	if player_view.model.weapon_kind == "lamp_staff":
		a = w.global_transform * Vector3(0, 0.3, 0)
		b = w.global_transform * Vector3(0, 0.58, 0)
		if pl.skill_id == &"byeorak" and pl.act_t < 0.28 and _tip != Vector3.INF and _tip.distance_to(b) < 1.6:   # 허공에 긋는 번개 글자가 잠깐 남는다
			_one_bolt(_tip, b, 0.42, 0.7, 7.0, 0.0, 0.42, 0.0, Color(BOLT, 1.5))
			light(b, BOLT_L, 2.5, 5.0, 0.12, 0.5)
		_tip = b
	if float(lk["bolt"]) > 0.0 or pl.skill_id == &"byeorak":
		var f := _r(0.0, 0.5)
		_one_bolt(a.lerp(b, f), a.lerp(b, f + 0.5), 0.26, 1.8, _r(1, 90), 0.0, 0.1, 0.0, Color(BOLT, 1.1))
	if float(lk["fire"]) > 0.0 or float(lk["ground"]) > 0.0:
		for i in 2:
			fling(a.lerp(b, _rng.randf()), Vector3(_r(-0.8, 0.8), _r(-0.5, 1.5), _r(-0.8, 0.8)), 0.06, _r(0.3, 0.6), Color(1.0, 0.5, 0.14, 2.2), 3.0, 1.0, 0.05, 0.0, 0.1, 0.6)


## 날아가는 화살·탄: 폭발 룬이면 타는 촉과 불꼬리, 연쇄면 살을 감는 번개.
func _tick_shots(dt: float) -> void:
	_shot_acc += dt
	if _shot_acc < 0.016:
		return
	_shot_acc = 0.0
	for pr: Dictionary in world.combat.projectiles:
		var style := str(pr["style"])
		if style.begins_with("glyph") or not (style.begins_with("arrow") or style.begins_with("bolt")):
			continue
		var lk := look(pr["key"])
		if float(lk["fire"]) + float(lk["bolt"]) <= 0.0:
			continue
		var p := _v3(pr["pos"], 1.25)
		var d2: Vector2 = pr["dir"]
		var d := Vector3(d2.x, 0, d2.y)
		if float(lk["fire"]) > 0.0:
			fling(p, d * 26.0, 0.5, 0.09, Color(1.0, 0.62, 0.24, 2.2), 0.0, 0.0, 0.07)
			for i in 2:
				fling(p - d * _r(0.0, 0.7), d * _r(2.0, 6.0) + Vector3(_r(-1, 1), _r(-0.4, 1.2), _r(-1, 1)), 0.06, _r(0.25, 0.55), Color(1.0, 0.5, 0.14, 2.0), 3.0, 2.0, 0.05, 0.0, 0.1, 0.7)
		if float(lk["bolt"]) > 0.0:
			_one_bolt(p + d * 0.4, p - d * _r(1.2, 2.2), 0.3, 1.5, _r(1, 90), 0.0, 0.08, 0.0, Color(BOLT, 1.1))


var _shot_acc := 0.0
var _tip := Vector3.INF
var _rain_acc := 0.0


## 이 장판은 여기서 그린다(룬 고리 그림을 끔): 타는 땅.
static func burns(z: Dictionary) -> bool:
	return str(z["kind"]) in FIRE_KINDS or (str(z["kind"]) == "rune" and str(z.get("elem", "")) == "ember")


## 룬 고리 그림을 끄는 장판(여기서 땅 자국까지 그림): 타는 땅 + 번개 문자.
static func owns(z: Dictionary) -> bool:
	return burns(z) or loose(z) or str(z.get("glyph", "")) in ["bolt", "ember"] or str(z.get("elem", "")) == "bolt"


## 기술이 지나간 자리에 남는 것: 번개 자국(spark)·휘도는 흙바람(gale).
static func loose(z: Dictionary) -> bool:
	return str(z["kind"]) in ["spark", "gale", "bolt_ring"]


func _sync_zones(dt: float) -> void:
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if str(z.get("form", "")) != "":
			continue
		var id := int(z["id"])
		var glyph := str(z.get("glyph", ""))
		if str(z["kind"]) == "storm_rain":   # 쉬지 않는 비
			_gloom_t = maxf(_gloom_t, 0.3)
			_rain_acc += dt * (70.0 if quality > 0 else 25.0)
			while _rain_acc > 1.0:
				_rain_acc -= 1.0
				arrow_fall(_v3(z["pos"]) + _flat() * sqrt(_rng.randf()) * float(z["r"]), Vector3(_r(-13, 13), -44.0, -10.0 + _r(-8, 8)), _r(1.1, 1.4), 0.26, _r(0.9, 1.6), _rain_color(z["key"]), 2.0)
		if burns(z) or (glyph == "ember" and float(z["time"]) - float(z["left"]) < float(z.get("burn", 0.0))):
			seen[id] = true
			if not _fires.has(id):
				_fire_low = 0.55 if str((world.player.skills.get(z["key"], {}) as Dictionary).get("id", "")) == "hwatotbul" else (0.65 if float(z["r"]) > 5.0 else 1.0)   # 잿불 제단: 안에 서서 싸우는 자리라 불을 낮게. 넓은 불밭도
				_fire_on(id, _v3(z["pos"]), float(z["r"]), _v3((z["pos"] as Vector2) + (z["dir"] as Vector2) * float(z.get("length", 0.0))))
		elif glyph == "ember":   # 다 타고 남은 문자: 잉걸 금만 은은하게(다른 기술로 터뜨릴 수 있는 동안)
			seen[id] = true
			if not _fields.has(id):
				_fields[id] = {"mark": mark("scorch", _v3(z["pos"]), float(z["r"]) * 1.1, 99.0, Color(1.0, 0.3, 0.05), 1.5)}
		elif str(z["kind"]) in ["gale", "bolt_ring"]:
			_tick_gale(z, dt)
		elif glyph == "bolt" or str(z.get("elem", "")) == "bolt" or str(z["kind"]) == "spark":
			seen[id] = true
			_tick_field(id, z, dt)
	for id: int in _fires.keys():
		if not seen.has(id):
			_fire_off(id)
	for id: int in _fields.keys():
		if not seen.has(id):
			var m := int(_fields[id]["mark"])
			if m >= 0:
				_mark_d[m]["life"] = float(_mark_d[m]["t"]) + 1.6
			_fields.erase(id)


## 도끼가 지나간 자리에 휘도는 흙바람: 땅에 그림을 깔지 않고 먼지·마른 부스러기·불티가 돈다(여러 자리가 겹치므로 자리마다 조금씩).
func _tick_gale(z: Dictionary, dt: float) -> void:
	if _rng.randf() > dt * (9.0 if quality > 0 else 3.0):
		return
	var o := _flat()
	var go := Vector3(-o.z, 0, o.x)
	var r := float(z["r"])
	var at := _v3(z["pos"]) + o * r * _r(0.35, 0.95)
	sfx._impact.dust(at, 1, 0.3, 3.4, 1.0, 0.32, go, 0.0)
	fling(at + Vector3(0, _r(0.1, 1.0), 0), go * _r(4.0, 8.0) - o * _r(1.0, 2.5) + Vector3(0, _r(0.5, 2.0), 0), _r(0.04, 0.08), _r(0.4, 0.7), Color(0.34, 0.26, 0.18, 1.0), 3.0, 0.8, 0.05)
	if _rng.randf() < 0.3:
		fling(at + Vector3(0, 0.1, 0), go * _r(3.0, 6.0) + Vector3(0, _r(1.0, 2.5), 0), _r(0.03, 0.05), _r(0.3, 0.6), Color(1.0, 0.5, 0.16, 1.3), 3.0, 0.8, 0.05)


## 번개 깔린 땅: 안쪽 땅을 번개가 이따금 기고, 가까운 번개 문자끼리는 굵은 줄기로 이어진다.
func _tick_field(id: int, z: Dictionary, dt: float) -> void:
	if not _fields.has(id):
		_fields[id] = {"acc": 0.0, "link": 0.0, "mark": mark("scorch", _v3(z["pos"]), float(z["r"]) * 0.95, 99.0, Color(0.3, 0.55, 1.0), 0.9)}   # 파란 나뭇가지 그림을 땅에 붙이면 뿌리·네온으로 보인다 → 그을린 땅 위로 진짜 번개만 긴다
	var f: Dictionary = _fields[id]
	f["acc"] = float(f["acc"]) - dt
	var at := _v3(z["pos"], 0.09)
	var r := float(z["r"])
	if float(f["acc"]) <= 0.0:
		f["acc"] = _r(0.04, 0.12)
		var a := at + _flat() * r * sqrt(_rng.randf())
		var b := at + _flat() * r * _r(0.3, 1.0)
		bolt(a, b, 0.24, _r(0.1, 0.2), 1, 0, 0.75, 0.0, 1.5, 0.03)
		if _rng.randf() < 0.3:
			light(at + Vector3(0, 0.8, 0), BOLT_L, 2.0, r + 2.5, 0.16, 0.6)
	f["link"] = float(f["link"]) - dt
	if float(f["link"]) <= 0.0:
		f["link"] = 0.1
		for o: Dictionary in world.combat.zones:
			if int(o["id"]) > id and str(o.get("glyph", "")) == "bolt" and (o["pos"] as Vector2).distance_to(z["pos"]) < 14.0:
				bolt(at + Vector3(0, 0.35, 0), _v3(o["pos"], 0.44), 0.55, 0.16, 4, 1, 0.9, 0.0, 0.8, 0.0)


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	for m in _mats:
		m.set_shader_parameter(&"clock", _now)
	boom.tick(_now)
	_tick_sigil()
	relic.tick(dt)
	if lantern_fx != null:
		lantern_fx.tick(dt)
	var k := 0
	while k < _later.size():
		_later[k]["t"] = float(_later[k]["t"]) - dt
		if float(_later[k]["t"]) <= 0.0:
			var f: Callable = _later[k]["f"]
			_later.remove_at(k)
			f.call()
		else:
			k += 1
	if _pairs.size() > 200:
		_pairs.clear()
	if world.combat != null:
		_sync_zones(dt)
		_tick_shots(dt)
	_gloom_t = maxf(_gloom_t - dt, 0.0)
	gloom = move_toward(gloom, 1.0 if _gloom_t > 0.0 else 0.0, dt * 3.0)
	_tick_weapon(dt)
	_tick_crawl(dt)
	_tick_sticks(dt)
	_tick_fires(dt)
	_tick_vols(dt)
	_tick_burn(dt)
	_tick_lights(dt)
	_tick_body_light(dt)
	_tick_marks(dt)


func clear_all() -> void:
	boom.clear()
	if lantern_fx != null:
		lantern_fx.clear()
	relic.clear_all()
	_blazes.clear()
	_later.clear()
	_crawl.clear()
	_sticks.clear()
	_fields.clear()
	_pairs.clear()
	for id: int in _fires.keys():
		for fl: Dictionary in _fires[id]["flames"]:
			_flame[int(fl["pool"])].set_instance_transform(int(fl["slot"]), _hidden())
			(_flame_free[int(fl["pool"])] as Array).append(fl["slot"])
	_fires.clear()
	_burn.clear()
	for i in _vol_d.size():
		_vol_d[i] = {"t": -1.0}
		_vol.set_instance_transform(i, _hidden())
	for i in N_BOLT:
		_bolt.set_instance_transform(i, _hidden())
	for i in N_FLING:
		_fling.set_instance_transform(i, _hidden())
	for i in N_BLAST:
		_blast.set_instance_transform(i, _hidden())
	for i in N_SHAFT:
		_shaft.set_instance_transform(i, _hidden())
	for i in N_PILLAR:
		_pillar.set_instance_transform(i, _hidden())
	for i in N_ICE:
		_ice.set_instance_transform(i, _hidden())
	_gloom_t = 0.0
	gloom = 0.0
	for i in N_LIGHT:
		_light_d[i]["t"] = -1.0
		_lights[i].visible = false
	for i in _marks.size():
		_mark_d[i]["t"] = -1.0
		_marks[i].visible = false


## 셰이더 미리 그리기: 부품을 하나씩 주인공 옆에 잠깐 켠다(WorldView._warm_stage).
func warm(at: Vector3) -> void:
	boom.burst(at, 0.05, Color(0.05, 0.05, 0.05), 0.1)
	bolt(at, at + Vector3(1, 1, 0), 0.05, 0.4)
	fling(at, Vector3.UP, 0.02, 0.4, Color(0.1, 0.1, 0.1, 0.1))
	_puff(at, 0.1, 0.4, 0.0)
	arrow_fall(at, Vector3.DOWN, 0.05, 0.05, 0.4, GLINT, 0.1)
	arrow_fall(at, Vector3.DOWN, 0.05, 0.05, 0.4, GLINT, 0.1, true)
	ice(at, 0.05, Vector3.ZERO, 0.0, 0.4)
	volume(Vol.BURST, at, Vector3.RIGHT, Vector3(0.1, 0.1, 0.1), 0.4, 0.05, 0.05)
	mark("bolt", at, 0.2, 1.1, Color.BLACK, 0.0)
	mark("scorch", at, 0.2, 1.1, Color.BLACK, 0.0)
