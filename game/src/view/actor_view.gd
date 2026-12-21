class_name ActorView
extends Node3D
## 규칙 개체 하나를 3D로 그린다. 위치·방향은 prev → 지금을 alpha로 보간.
## 사람 모델(CharacterModel)을 쓰거나, 아직 모델이 없는 개체는 캡슐로 그린다.
## 주인공(Player)은 행동(Act)에 따라 베기 3타·대시·쓰러짐 동작을 고른다(g1.3.0).

## 3타 베기 동작: [동작, 마무리 동작, 타격 순간(초, 손 속도 최고), 재생 속도].
## 규칙의 준비 시간(combo.hits[i].windup)이 끝나는 순간에 동작의 타격 순간이 오도록 앞부분을 건너뛰고 시작한다.
## 속도는 (동작 길이 − 타격 순간) ÷ (판정 + 마무리 시간)에 가깝게 — 마무리가 끝날 때 동작도 거의 끝나게.
const COMBO_ANIMS := [
	["heavy_a", "heavy_a_rec", 0.40, 1.3],   # 1타: 오른 어깨 위 → 왼쪽 아래 비껴 베기
	["heavy_b", "heavy_b_rec", 0.40, 1.1],   # 2타: 아래에서 위로 올려 베기
	["heavy_c", "heavy_c_rec", 0.52, 1.25],  # 3타: 몸을 돌려 넓게 휩쓸기
]
const DASH_ANIM := "sprint"
## 스킬 동작(g1.3.53): 키 → 열쇠 자세 동작(data/motions.json). 동작의 시간 = 규칙의 시간(판정 순간 strikes[i].t에 내려찍기·가르기가 온다).
const SKILL_MOTIONS := {
	&"skill_q": "whirl",           # 회오리: 칼을 옆으로 뻗고 몸째 빠르게 돈다(한 번 누르면 2초, g1.3.80)
	&"skill_w": "execute",         # 처형 베기: 왼 어깨 뒤로 감았다가 앞쪽 300°를 휩쓸며 몸이 돌아간다
	&"skill_e": "upheaval",        # 대지 가르기: 뒤로 들어 땅에 꽂고 끌다가 앞으로 찢어 올린다
	&"skill_r": "leap",            # 도약 내려찍기: 웅크렸다 머리 위로 들고 뛰어 떨어지며 내려찍는다
	&"ult": "rune_release",        # 룬 해방: 머리 위로 들어 룬을 깨우고 뒤로 젖혔다 내려찍는다
}

var entity: Entity
var model: CharacterModel
var armed := true
var fx: CombatFx
var _last_act := -1
var _last_combo := -1
var _last_act_t := 0.0
var _dash_from := Vector3.ZERO


## 사람 모델(주인공 몸 + 동작).
func setup_character(e: Entity, with_sword: bool) -> void:
	entity = e
	armed = with_sword
	model = CharacterModel.new()
	add_child(model)
	model.setup(with_sword)


## 모델이 아직 없는 개체용 캡슐(+ 앞쪽 표시).
func setup(e: Entity, height: float, color: Color) -> void:
	entity = e
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = e.radius
	capsule.height = height
	body.mesh = capsule
	body.material_override = mat
	body.position.y = height * 0.5
	add_child(body)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(e.radius * 0.9, 0.18, 0.22)
	nose.mesh = box
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = color.lightened(0.45)
	nose.material_override = nose_mat
	nose.position = Vector3(e.radius * 0.85, height * 0.72, 0.0)
	add_child(nose)


func render(alpha: float) -> void:
	var p := entity.interp_pos(alpha)
	var jumped := Vector2(position.x, position.z).distance_squared_to(p) > 9.0   # 3m 넘게 = 순간 이동(지도 바꿈)
	if entity is Player and (entity as Player).act == Player.Act.DASH:
		jumped = false   # 대시는 순간 이동이 아니다
	position = Vector3(p.x, 0.0, p.y)
	rotation.y = -entity.interp_facing(alpha)
	visible = entity.alive
	if model == null:
		return
	if jumped:
		model.reset_cloak()
	if entity is Player:
		_drive_player(entity as Player)
	else:
		model.locomote(0.0, armed)


func _drive_player(pl: Player) -> void:
	var act := int(pl.act)
	var new_act := act != _last_act
	match pl.act:
		Player.Act.ATTACK:
			# 새 타: 행동이 바뀌었거나, 타 번호가 바뀌었거나, 같은 번호로 다시 시작(act_t가 되감김)
			if new_act or pl.combo_i != _last_combo or pl.act_t < _last_act_t:
				var c: Array = COMBO_ANIMS[clampi(pl.combo_i, 0, COMBO_ANIMS.size() - 1)]
				var hit: Dictionary = pl.combo_hits[pl.combo_i]
				var speed := float(c[3])
				var offset := maxf(float(c[2]) - float(hit["windup"]) * speed, 0.0)
				model.play_from(str(c[0]), offset, speed, 0.07, str(c[1]))
			model.set_speed(0.0)
		Player.Act.SKILL:
			var mname := str(SKILL_MOTIONS.get(pl.skill_key, "upheaval"))
			if new_act or pl.act_t < _last_act_t or model.motion_name != mname:
				model.play_motion(mname, 1.0, 0.0, 0.06)
				_dash_from = position
			model.set_speed(pl.cur_speed)
		Player.Act.DASH:
			if new_act:
				_dash_from = position
				model.play(DASH_ANIM, 0.05, 1.7)
			model.set_speed(pl.cur_speed)
		Player.Act.DOWN:
			if new_act:
				model.restart("death_a", 0.12, 1.0)
		_ when pl.use_anim != "":
			# 탐험 상호작용 손 쓰기(g1.3.126): 그릇·주검 = 몸을 숙여 뒤짐, 비석·제단 = 손을 댐
			if model.current != pl.use_anim:
				model.restart(pl.use_anim, 0.15, 1.0)
			model.set_speed(0.0)
		_:
			# g1.3.60: 구르기 뒤 빛나는 띠 한 장(dash_streak)은 '붙인 그림'이라 뺌 — 흙먼지 줄은 SkillFx._tick_steps
			var rec := model.current.begins_with("heavy_") and model.anim.is_playing()
			if model.motion_name in SKILL_MOTIONS.values() and model.motion_left() > 0.0:
				rec = true   # 스킬 동작 마무리(규칙의 행동이 먼저 끝나도 몸은 끝까지 내린다)
			if rec and pl.cur_speed < 0.25:
				pass   # 베기 마무리 동작을 끝까지(서 있을 때만 — 움직이면 바로 걷기로)
			else:
				model.locomote(pl.cur_speed, armed)
	_last_act = act
	_last_combo = pl.combo_i
	_last_act_t = pl.act_t
