class_name CampAnimal
extends Node3D
## 야영지 짐승(g1.3.91, 성훈 님 12-20 05:46 「주민·동물 추가」 · 시안 a06 유랑 상단의 말): Mesh2Motion CC0 뼈대(말·새)와 그 동작.
## 노새(g1.3.210 다시 지음, 성훈 님 12-22 16:04 「이건 뭐냐 대체」) = 짐을 싣고 말뚝에 묶여 여물통 앞에 선 짐승: 털 결·갈기·길마·고삐,
##   네 발로 선 채 고개만 숙여 먹기·귀 털기·두리번. 까마귀 = 불빛 받는 땅·통 위에서 쉬기·깡충, 깃털 질감.
## 몸과 동작·질감은 tools/assets/animals_kit.py가 짓는다. 겉감은 재질 이름(hide·hair·leather·cloth·wood·straw·feather)으로 고른다.
## 동작은 바탕 하나를 되풀이하다 몇 초마다 다른 동작으로 넘어갔다 돌아온다(사람 _npc 할 일 돌리기와 같은 방식).
## 까마귀는 주인공이 다가오면 날아올라 사라졌다가, 멀어지면 날아와 제자리에 내려앉는다(디아블로4·POE 마을 새처럼 —
## 쿼터뷰 기본 줌에서 앉은 까마귀는 작은 점이지만 날개 편 모습은 새로 읽힌다).

const DIR := "res://assets/characters/animals/"
## kind → 몸·질감·크기(원본 → 게임 m 배율)·동작(이름 → 파일)·바탕 동작·사이 동작
const KINDS := {
	"mule": {"body": "mule.glb", "scale": 0.78,   # 원본 키 2.03·길이 3.27 → 1.6·2.55m. 동작은 몸 파일 안에 있다
		"anims": {"eat": "", "idle": "", "look": ""}, "base": "eat", "other": ["idle", "look", "idle"]},
	"crow": {"body": "crow.glb", "scale": 0.21,   # 원본 길이 1.93 → 0.41m(까마귀). g1.3.209: 0.32는 날개 편 폭이 사람 키를 넘어 보였다
		"anims": {"idle": "anim_crow_idle.glb", "hop": "anim_crow_hop.glb",   # 걷기는 제자리 걸음이 돼 뺌
			"takeoff": "anim_crow_takeoff.glb", "flap": "anim_crow_flap.glb", "land": "anim_crow_land.glb"},
		"base": "idle", "other": ["hop", "idle", "hop"]},
}
const LOOPS := ["eat", "idle", "look", "flap"]
const TEX := "res://assets/textures/"
## 겉감 이름 → {색 그림, 법선 그림, 색 배율, 거칠기, 윤, 양면}
const SKINS := {
	"hide": {"alb": DIR + "mule_fur.png", "nor": DIR + "mule_fur_n.png", "tint": Color(1.12, 1.24, 1.36), "rough": 0.92, "spec": 0.25},
	"feather": {"alb": DIR + "crow_plume.png", "nor": DIR + "crow_plume_n.png", "rough": 0.55, "spec": 0.5, "two": true},
	"hair": {"tint": Color(0.085, 0.068, 0.058), "rough": 0.8, "spec": 0.35, "two": true},
	"leather": {"alb": TEX + "canvas_diff.jpg", "nor": TEX + "canvas_nor.jpg", "tint": Color(0.36, 0.22, 0.14), "rough": 0.62, "spec": 0.45},
	"cloth": {"alb": TEX + "canvas_diff.jpg", "nor": TEX + "canvas_nor.jpg", "tint": Color(0.8, 0.74, 0.66), "rough": 0.96, "spec": 0.2},
	"wood": {"alb": TEX + "rough_wood_diff.jpg", "nor": TEX + "rough_wood_nor.jpg", "tint": Color(1.0, 0.95, 0.88), "rough": 0.9, "spec": 0.25},
	"straw": {"tint": Color(0.52, 0.43, 0.25), "rough": 0.95, "spec": 0.2, "two": true},
}
const FLEE_R := 3.4   ## 주인공이 이만큼(m) 다가오면 까마귀가 날아오른다
const BACK_R := 13.0   ## 날아간 뒤 주인공이 이만큼 멀어지면 날아와 내려앉는다
const FLY_SEC := 3.6   ## 날아가 사라질 때까지
const FLY_H := 2.3   ## 나는 높이(m)
const IN_SEC := 2.0   ## 돌아와 제자리 위에 닿을 때까지(그다음 내려앉기 동작)

static var _libs := {}
static var _mats := {}

var kind := ""
var anim: AnimationPlayer
var _rng := RandomNumberGenerator.new()
var _next := 0.0
var _model: Node3D
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _state := 0   ## 까마귀: 0 앉음, 1 날아감, 2 없음, 3 돌아옴, 4 내려앉음
var _t := 0.0
var _vel := Vector3.ZERO
var _from := Vector3.ZERO


func setup(k: String, seed: int) -> void:
	kind = k
	var d: Dictionary = KINDS[k]
	_rng.seed = seed
	_model = (load(DIR + str(d["body"])) as PackedScene).instantiate()
	_model.scale = Vector3.ONE * float(d["scale"])
	add_child(_model)
	anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:   # 동작이 몸 파일 안에 있는 짐승(노새)
		for n: String in anim.get_animation_list():
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	else:
		anim = AnimationPlayer.new()
		_model.add_child(anim)
		anim.add_animation_library("", _library(k))
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, skin(mi.mesh.surface_get_material(i).resource_name))
		mi.layers = CharacterModel.ACTOR_LAYER   # 바닥 자국(Decal)이 묻지 않게 — 사람 몸과 같은 층
	anim.play(str(d["base"]))
	anim.seek(_rng.randf() * anim.current_animation_length, true)
	anim.speed_scale = _rng.randf_range(0.85, 1.1)
	_next = _rng.randf_range(3.0, 9.0)


## 지도 자리·방향(MapView._animal). 까마귀가 날아갔다 돌아올 자리.
func place(p: Vector3, yaw: float) -> void:
	_home = p
	_home_yaw = yaw
	position = p
	rotation.y = yaw


## 가까이 있을 때만 MapView가 부른다(멀면 동작 계산도 멈춤). hero = 주인공 발 자리.
func tick(dt: float, hero: Vector3) -> void:
	if kind == "crow" and _fly(dt, hero):
		return
	_next -= dt
	if _next > 0.0:
		return
	var d: Dictionary = KINDS[kind]
	var base := str(d["base"])
	var pick := base
	if anim.current_animation == base:
		var other: Array = d["other"]
		pick = str(other[_rng.randi() % other.size()])
	anim.play(pick, 0.4)
	var a := anim.get_animation(pick)
	if a.loop_mode == Animation.LOOP_NONE:
		_next = a.length / maxf(anim.speed_scale, 0.1) - 0.3
	else:
		_next = _rng.randf_range(6.0, 12.0) if pick == base else _rng.randf_range(3.0, 7.0)


## 까마귀 날기(g1.3.91): 앉아 있으면 false(평소 동작 돌리기), 날고·사라지고·내려앉는 동안 true.
func _fly(dt: float, hero: Vector3) -> bool:
	var flat := Vector2(position.x - hero.x, position.z - hero.z)
	_t += dt
	match _state:
		0:
			if flat.length() >= FLEE_R:
				return false
			var dir := flat.normalized() if flat.length() > 0.1 else Vector2.RIGHT
			dir = dir.rotated(_rng.randf_range(-0.5, 0.5))
			_vel = Vector3(dir.x, 0.0, dir.y) * _rng.randf_range(3.0, 3.8)
			rotation.y = atan2(dir.x, dir.y)
			anim.speed_scale = 1.0
			anim.play("takeoff", 0.1)
			_state = 1
			_t = 0.0
		1:
			if _t > 0.2:   # 발 떼는 순간까지는 제자리
				# g1.3.209: 낮게(약 2.3m) 떠서 빠르게 화면 밖으로 — 7m까지 솟으면 카메라에 가까워져 사람보다 커 보였다
				position += _vel * minf(_t, 2.4) * dt
				position.y = move_toward(position.y, FLY_H, minf(_t, 1.0) * 1.7 * dt)
			if _t > 1.1 and anim.current_animation == "takeoff":
				anim.play("flap", 0.25)
			if _t > FLY_SEC:
				_model.visible = false
				_state = 2
				_t = 0.0
		2:
			if _t > 6.0 and Vector2(_home.x - hero.x, _home.z - hero.z).length() > BACK_R:   # 돌아올 자리가 비었을 때만
				var a := _rng.randf() * TAU
				_from = _home + Vector3(cos(a) * 11.0, FLY_H, sin(a) * 11.0)
				position = _from
				rotation.y = atan2(_home.x - _from.x, _home.z - _from.z)
				_model.visible = true
				anim.play("flap", 0.0)
				_state = 3
				_t = 0.0
		3:
			var k := smoothstep(0.0, 1.0, _t / IN_SEC)
			position = _from.lerp(_home, k)
			if _t >= IN_SEC:
				position = _home
				anim.play("land", 0.2)
				_state = 4
				_t = 0.0
		4:
			rotation.y = lerp_angle(rotation.y, _home_yaw, minf(dt * 2.0, 1.0))
			if _t > anim.get_animation("land").length - 0.2:
				anim.play(str(KINDS[kind]["base"]), 0.3)
				anim.speed_scale = _rng.randf_range(0.85, 1.1)
				_next = _rng.randf_range(3.0, 9.0)
				_state = 0
	return _state != 0


static func _library(k: String) -> AnimationLibrary:
	if _libs.has(k):
		return _libs[k]
	var lib := AnimationLibrary.new()
	var anims: Dictionary = KINDS[k]["anims"]
	for n: String in anims:
		var inst := (load(DIR + str(anims[n])) as PackedScene).instantiate()
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if ap != null and not ap.get_animation_list().is_empty():
			var a := ap.get_animation(ap.get_animation_list()[0]).duplicate() as Animation
			a.loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
			lib.add_animation(n, a)
		inst.free()
	_libs[k] = lib
	return lib


## 겉감 재질 하나(같은 겉감은 모두 나눠 씀). 까마귀 몬스터(CharacterModel._crow_look)도 feather를 빌려 쓴다.
static func skin(skin_name: String) -> StandardMaterial3D:
	if _mats.has(skin_name):
		return _mats[skin_name]
	var d: Dictionary = SKINS[skin_name]
	var m := StandardMaterial3D.new()
	m.resource_name = "animal_" + skin_name
	if d.has("alb"):
		m.albedo_texture = load(str(d["alb"])) as Texture2D
		m.normal_enabled = true
		m.normal_texture = load(str(d["nor"])) as Texture2D
	m.albedo_color = d.get("tint", Color.WHITE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = float(d["rough"])
	m.metallic_specular = float(d["spec"])
	if d.has("two"):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[skin_name] = m
	return m
