class_name MarchView
extends Node3D
## 등을 끈 길에서 멀리 지나가는 군대(프롤로그 「dark」): 세 줄로 발을 맞춰 길게 지나간다. 앞에는 기수, 방패병 뒤에 끌려가는 사람 둘, 그 뒤로 석궁병.
## 성채의 등이 꺼진 군대라 깃대에 꺼진 등을 달고, 가슴에는 빛바랜 룬을 지니고, 남의 불(횃불)로 걷는다(성훈 님 12-23).
## 규칙에는 없는 화면만의 일이다(싸우지 않는다). 길은 방랑자가 선 자리에서 화면을 가로지르게 규칙이 그때 고른다(PrologueTale.march_way)
## (정해 둔 길은 한 걸음만 비켜서도 화면 밖이었다: 보이는 폭이 좌우 11m).

const SPEED := 1.55
const ROW := 1.75           ## 앞뒤 사이
const FILE := 0.95          ## 줄 사이
const ROWS := 13
const HELD_ROW := 6           ## 끌려가는 사람 둘(가운데는 비움)
const BOW_ROW := 8            ## 여기부터 석궁병
const TORCH_ROWS := [1, 5, 7, 11]   ## 횃불은 병사가 든다. 끌려가는 줄은 앞뒤 불빛 사이
const TAKEN := [
	{"body": "npc_m4", "at": [0, 0], "tint": [0.74, 0.68, 0.56], "look": [0.93, 0.86, 0.8, 0.5, 0.4, 0.32]},
	{"body": "npc_m", "at": [0, 0], "tint": [0.6, 0.56, 0.5], "look": [0.84, 0.76, 0.7, 0.3, 0.26, 0.24]},
]

var terrain: FieldTerrain
var way: Array[Vector2] = [Vector2.ZERO, Vector2.LEFT]
var _men: Array[CharacterModel] = []
var _slots: Array[Vector2] = []     ## [뒤로, 옆으로]
var _fires: Array[OmniLight3D] = []
var _t := 0.0


## 맨 앞이 t초에 서 있는 자리(소리도 여기서 난다).
static func at(way: Array[Vector2], t: float) -> Vector2:
	return way[0] + way[1] * t * SPEED


static func length() -> float:
	return PrologueTale.MARCH_BEFORE + PrologueTale.MARCH_AFTER


func _ready() -> void:
	for r in ROWS:
		for side: float in ([0.0] if r == 0 else [-1.0, 1.0] if r == HELD_ROW else [-1.0, 0.0, 1.0]):
			var held := r == HELD_ROW
			var walk := "ex_walk" if r >= BOW_ROW else "eh_walk"
			var cm: CharacterModel
			if held:
				cm = MapView.dress(TAKEN[0 if side < 0.0 else 1], self)
				cm.play("l_walk_limp" if side < 0.0 else "l_walk_down", 0.0)
			else:
				cm = CharacterModel.new()
				add_child(cm)
				cm.setup(false, "foe_xbow" if r >= BOW_ROW else "foe_faceless_shield")
				cm.play(walk, 0.0, SPEED / maxf(0.1, GiantClips.gait_speed(walk)))
				cm.anim.seek(0.0, true)   # 모두 같은 발부터
				outfit(cm)
			cm.set_layers(CharacterModel.ACTOR_LAYER | CrewView.LAYER)
			_men.append(cm)
			_slots.append(Vector2(r * ROW, side * (FILE if not held else FILE * 0.6)))
			if r in TORCH_ROWS and side > 0.0:
				_torch(cm)
			if r == 0:
				_standard(cm)
	_place()


func _torch(cm: CharacterModel) -> void:
	var fl := FireFx.flame(Vector3(0.3, 2.25, 0.35), 0.15, 0.6, "ember", "campfire", true)
	cm.add_child(fl)
	cm.add_child(AmbushView.rod(0.03, 1.1, Vector3(0.3, 1.75, 0.35), Color(0.2, 0.13, 0.08), true))
	var l := OmniLight3D.new()
	l.light_color = AmbushView.TORCH_COLOR
	l.light_energy = 2.6 * CrewView.gain()
	l.omni_range = 10.0
	l.omni_attenuation = 1.0
	l.light_specular = 0.2
	l.shadow_enabled = false
	l.position = Vector3(0.3, 2.6, 0.35)
	cm.add_child(l)
	_fires.append(l)


## 군기: 성채에서 떼어 온 등. 불이 꺼진 채로 깃대에 달고 다닌다.
func _standard(cm: CharacterModel) -> void:
	const WOOD := Color(0.16, 0.12, 0.09)
	var at := Vector3(0.32, 0.0, 0.34)
	cm.add_child(AmbushView.rod(0.03, 2.85, at + Vector3(0, 1.5, 0), WOOD, true))
	var bar := AmbushView.rod(0.022, 1.15, at + Vector3(0, 2.74, 0), WOOD, true)
	bar.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	cm.add_child(bar)
	var lamp := (load("res://assets/env/lk_lantern.glb") as PackedScene).instantiate() as Node3D
	lamp.scale = Vector3.ONE * 1.5
	lamp.position = at + Vector3(0.0, 2.7, 0.0)
	for mi: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():   # 등 속(gk_cold)에는 불이 없고 쇠는 그을렸다
			var glass := str(mi.mesh.surface_get_material(i).resource_name) == "gk_cold"
			mi.set_surface_override_material(i, _plain(Color(0.07, 0.07, 0.075) if glass else Color(0.17, 0.16, 0.15), 0.35 if glass else 0.7))
	cm.add_child(lamp)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.2, 0.21, 0.24)
	cloth.roughness = 1.0
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.26, 0.9 if side < 0.0 else 0.72)   # 한쪽이 찢겨 짧다
		mi.mesh = q
		mi.material_override = cloth
		mi.position = at + Vector3(0.0, 2.72 - q.size.y * 0.5, side * 0.42)
		mi.rotation.y = PI / 2.0
		cm.add_child(mi)


static func _plain(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


static var _faded: StandardMaterial3D
static var _boot: StandardMaterial3D


static var _rune: StandardMaterial3D


## 망한 성채의 군대 차림(행렬과 수레를 지키는 병사가 같이 쓴다): 방패의 룬은 빛이 바랬고, 맨살이던 손발은 가죽으로 감쌌다.
static func outfit(cm: CharacterModel) -> void:
	if _faded == null:
		_faded = _plain(Color(0.36, 0.35, 0.33), 0.75)
		_faded.emission_enabled = true
		_faded.emission = Color(0.4, 0.43, 0.46)
		_faded.emission_energy_multiplier = 0.12
		_boot = _plain(Color(0.085, 0.066, 0.05), 0.85)
	for mi: MeshInstance3D in cm.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null:
				continue
			if m.resource_name == "foe_glow_gold":
				mi.set_surface_override_material(i, _faded)
			elif m.resource_name in ["foe_leather", "ghoul_skin"]:
				mi.set_surface_override_material(i, _boot)
	wear_rune(cm)


## 가슴에 매단 빛바랜 룬: 빛이 거의 나간 잿빛 결정 조각.
static func wear_rune(cm: CharacterModel) -> void:
	var b := cm.skeleton.find_bone("spine_03")
	if b < 0:
		return
	if _rune == null:
		_rune = StandardMaterial3D.new()
		_rune.albedo_color = Color(0.5, 0.53, 0.56)
		_rune.roughness = 0.45
		_rune.emission_enabled = true
		_rune.emission = Color(0.42, 0.5, 0.58)
		_rune.emission_energy_multiplier = 0.35
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	cm.skeleton.add_child(att)
	var shard := (load("res://assets/env/cp_shard.glb") as PackedScene).instantiate() as Node3D
	for mi: MeshInstance3D in shard.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _rune
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = CharacterModel.ACTOR_LAYER | CrewView.LAYER
	var rest := cm.skeleton.get_bone_global_rest(b)
	var toe := cm.skeleton.get_bone_global_rest(cm.skeleton.find_bone("ball_l")).origin - cm.skeleton.get_bone_global_rest(cm.skeleton.find_bone("foot_l")).origin
	att.add_child(shard)
	shard.transform = rest.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * 0.3), rest.origin + Vector3(0.0, 0.0, signf(toe.z) * 0.2))


func fires() -> Array[OmniLight3D]:
	return _fires


func shade(s: ContactShadows) -> void:
	for cm in _men:
		s.add(-cm.get_instance_id(), cm.foot(), cm.global_position.y, 0.42)


## 세상 시간으로 간다(화면이 끊겨도 말과 걸음이 어긋나지 않게).
func tick(dt: float) -> void:
	_t += dt
	_place()
	if _t * SPEED > length() + ROWS * ROW:
		queue_free()


func _place() -> void:
	for i in _men.size():
		var p := at(way, _t - _slots[i].x / SPEED) + way[1].orthogonal() * _slots[i].y
		var y := terrain.height_at(p) if terrain != null else 0.0
		_men[i].position = Vector3(p.x, maxf(y, 0.0), p.y)
		_men[i].rotation.y = -way[1].angle()
