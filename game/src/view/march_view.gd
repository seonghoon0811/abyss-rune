class_name MarchView
extends Node3D
## 등을 끈 길에서 멀리 지나가는 군대(프롤로그 「dark」): 네 줄로 발을 맞춰 길게 지나간다. 앞에는 꺼진 등 깃대를 든 조장, 방패병 뒤에 끌려가는 사람 둘과 앞뒤의 포획병, 그 뒤로 석궁병, 끝에 유리통을 진 추출병.
## 성채의 등이 꺼진 군대라 방패와 가슴의 룬은 빛이 바랬고 남의 불(횃불)로 걷는다(성훈 님 12-23). 몸은 징발군 병사(levy_kit) 그대로.
## 규칙에는 없는 화면만의 일이다(싸우지 않는다). 길은 방랑자가 선 자리에서 화면을 가로지르게 규칙이 그때 고른다(PrologueTale.march_way)
## (정해 둔 길은 한 걸음만 비켜서도 화면 밖이었다: 보이는 폭이 좌우 11m).

const SPEED := 1.55
const ROW := 1.6            ## 앞뒤 사이
const FILE := 0.92          ## 줄 사이
const ROWS := 15
const HELD_ROW := 7           ## 끌려가는 사람 둘(가운데는 비움)
const BOW_ROW := 9            ## 여기부터 석궁병
const DRAW_ROW := ROWS - 1    ## 맨 끝: 뽑은 룬을 진 추출병
const TORCH_ROWS := [1, 4, 8, 12]   ## 횃불은 병사가 등에 꽂는다. 끌려가는 줄은 앞뒤 불빛 사이
const LAYER := 1 << 8         ## 군대 층: 달빛(RIM)이 병사만 훑고 땅과 풀은 밝히지 않게
const RIM_COLOR := Color(0.6, 0.72, 0.95)
const RIM := 0.9
## 오래 돌아다닌 군대라 옷과 갑옷이 저마다 다르게 바랬다: [외투, 갑옷, 방패 나무]에 곱하는 색
const WORN := [
	[Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0)],
	[Color(0.62, 0.62, 0.66), Color(0.72, 0.68, 0.64), Color(0.6, 0.56, 0.54)],
	[Color(1.45, 1.32, 1.12), Color(1.18, 1.14, 1.08), Color(1.35, 1.22, 1.05)],
	[Color(1.1, 0.86, 0.72), Color(0.86, 0.72, 0.6), Color(0.85, 0.68, 0.55)],
	[Color(0.82, 0.95, 0.9), Color(0.92, 0.96, 1.0), Color(1.1, 1.08, 1.05)],
]
const WORN_PART := {"levy_coat": 0, "levy_cloth": 0, "levy_plate": 1, "foe_wood": 2,
	"ppl_tunic": 0, "ppl_robe": 0, "ppl_vest": 0, "ppl_iron": 1}
const TAKEN := [
	{"body": "npc_m4", "at": [0, 0], "tint": [0.74, 0.68, 0.56], "look": [0.93, 0.86, 0.8, 0.5, 0.4, 0.32]},
	{"body": "npc_m", "at": [0, 0], "tint": [0.6, 0.56, 0.5], "look": [0.84, 0.76, 0.7, 0.3, 0.26, 0.24]},
]

var terrain: FieldTerrain
var shadows := 0                     ## 그림자를 드리우는 불의 수(Graphics.fire_shadows)
var way: Array[Vector2] = [Vector2.ZERO, Vector2.LEFT]
var _men: Array[CharacterModel] = []
var _slots: Array[Vector2] = []     ## [뒤로, 옆으로]
var _fires: Array[OmniLight3D] = []
var _t := 0.0
var _worn: Dictionary = {}           ## [재질, 바랜 몫] → 물들인 재질(병사끼리 나눠 씀)


## 맨 앞이 t초에 서 있는 자리(소리도 여기서 난다).
static func at(way: Array[Vector2], t: float) -> Vector2:
	return way[0] + way[1] * t * SPEED


static func length() -> float:
	return PrologueTale.MARCH_BEFORE + PrologueTale.MARCH_AFTER


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6   # 여섯째 성채: 늘 같은 사람들
	var full: Array = [-1.5, -0.5, 0.5, 1.5] if shadows > 0 else [-1.0, 0.0, 1.0]   # 약한 그래픽카드는 세 줄
	for r in ROWS:
		for side: float in ([0.0] if r == 0 else [-1.0, 1.0] if r == HELD_ROW else full):
			var held := r == HELD_ROW
			var cm: CharacterModel
			if held:
				cm = MapView.dress(TAKEN[0 if side < 0.0 else 1], self)
				cm.play("l_walk_limp" if side < 0.0 else "l_walk_down", 0.0)
			else:
				cm = CharacterModel.new()
				add_child(cm)
				var man := _man(r)
				var walk := man[1]
				cm.setup(false, man[0])
				cm.other_face(_men.size())
				cm.play(walk, 0.0, SPEED / maxf(0.1, GiantClips.gait_speed(walk)))
				cm.anim.seek(0.0, true)   # 모두 같은 발부터
				if r > 0:
					_wear(cm, rng.randi() % WORN.size())
					cm.scale = Vector3.ONE * rng.randf_range(0.95, 1.05)
			cm.set_layers(CharacterModel.ACTOR_LAYER | LAYER)
			_men.append(cm)
			_slots.append(Vector2(r * ROW, side * (FILE if not held else FILE * 0.6)))
			if r in TORCH_ROWS and side == full[0 if r == TORCH_ROWS[1] else -1]:   # 거의 다 이쪽 줄에: 얼굴과 방패가 불빛을 받는다
				_torch(cm)
	_rim()
	_place()


## 달빛: 카메라 맞은편 위에서 투구와 어깨의 가장자리만 훑는다(병사 층에만).
func _rim() -> void:
	var cam := get_viewport().get_camera_3d()
	var l := DirectionalLight3D.new()
	l.light_cull_mask = LAYER
	l.light_color = RIM_COLOR
	l.light_energy = RIM * Graphics.light_gain()
	l.light_specular = 0.6
	l.light_volumetric_fog_energy = 0.0
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	l.shadow_enabled = false
	add_child(l)
	var yaw := cam.global_rotation.y if cam != null else 0.0
	l.rotation = Vector3(deg_to_rad(-38.0), yaw + PI + 0.5, 0.0)


func _wear(cm: CharacterModel, k: int) -> void:
	for n: Node in cm.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m == null or not WORN_PART.has(m.resource_name):
				continue
			var key := [m, k]
			if not _worn.has(key):
				var d := m.duplicate() as StandardMaterial3D
				d.albedo_color = m.albedo_color * (WORN[k][WORN_PART[m.resource_name]] as Color)
				_worn[key] = d
			mi.set_surface_override_material(i, _worn[key])


## 줄마다 서는 병사: [몸, 순찰 걸음]. 걸음은 여섯 종류가 모두 한 박자다.
static func _man(r: int) -> PackedStringArray:
	if r == 0:
		return ["foe_levy_chief", "vhm_walk"]
	if r in [HELD_ROW - 1, HELD_ROW + 1]:
		return ["foe_levy_catch", "vcm_walk"]
	if r == DRAW_ROW:
		return ["foe_levy_draw", "vhm_walk"]
	return ["foe_levy_bow", "vbm_walk"] if r >= BOW_ROW else ["foe_levy_shield", "vsm_walk"]


## 두 손에 방패와 창을 들었으니 횃불은 등에 꽂고 걷는다.
func _torch(cm: CharacterModel) -> void:
	var fl := FireFx.flame(Vector3(-0.34, 2.5, 0.2), 0.15, 0.6, "ember", "campfire", true)
	cm.add_child(fl)
	cm.add_child(AmbushView.rod(0.03, 1.5, Vector3(-0.34, 1.75, 0.2), Color(0.2, 0.13, 0.08), true))
	var l := OmniLight3D.new()
	l.light_color = AmbushView.TORCH_COLOR
	l.light_energy = 4.4 * CrewView.gain()
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.light_specular = 0.5
	l.light_volumetric_fog_energy = 0.0   # 켜 두면 병사 앞이 통째로 주황 김으로 덮인다(성훈 님 12-23 「뿌연대」)
	l.shadow_enabled = _fires.size() < shadows
	l.shadow_bias = 0.06
	l.position = Vector3(-0.75, 3.1, 0.45)   # 불보다 조금 뒤·위: 든 사람의 투구가 발밑을 통째로 가리지 않게
	cm.add_child(l)
	_fires.append(l)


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
