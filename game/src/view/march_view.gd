class_name MarchView
extends Node3D
## 등을 끈 길에서 멀리 지나가는 군대(프롤로그 「dark」): 세 줄로 발을 맞춰 길게 지나간다. 앞에는 꺼진 등 깃대를 든 조장, 방패병 뒤에 끌려가는 사람 둘과 앞뒤의 포획병, 그 뒤로 석궁병, 끝에 유리통을 진 추출병.
## 성채의 등이 꺼진 군대라 방패와 가슴의 룬은 빛이 바랬고 남의 불(횃불)로 걷는다(성훈 님 12-23). 몸은 징발군 병사(levy_kit) 그대로.
## 규칙에는 없는 화면만의 일이다(싸우지 않는다). 길은 방랑자가 선 자리에서 화면을 가로지르게 규칙이 그때 고른다(PrologueTale.march_way)
## (정해 둔 길은 한 걸음만 비켜서도 화면 밖이었다: 보이는 폭이 좌우 11m).

const SPEED := 1.55
const ROW := 1.75           ## 앞뒤 사이
const FILE := 0.95          ## 줄 사이
const ROWS := 13
const HELD_ROW := 6           ## 끌려가는 사람 둘(가운데는 비움)
const BOW_ROW := 8            ## 여기부터 석궁병
const DRAW_ROW := ROWS - 1    ## 맨 끝: 뽑은 룬을 진 추출병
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
				cm.play(walk, 0.0, SPEED / maxf(0.1, GiantClips.gait_speed(walk)))
				cm.anim.seek(0.0, true)   # 모두 같은 발부터
			cm.set_layers(CharacterModel.ACTOR_LAYER | CrewView.LAYER)
			_men.append(cm)
			_slots.append(Vector2(r * ROW, side * (FILE if not held else FILE * 0.6)))
			if r in TORCH_ROWS and side > 0.0:
				_torch(cm)
	_place()


## 줄마다 서는 병사: [몸, 순찰 걸음]. 걸음은 여섯 종류가 모두 한 박자다.
static func _man(r: int) -> PackedStringArray:
	if r == 0:
		return ["foe_levy_chief", "vhm_walk"]
	if r in [HELD_ROW - 1, HELD_ROW + 1]:
		return ["foe_levy_catch", "vcm_walk"]
	if r == DRAW_ROW:
		return ["foe_levy_draw", "vhm_walk"]
	return ["foe_levy_bow", "vbm_walk"] if r >= BOW_ROW else ["foe_levy_shield", "vsm_walk"]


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
