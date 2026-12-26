class_name FireFx
extends RefCounted
## 불 묶음(g1.3.78): 게임 안 모든 불(야영지 화톳불·모닥불·대장간·횃불·촛불·지하 화로·작은 심연의 뒤틀린 불·대심연의 검은 불)을
## 한 곳에서 짓는다. 성훈 님 12-17 16:40 「불은 횃불·지상·지하·심연·대심연 어디서나 중요 — 하나하나 다 만들어 둘 것」.
##
## 디아블로4·POE2·로스트아크의 불처럼 '시뮬레이션해서 구운 불꽃 묶음(flipbook)을 카메라를 보는 판 여러 겹에' 띄운다.
## 묶음은 tools/fx/fire_sim.py(2D 연소 유체 — 부력·소용돌이·식힘)가 불 종류마다 따로 계산한 64장(assets/fx/fire_*.png).
##   움직임(motion) = 어떤 묶음: bonfire 큰 화톳불(혀 여럿이 덤불처럼) · campfire 작은 불 · torch 횃불(바람에 흔들리며 길게)
##                    · candle 촛불(잔잔한 물방울). (느리게 말려 오르는 실 묶음도 만들어 봤지만 분홍 번개·얼룩으로 읽혀 뺐다)
##   색(pal) = 온도 띠: ember 잿불 · forge 대장간(더 뜨거운 흰 노랑) · rune 룬 금빛 · twist 뒤틀린 자줏빛(#9a5a86 계열)
##            · abyss 대심연 검은 불(빛을 먹는 몸 + 자줏빛 가장자리, fire_dark 셰이더 — 화톳불 묶음을 느리게)
## 불 하나 = 판 몇 장(가운데 + 둘레 혀). 빛무리 판(halo)은 웹(깊이로 부드럽게 못 지움)에서 땅에 잘린 네모가 보여 기본은 끔. 불빛·불티·연기는 MapView가 같은 색 표(LIGHT·SPARK)로 붙인다.
## 재질은 (색, 묶음, 세기)마다 하나를 모든 불이 같이 쓴다(셰이더 미리 그리기 조합이 늘지 않게).

const SHADER: Shader = preload("res://src/view/shaders/fire.gdshader")
const DARK_SHADER: Shader = preload("res://src/view/shaders/fire_dark.gdshader")
const FLIPS := {
	"bonfire": preload("res://assets/fx/fire_bonfire.png"),
	"campfire": preload("res://assets/fx/fire_campfire.png"),
	"field": preload("res://assets/fx/fire_field.png"),
	"torch": preload("res://assets/fx/fire_torch.png"),
	"candle": preload("res://assets/fx/fire_candle.png"),
}
## 묶음 한 장 안에서 불이 차지하는 몫(fire_sim 결과를 재서 정함 — 불 밑 폭 ≈ 칸 폭의 28%, 높이 ≈ 50%):
## 판 가로 = 불 밑 반지름 r × x, 판 세로 = 보이는 불 높이 h × y.
const FIT := {"bonfire": Vector2(7.0, 2.0), "campfire": Vector2(10.0, 2.5), "field": Vector2(6.0, 1.9), "torch": Vector2(12.0, 2.1),
	"candle": Vector2(20.0, 2.3)}
## 온도 띠 넷(c_lo → c_mid → c_hi → c_core). 색은 빛 색만(아트 규칙 0-6) — 적 공격 색 #d8344c는 쓰지 않는다.
const PALS := {
	"ember": [Color(1.0, 0.24, 0.03), Color(1.0, 0.52, 0.11), Color(1.0, 0.76, 0.36), Color(1.0, 0.9, 0.7)],
	"forge": [Color(1.0, 0.3, 0.05), Color(1.0, 0.6, 0.18), Color(1.0, 0.84, 0.52), Color(1.0, 0.96, 0.86)],
	"rune": [Color(0.95, 0.45, 0.08), Color(1.0, 0.68, 0.24), Color(1.0, 0.86, 0.52), Color(1.0, 0.97, 0.86)],
	"cold": [Color(0.1, 0.24, 0.5), Color(0.3, 0.52, 0.86), Color(0.6, 0.8, 1.0), Color(0.9, 0.96, 1.0)],   # 식은 등불(수도원 오르엔, g1.3.200)
	"twist": [Color(0.42, 0.1, 0.4), Color(0.7, 0.34, 0.64), Color(0.88, 0.6, 0.86), Color(0.98, 0.88, 0.98)],
	"abyss": [Color(0.3, 0.05, 0.28), Color(0.62, 0.3, 0.58), Color(0.85, 0.55, 0.82), Color(1.0, 0.9, 1.0)],
}
## 불빛 색(OmniLight)·불티 색(밝을 때, 식을 때)
const LIGHT := {"ember": Color(1.0, 0.57, 0.27), "forge": Color(1.0, 0.5, 0.2), "rune": Color(1.0, 0.72, 0.38),
	"cold": Color(0.5, 0.72, 1.0), "twist": Color(0.72, 0.4, 0.66), "abyss": Color(0.55, 0.28, 0.52)}
const SPARK := {
	"ember": [Color(1.0, 0.85, 0.5), Color(1.0, 0.5, 0.12), Color(0.6, 0.12, 0.02)],
	"forge": [Color(1.0, 0.92, 0.65), Color(1.0, 0.6, 0.18), Color(0.7, 0.18, 0.03)],
	"rune": [Color(1.0, 0.92, 0.65), Color(1.0, 0.7, 0.28), Color(0.6, 0.3, 0.05)],
	"cold": [Color(0.85, 0.94, 1.0), Color(0.45, 0.66, 1.0), Color(0.08, 0.16, 0.36)],
	"twist": [Color(0.95, 0.8, 0.95), Color(0.75, 0.4, 0.7), Color(0.3, 0.08, 0.28)],
	"abyss": [Color(0.85, 0.6, 0.85), Color(0.55, 0.25, 0.52), Color(0.12, 0.02, 0.12)],
}
## 빛무리 세기(불 둘레 옅은 빛 — 웹에선 빛 번짐이 약해 불이 '붙인 그림'처럼 떠 보이지 않게)
const HALO_GAIN := {"ember": 0.2, "forge": 0.24, "rune": 0.22, "cold": 0.18, "twist": 0.18, "abyss": 0.12}

static var _mats: Dictionary = {}
static var _quad: QuadMesh
static var _tips: Dictionary = {}   ## 메시 id → Array[AABB] (촛불 끝 덩어리)


## 불 하나: at = 불 밑(부모 기준), r = 불 밑 반지름, h = 보이는 불 높이.
## motion이 비면 크기로 고른다(큰 불 → bonfire, 손바닥 불 → campfire, 가는 불 → torch).
static func flame(at: Vector3, r: float, h: float, pal := "ember", motion := "", halo := false) -> Node3D:
	if motion == "":
		motion = "bonfire" if r >= 0.3 else ("campfire" if r >= 0.16 else "torch")
	if pal == "abyss" and motion == "":
		motion = "bonfire"
	var root := Node3D.new()
	root.name = "Fire"
	root.position = at
	# 혀 배치: [x, z, 반지름 몫, 높이 몫]
	var tongues: Array[Vector4] = [Vector4(0, 0, 1.0, 1.0)]
	var g := 1.0
	match motion:
		"bonfire":
			if r >= 0.3:
				var n := clampi(int(round(r / 0.2)), 3, 6)
				tongues = [Vector4(0, 0, 0.75, 1.0)]
				for k in n:
					var a := TAU * float(k) / float(n) + 0.4
					tongues.append(Vector4(cos(a) * r * 0.5, sin(a) * r * 0.5, 0.5, 0.55 + 0.25 * float((k * 7) % 3) / 2.0))
				g = 0.65
			else:
				tongues.append(Vector4(r * 0.3, -r * 0.2, 0.6, 0.7))
				g = 0.85
		"campfire":
			tongues.append(Vector4(r * 0.35, r * 0.1, 0.65, 0.75))
			tongues.append(Vector4(-r * 0.3, -r * 0.15, 0.6, 0.65))
			g = 0.85
		"torch":
			tongues.append(Vector4(r * 0.2, -r * 0.15, 0.7, 0.8))
			g = 0.95
	var fit: Vector2 = FIT[motion]
	var mat := material(pal, motion, g)
	for t: Vector4 in tongues:
		var mi := MeshInstance3D.new()
		mi.mesh = quad()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3(r * t.z * fit.x, h * t.w * fit.y, h * t.w * fit.y)
		mi.position = Vector3(t.x, 0.0, t.y)
		root.add_child(mi)
	if halo:
		var hm := MeshInstance3D.new()
		hm.mesh = quad()
		hm.material_override = material(pal, "halo", 1.0)
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var d := (r * 2.0 + h) * 1.5
		hm.scale = Vector3(d, d, d)
		hm.position = Vector3(0, h * 0.4, 0)
		root.add_child(hm)
	return root


## 판 하나(1×1, 셰이더가 카메라 쪽으로 세운다). 경계 상자는 셰이더가 옮기는 만큼 넉넉히(MultiMesh도 이 상자로 자른다).
static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1.0, 1.0)
		_quad.custom_aabb = AABB(Vector3(-1.0, -0.6, -1.0), Vector3(2.0, 1.8, 2.0))
	return _quad


static func material(pal: String, motion: String, g: float) -> ShaderMaterial:
	var key := "%s|%s|%.2f" % [pal, motion, g]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = DARK_SHADER if pal == "abyss" and motion != "halo" else SHADER
	var c: Array = PALS[pal]
	m.set_shader_parameter(&"c_lo", c[0])
	m.set_shader_parameter(&"c_mid", c[1])
	m.set_shader_parameter(&"c_hi", c[2])
	m.set_shader_parameter(&"c_core", c[3])
	if motion == "halo":
		m.set_shader_parameter(&"halo", 1.0)
		m.set_shader_parameter(&"gain", float(HALO_GAIN[pal]) * g)
		m.set_shader_parameter(&"soft_m", 1.2)
	else:
		m.set_shader_parameter(&"flip", FLIPS[motion])
		# 뒤틀린 자줏빛은 같은 세기에서 잿불보다 어둡게 읽힌다(밝기 몫이 작은 색) → 1.5배
		m.set_shader_parameter(&"gain", g * (1.5 if pal == "twist" else 1.0))
		m.set_shader_parameter(&"speed", {"abyss": 0.6, "twist": 0.8}.get(pal, 1.0))
		m.set_shader_parameter(&"soft_m", 0.06 if motion == "candle" else 0.3)
		# 균열·구덩이에서 솟는 불(뒤틀린·검은 불)은 밑을 넓게 지운다 — 바닥 덮개(룬 바닥·구덩이 판)에 잘린 곧은 선이 안 보이게
		m.set_shader_parameter(&"base_fade", 0.32 if pal in ["twist", "abyss"] else 0.1)
	m.resource_name = "fire_" + key
	_mats[key] = m
	return m


## 모델 메시 속 촛불 끝(candle_flame 재질 면) 덩어리들 — 삼각형이 맞닿은 것끼리 묶어 상자로.
## 모델(crypt_candles·wayside_shrine·great_pillar·archive_hut·pilgrim_shrine)의 빛나는 촛불 모양 자리에 진짜 촛불을 세운다.
static func flame_tips(mesh: Mesh) -> Array[AABB]:
	var id := mesh.get_instance_id()
	if _tips.has(id):
		return _tips[id]
	var out: Array[AABB] = []
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat == null or mat.resource_name != "candle_flame":
			continue
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		# 같은 자리 꼭짓점(면마다 갈라진 법선)을 하나로 → 삼각형으로 이어진 덩어리(합집합 찾기)
		var key_of := {}
		var parent := PackedInt32Array()
		var vid := PackedInt32Array()
		vid.resize(verts.size())
		for i in verts.size():
			var v := verts[i]
			var k := Vector3i(roundi(v.x * 2000.0), roundi(v.y * 2000.0), roundi(v.z * 2000.0))
			if not key_of.has(k):
				key_of[k] = parent.size()
				parent.append(parent.size())
			vid[i] = key_of[k]
		var tri := idx if idx.size() > 0 else PackedInt32Array(range(verts.size()))
		for t in range(0, tri.size() - 2, 3):
			var a := _root(parent, vid[tri[t]])
			for j: int in [1, 2]:
				var b := _root(parent, vid[tri[t + j]])
				if a != b:
					parent[b] = a
		var boxes := {}
		for i in verts.size():
			var rt := _root(parent, vid[i])
			if boxes.has(rt):
				var bx: AABB = boxes[rt]
				boxes[rt] = bx.expand(verts[i])
			else:
				boxes[rt] = AABB(verts[i], Vector3.ZERO)
		for b: AABB in boxes.values():
			out.append(b)
	_tips[id] = out
	return out


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


## 촛불 끝 상자 → 촛불 판 하나의 자리(밑 = 끝 상자 아래 12%, 가로 = 반지름 × FIT, 세로 = 끝 높이 × 2.4 × FIT).
static func candle_xf(tip: AABB) -> Transform3D:
	var fit: Vector2 = FIT["candle"]
	# 실제 촛불보다 조금 크게(쿼터뷰 줌에서 점이 아니라 불로 읽히게 — 1.5배 폭, 2.4배 높이)
	var r := maxf(maxf(tip.size.x, tip.size.z) * 0.75, 0.01)
	var h := maxf(tip.size.y, 0.03) * 2.4
	var base := Vector3(tip.get_center().x, tip.position.y + tip.size.y * 0.12, tip.get_center().z)
	return Transform3D(Basis.from_scale(Vector3(r * fit.x, h * fit.y, h * fit.y)), base)


## 촛불 판 묶음(지도 하나에 하나): 판 자리 목록 → MultiMesh. 촛불마다 시작 장·뒤집기·빠르기가 자리로 달라 따로 떤다.
static func candles(xfs: Array[Transform3D], pal := "ember") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Candles"
	mmi.multimesh = mm
	mmi.material_override = material(pal, "candle", 1.3)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
