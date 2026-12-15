class_name EnvKit
extends RefCounted
## 환경 자료 모음: 바닥 재질(look별), 벽 재질, 모델(바위·나무·소품) 메시.
## 한 번 불러온 것은 캐시해서 같은 재질·메시를 여러 곳이 같이 쓴다(그리기 묶음이 줄어 빠름).
## 자료 출처: assets/LICENSES.md (모두 CC0), 만드는 법: tools/assets/build_assets.py

const GROUND_SHADER: Shader = preload("res://src/view/shaders/ground.gdshader")
const TEX := "res://assets/textures/"

## 바닥 모양(look) → 질감 A, 질감 B(섞기), 크기(m), 색 보정, 섞는 양.
## 채도(sat)는 잿빛 세계 규칙에 맞춰 낮춘다(g1.1.4): 풀은 마른 회녹, 흙은 회갈, 돌은 회색.
const GROUND := {
	"grass": {"a": "ground_dirt", "b": "ground_moss", "sa": 3.2, "sb": 4.0, "ta": Color(0.74, 0.73, 0.7),
		"tb": Color(0.6, 0.62, 0.56), "mix": 0.3, "macro": 0.3, "sat": 0.38},
	"farm": {"a": "ground_farm", "b": "ground_dirt", "sa": 2.6, "sb": 3.2, "ta": Color(0.7, 0.68, 0.66),
		"tb": Color(0.74, 0.72, 0.7), "mix": 0.3, "macro": 0.2, "sat": 0.3},
	"stone": {"a": "stone_floor", "b": "ground_dirt", "sa": 3.4, "sb": 3.2, "ta": Color(0.72, 0.72, 0.74),
		"tb": Color(0.74, 0.72, 0.7), "mix": 0.4, "macro": 0.22, "sat": 0.45},
	"ash": {"a": "ground_dirt", "b": "ground_trail", "sa": 3.0, "sb": 3.6, "ta": Color(0.6, 0.58, 0.58),
		"tb": Color(0.55, 0.53, 0.52), "mix": 0.35, "macro": 0.28, "sat": 0.22},
	"trail": {"a": "ground_trail", "b": "ground_dirt", "sa": 3.0, "sb": 3.2, "ta": Color(0.68, 0.65, 0.62),
		"tb": Color(0.74, 0.72, 0.7), "mix": 0.3, "macro": 0.2, "sat": 0.4},
	"road": {"a": "stone_road", "b": "ground_dirt", "sa": 4.2, "sb": 3.2, "ta": Color(0.76, 0.75, 0.74),
		"tb": Color(0.72, 0.7, 0.68), "mix": 0.32, "macro": 0.18, "sat": 0.45},
	"crypt": {"a": "stone_floor", "b": "ground_dirt", "sa": 3.0, "sb": 3.0, "ta": Color(0.8, 0.82, 0.9),
		"tb": Color(0.55, 0.55, 0.56), "mix": 0.2, "macro": 0.2, "sat": 0.6},
	"outer": {"a": "ground_dirt", "b": "ground_moss", "sa": 3.2, "sb": 4.0, "ta": Color(0.58, 0.57, 0.55),
		"tb": Color(0.48, 0.5, 0.45), "mix": 0.3, "macro": 0.3, "sat": 0.3},
}

## 모델 색 보정(원본 사진 질감이 너무 밝거나 따뜻한 것을 어두운 세계에 맞춘다). 곱하는 색.
const TINT := {
	"rock_dark_a": Color(0.8, 0.8, 0.82), "rock_dark_b": Color(0.75, 0.74, 0.76),
	"rock_moss_set": Color(0.55, 0.55, 0.52), "rock_grey": Color(0.42, 0.42, 0.44),
	"boulder_big": Color(0.62, 0.6, 0.6), "stump": Color(0.6, 0.58, 0.56), "fallen_log": Color(0.55, 0.53, 0.52),
	"dead_tree_a": Color(0.42, 0.4, 0.4), "dead_tree_b": Color(0.42, 0.4, 0.4), "dead_tree_c": Color(0.42, 0.4, 0.4),
	"rock_dark_a_lo": Color(0.8, 0.8, 0.82), "rock_dark_b_lo": Color(0.75, 0.74, 0.76), "rock_grey_lo": Color(0.42, 0.42, 0.44),
	"chest": Color(0.75, 0.7, 0.66), "barrel": Color(0.7, 0.66, 0.62), "crate": Color(0.7, 0.66, 0.62),
}

var _ground: Dictionary = {}
var _walls: Dictionary = {}
var _meshes: Dictionary = {}
var _scenes: Dictionary = {}
var _aabbs: Dictionary = {}


func ground(look: String) -> ShaderMaterial:
	if _ground.has(look):
		return _ground[look]
	var g: Dictionary = GROUND.get(look, GROUND["grass"])
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("albedo_a", _tex(g["a"], "diff"))
	m.set_shader_parameter("normal_a", _tex(g["a"], "nor"))
	m.set_shader_parameter("noise_rg", load(TEX + "noise_rg.png") as Texture2D)
	m.set_shader_parameter("albedo_b", _tex(g["b"], "diff"))
	m.set_shader_parameter("normal_b", _tex(g["b"], "nor"))
	m.set_shader_parameter("scale_a", g["sa"])
	m.set_shader_parameter("scale_b", g["sb"])
	m.set_shader_parameter("tint_a", g["ta"])
	m.set_shader_parameter("tint_b", g["tb"])
	m.set_shader_parameter("mix_b", g["mix"])
	m.set_shader_parameter("macro", g["macro"])
	m.set_shader_parameter("saturation", g.get("sat", 1.0))
	_ground[look] = m
	return m


## 벽·기둥·건물용 돌 재질. 세계 좌표 삼면 투영이라 상자 크기와 상관없이 돌 크기가 같다.
func wall(kind := "stone", tint := Color(0.7, 0.7, 0.72)) -> StandardMaterial3D:
	var key := "%s|%s" % [kind, tint.to_html()]
	if _walls.has(key):
		return _walls[key]
	var name := "stone_wall" if kind == "stone" else "stone_floor"
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(name, "diff")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _tex(name, "nor")
	m.roughness_texture = _tex(name, "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = _tex(name, "arm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_walls[key] = m
	return m


## 모델 파일의 메시 목록(세트 모델은 여러 개). MultiMesh에 넣을 때 쓴다.
func meshes(model: String) -> Array[Mesh]:
	if _meshes.has(model):
		return _meshes[model]
	var out: Array[Mesh] = []
	var node := scene(model).instantiate()  # scene()이 색 보정을 먼저 한다
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		out.append((mi as MeshInstance3D).mesh)
	node.free()
	_meshes[model] = out
	return out


func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var ps: PackedScene = load("res://assets/env/%s.glb" % model)
		_scenes[model] = ps
		# 색 보정은 불러온 재질 자원에 한 번만 → 이 모델을 쓰는 모든 곳에 같이 적용
		var node := ps.instantiate()
		var box := AABB()
		var first := true
		for n: Node in node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var t: Transform3D = _local_xform(mi, node)
			var bb: AABB = t * mi.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
				if mat == null or mat.has_meta("tinted"):
					continue
				mat.set_meta("tinted", true)
				if TINT.has(model):
					mat.albedo_color = TINT[model]
				# 사진 질감의 거칠기 지도가 어두운 장면에서 기름진 반짝임으로 보여서: 반사 세기를 낮추고
				# 돌·나무는 거칠기를 고정값으로
				mat.metallic_specular = 0.3
				if not (model in ["chest", "barrel", "crate", "lantern"]):
					mat.roughness_texture = null
					mat.roughness = 0.92
		_aabbs[model] = box
		node.free()
	return _scenes[model]


## 모델 원래 크기(모든 메시를 합친 상자). 배치할 때 원하는 크기로 맞추는 데 쓴다.
func aabb(model: String) -> AABB:
	scene(model)
	return _aabbs[model]


func _local_xform(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func instance(model: String) -> Node3D:
	return scene(model).instantiate() as Node3D


func _tex(name: String, kind: String) -> Texture2D:
	return load("%s%s_%s.jpg" % [TEX, name, kind]) as Texture2D
