class_name RelicLook
extends RefCounted
## 이름 있는 적이 지고, 들고, 던지는 물건(assets/env/nm_*)의 재질(g1.3.489).
## 건물 재질(EnvKit.MATS)을 그대로 쓰면 돌·합금·나무가 모두 같은 회색 얼룩이 되고 걸을 때 무늬가 미끄러져서 따로 둔다.

const SHADER: Shader = preload("res://src/view/shaders/relic.gdshader")
const NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")

## 재질 이름 → tex 질감 · hue 색 · alb 밝기(0~255) · stain 얼룩 색과 양 · worn 닳은 모서리 색 · uv 1m에 몇 장.
const MATS := {
	"abbey_stone": {"tex": "stone_block", "hue": Color(0.50, 0.46, 0.40), "alb": 92, "stain": Color(0.17, 0.15, 0.13), "amount": 0.28, "worn": Color(0.66, 0.62, 0.53), "uv": 1.3, "cracked": 1.0},
	"rubble_stone": {"tex": "stone_floor", "hue": Color(0.47, 0.41, 0.35), "alb": 88, "stain": Color(0.12, 0.10, 0.08), "amount": 0.35, "worn": Color(0.60, 0.54, 0.46), "uv": 1.1, "cracked": 1.0},
	"abbey_black": {"tex": "stone_block", "hue": Color(0.40, 0.40, 0.46), "alb": 46, "stain": Color(0.03, 0.03, 0.04), "amount": 0.2, "worn": Color(0.30, 0.31, 0.36), "uv": 1.3, "rough": 0.6},
	"abbey_alloy": {"tex": "ancient_alloy", "hue": Color(0.62, 0.57, 0.45), "alb": 98, "stain": Color(0.12, 0.16, 0.14), "amount": 0.36, "worn": Color(0.86, 0.80, 0.64), "uv": 0.9, "metal": 0.45, "rough": 0.42},
	"iron_dark": {"tex": "alloy_plate", "hue": Color(0.40, 0.41, 0.46), "alb": 66, "stain": Color(0.19, 0.115, 0.075), "amount": 0.32, "worn": Color(0.56, 0.57, 0.60), "uv": 1.2, "metal": 0.5, "rough": 0.45},
	"scrap_rust": {"tex": "stone_floor", "hue": Color(0.44, 0.28, 0.20), "alb": 72, "stain": Color(0.09, 0.07, 0.07), "amount": 0.45, "worn": Color(0.60, 0.50, 0.42), "uv": 1.5, "metal": 0.25, "rough": 0.75},
	"abbey_gold": {"tex": "ancient_alloy", "hue": Color(0.72, 0.48, 0.19), "alb": 106, "stain": Color(0.14, 0.09, 0.04), "amount": 0.32, "worn": Color(0.98, 0.78, 0.42), "uv": 1.2, "metal": 0.55, "rough": 0.36},
	"ruin_wood": {"tex": "rough_wood", "hue": Color(0.46, 0.35, 0.24), "alb": 84, "stain": Color(0.09, 0.06, 0.04), "amount": 0.3, "worn": Color(0.66, 0.50, 0.33), "uv": 1.5, "grain": 1.0},
	"abbey_cloth": {"tex": "canvas", "hue": Color(0.39, 0.37, 0.41), "alb": 72, "stain": Color(0.08, 0.07, 0.07), "amount": 0.4, "worn": Color(0.48, 0.47, 0.52), "uv": 2.2, "rough": 0.95},
	"tent_cloth": {"tex": "canvas", "hue": Color(0.54, 0.40, 0.25), "alb": 98, "stain": Color(0.12, 0.08, 0.05), "amount": 0.35, "worn": Color(0.64, 0.52, 0.36), "uv": 2.2, "rough": 0.95},
	"parchment": {"tex": "canvas", "hue": Color(0.70, 0.58, 0.39), "alb": 116, "stain": Color(0.24, 0.15, 0.08), "amount": 0.35, "worn": Color(0.40, 0.28, 0.17), "uv": 2.6, "rough": 0.95},
	"urn_clay": {"tex": "stone_floor", "hue": Color(0.54, 0.37, 0.28), "alb": 86, "stain": Color(0.12, 0.09, 0.08), "amount": 0.35, "worn": Color(0.74, 0.52, 0.38), "uv": 1.4, "cracked": 1.0},
	"ash_pile": {"tex": "stone_floor", "hue": Color(0.40, 0.37, 0.35), "alb": 70, "stain": Color(0.08, 0.07, 0.07), "amount": 0.3, "worn": Color(0.5, 0.46, 0.42), "uv": 1.8, "rough": 0.98},
	"wax": {"tex": "canvas", "hue": Color(0.70, 0.62, 0.48), "alb": 112, "stain": Color(0.34, 0.26, 0.17), "amount": 0.3, "worn": Color(0.86, 0.80, 0.66), "uv": 1.2, "rough": 0.55},
	"ash_white": {"tex": "stone_floor", "hue": Color(0.62, 0.56, 0.47), "alb": 108, "stain": Color(0.22, 0.17, 0.13), "amount": 0.3, "worn": Color(0.76, 0.70, 0.60), "uv": 1.6, "cracked": 1.0},
}

static var _mats: Dictionary = {}
static var _dressed: Dictionary = {}


## 모델의 메시들에 물건 재질을 입힌 사본. 표에 없는 재질(불꽃·결정)은 그대로 둔다.
static func dress(kit: EnvKit, model: String) -> Array[Mesh]:
	if _dressed.has(model):
		return _dressed[model]
	var out: Array[Mesh] = []
	for m: Mesh in kit.meshes(model):
		var d := m.duplicate() as ArrayMesh
		for i in d.get_surface_count():
			var mat_name := d.surface_get_name(i)   # 재질 자체는 EnvKit이 이미 바꿔 놓아 이름이 없다
			if MATS.has(mat_name):
				d.surface_set_material(i, material(mat_name))
			elif mat_name == "gear_ice":   # 짐과 연장에 앉은 얼음(g1.3.695)
				d.surface_set_material(i, CharacterModel.rime_mat())
			elif model == "nm_glass" and mat_name in ["lamp_crystal", "rune_faint"]:   # 등에 박힌 깨진 유리: 고른 주황 판이 아니라 모서리와 결만 빛나게
				d.surface_set_material(i, _amber_glass())
			elif model == "nm_t_log":   # 타던 장작: 주황 막대를 꽂은 검은 통으로 보였다 → 통째로 숯이고 결을 따라 불기가 샌다
				d.surface_set_material(i, _burning_log())
			elif mat_name == "ember_heart":   # 화로 속 숯과 달군 쇠: 고른 노란 판으로 보였다(g1.3.955)
				d.surface_set_material(i, _banked_coal())
		var fires := _flames(d)
		if fires != null:
			out.append(fires)
		out.append(d)
	_dressed[model] = out
	return out


## 모델에서 불꽃 겉면을 떼어 내고, 불꽃 하나마다 화면을 보는 불길을 세운 메시를 준다. 불꽃이 없으면 null.
static func _flames(d: ArrayMesh) -> ArrayMesh:
	var at := -1
	for i in d.get_surface_count():
		if d.surface_get_name(i) == "candle_flame":
			at = i
	if at < 0:
		return null
	var boxes: Array[AABB] = []
	for v: Vector3 in d.surface_get_arrays(at)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var mine := -1
		for k in boxes.size():
			if boxes[k].grow(0.05).has_point(v):
				mine = k
				break
		if mine < 0:
			boxes.append(AABB(v, Vector3.ZERO))
		else:
			boxes[mine] = boxes[mine].expand(v)
	var hot := SurfaceTool.new()
	hot.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in boxes.size():
		var b := boxes[k]
		var foot := b.get_center() - Vector3(0, b.size.y * 0.5, 0)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			hot.set_uv(q)
			hot.set_uv2(Vector2(clampf(b.get_longest_axis_size(), 0.08, 0.30), fmod(float(k) * 0.618, 1.0)))
			hot.add_vertex(foot)
	d.surface_remove(at)
	var out := hot.commit()
	out.surface_set_material(0, _wick_fire())
	return out


## 등잔에 앉은 불길 한 자락(g1.3.982). 키는 tall(m), 재질의 power(0~1)로 사그라뜨린다.
static func wick(tall: float, seed_at := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(c)
		st.set_uv2(Vector2(tall, fmod(seed_at * 0.618, 1.0)))
		st.add_vertex(Vector3.ZERO)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _wick_fire().duplicate()
	node.custom_aabb = AABB(Vector3(-tall, 0.0, -tall), Vector3(2.0, 2.0, 2.0) * tall)   # 네 귀는 셰이더가 벌린다
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _wick_fire() -> ShaderMaterial:
	if not _mats.has("wick_fire"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/view/shaders/wick_flame.gdshader")
		m.set_shader_parameter(&"noise_tex", NOISE)
		_mats["wick_fire"] = m
	return _mats["wick_fire"]


static func _banked_coal() -> ShaderMaterial:
	if not _mats.has("banked_coal"):
		_mats["banked_coal"] = CharacterModel.vein_mat(Color(1.0, 0.56, 0.18), Color(0.58, 0.14, 0.02), 1.1, 2.2)
	return _mats["banked_coal"]


static func _burning_log() -> ShaderMaterial:
	if not _mats.has("burning_log"):
		_mats["burning_log"] = CharacterModel.vein_mat(Color(1.0, 0.52, 0.16), Color(0.62, 0.13, 0.02), 1.2, 1.5, Vector3(1.0, 0.22, 1.0))
	return _mats["burning_log"]


static func _amber_glass() -> ShaderMaterial:
	if not _mats.has("amber_glass"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/view/shaders/rune_crystal.gdshader")
		m.set_shader_parameter(&"body", Color(0.20, 0.085, 0.03))
		m.set_shader_parameter(&"glow", Color(1.0, 0.52, 0.18))
		m.set_shader_parameter(&"energy", 0.42)
		m.set_shader_parameter(&"noise_tex", NOISE)
		_mats["amber_glass"] = m
	return _mats["amber_glass"]


## 색이 정점에 칠해진 물건(보스 방에 서는 것들). 쇠·놋쇠·돌은 칠해진 색에서 가른다(g1.3.971).
static func painted(tone := Color.WHITE, fill := 0.55) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo_tex", load("%sstone_floor_diff.jpg" % EnvKit.TEX))
	m.set_shader_parameter(&"normal_tex", load("%sstone_floor_nor.jpg" % EnvKit.TEX))
	m.set_shader_parameter(&"noise_tex", NOISE)
	m.set_shader_parameter(&"base", EnvKit.albedo_tint("stone_floor", Color.WHITE, 255.0) * tone)
	m.set_shader_parameter(&"stain", Color(0.74, 0.64, 0.54))
	m.set_shader_parameter(&"stain_amount", 0.40)
	m.set_shader_parameter(&"uv_scale", 1.3)
	m.set_shader_parameter(&"fill", fill)
	m.set_shader_parameter(&"painted", 1.0)
	return m


static func material(mat_name: String) -> ShaderMaterial:
	if _mats.has(mat_name):
		return _mats[mat_name]
	var d: Dictionary = MATS[mat_name]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var tex := str(d["tex"])
	m.set_shader_parameter(&"albedo_tex", load("%s%s_diff.jpg" % [EnvKit.TEX, tex]))
	m.set_shader_parameter(&"normal_tex", load("%s%s_nor.jpg" % [EnvKit.TEX, tex]))
	m.set_shader_parameter(&"noise_tex", NOISE)
	m.set_shader_parameter(&"base", EnvKit.albedo_tint(tex, d["hue"], float(d["alb"])))
	m.set_shader_parameter(&"stain", d["stain"])
	m.set_shader_parameter(&"stain_amount", float(d["amount"]))
	m.set_shader_parameter(&"worn", d["worn"])
	m.set_shader_parameter(&"uv_scale", float(d["uv"]))
	m.set_shader_parameter(&"grain", float(d.get("grain", 0.0)))
	m.set_shader_parameter(&"cracked", float(d.get("cracked", 0.0)))
	m.set_shader_parameter(&"metal", float(d.get("metal", 0.0)))
	m.set_shader_parameter(&"rough", float(d.get("rough", 0.85)))
	_mats[mat_name] = m
	return m
