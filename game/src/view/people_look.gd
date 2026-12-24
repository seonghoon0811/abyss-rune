class_name PeopleLook
extends RefCounted
## 마을 사람 새 몸(12-24): 얼굴·머리카락·옷이 저마다 다른 사람 한 벌씩. 만드는 곳 = tools/assets/people.py,
## 바탕 = Microsoft Rocketbox Avatar Library(MIT). 뼈대와 동작은 예전 몸(camp_*.glb) 것을 그대로 쓰고 살만 갈아 끼운다.

const DIR := "res://assets/characters/people/"
const PLAIN := ["ppl_trim", "ppl_leather", "ppl_boots", "ppl_gloves", "ppl_shoes_f", "ppl_tall_f", "ppl_wellies"]
const WORN := Color(0.72, 0.69, 0.65)      ## 볕과 재에 바랜 옷감(갓 물들인 색이면 잿빛 땅 위에서 장난감처럼 떠 보인다)
static var _parts := {}      ## 이름 → [Mesh, Skin]
static var _mats := {}


static func _load(who: String) -> void:
	if _parts.has(who):
		return
	var s := (load(DIR + who + ".glb") as PackedScene).instantiate()
	for n: Node in s.find_children("*", "MeshInstance3D", true, false):
		_parts[str(n.name)] = [(n as MeshInstance3D).mesh, (n as MeshInstance3D).skin]
	s.free()


static func _mat(n: String, dye := Color.WHITE) -> StandardMaterial3D:
	if dye != Color.WHITE and n.begins_with("ppl_") and not n in PLAIN:      # 옷감만 다른 물빛(가죽·자수 띠는 그대로)
		var key := n + dye.to_html(false)
		if not _mats.has(key):
			_mats[key] = _mat(n).duplicate()
			(_mats[key] as StandardMaterial3D).albedo_color = dye * WORN
		return _mats[key]
	if _mats.has(n):
		return _mats[n]
	var m := StandardMaterial3D.new()
	m.resource_name = n
	var base := DIR + n
	m.albedo_texture = load(base + ("_diff.webp" if n.begins_with("hair_") else "_diff.jpg"))
	if ResourceLoader.exists(base + "_nor.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "_nor.jpg")
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if ResourceLoader.exists(base + "_orm.jpg"):
		var orm: Texture2D = load(base + "_orm.jpg")
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.roughness = 1.0 if m.roughness_texture else 0.9
	m.metallic_specular = 0.3
	if n.begins_with("hair_"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.6
	elif n.begins_with("head_") or n.begins_with("skin_"):
		m.roughness = 0.6
		m.metallic_specular = 0.4
		if n == "head_f_kid2":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED      # 머릿수건이 얼굴과 한 장이라 접힌 안쪽이 보인다
	elif n in ["ppl_boots", "ppl_gloves", "ppl_shoes_f", "ppl_tall_f", "ppl_wellies"] or n == "ppl_leather":
		m.roughness = 0.58
		m.metallic_specular = 0.45
	else:
		if n != "ppl_trim":
			m.albedo_color = WORN
			m.normal_scale = 1.7
		m.cull_mode = BaseMaterial3D.CULL_DISABLED      # 치맛자락·소매 안쪽
	_mats[n] = m
	return m


static func wear(model: Node3D, skeleton: Skeleton3D, who: String, dye := Color.WHITE) -> void:
	_load(who)
	for c: Node in model.find_children("*", "MeshInstance3D", true, false):
		if c.has_meta("villager_head"):
			c.get_parent().remove_child(c)
			c.queue_free()
		else:
			(c as MeshInstance3D).visible = false
	var p: Array = _parts[who]
	var mi := MeshInstance3D.new()
	mi.name = who
	mi.mesh = p[0]
	mi.skin = p[1]
	mi.set_meta("villager_head", true)
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.layers = CharacterModel.ACTOR_LAYER
	mi.lod_bias = 0.6      # 게임 거리(23m)에서 열두 명 36만 → 27만 면. 더 줄이면 겹친 옷 사이로 속옷이 점처럼 비친다
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, _mat(mi.mesh.surface_get_material(i).resource_name, dye))
