class_name ActorView
extends Node3D
## 규칙 개체 하나를 3D로 그린다. 위치·방향은 prev → 지금을 alpha로 보간.
## 사람 모델(CharacterModel)을 쓰거나, 아직 모델이 없는 개체는 캡슐로 그린다.
## 주인공(Player)은 행동(Act)에 따라 베기 3타·대시·쓰러짐 동작을 고른다(g1.3.0).

## 평타 3타(g1.3.111): 작가가 만든 동작(UAL2 Sword_Heavy_A·C = 한 손 무거운 베기, Sword_GroundPound = 두 손 뛰어 내려찍기)을
## 제 박자로 튼다. 옛 판 둘 다 어색: g1.3.98 = 같은 동작의 준비를 0.08초만 남기고 빨리 돌림(「휙휙 파리채」),
## g1.3.107 = 손으로 짠 열쇠 자세(「너무 어색 — 두 손으로도, 한 손으로도 무겁게 휘두르게, 다른 게임 참고」).
## 성훈 님 12-21 요청대로 1·2타는 한 손(왼손 놓음, 몸을 낮춰 감았다 휩쓺), 3타는 제자리에서 두 손으로 크게 들어 땅을 내려찍는다
## (g1.3.140: 뛰어오르는 Sword_GroundPound → Mesh2Motion Sword_Attack_RM — 성훈 님 「뛰어오르지 않더라도 제자리에서 두 손으로 크게」)
## (디아블로4 야만용사 두손 무기·로아 버서커 마무리·POE2 대검 마무리 박자).
## from = 시작 초(앞의 가만히 선 몇 프레임 건너뜀), hit = 칼이 앞을 지나는 순간(손 속도 최고 — 잼),
## warp = [[이 초까지, 재생 속도], ...] — 감기는 조금 빠르게, 정점 버팀은 느리게, 휘두름은 제 속도.
## 시작부터 hit까지 걸리는 실제 시간 = 규칙의 준비 시간(combo.hits[i].windup) — test_motions가 맞춰 본다.
const COMBO_CLIPS := [
	{"anim": "heavy_a", "from": 0.08, "hit": 0.42, "one_hand": true, "warp": [[0.33, 1.25], [0.42, 0.9], [9.0, 1.0]]},
	{"anim": "heavy_c", "from": 0.12, "hit": 0.50, "one_hand": true, "warp": [[0.43, 1.4], [0.50, 1.0], [9.0, 1.0]]},
	{"anim": "m_sword_attack_rm", "from": 0.1, "hit": 0.55, "one_hand": false, "warp": [[0.40, 0.95], [0.55, 1.0], [0.90, 1.0], [9.0, 1.3]], "until": 1.5},
]


## 동작 시간 t에서의 재생 속도.
static func clip_rate(c: Dictionary, t: float) -> float:
	for seg: Array in c["warp"]:
		if t < float(seg[0]):
			return float(seg[1])
	return 1.0


## 동작 시간 a → b까지 걸리는 실제 시간(재생 속도를 따라).
static func clip_real_time(c: Dictionary, a: float, b: float) -> float:
	var total := 0.0
	var t := a
	for seg: Array in c["warp"]:
		var end := minf(float(seg[0]), b)
		if end > t:
			total += (end - t) / float(seg[1])
			t = end
		if t >= b:
			break
	return total
## 대시(g1.3.111): Mesh2Motion 칼 돌진(Sword_Dash_RM) — 몸을 낮게 숙여 박차고 칼을 뒤로 끌며 파고든 뒤 버팀.
## 옛 판 g1.3.98 = 달리기 1.7배, g1.3.108 = 손으로 짠 열쇠 자세(「너무 어색」). 박차기~파고듦(0~0.4초)을 규칙의 대시 시간(0.22초)에
## 맞춰 빨리, 버팀·일어섬(0.4~0.75초)은 제 속도로 마무리.
const DASH_CLIP := {"anim": "m_sword_dash_rm", "from": 0.0, "hit": 0.4, "one_hand": true, "warp": [[0.4, 1.8], [9.0, 1.0]], "until": 0.75}
const DASH_MOTION := "dash"   ## 옛 열쇠 자세(지금은 안 씀 — data/motions.json에 남김)
## 스킬 동작(g1.3.140): 키 → 작가가 만든 동작(평타·대시처럼 COMBO_CLIPS 꼴). 옛 판 = 손으로 짠 열쇠 자세(data/motions.json —
## 평타·대시와 같은 「어색함」). hit = 칼이 맞는 순간(손 속도 최고), 시작→hit 실제 시간 = 규칙의 판정 순간(skills.*.strikes[0].t,
## test_skill_clips_match_rules). loop = [시작, 끝] 이 구간을 되풀이(회오리: 스킬이 끝날 때까지 몸째 돈다).
##   Q 회오리 = Mesh2Motion Sword_Combo의 한 바퀴 돌며 베기(1.10~1.50초, 골반이 한 바퀴)를 되풀이 — 디아블로4 휠윈드처럼 몸 전체가 돈다
##     (옛 판은 자세 하나를 노드째 1080°/초로 돌림 → 「붕쯔붕쯔」).
##   W 처형 베기 = 같은 묶음 첫 동작: 몸을 바닥까지 낮춰 감았다(0~0.2초) 일어서며 칼을 낮게 120° 휩쓴다.
##   E 대지 가르기 = UAL Uppercut: 웅크려 칼을 땅에 끌다가 아래에서 위로 찢어 올린다(띄우기 판정과 맞음).
##   R 도약 내려찍기 = Mesh2Motion Jump_Attack: 웅크렸다 뛰어올라 머리 위로 든 칼을 떨어지며 내려찍는다.
##   F 룬 해방 = UAL 대검 내려찍기(GS_Slam): 두 손으로 칼을 머리 위로 천천히 들어(룬이 차오름) 앞 땅을 내려찍는다.
const SKILL_CLIPS := {
	&"skill_q": {"anim": "m_sword_combo", "from": 1.10, "hit": 1.10, "one_hand": true, "loop": [1.10, 1.50], "warp": [[9.0, 1.15]], "until": 0.0},
	&"skill_w": {"anim": "m_sword_combo", "from": 0.0, "hit": 0.27, "one_hand": true, "warp": [[0.2, 0.5], [0.35, 1.0], [9.0, 0.9]], "until": 0.42},
	&"skill_e": {"anim": "uppercut", "from": 0.0, "hit": 0.20, "one_hand": true, "warp": [[0.12, 0.28], [0.30, 0.9], [9.0, 1.0]], "until": 0.5},
	&"skill_r": {"anim": "m_jump_attack", "from": 0.30, "hit": 1.30, "one_hand": false, "warp": [[0.55, 1.8], [1.05, 2.1], [1.30, 1.55], [9.0, 1.2]], "until": 1.75, "glow": 0.5},
	&"ult": {"anim": "m_air_vertical", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.25, 0.43], [0.45, 0.9], [9.0, 1.0]], "until": 1.1, "glow": 1.0},
}
const SKILL_MOTIONS := {   ## 옛 열쇠 자세(g1.3.53~111) — 지금은 안 씀, data/motions.json에 남김
	&"skill_q": "whirl", &"skill_w": "execute", &"skill_e": "upheaval", &"skill_r": "leap", &"ult": "rune_release",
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


var _clip: Dictionary = {}   ## 지금 틀고 있는 평타 동작(COMBO_CLIPS 한 칸)


## 평타 동작 박자: 지금 재생 위치에 맞는 속도로(맞힌 순간 멈춤은 CharacterModel이 따로).
func _tick_clip() -> void:
	if _clip.is_empty() or model.current != str(_clip["anim"]):
		return
	var pos := model.anim.current_animation_position
	if _clip.has("loop") and pos >= float(_clip["loop"][1]):
		pos = float(_clip["loop"][0]) + fmod(pos - float(_clip["loop"][0]), float(_clip["loop"][1]) - float(_clip["loop"][0]))
		model.anim.seek(pos, true)   # 회오리: 한 바퀴 구간을 되풀이
	model.set_anim_speed(clip_rate(_clip, pos))


func _drive_player(pl: Player) -> void:
	var act := int(pl.act)
	var new_act := act != _last_act
	match pl.act:
		Player.Act.ATTACK:
			# 새 타: 행동이 바뀌었거나, 타 번호가 바뀌었거나, 같은 번호로 다시 시작(act_t가 되감김)
			if new_act or pl.combo_i != _last_combo or pl.act_t < _last_act_t:
				var c: Dictionary = COMBO_CLIPS[clampi(pl.combo_i, 0, COMBO_CLIPS.size() - 1)]
				model.play_from(str(c["anim"]), float(c["from"]), clip_rate(c, float(c["from"])), 0.08)
				model.set_one_hand(bool(c["one_hand"]))
				_clip = c
			_tick_clip()
			model.set_speed(pl.cur_speed)
		Player.Act.SKILL:
			var sc: Dictionary = SKILL_CLIPS.get(pl.skill_key, SKILL_CLIPS[&"skill_w"])
			if new_act or pl.act_t < _last_act_t or _clip != sc:
				model.play_from(str(sc["anim"]), float(sc["from"]), clip_rate(sc, float(sc["from"])), 0.06)
				model.set_one_hand(bool(sc["one_hand"]))
				_clip = sc
				_dash_from = position
			_tick_clip()
			model.glow_req = float(sc.get("glow", 0.0)) * minf(pl.act_t / 0.4, 1.0)   # 들어 올리며 룬이 차오른다
			model.set_speed(pl.cur_speed)
		Player.Act.DASH:
			if new_act:
				_dash_from = position
				model.play_from(str(DASH_CLIP["anim"]), 0.0, clip_rate(DASH_CLIP, 0.0), 0.04)
				model.set_one_hand(true)
				_clip = DASH_CLIP
			_tick_clip()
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
			var rec := false
			var mn := model.motion_name
			if (mn in SKILL_MOTIONS.values() or mn == DASH_MOTION) and model.motion_left() > 0.0:
				rec = true
			if not _clip.is_empty() and model.current == str(_clip["anim"]) and model.anim.is_playing() \
					and model.anim.current_animation_position < float(_clip.get("until", 99.0)):
				rec = true   # 평타·대시 마무리(칼이 몸을 지나 내려오고 겨눔으로 — 작가 동작 끝까지)
				_tick_clip()   # 평타·스킬·대시 마무리(규칙의 행동이 먼저 끝나도 몸은 끝까지 내린다)
			if rec and pl.cur_speed < 0.25:
				pass   # 베기 마무리 동작을 끝까지(서 있을 때만 — 움직이면 바로 걷기로)
			else:
				model.locomote(pl.cur_speed, armed)
	if pl.act != Player.Act.ATTACK and pl.act != Player.Act.DASH and pl.act != Player.Act.SKILL and not (not _clip.is_empty() and model.current == str(_clip["anim"])):
		_clip = {}
	if pl.act != Player.Act.SKILL:
		model.glow_req = move_toward(model.glow_req, 0.0, 0.05)
	_last_act = act
	_last_combo = pl.combo_i
	_last_act_t = pl.act_t
