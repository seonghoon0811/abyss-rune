class_name EnemyView
extends Node3D
## 적 하나(룬 감염자 계열)를 그린다: 위치·방향 보간 + 상태(Enemy.State)에 맞는 동작 + 맞음 번쩍·커서 외곽 빛 +
## 머리 위 체력 막대 + 죽으면 잿빛 돌로 굳어 위에서부터 부서짐(컨셉: 피 대신 재·룬 조각).
## 규칙은 읽기만 한다. 동작 이름은 주인공 동작 묶음(sources.py ANIMS)의 z_* · hit_chest · death_*.

## 공격 동작: [이름, 타격 순간(초, 손 속도 최고), 길이(초)] — 공격 준비(windup)가 끝나는 순간에 타격 순간이 오도록 재생 속도를 맞춘다.
const ATTACK_ANIM := {
	"husk": ["z_scratch", 0.56, 1.8],
	"brute": ["z_scratch", 0.56, 1.8],
	"lunger": ["z_bite", 0.42, 1.5],
	"beast": ["beast_bite", 0.36, 0.83],
	# g1.3.61 적 집단: 사람(약탈자·노예상)은 칼 베기, 나머지는 몸 틀이 같은 옛 종류의 동작
	"raider": ["regular_a", 0.36, 0.9],
	"slaver": ["heavy_a", 0.5, 1.2],
	"thrall": ["z_scratch", 0.56, 1.8],
	"miner": ["z_scratch", 0.56, 1.8],
	"warden": ["z_scratch", 0.56, 1.8],
	"crawler": ["z_bite", 0.42, 1.5],
	"shardling": ["z_bite", 0.42, 1.5],
	"rift_brute": ["z_scratch", 0.56, 1.8],
	"rift_beast": ["beast_bite", 0.36, 0.83],
}
## 걸음 보폭(g1.3.219, 성훈 님 12-22 「몬스터가 걷는 모션도 없고 공중에도 붕~ 떠다니면서 이동해」): 동작 1배 빠르기에서
## 디딘 발이 몸 뒤로 가는 속도(m/s, 몸 배율 1). data/gait.json = tests/gait_audit.gd --write가 종류마다 발바닥 정점으로 잰 값
## {종류: [걷기, 뛰기]}. 화면은 이동 속도 ÷ (보폭 × 몸 배율)로 재생 빠르기를 정하고, 그 빠르기가 1에 가장 가까운 걸음을 고른다
## (전엔 사람 보폭을 몸 배율 없이 써서 큰 몸 보스가 뒷걸음질하듯 미끄러졌고, 들개는 다리가 속도의 1/4만 움직였다).
const GAIT_FILE := "res://data/gait.json"
const STRIDE_HUMAN := Vector2(0.98, 6.2)   ## 표에 없을 때 기본(사람 몸 walk·jog)
const STRIDE_GHOUL := Vector2(1.1, 3.9)    ## 감염자 몸 z_walk·z_run
const STRIDE_BEAST := Vector2(1.29, 6.4)   ## 여우 뼈대 z_walk·z_run
const WALK_RATE := Vector2(0.3, 2.4)       ## 걷기 재생 빠르기 범위
const TROT_RATE := Vector2(0.6, 2.6)       ## 속보(네발짐승 z_trot = 걷기 다리 대각선 짝)
const RUN_RATE := Vector2(0.45, 2.4)
const TROT_AT := 1.6      ## 속보(걷기 다리를 대각선 짝으로 바꾼 동작)가 가장 어울리는 재생 빠르기 — 걷기보다 빨리 돌려야 속보로 읽힌다
const TROT_BIAS := 0.1    ## 속보는 걷기·달리기보다 이만큼 덜 맞다고 친다(겹치는 속도에선 걷기·달리기가 먼저)
const GAIT_STICK := 0.12  ## 지금 걸음을 이만큼 더 맞다고 쳐서 경계 속도에서 걸음이 깜빡이지 않게
const FLY_RATE := Vector2(0.9, 1.6)   ## 나는 적 날갯짓·떠다님 빠르기(서 있으면 0.9, 뛰기 속도에 1.6)
static var _gait_tbl: Dictionary = {}
static var _gait_read := false
const FREEZE_OWN := 0.8       ## 제 몸으로 짠 쓰러짐(_fall)은 땅에 닿는 데까지 보여 주고 굳힌다(g1.3.854)
const FREEZE_AT := 0.62      ## 죽음 동작을 이 시간(초)에 멈추고 굳힌다(쓰러지는 도중). 제 마지막 몸짓이 있는 이는 _freeze_at
const PETRIFY_TIME := 0.35   ## 굳는 데 걸리는 시간(번쩍 → 잿빛)
const CRUMBLE_TIME := 1.1    ## 부서져 사라지는 시간
const BAR_W := 0.9
const STEP_ANIMS := {"b_stalk": 0, "z_walk": 0, "b_run_low": 1, "z_run": 1}   ## 기술 동안의 걸음 동작 → _stride 칸
const SHOW_DIST := 42.0      ## 이보다 멀면 그리지도 동작을 돌리지도 않는다

static var world_time := 0.0   ## 세계 시각(WorldView가 매 프레임 넣음 — 띄우기 포물선)
var enemy: Enemy
var _placed := false
var _follow := SpringFollow.new()   ## 화면에 그린 자리
var _bar_k := 1.0             ## 체력 막대가 보여 주는 값
const SOFT_POS := 0.06
const SOFT_YAW := 0.06
var model: CharacterModel
var scale_k := 1.0
var hover := 0.0              ## 커서가 올라가 있음(0~1, 화면이 부드럽게)
var hovered := false
var _flash := 0.0
var _hit_big := false         ## 방금 크게(치명타) 맞음
var _hit_n := 0               ## 맞은 횟수(움찔 동작 번갈기)
var _last_state := -1
var _dead_t := -1.0
var _petrified := false
var _death_anim := "death_a"
var _freeze_at := FREEZE_AT
var _bar: Node3D
var _bar_fill: MeshInstance3D
const NAMED_LIFT := 1.4   ## 이름 있는 사람의 옷과 살은 졸개보다 밝다: 어두운 들판에서 몸이 바닥과 갈리게(g1.3.557)
var _name: Label3D           ## 정예·네임드·보스만: 머리 위 이름(디아블로식 — 강한 적을 멀리서도 알아봄)
var _bark: Label3D = null    ## 네임드·보스 대사(g1.3.71): 이름 위 한 줄, 3.4초 뒤 사라짐
var _bark_t: float = 0.0
var _bark_len: float = 3.4   ## 이 대사가 떠 있는 시간(긴 말은 더 오래, g1.3.303)
var _bark_h: float = 0.0     ## 대사 전체 높이(m)
var _bark_w: float = 0.0     ## 대사 전체 너비(m)
const BARK_W := 540.0        ## 대사 한 줄 너비(글꼴 px) — 넘으면 띄어쓰기에서 줄을 바꾼다
const BARK_MAP := 0.33       ## 오른쪽 위 작은 지도가 차지하는 너비와(화면 높이 배)
const BARK_MAP_LOW := 0.4     ## 그 아래 끝
const BARK_TOP := 0.23       ## 화면 위 이만큼은 보스 체력 막대와 단계 이름 띠 자리: 대사가 넘어가면 그 아래로 내린다
var _fx: CombatFx
var _aura: MeshInstance3D     ## 정예 발밑의 룬 기운(g1.3.25)
var _body := "ghoul"          ## 몸 모델(g1.3.61)
var _human := false           ## 사람 걸음·서기 동작(약탈자·노예상)
## 순찰하는 몸(징발군, g1.3.434): cfg drill = 순찰할 때 걸음 무리. 모두 한 박자(DRILL_BEAT)로 딛는다
const DRILL_BEAT := 0.96
var _drill := PackedStringArray()
var _war := PackedStringArray()
var _war_stride := Vector2.ONE
var _quad := ""                  ## 제 걸음을 가진 네발짐승의 이름(BeastGait). 없으면 빈 글
var _own := ""                   ## 제 동작 이름의 앞머리
var _cue := ""                   ## 지금 하는 한 번짜리 몸짓(나팔·줄 세우기·룬 넣기)
var _cue_t := 0.0
var _loco := PackedStringArray(["z_idle", "z_walk", "z_run"])   ## 서기·걷기·뛰기 동작 이름(cfg "loco"로 바꿈)
var _stride := STRIDE_GHOUL   ## 걷기·뛰기 보폭(몸 배율 1, g1.3.219)
var _stride_trot := 0.0       ## 속보 보폭(몸 배율 1, 없으면 0)
var _trot := false            ## 속보 동작(z_trot)이 있는 네발짐승
var _gait := 0                ## 지금 걸음: 0 서기 · 1 걷기 · 2 속보 · 3 뛰기
var _step := 0.0              ## 이 개체가 걸음을 떼는 자리(0~1) — 무리가 발을 맞춰 걷지 않게(g1.3.250)
var _pivot_t := 0.0           ## 제자리에서 도느라 발을 옮기는 시간이 남음(초)
var _cfg: Dictionary = {}     ## 이 종류의 적 자료(balance enemies.<종류>)
var _beastly := false         ## 여우 뼈대 몸(밤짐승·들개·사냥개·우두머리·결정 포식자)
var _fly := 0.0               ## 나는 높이(g1.3.129 비행 역할) — 몸을 띄우고 땅에 그림자를 따로 그린다
var _shadow: MeshInstance3D
var _aura_ring: MeshInstance3D   ## 둘레 강화 몹(등불지기 망자)의 미치는 둘레 — 바닥에 옅은 식은 푸른 고리
var _blasted := false         ## 자폭으로 부서짐(굳지 않고 바로 흩어짐)
const BIG_BODY := 1.6          ## 이보다 큰 몸은 무거워 덜 기운다
const PIVOT_AT := 1.1          ## 라디안/초. 이보다 빨리 돌면 발을 옮긴다
const PIVOT_HOLD := 0.22
const PIVOT_TWO := 0.3         ## 도는 중심에서 발까지(m, 몸 배율 1)
const PIVOT_FOUR := 0.55
var _rune := -1.0             ## 켜진 룬이 차오른 높이(음수 = 꺼짐)
var _rune_power := 0.0
var _air := 0.0               ## 보스 도약 높이(화면, 규칙 air를 부드럽게)
var _move_n := -1             ## 동작을 건 기술 번호(g1.3.110)
var _anim_i := 0              ## 기술 동작 목록에서 다음에 걸 칸
var _groggy_t := 0.0
var _fires: Node3D = null      ## 머리 위 신호 불빛(g1.3.353)
var _note: Label3D            ## 띄어쓰기에서만 줄을 바꾼다(Label3D의 자동 줄 바꿈은 한글 낱말 가운데를 자른다).
func _wrap(text: String) -> String:
	var out := ""
	var line := ""
	for word in text.split(" "):
		var next := word if line == "" else line + " " + word
		if line != "" and _bark.font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _bark.font_size).x > BARK_W:
			out += line + "\n"
			line = word
		else:
			line = next
	return out + line


const BARK_GAP := 0.5     ## 대사와 머리 사이의 빈 높이(m)
const BARK_ASIDE := 0.75  ## 옆으로 비킬 때 몸 가운데에서 글까지(m, 몸 배율 1)


## 큰 적은 머리가 화면 위 끝에 닿아 대사가 잘렸다(g1.3.303 오르엔): 넘친 만큼 화면 아래로 내린다. 옆으로 넘치거나
## 작은 지도에 덮이면 그만큼 안쪽으로 당긴다(g1.3.312 묘역의 문지기). 돌려줌 = 내렸나.
func _keep_bark_in(cam_basis: Basis) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var top := _bark.global_position + cam_basis.y * _bark_h
	if cam.is_position_behind(top):
		return false
	var view := get_viewport().get_visible_rect().size
	var at := cam.unproject_position(top)
	var depth := (cam.global_position - top).dot(cam_basis.z)
	var per_px := 2.0 * depth * tan(deg_to_rad(cam.fov * 0.5)) / view.y   # 화면 1px = 몇 m
	var over := maxf(view.y * BARK_TOP - at.y, 0.0)
	_bark.global_position -= cam_basis.y * (over * per_px)
	var half := _bark_w * 0.5 / per_px
	# 이름 위 빈 곳보다 더 내려오면 글이 몸을 덮는다(g1.3.487): 그만큼 몸 옆으로 비켜난다
	var aside := smoothstep(BARK_GAP * 0.5, BARK_GAP * 1.5, over * per_px) * (_bark_w * 0.5 + BARK_ASIDE * scale_k)
	_bark.global_position -= cam_basis.x * aside
	at.x -= aside / per_px
	var right := view.x - (view.y * BARK_MAP if at.y + over < view.y * BARK_MAP_LOW else 12.0)
	var side := clampf(at.x, 12.0 + half, maxf(right - half, 12.0 + half)) - at.x
	_bark.global_position += cam_basis.x * (side * per_px)
	return over > 0.0


## 상태 알림(무력화·문짝이 박혔다, g1.3.231)
var _note_t := 0.0
var _drop_gate := false       ## 셋째 단계: 팔의 문짝을 내려놓음
var _trail: WeaponTrail       ## 쥔 무기가 지나간 자국(이름 있는 적)
var _relic_back := 0.0        ## 지닌 물건이 돌아올 때까지(초)
const AURA_SHADER: Shader = preload("res://src/view/shaders/rank_aura.gdshader")
const COLD_REACH: Shader = preload("res://src/view/shaders/cold_reach.gdshader")   ## 등불지기 망자의 식은 빛이 미치는 둘레
const NOISE_TEX: Texture2D = preload("res://assets/fx/trail_noise.png")
const TWIST_COL := Color(0.604, 0.353, 0.525)   ## 뒤틀린 룬 #9a5a86(아트 규칙 0-4)
var _wisps: CPUParticles3D    ## 네임드·보스: 발밑에서 피어오르는 검은 그을음 연기(g1.3.60)
var _sparks: CPUParticles3D   ## 네임드·보스: 몸 둘레를 떠도는 뒤틀린 룬 티끌
static var _wisp_mat: StandardMaterial3D
static var _spark_mat: StandardMaterial3D
static var _wisp_tex: GradientTexture2D


## 지닌 물건을 던지거나 굴리는 동안 몸에서 감춘다(g1.3.212).
func hide_relic(t: float) -> void:
	if model.relic == null:
		return
	model.relic.visible = false
	_relic_back = maxf(_relic_back, t)


func setup(e: Enemy, cfg: Dictionary, fx: CombatFx, outdoors := false) -> void:
	enemy = e
	_fx = fx
	_cfg = cfg
	scale_k = float(cfg.get("scale", 1.0))
	# 보스 전용 몸(g1.3.129, cfg boss_body)은 이미 제 크기 — 정예 몸을 보스로 쓸 때만 키운다
	if e.rank == "named" and e.named_id == "":
		scale_k *= float(cfg.get("named_scale", 1.12))
	elif e.rank == "boss" and not bool(cfg.get("boss_body", false)):
		scale_k *= 1.25
	model = CharacterModel.new()
	add_child(model)
	# g1.3.61: 몸 모델·색·뒤틀림·무기를 적 자료(balance enemies)에서 — 같은 몸 틀 × 집단 × 룬 변형으로 종류를 넓힌다
	# (세계관 v0.7 「룬 종류 무궁무진 → 크리처도 무궁무진」, 제작은 몸 틀 × 행동 역할 × 룬 변형)
	_body = str(cfg.get("body", "ghoul"))
	var beastly := (_body == "beast" or CharacterModel.BEAST_VARIANTS.has(_body))
	_beastly = beastly
	_human = str(cfg.get("anim", "")) == "human"
	# 서기·걷기·뛰기 동작(g1.3.178): 사람 몸 기본 = 칼 서기·걷기·조깅, 활 든 수비대 궁수 = 사냥꾼 활 서기·걷기·달리기(활을 붙든 상체)
	var lc: Array = cfg.get("loco", ["sword_idle", "walk", "jog"] if _human else ["z_idle", "z_walk", "z_run"])
	_loco = PackedStringArray([str(lc[0]), str(lc[1]), str(lc[2])])
	_stride = stride_for(e.kind, cfg, _body)
	# g1.3.405: gaits = 제 몸·제 무기로 짠 걸음 무리 이름(tools/anim/foe_clips.gd). 여럿이면 마리마다 다른 걸음
	var own: Array = cfg.get("gaits", [])
	if not own.is_empty():
		var g := str(own[posmod(e.id, own.size())])
		_loco = PackedStringArray([g + "_idle", g + "_walk", g + "_run"])
		_stride = Vector2(GiantClips.gait_speed(_loco[1]), GiantClips.gait_speed(_loco[2])) * float(cfg.get("gait_k", 1.0))   # gait_k = 다리 길이가 다른 몸의 보폭 배율
		_quad = g if BeastGait.has(g) else ""
		if _quad != "":   # 네발짐승은 받은 걸음의 보폭을 제 배율만큼 벌린다(g1.3.852)
			_stride = stride_for(e.kind, cfg, _body) * Vector2(BeastGait.reach(g, 0), BeastGait.reach(g, 1))
	_own = _loco[0].trim_suffix("_idle")
	_war = _loco
	_war_stride = _stride
	if cfg.has("drill"):
		var dg := str(cfg["drill"])
		_drill = PackedStringArray([dg + "_idle", dg + "_walk", _war[2]])
	_stride_trot = trot_stride_for(e.kind) * (BeastGait.reach(_quad, 0) if _quad != "" else 1.0)
	_fly = float(cfg.get("fly", 0.0))
	_step = fposmod(float(e.id) * 0.618, 1.0)
	var twisted := bool(cfg.get("twist", false))
	model.setup(false, _body)
	model.other_face(e.id if e.rank != "named" else hash(e.named_id))
	model.dress_as(str(cfg.get("who", "")))
	model.scale = Vector3.ONE * scale_k
	if e.rank in ["boss", "named"]:   # 떼 적은 예고가 짧아 굳을 틈이 없다
		model.brace(scale_k, 1.0 if e.id % 2 == 0 else -1.0)
	if model.has_move(_loco[0]):   # 무리가 한 박자로 숨 쉬지 않게
		model.play_from(_loco[0], _step * model.move_of(_loco[0]).length, 1.0, 0.0)
	_trot = model.has_move("z_trot") and _stride_trot > 0.0
	if cfg.has("build"):
		var bd: Dictionary = cfg["build"]
		model.set_build(bd)
		model.scale = Vector3(float(bd.get("wide", 1.0)), float(bd.get("tall", 1.0)), float(bd.get("wide", 1.0))) * scale_k
	var tint: Array = cfg.get("tint", [])
	var lift := NAMED_LIFT if e.rank == "named" and not beastly else 1.0
	var out := float(cfg.get("lift_out", 1.0)) if outdoors else 1.0   # 들판 땅은 지하보다 밝아 같은 몸이 묻힌다(tools/foe_lift.py, g1.3.823)
	model.tint_body((Color(float(tint[0]), float(tint[1]), float(tint[2])) if tint.size() == 3 else Color.WHITE) * Color(out, out, out), lift)
	if twisted and _body.begins_with("foe_rune_"):
		model.twist_crystals()
	if str(cfg.get("weapon", "")) == "blade" and str(cfg.get("held", "")) == "":
		model.hold_blade(0.62 if e.kind == "raider" else 0.75)
	# 종류마다 실루엣(g1.3.7): 거구 = 등에 솟은 룬 결정, 뛰어드는 자 = 마르고 길쭉하게(옆 폭 88%)
	if beastly:
		if not bool(cfg.get("own_shards", false)):
			model.add_beast_shards(twisted)
		else:
			var ec: Array = cfg.get("eye", [])
			model.add_beast_eyes(Color(float(ec[0]), float(ec[1]), float(ec[2])) if ec.size() == 3 else Color(0, 0, 0, 0),
					float(cfg.get("eye_size", 1.0)))
	elif bool(cfg.get("crystals", e.kind in ["brute", "rift_brute", "shardling"])) or \
			((e.rank == "named" or e.rank == "boss") and e.named_id == "" and not _human and _body == "ghoul"):
		model.add_rune_crystals(twisted)
	if _fly <= 0.0:
		model.plant_feet()
		if model.plant != null:
			model.plant.heavy = e.grand()
	if e.crew >= 0:
		model.add_tool(0.55)
	if str(cfg.get("relic", "")) != "":
		model.add_relic(str(cfg["relic"]), cfg.get("relic_fit", []))   # 네임드마다 지닌 물건(g1.3.210)
	if str(cfg.get("held", "")) != "":
		model.add_held(str(cfg["held"]))
		if model.held_pole != null:
			_trail = WeaponTrail.new()
			add_child(_trail)
			_trail.setup(model.held_pole, model.held_reach)
	if str(cfg.get("off", "")) != "":
		model.add_off(str(cfg["off"]))
	if str(cfg.get("cap", "")) != "":
		model.add_headgear(str(cfg["cap"]))
	if cfg.has("heart"):
		model.add_heart(cfg["heart"], e.rank == "named")
	if _fly > 0.0:
		_add_ground_shadow(float(cfg.get("radius", 0.4)) * 2.2)
	if not (cfg.get("aura", {}) as Dictionary).is_empty():
		_add_aura_ring(float((cfg["aura"] as Dictionary).get("r", 7.0)))
	# g1.3.202 늘 켜진 옅은 윤곽: 밤 들판의 어두운 짐승 무리가 한 덩어리로, 작은 기계·까마귀가 땅에 묻혀 안 보였다(게임 안 캡처).
	# cfg edge [r, g, b, 세기, 위쪽 빛(없어도 됨)], 없으면 짐승 몸(보스 빼고)은 잿불빛 0.3,
	# 이름 있는 적은 사람이든 짐승이든 윗빛까지(어두운 옷이 땅에 묻혀 몸짓이 안 읽혔다)
	var edge_def: Array = []
	if e.rank == "named":
		edge_def = [0.82, 0.74, 0.62, 0.26, 0.12]
		if _human:   # 쇠와 검은 가죽을 걸친 수비대·약탈단은 달빛에 더 묻힌다
			edge_def = [0.8, 0.78, 0.74, 0.3, 0.2]   # 테를 세게 두르면 잔 조각마다 흰 점선이 되어(557) 겉면을 밝히고 테는 줄였다
	elif beastly and e.rank != "boss":
		edge_def = [0.8, 0.7, 0.58, 0.3]
	var ed: Array = cfg.get("edge", edge_def)
	if ed.size() >= 4:
		model.set_edge(float(ed[3]), Color(float(ed[0]), float(ed[1]), float(ed[2])), float(ed[4]) if ed.size() > 4 else 0.0)
	if e.rank == "named":
		model.show_behind()
	if _body == "ghoul" and e.kind in ["lunger", "crawler", "shardling"]:
		model.scale = Vector3(0.88, 1.0, 0.88) * scale_k
		if not own.is_empty():
			_stride *= 0.88   # 폭이 준 만큼 보폭도 줄어든다
	# 등급 표식(g1.3.25, 아트 규칙 3-4-1 「보면 안다」): 정예 = 잿불빛 결정 왕관 + 몸 주위 오라,
	# 네임드·보스 = 뒤틀린 룬(자주) 왕관 + 룬 연기. 실루엣 크기 → 빛 개수·색 → 표식 순서로 읽힘
	var crown := not bool(cfg.get("no_crown", false))
	if e.rank == "elite":
		if crown:
			model.add_rune_crown(false)
		_add_aura(Color(0.74, 0.66, 0.54), 2.3, 0.34)   # 붉은 기는 공격 자리에만(g1.3.242)
	elif e.rank == "named" or e.rank == "boss":
		if crown and (e.tier == "" or e.tier == "mid"):   # 왕관 결정은 중간 보스부터 — 멀리서 등급이 읽히게
			model.add_rune_crown(true)
		# 발밑의 자줏빛 빛 고리는 뗐다(g1.3.864): 큰 몸을 떠 있어 보이게 하고 붉은 공격 자리와 헷갈렸다. 등급은 이름·왕관 결정·윗빛·룬 연기로 읽힌다
		if e.tier != "minor" and not (beastly and e.rank == "named"):   # 땅 위 짐승에게는 룬이 없다
			_add_twist_fx(e.rank == "boss" or e.tier == "mid")
	_death_anim = _own_clip("fall", "death_a" if e.id % 2 == 0 else "death_b")
	if _death_anim == _own + "_fall":   # 네발짐승은 다 넘어진 다음에 굳는다(g1.3.853)
		_freeze_at = FREEZE_OWN if _quad == "" else model.anim.get_animation(_death_anim).length
	if e.named_id != "" and model.has_move("la_" + e.named_id):   # 이름 있는 적은 마지막 말에 맞춘 제 몸짓을 끝까지 하고 굳는다(g1.3.784)
		_death_anim = "la_" + e.named_id
		_freeze_at = model.anim.get_animation(_death_anim).length
	if model.inert != null:
		model.inert.flow = true
	model.merge_parts(["Drall_Gate"])   # 문지기의 문은 내려놓으면 손에서 사라진다(drop_gate)
	_build_bar()


## 제 몸으로 짠 동작(걸음 무리 이름 + _hit·_reel·_fall·_rise, g1.3.409)이 있으면 그것, 없으면 모두가 같이 쓰는 동작.
func _own_clip(what: String, common: String) -> String:
	var own := _own + "_" + what
	return own if model.has_move(own) else common


## dist: 플레이어까지 거리(멀면 그리지 않음). cam_basis: 체력 막대를 카메라 쪽으로 돌리는 데 쓴다.
func render(alpha: float, delta: float, dist: float, cam_basis: Basis) -> void:
	if _relic_back > 0.0:
		_relic_back -= delta
		if _relic_back <= 0.0:
			model.relic.visible = true
	var e := enemy
	var near := dist < SHOW_DIST
	visible = near and not e.gone and (e.grand() or e.state != Enemy.State.DEAD or e.loose or _dead_t < PETRIFY_TIME + CRUMBLE_TIME + _freeze_at)
	model.anim.active = visible
	model.wake(visible)
	if not visible:
		_placed = false
		_unseen = _unseen + delta if e.gone else 0.0
		return
	if _unseen > 0.0:   # 하늘이나 땅속에 있던 동안 멈춰 있던 동작을 그만큼 흘린다(안 그러면 판정이 끝난 뒤에야 몸이 솟는다, g1.3.671)
		model.anim.advance(_unseen)
		_unseen = 0.0
	var p := e.interp_pos(alpha)
	_air = lerpf(_air, e.air, 1.0 - exp(-delta * 55.0)) if e.air != 0.0 or _air > 0.01 else 0.0
	# 규칙의 몸은 한 칸 만에 제 속도로 걷고 서고 밀린다 → 그림은 몇 프레임에 걸쳐 따라붙는다(g1.3.194). 멀리 옮겨지면(점멸·되살아남) 바로.
	if not _placed or Vector2(_follow.pos.x, _follow.pos.z).distance_squared_to(p) > 9.0:
		_placed = true
		_follow.snap(Vector3(p.x, 0.0, p.y))
		rotation.y = -e.interp_facing(alpha)
		model.inert.clear()
		if model.plant != null:
			model.plant.drop()
	else:
		var tau := 0.025 if e.state == Enemy.State.MOVE else SOFT_POS   # 보스 기술은 예고 장판과 자리가 맞아야 한다
		_follow.step(Vector3(p.x, 0.0, p.y), tau, delta)
		if e.state != Enemy.State.DEAD or e.loose:
			rotation.y = lerp_angle(rotation.y, -e.interp_facing(alpha), 1.0 - exp(-delta / _yaw_tau(e)))
	position = _follow.pos + Vector3(0.0, _launch_y(e) + _air + _fly_y(e) + _rise_y(e), 0.0)
	if _shadow != null:
		_shadow.global_position = Vector3(_follow.pos.x, 0.04, _follow.pos.z)
		_shadow.visible = e.state != Enemy.State.DEAD or e.loose
	if _aura_ring != null:
		_aura_ring.global_position = Vector3(_follow.pos.x, 0.1, _follow.pos.z)
		# g1.3.200: 싸울 때만 — 쉬는 무리까지 푸른 고리를 둘러 방마다 푸른 원이 겹쳤다
		_aura_ring.visible = not (e.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN])
	_drive_anim(delta)
	if model.plant != null:
		model.plant.goal = _plant_goal(e)
		_drive_lunge(e)
		_drive_thuds()
	if e.frozen_t > 0.0 and e.state != Enemy.State.DEAD:   # 얼음(룬 변화 서리, g1.3.202): 언 동안 몸이 그 자세로 굳음
		model.hitstop(0.1)
		model.anim.speed_scale = 0.0
	if _aura != null:
		_aura.visible = e.state != Enemy.State.DEAD
	if _wisps != null:
		var alive := e.state != Enemy.State.DEAD
		_wisps.emitting = alive
		_sparks.emitting = alive
	_flash = maxf(_flash - delta * 7.0, 0.0)
	hover = move_toward(hover, 1.0 if hovered and e.targetable() else 0.0, delta * 8.0)
	if not _petrified:
		_render_rune(delta)
	_update_bar(cam_basis, delta)


## 땅에서 일어남(큰 무리, g1.3.227): 땅 밑에서 제 높이로 올라온다.
func _rise_y(e: Enemy) -> float:
	if e.state != Enemy.State.RISE:
		return 0.0
	var f := clampf(e.state_t / maxf(e.rise_time, 0.05), 0.0, 1.0)
	return -e.height * scale_k * 0.85 * pow(1.0 - f, 1.6)


## 켜진 룬(g1.3.226): 준비 동작 동안 발에서 머리로 빛이 차오르고, 치는 순간 꺼진다. 맞아 끊기면 잠깐 사그라진다.
func _render_rune(delta: float) -> void:
	var e := enemy
	if e.turns and e.state == Enemy.State.WINDUP:
		_rune = clampf(e.state_t / maxf(e.windup, 0.05), 0.0, 1.0)
		_rune_power = move_toward(_rune_power, 1.0 + 0.5 * smoothstep(0.8, 1.0, _rune), delta * 8.0)
	else:
		_rune_power = move_toward(_rune_power, 0.0, delta * 4.0)
		if _rune_power <= 0.0:
			_rune = -1.0
	# 우두머리는 싸우는 내내 커서가 올라가 있고 계속 맞는다: 보통 적만큼 빛나면 몸빛이 다 날아가 아이보리 덩어리로 보였다(g1.3.474, 이름 있는 적은 554)
	model.set_overlay(_flash, hover * (0.22 if e.grand() else 0.34 if e.rank == "named" else 1.0), _rune, _rune_power, e.height * float(_cfg.get("scale", 1.0)))


## 띄우기(대지 가르기·룬 해방, g1.3.53): 맞은 순간부터 포물선으로 떴다 떨어진다(규칙의 묶임 시간 안).
func _launch_y(e: Enemy) -> float:
	if e.launch_t < 0.0 or e.launch_h <= 0.0:
		return 0.0
	var dur := 0.3 + sqrt(e.launch_h) * 0.32
	var f := (world_time - e.launch_t) / dur
	if f >= 1.0 or f < 0.0:
		return 0.0
	return e.launch_h * 4.0 * f * (1.0 - f)


## dir = 맞아 밀리는 쪽(세계 바닥). 막지 못한 몸은 맞은 쪽 반대로 꺾인다 — 연달아 맞거나 버티는(보스) 몸도 매번 반응(g1.3.195).
func on_hit(crit: bool, died: bool, dir := Vector2.ZERO) -> void:
	if dir != Vector2.ZERO and not died:
		model.flinch(dir, (0.25 if enemy.rank == "boss" else 0.45) * (1.6 if crit else 1.0))
		_hit_big = crit
	_flash = (1.0 if not crit else 1.3) * (0.13 if enemy.grand() else 0.32 if enemy.rank == "boss" else 0.42)   # 온몸이 하얗게 날아가 동작이 안 보였다(거인 g1.3.241 · 나머지 g1.3.478: 여러 번 맞는 기술 앞에서 무리가 통째로 흰 그림자였다)
	if enemy.grand() and not died:   # 거인은 칼에 멈추지 않는다: 무게는 제가 칠 때 싣는다(BlowFx)
		return
	if enemy.manner != null and enemy.state == Enemy.State.MOVE and not died:   # 이름 있는 적의 기술은 연달아 맞아도 판정과 함께 간다(g1.3.639)
		return
	model.hitstop(0.09 if crit or died else 0.06)


## 몸으로 알리는 예고(g1.3.232): 때리기까지 t초 동안 눈이 부릅떠지고, 닿기 직전에 번쩍인다.
func tell(t: float, big := 1.7) -> void:
	_tell_t = t
	_tell_len = maxf(t, 0.01)
	_tell_big = big


func _tick_tell(delta: float) -> void:
	_sink = move_toward(_sink, 0.86 if enemy.veil else 0.0, delta * (2.6 if enemy.veil else 5.0))
	if absf(_sink - _sunk) > 0.004:
		_sunk = _sink
		model.sink(_sink)
	if _tell_t <= 0.0 and _sink <= 0.0 and _glared:
		_glared = false
		model.glare(1.0)
	if _tell_t > 0.0 or _sink > 0.0:
		_glared = true
		_tell_t = maxf(_tell_t - delta, 0.0)
		var f := 1.0 - _tell_t / _tell_len if _tell_t > 0.0 else 0.0
		model.glare(1.0 + (_tell_big - 1.0) * smoothstep(0.0, 0.35, f) + 0.7 * smoothstep(0.8, 1.0, f) + 0.5 * _sink)


var _tell_t := 0.0
var _tell_len := 1.0
var _tell_big := 1.7
var _glared := false
var _sink := 0.0
var _unseen := 0.0                       ## 자리에 없던(Enemy.gone) 초
var _sunk := 0.0


## 발밑 그림자 진하기: 죽어 부서지는 동안 같이 옅어진다.
func shadow_fade() -> float:
	if enemy.state != Enemy.State.DEAD:
		return 1.0
	return 1.0 - smoothstep(_freeze_at + PETRIFY_TIME, _freeze_at + PETRIFY_TIME + CRUMBLE_TIME, _dead_t)


## 네발 몸은 앞뒤 두 군데로 나눠 그린다(둥근 그림자 하나면 몸 가운데만 닿은 듯 보인다).
func shadow_along() -> Vector2:
	if not _beastly:
		return Vector2.ZERO
	return Vector2(global_basis.x.x, global_basis.x.z).normalized() * enemy.radius * 0.8


func _drive_anim(delta: float) -> void:
	if _beastly and enemy.state != Enemy.State.DEAD:
		_tick_tell(delta)
	var e := enemy
	if _trail != null:
		_trail.tick(delta, e.state == Enemy.State.MOVE and e.swinging())
	var st := int(e.state)
	var entered := st != _last_state
	_last_state = st
	if e.state != Enemy.State.GROGGY:
		model.position.x = 0.0
	if not _drill.is_empty():
		_pick_stance()
	model.foe_gait = 0.0
	model.set_speed(0.0)
	var busy := e.state in [Enemy.State.WINDUP, Enemy.State.RECOVER, Enemy.State.MOVE]
	if model.heave != null:   # 치기 전에 한 자세로 멈춘 동안 힘을 모은다(g1.3.979)
		model.heave.strain = 1.0 if busy else 0.0
	if model.lean != null:   # 겨누고 버티는 자세가 석상처럼 굳지 않게(g1.3.401)
		model.lean.strain = move_toward(model.lean.strain, 1.0 if busy else 0.0, delta * 4.0)
		model.lean.strain_t = world_time + float(e.id) * 0.37
		if model.physique != null:
			model.physique.strike = model.lean.strain
	match e.state:
		_ when e.duty == "cower" and e.state != Enemy.State.DEAD:   # 담이 우는 소리에 엎드린다(외성 보루)
			model.play("crouch" if not _beastly else _own_clip("pant", "b_pant"), 0.2, 1.0)
		Enemy.State.IDLE, Enemy.State.CHASE when _cue_t > 0.0:
			_cue_t -= delta
		Enemy.State.IDLE when e.crew >= 0:
			_drive_crew(e, entered)
		Enemy.State.IDLE, Enemy.State.CHASE, Enemy.State.RETURN when e.manner != null:
			_drive_manner(e)
		Enemy.State.IDLE, Enemy.State.CHASE, Enemy.State.RETURN:
			# g1.3.219: 쉬는 상태도 배회·앞 개체 따라가기로 실제로 움직인다(전엔 늘 서기 동작 → 선 채 미끄러짐)
			_drive_loco(e.speed_now)
		Enemy.State.WINDUP:
			if entered:
				var a: Array = _attack_anim()
				var peak := float(a[1])
				# 준비 시간 안에 타격 순간까지: 앞부분을 조금 건너뛰어 너무 느리지 않게(최소 0.4배 속도 — g1.3.216 준비가 길어져 타격 순간과 어긋나지 않게)
				var speed := clampf(peak / maxf(e.windup, 0.05), 0.4, 2.2)
				var offset := maxf(peak - e.windup * speed, 0.0)
				model.play_from(str(a[0]), offset, speed, 0.1)
				if e.blast_r > 0.0:
					# 자폭(g1.3.129, 아트 규칙 3-3 「부풀며 깜빡임 + 예고 원」): 둘레 원을 적 색으로
					_fx.telegraph(e.id, Vector3(position.x, 0.0, position.z), e.attack_dir, e.blast_r, 360.0, e.windup)
				elif e.rank == "named" or e.rank == "boss":
					_fx.telegraph(e.id, position, e.attack_dir, e.reach + e.radius + 0.25, e.arc, e.windup)
			if e.blast_r > 0.0:
				var f := clampf(e.state_t / maxf(e.windup, 0.05), 0.0, 1.0)
				model.scale = Vector3.ONE * scale_k * (1.0 + 0.28 * f * f)
				_flash = maxf(_flash, 0.5 + 0.5 * sin(e.state_t * (10.0 + 26.0 * f)))
		Enemy.State.RECOVER:
			if entered:
				var a: Array = _attack_anim()
				var rest := float(a[2]) - float(a[1])
				if a.size() > 3 and model.has_move(str(a[3])):   # 닿은 뒤가 다른 동작(활: 당김 → 놓음)
					model.play_from(str(a[3]), 0.0, 1.0, 0.05)
				else:
					model.play(str(a[0]), 0.1, clampf(rest / maxf(e.recover, 0.1), 0.8, 2.4))
			elif not model.anim.is_playing():   # 거두는 동작이 먼저 끝나면 마지막 자세로 굳지 않고 제 서기로
				model.play(_loco[0], 0.25)
		Enemy.State.RISE:
			if entered:
				var up := _own_clip("rise", "z_spawn")
				if model.has_move(up):
					model.play_from(up, 0.0, clampf(model.move_of(up).length / maxf(e.rise_time, 0.2), 0.8, 3.0), 0.0)
				else:
					model.play(_loco[0], 0.0)
		Enemy.State.MOVE:
			_drive_move(e, delta)
		Enemy.State.GROGGY:
			if e.daze_why == "down":   # 쓰러지지 않는 이가 멈춰 섰다(공방의 제7호)
				if entered:
					model.play(e.manner.loco(e) + "_off", 0.2)
				return
			if e.daze_why == "relay":   # 교대: 휘청이지 않고 문짝을 내리고 선다(g1.3.231)
				if entered:
					model.play("crouch", 0.45, 0.6)
				return
			if e.daze_why == "bell":   # 묘소의 종: 고개를 숙이고 멈춰 선다(g1.3.336)
				if entered:
					model.play("crouch" if not _beastly else _own_clip("pant", "b_pant"), 0.3, 0.5)
				return
			if e.daze_why == "wedge":   # 담에 박힌 문짝을 빼느라 버틴다
				if entered:
					model.play_from("sword_dash", 0.5, 0.05, 0.05)
				_groggy_t += delta
				model.position.x = sin(_groggy_t * 34.0) * 0.035
				return
			if e.manner != null and (e.daze_why in ["jam", "crash", "recount", "choke"] or (e.manner.cfg.get("clips", {}) as Dictionary).has(e.daze_why)):   # 까닭이 있는 틈은 제 몸짓으로: 일감이 빠져 덜컹거린다 · 기둥을 들이받고 휘청인다 · 부품을 들여다본다
				if entered:
					model.play_from(e.manner.clip(e.daze_why), 0.0, 1.0, 0.08)
				return
			if e.manner != null:   # 몸가짐이 있는 보스: 한 걸음 휘청이고 제 버릇대로 무릎을 꿇는다
				if entered:
					model.play_from(e.manner.clip("fall"), 0.0, 1.0, 0.1)
					_groggy_t = 0.0
				_groggy_t += delta
				if _groggy_t > 1.08:
					model.play(e.manner.clip("kneel"), 0.15, 1.0)
				return
			# 무력화(g1.3.110): 크게 휘청였다가 무릎 꿇고 버팀(로아 무력화) — 머리 위에 「무력화」
			if entered:
				model.restart(_own_clip("reel", "knockback" if not _beastly else _own_clip("hit", "hit_chest")), 0.06, 1.0)
				_groggy_t = 0.0
			_groggy_t += delta
			if _groggy_t > 0.7:
				model.play("crouch" if not _beastly else _own_clip("pant", "b_pant"), 0.25, 1.0)
		Enemy.State.HURT:
			if entered:
				# 늘 같은 움찔이 되풀이되지 않게: 크게 맞으면 휘청, 아니면 가슴·머리를 번갈아, 빠르기도 조금씩 다르게
				_hit_n += 1
				var hs := 1.4 + 0.1 * float((enemy.id + _hit_n * 2) % 4)
				if e.swarm and e.hits_taken == 0:
					model.restart(_own_clip("rise", "z_spawn"), 0.0, 1.6)   # 재 떼가 바닥에서 몸을 일으킴(g1.3.211)
				elif _hit_big and (not _beastly or model.has_move(_own + "_reel")):
					model.restart(_own_clip("reel", "knockback"), 0.06, 1.5)
				else:
					model.restart(_own_clip("hit", "hit_head" if (enemy.id + _hit_n) % 2 == 0 and not _beastly else "hit_chest"), 0.06, hs)
				_hit_big = false
				_fx.cancel_telegraph(e.id)
		Enemy.State.DEAD:
			_drive_death(entered, delta)


## 벽의 일꾼(g1.3.243): 벽을 캐다가, 감독이 내리치면 돌아서 따라 내리친다(판정 1.2초 뒤). 감독이 혼자 남으면 손을 놓고 그를 본다.
const CREW_CLIP := "m_chop_wood"
const CREW_PEAK := 0.62         ## 동작에서 내리찍는 때(초)
var _crew_n := 0


func _drive_crew(e: Enemy, entered: bool) -> void:
	if e.crew_quiet:
		model.play("idle", 0.5)
	elif e.crew_n != _crew_n:
		_crew_n = e.crew_n
		model.play_from(CREW_CLIP, 0.0, CREW_PEAK / 1.2, 0.15)
	elif e.crew_t <= 0.0 and (entered or not model.anim.is_playing() or model.anim.current_animation != CREW_CLIP):
		model.play_from(CREW_CLIP, 0.0, 0.62 + 0.07 * float(e.id % 4), 0.25)   # 저마다 다른 박자로 캔다


## 몸가짐이 있는 보스(g1.3.241, BossManner): 상대를 본 채 앞·옆·뒤로 걷고, 쉬는 틈에는 제 몸짓을 한다.
## 걸음 동작마다 1배일 때 빠르기(m/s, 몸 배율 1)는 굽는 도구가 적어 둔다(giant_clips.gd: stride ÷ t).
var _gest_n := 0
var _gest_t := 0.0


func _drive_manner(e: Enemy) -> void:
	var m := e.manner
	var kit := m.loco(e)
	if e.state == Enemy.State.IDLE:
		if e.ended and model.has_move(kit + "_off"):
			model.play(kit + "_off", 1.2)
			return
		model.play(kit + "_wait" if model.has_move(kit + "_wait") else kit + "_idle", 0.3)
		_gest_n = m.gest_n
		return
	if m.gest_n != _gest_n:
		_gest_n = m.gest_n
		if model.has_move(m.gest):
			model.play_from(m.gest, 0.0, 1.0, 0.18)
			_gest_t = model.move_of(m.gest).length
	_gest_t -= get_process_delta_time()
	var v := e.speed_now
	if _gest_t > 0.05 and (m.reeling() or v < 0.3):
		return
	_gest_t = 0.0
	if v < 0.15:
		model.play(kit + "_idle", 0.3)
		return
	var a := angle_difference(e.facing, m.vel.angle())
	model.foe_gait = 1.3
	model.set_speed(v * maxf(cos(a), 0.0))   # 옆이나 뒤로 갈 때는 앞으로 숙이지 않는다
	var nm := kit + "_walk"
	if absf(a) > 2.2:
		nm = kit + "_back"
	elif absf(a) > 0.85:
		nm = kit + ("_side_r" if a > 0.0 else "_side_l")   # 게임 각은 시계 방향이 +(y가 아래)
	else:   # 걷는 동작을 너무 빨리 돌려야 하면 뛴다(전엔 초속 3.2m까지 걷기를 끌어 써서 발이 미끄러졌다)
		var run := m.clip("run")
		var r := v / scale_k
		if absf(log(r / GiantClips.gait_speed(run))) < absf(log(r / GiantClips.gait_speed(nm))) - 0.15:
			nm = run
	model.play(nm, 0.22, clampf(v / (GiantClips.gait_speed(nm) * scale_k), 0.55, 1.8))


## 걸음 고르기(g1.3.219): 걸음마다 재생 빠르기 = v ÷ (그 걸음 보폭 × 몸 배율) — |ln 빠르기|가 가장 작은 걸음
## (= 동작 1배에 가장 가까워 디딘 발이 덜 미끄러지는 걸음)을 고른다. 나는 적은 보폭 대신 속도에 맞춘 날갯짓.
## 한 번짜리 몸짓을 시작한다(foe_cue). 빈 이름 = 그만둔다.
func cue(what: String, t: float) -> void:
	_cue_t = 0.0
	var nm := _own + "_" + what
	if what == "" or not model.has_move(nm):
		return
	_cue = nm
	_cue_t = t
	model.play_from(nm, 0.0, model.anim.get_animation(nm).length / maxf(t, 0.1), 0.12)


## 순찰 걸음과 싸움 걸음을 바꾼다.
func _pick_stance() -> void:
	var want := _drill if enemy.stance == "drill" else _war
	if want == _loco:
		return
	_loco = want
	_stride = _war_stride if want == _war else Vector2(GiantClips.gait_speed(want[1]), _war_stride.y)


func _drive_loco(v: float) -> void:
	if _fly > 0.0:
		var f := clampf(v / maxf(enemy.run_speed, 0.5), 0.0, 1.0)
		model.play(_loco[0] if v < 0.15 else _loco[2] if f > 0.6 else _loco[1], 0.25, lerpf(FLY_RATE.x, FLY_RATE.y, f))
		return
	model.foe_gait = CharacterModel.FOE_LEAN if scale_k < BIG_BODY else 1.3
	model.set_speed(v)
	var was := _gait > 0
	if enemy.stance == "drill" and not _drill.is_empty() and v >= 0.15 and v < 2.6:   # 발을 맞춘다: 빠르기가 조금 달라도 박자는 하나
		var fresh := model.current != _loco[1]
		_gait = 1
		_pivot_t = 0.0
		model.play(_loco[1], 0.22, 1.0)
		if fresh:
			model.anim.seek(fposmod(world_time, DRILL_BEAT), true)
		return
	if v < 0.15:
		_gait = 0
		_drive_pivot(was)
		return
	_pivot_t = 0.0
	var rw := v / maxf(_stride.x * scale_k, 0.01)
	var rr := v / maxf(_stride.y * scale_k, 0.01)
	var rt := v / maxf(_stride_trot * scale_k, 0.01)
	var cost: Array[float] = [INF, absf(log(rw)), INF, absf(log(rr))]
	if _trot:
		cost[2] = absf(log(rt / TROT_AT)) + TROT_BIAS
	if was:
		cost[_gait] -= GAIT_STICK
	var g := 1
	for i: int in [2, 3]:
		if cost[i] < cost[g]:
			g = i
	_gait = g
	match g:
		1:
			model.play_gait(_loco[1], 0.2, clampf(rw, WALK_RATE.x, WALK_RATE.y), _step, was)
		2:
			model.play_gait("z_trot" if _quad == "" else _quad + "_trot", 0.18, clampf(rt, TROT_RATE.x, TROT_RATE.y), _step, was)
		_:
			model.play_gait(_loco[2], 0.18, clampf(rr, RUN_RATE.x, RUN_RATE.y), _step, was)


## 몸이 도는 박자(g1.3.403): 큰 몸은 두 발로 버틸 때 느리게, 발을 옮기는 동안 성큼 돈다. 기술 중에는 예고 장판과 어긋나지 않게 바로.
func _yaw_tau(e: Enemy) -> float:
	if e.manner == null or e.state != Enemy.State.CHASE or model.plant == null or model.plant.gait:
		return SOFT_YAW
	return SOFT_YAW if model.plant.stepping() else SOFT_YAW * (9.0 if model.plant.heavy else 4.0)


## 기술의 내딛기에 발을 맞춘다(g1.3.403): 짧으면 그만큼 한 걸음, 길면 달음질. 전엔 두 발이 선 채 몸만 밀려 나갔다.
var _lunge_at := -1.0


func _drive_lunge(e: Enemy) -> void:
	var lg := e.lunge_now(e.state_t / maxf(e.tempo, 0.01)) if e.state == Enemy.State.MOVE and e.air <= 0.0 else []
	model.plant.run = Vector3.ZERO
	var st := e.path_now(e.state_t / maxf(e.tempo, 0.01)) if e.state == Enemy.State.MOVE and e.air <= 0.0 else {}
	if not st.is_empty():
		_drive_path(e, st)
		return
	if lg.is_empty():
		_lunge_at = -1.0
		return
	var way := Vector3(e.attack_dir.x, 0.0, e.attack_dir.y)
	if float(lg[2]) >= Enemy.LUNGE_RUN:
		model.plant.run = way * maxf(e.speed_now, 1.0)
	elif _lunge_at != float(lg[0]):
		_lunge_at = float(lg[0])
		model.plant.stride(way * float(lg[2]), (float(lg[1]) - e.state_t / maxf(e.tempo, 0.01)) * e.tempo)


## 기술 속 발놀림(Enemy.path_now): 한 걸음 길이(몸 배율만큼)면 한 발 크게, 더 길거나 빠르면 달음질.
func _drive_path(e: Enemy, st: Dictionary) -> void:
	var d: Vector2 = (st["to"] as Vector2) - (st["from"] as Vector2)
	if d.length() < 0.15:
		return
	var way := Vector3(d.x, 0.0, d.y)
	if d.length() >= Enemy.LUNGE_RUN * maxf(scale_k, 1.0) or (d.length() >= 2.0 and scale_k < 1.3):
		model.plant.run = way.normalized() * maxf(e.speed_now, 1.0)
	elif _lunge_at != float(st["a"]):
		_lunge_at = float(st["a"])
		model.plant.stride(way, (float(st["b"]) - e.state_t / maxf(e.tempo, 0.01)) * e.tempo)


## 큰 보스가 발을 내려놓은 자리에 먼지(g1.3.404): 옷자락에 발이 가려도 딛는 것이 보이게.
func _drive_thuds() -> void:
	if model.plant.thuds.is_empty():
		return
	if _fx != null and _fx.impact != null and visible:
		for at: Vector3 in model.plant.thuds:
			_fx.impact.dust(Vector3(at.x, 0.05, at.z), 5, 0.35 * scale_k, 1.7, 0.75, 0.4)
	model.plant.thuds.clear()


## 디딘 발을 땅에 붙이는 때(g1.3.403, FootPlant): 제 발걸음이 있는 걷기·뛰기, 뜬 몸, 땅에서 솟거나 쓰러지는 몸은 뺀다.
func _plant_goal(e: Enemy) -> float:
	if e.state in [Enemy.State.DEAD, Enemy.State.RISE] or absf(position.y) > 0.05:
		return 0.0
	model.plant.gait = e.state in [Enemy.State.IDLE, Enemy.State.CHASE, Enemy.State.RETURN] and e.speed_now >= 0.15
	if model.plant.gait and e.manner == null and e.rank == "normal" and absf(model.turn_rate()) < 0.6:   # 곧게 걷는 졸개는 동작의 발걸음이 이미 맞다(값을 아낀다)
		return 0.0
	return 1.0


## 제자리에서 돌 때: 디딘 발을 붙이는 뼈 보정(FootPlant)이 한 발씩 옮겨 딛게 한다. 그것이 없는 몸은 제자리걸음으로(g1.3.250).
func _drive_pivot(was: bool) -> void:
	if model.plant != null:
		model.play_gait(_loco[0], 0.25, 1.0, _step, false)
		return
	var w := absf(model.turn_rate())
	_pivot_t = PIVOT_HOLD if w > PIVOT_AT else _pivot_t - get_process_delta_time()
	if _pivot_t <= 0.0:
		model.play_gait(_loco[0], 0.25, 1.0, _step, false)
		return
	var foot := w * (PIVOT_FOUR if _beastly else PIVOT_TWO)
	model.play_gait(_loco[1], 0.2, clampf(foot / maxf(_stride.x, 0.01), 0.55, 1.3), _step, was)


## 속보 보폭(몸 배율 1): data/gait.json의 세 번째 값(속보 동작이 있는 네발짐승만), 없으면 0.
static func trot_stride_for(kind: String) -> float:
	var g: Variant = _gait_tbl.get(kind, null)
	if g is Array and (g as Array).size() >= 3:
		return float(g[2])
	return 0.0


## 종류의 보폭(몸 배율 1): data/gait.json(잰 값) → balance enemies.<종류>.stride → 몸 틀 기본값.
static func stride_for(kind: String, cfg: Dictionary, body: String) -> Vector2:
	if not _gait_read:
		_gait_read = true
		if FileAccess.file_exists(GAIT_FILE):
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(GAIT_FILE))
			if j is Dictionary:
				_gait_tbl = j
	var g: Variant = _gait_tbl.get(kind, cfg.get("stride", null))
	if g is Array and (g as Array).size() >= 2 and float(g[0]) > 0.0 and float(g[1]) > 0.0:
		return Vector2(float(g[0]), float(g[1]))
	if str(cfg.get("anim", "")) == "human":
		return STRIDE_HUMAN
	if body == "beast" or CharacterModel.BEAST_VARIANTS.has(body):
		return STRIDE_BEAST
	return STRIDE_GHOUL


## 보스·네임드 기술 동작(g1.3.110): balance boss.moves.<기술>.anim(사람 몸)·anim_claw(감염자 몸) = [[시작, 동작, 빠르기, 처음 자리]].
## 처음 자리 -1 = 같은 동작을 이어서 빠르기만 바꿈 → '들어 올려 멈칫(0.08배) → 확 내려침' 같은 준비 버팀을 가져온 동작으로 만든다.
## 시간은 규칙 기술 시간 ÷ tempo(2단계는 빨라짐).
var _sync_at := 0.0                    ## 기술 동작이 지금 있어야 할 자리(초). 멈춤이 없었다면 재생기가 와 있을 곳
var _sync_sp := 0.0                    ## 그 동작의 제 빠르기

const SYNC_LAG := 0.025                ## 이보다 늦으면 따라잡는다(초)
const SYNC_GAIN := 7.0


## 기술 동작을 판정 시계에 묶는다(g1.3.473). 맞을 때마다 몸이 0.06초씩 멈추고 그만큼 늦은 채로 갔더니, 연달아 맞는 보스는
## 판정이 지나간 뒤에야 느릿느릿 팔을 휘둘렀다. 늦은 만큼 빨리 돌려 곧 제자리로 온다.
func _keep_time(delta: float) -> void:
	_sync_at += delta * _sync_sp
	if _sync_sp <= 0.0 or not model.anim.is_playing():
		return
	var lag := _sync_at - model.anim.current_animation_position
	model.set_anim_speed(_sync_sp * (1.0 + clampf((lag - SYNC_LAG) * SYNC_GAIN, 0.0, 1.6)))


func _drive_move(e: Enemy, delta: float) -> void:
	if e.move_n != _move_n:
		_move_n = e.move_n
		_anim_i = 0
	var list: Array = e.move.get("anim" if _human else "anim_claw", e.move.get("anim", []))
	var t := e.state_t / maxf(e.tempo, 0.01)
	while _anim_i < list.size() and t >= float(list[_anim_i][0]):
		var a: Array = list[_anim_i]
		var nm := str(a[1])
		var sp := float(a[2]) / maxf(e.tempo, 0.01)
		if not model.has_move(nm):
			# 제 뼈대 몸(균열의 어미·결정 포식자 등)엔 사람·감염자 동작 이름이 없다 → 그 몸의 공격 동작으로(멈춰 선 채 기술이 나가지 않게)
			nm = str(_attack_anim()[0])
		_sync_sp = sp
		if float(a[3]) < 0.0 and model.current == nm:
			model.set_anim_speed(sp)
		else:
			_sync_at = maxf(float(a[3]), 0.0)
			model.play_from(nm, maxf(float(a[3]), 0.0), sp, 0.08)
			model.current = nm if _beastly else model.current
		_anim_i += 1
	_keep_time(delta)
	if _anim_i >= list.size() and e.air <= 0.0 and not model.anim.is_playing():
		model.play(_loco[0] if e.manner == null else e.manner.loco(e) + "_idle", 0.25)   # 동작이 기술보다 먼저 끝남 → 제 서기로
	if _beastly and e.speed_now > 0.1 and STEP_ANIMS.has(model.current):   # 돌며 걷는 발은 실제 빠르기에 맞춘다
		model.set_anim_speed(clampf(e.speed_now / (_stride[int(STEP_ANIMS[model.current])] * scale_k), 0.6, 2.2))


## 사슬이 끊긴 사람(g1.3.292): 재로 굳지 않는다. 무릎이 꺾였다가 일어나 달아난다.
func _drive_loose(entered: bool) -> void:
	if entered:
		_fx.cancel_telegraph(enemy.id)
		model.restart("knockback", 0.06, 1.3)
		_bar.visible = false
	elif enemy.dead_t < Enemy.LOOSE_KNEEL and enemy.dead_t > 0.45:
		model.play("crouch", 0.3, 1.0)
	elif enemy.dead_t >= Enemy.LOOSE_KNEEL:
		_drive_loco(enemy.speed_now)


## 죽음: 쓰러지기 시작 → _freeze_at에 멈추며 잿빛 돌로 굳음 → 위에서부터 부서져 재가 흩날림.
func _drive_death(entered: bool, delta: float) -> void:
	if enemy.loose:
		_drive_loose(entered)
		return
	if entered and (enemy.blast_r > 0.0 or enemy.swarm) and not _blasted:   # 재 떼는 베인 자리에서 바로 재로 흩어진다(g1.3.211)
		_blasted = true
		_dead_t = _freeze_at + PETRIFY_TIME   # 굳는 단계를 건너뛰고 바로 흩어짐
		_petrified = true
		_fx.cancel_telegraph(enemy.id)
		model.anim.pause()
		model.petrify(global_position.y - 0.1, global_position.y + enemy.height * scale_k * 0.95)
		_bar.visible = false
		return
	if entered:
		_dead_t = 0.0
		_fx.cancel_telegraph(enemy.id)
		var slow := enemy.grand() or _freeze_at > FREEZE_OWN   # 끝까지 보여 주는 몸짓은 제 빠르기로
		model.restart(enemy.manner.clip("end") if enemy.grand() else _death_anim, 0.25 if enemy.grand() else 0.14 if slow else 0.06, 1.0 if slow else 1.2)
		_bar.visible = false
		return
	_dead_t += delta
	if enemy.kept:   # 추출병이 일으킬 수 있는 몸: 굳지 않고 누워 있다
		_dead_t = minf(_dead_t, _freeze_at - 0.01)
		return
	if enemy.grand():   # 문을 밀어 올린 채 돌로 굳는다 — 부서지지 않고 그 팔 밑으로 지나가게 남는다
		var still := float(enemy.manner.cfg.get("stiff_at", 3.0))   # 끝 동작을 다 마치고 굳는 때
		if _dead_t >= still and not _petrified:
			_petrified = true
			model.anim.pause()
			model.petrify(global_position.y - 0.1, global_position.y + enemy.height * scale_k * 0.95)
			_fx.ash_burst(global_position, enemy.height, scale_k * 0.5)
		if _petrified:
			model.crumble(0.0, 1.0 - smoothstep(still, still + 1.6, _dead_t))
		return
	if model.heart != null and _dead_t >= _freeze_at * 0.6:
		model.heart.drop(self, global_position.y)
	if not _petrified and _dead_t >= _freeze_at:
		_petrified = true
		model.anim.pause()
		model.petrify(global_position.y - 0.1, global_position.y + enemy.height * scale_k * 0.95)
		_fx.ash_burst(global_position, enemy.height * scale_k * 0.8, scale_k)
	if _petrified:
		var t := _dead_t - _freeze_at
		var veins := 1.0 - smoothstep(0.0, PETRIFY_TIME, t)
		var c := smoothstep(PETRIFY_TIME, PETRIFY_TIME + CRUMBLE_TIME, t)
		model.crumble(c, veins)


## 머리 위 체력 막대: 카메라를 향한 얇은 판 두 장(바탕·채움). 맞아서 줄었거나 커서가 올라가면 보인다.
func _build_bar() -> void:
	_bar = Node3D.new()
	add_child(_bar)
	# g1.3.45: 가는 청동 테(맨 뒤) — 화면 아래 대상 띠·행동 막대와 같은 쇠·청동 결
	var edge := MeshInstance3D.new()
	var eq := QuadMesh.new()
	eq.size = Vector2(BAR_W + 0.1, 0.165)
	edge.mesh = eq
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(0.36, 0.28, 0.18) if enemy.rank == "normal" else Color(0.62, 0.48, 0.28)
	em.no_depth_test = true
	em.render_priority = 4
	edge.material_override = em
	edge.position.z = -0.002
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(edge)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(BAR_W + 0.05, 0.125)
	bg.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.05, 0.045, 0.045)
	bm.no_depth_test = true
	bm.render_priority = 5
	bg.material_override = bm
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(bg)
	_bar_fill = MeshInstance3D.new()
	var f := QuadMesh.new()
	f.size = Vector2(BAR_W, 0.08)
	_bar_fill.mesh = f
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.no_depth_test = true
	fm.render_priority = 6
	match enemy.rank:
		"elite":
			fm.albedo_color = Color(0.86, 0.62, 0.3)    # 정예: 호박빛
		"named", "boss":
			fm.albedo_color = Color(0.95, 0.74, 0.36)
		_:
			fm.albedo_color = Color(0.6, 0.12, 0.07)    # 일반: 검붉은 피빛(적 공격 예고 #d8344c보다 어둡고 누런 붉은색)
	_bar_fill.material_override = fm
	_bar_fill.position.z = 0.002
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(_bar_fill)
	_bar.visible = false
	if enemy.rank != "normal":
		_name = Label3D.new()
		_name.font = UiKit.serif()
		_name.text = enemy.name
		_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name.no_depth_test = true
		_name.pixel_size = 0.006 * CameraRig.text_k
		_name.font_size = 40
		_name.outline_size = 10
		_name.outline_modulate = Color(0.04, 0.03, 0.03, 0.85)
		_name.modulate = Color(1.0, 0.8, 0.42) if enemy.rank != "elite" else Color(0.86, 0.66, 0.4)
		_name.render_priority = 7
		_name.add_to_group(&"name_plate")   # 피해 숫자가 비켜 앉는다(CombatFx._num_spot)
		add_child(_name)


## 대사 한 줄을 머리 위에 띄운다(이름보다 위, 쓰러지는 중에도 남음).
func bark(text: String, col: Color, whisper: bool) -> void:
	if text == "":
		return
	if _bark == null:
		_bark = Label3D.new()
		_bark.font = UiKit.serif()
		_bark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bark.no_depth_test = true
		_bark.pixel_size = 0.0055 * CameraRig.text_k
		_bark.font_size = 34
		_bark.outline_size = 12
		_bark.outline_modulate = Color(0.03, 0.02, 0.02, 0.9)
		_bark.render_priority = 8
		_bark.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(_bark)
	_bark.text = _wrap(("「%s」" % text) if not whisper else text)   # 속삭임·중얼거림은 따옴표 없이
	var box := _bark.font.get_multiline_string_size(_bark.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _bark.font_size) * _bark.pixel_size
	_bark_h = box.y
	_bark_w = box.x
	_bark.modulate = col
	_bark_len = maxf(3.4, 1.6 + 0.075 * float(text.length()))
	_bark_t = _bark_len
	_bark.visible = true
	add_to_group(&"barking")


## 떠 있는 대사가 화면에서 차지하는 칸(없으면 빈 칸). 길 이름처럼 땅에 박힌 글이 이 칸에 들면 비켜 숨는다.
func bark_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if _bark == null or not _bark.visible or cam == null or cam.is_position_behind(_bark.global_position):
		return Rect2()
	var basis := cam.global_basis
	var foot := cam.unproject_position(_bark.global_position)
	var top := cam.unproject_position(_bark.global_position + basis.y * _bark_h)
	var half := cam.unproject_position(_bark.global_position + basis.x * _bark_w * 0.5).x - foot.x
	return Rect2(foot.x - half, top.y, half * 2.0, foot.y - top.y)


## 떠 있는 대사의 아래 끝(없으면 INF). 머리 위에 다른 것을 띄우는 보스가 겹치지 않게 본다(거상의 다음 할 일).
func bark_foot() -> Vector3:
	return _bark.global_position if _bark != null and _bark.visible else Vector3.INF


## 떠 있는 대사의 너비와 높이(m, 없으면 0).
func bark_size() -> Vector2:
	return Vector2(_bark_w, _bark_h) if _bark != null and _bark.visible else Vector2.ZERO


## 상태 알림(무력화 · 문짝이 박혔다): 대사와 다른 줄 — 막대 밑에 짧게 떠올랐다 사라진다(g1.3.231, 말과 겹쳐 지우던 것).
func note(text: String, col: Color) -> void:
	if _note == null:
		_note = Label3D.new()
		_note.font = UiKit.serif()
		_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_note.no_depth_test = true
		_note.pixel_size = 0.0062 * CameraRig.text_k
		_note.font_size = 40
		_note.outline_size = 14
		_note.outline_modulate = Color(0.03, 0.02, 0.02, 0.92)
		_note.render_priority = 9
		_note.add_to_group(&"name_plate")   # 피해 숫자가 비켜 앉는다
		add_child(_note)
	_note.text = text
	_note.modulate = col
	_note_t = 1.7
	_note.visible = true


## 봉화지기의 불빛: 머리 위에 불 n개가 하나씩 차례로 켜진다(색이 아니라 수로 읽는다).
func signal_fires(n: int, t: float) -> void:
	if is_instance_valid(_fires):
		_fires.queue_free()
	_fires = Node3D.new()
	_fires.position = Vector3(0, enemy.height * scale_k + 2.05, 0)   # 이름과 두 줄 대사 위
	add_child(_fires)
	for i in n:
		var f := FireFx.flame(Vector3.ZERO, 0.2, 0.95, "ember", "torch")
		f.position.x = (float(i) - float(n - 1) * 0.5) * 0.85
		_fires.add_child(f)
		f.scale = Vector3.ONE * 0.01
		var tw := f.create_tween()
		tw.tween_interval(0.14 * i)
		tw.tween_property(f, "scale", Vector3.ONE, 0.16)
	var end := _fires.create_tween()
	end.tween_interval(t)
	end.tween_callback(_fires.queue_free)


## 단계가 바뀜: 드랄은 셋째 단계에서 문짝을 세워 두고 싸운다 → 팔의 문짝을 끈다(문짝 마디 = tools/assets/stone_giant.py).
func on_phase(n: int) -> void:
	var gate := model.find_child("Drall_Gate", true, false) as Node3D
	if gate != null:
		_drop_gate = n >= 3
		if not _drop_gate:
			gate.visible = true
	if enemy.grand() and n < 3 and model.relic != null:
		model.relic.visible = true


## 문짝이 손을 떠나(leave초 뒤) 돌아올(home초 뒤) 때까지 감춘다(TossFx leash).
func hide_gate(leave: float, home: float) -> void:
	var gate := model.find_child("Drall_Gate", true, false) as Node3D
	if gate == null or _drop_gate:
		return
	var tw := create_tween()
	tw.tween_interval(maxf(leave, 0.01))
	tw.tween_callback(func() -> void: gate.visible = false)
	tw.tween_interval(maxf(home - leave, 0.01))
	tw.tween_callback(func() -> void: gate.visible = not _drop_gate)


func _sync_gate() -> void:
	var gate := model.find_child("Drall_Gate", true, false) as Node3D
	if gate != null:
		gate.visible = not (_drop_gate and enemy.guard.is_empty() and not (enemy.state == Enemy.State.MOVE and str(enemy.move.get("id", "")) == "gate_plant" and enemy.state_t < 1.3))


## 이름과 생명 막대가 서는 높이(m, 땅에서). 짐승은 몸이 길어 화면 위쪽을 보고 서면 이름이 제 머리와 앞발을 덮었다(g1.3.864):
## 화면에서 머리가 있는 만큼 위로 비켜 선다. 물고 뛸 때 이름이 떨리지 않게 천천히 따라간다.
const TAG_RISE := 2.2     ## 비켜 서는 끝(m, 몸 배율 1)
var _tag_h := 0.0
var _head_bone := -2      ## 짐승과 까마귀의 머리뼈(-1 = 사람 몸, -2 = 아직 안 찾음)


func _tag_height(cam_up: Vector3, delta: float) -> float:
	var plain := enemy.height * scale_k
	if _head_bone == -2:
		_head_bone = model.skeleton.find_bone("head") if model.skeleton != null and (_beastly or CharacterModel.CROWS.has(_body)) else -1
	if _head_bone < 0:
		return plain
	var sk := model.skeleton
	var head := sk.global_transform * sk.get_bone_global_pose(_head_bone).origin
	var want := clampf(((head - global_position).dot(cam_up) + 0.1 * scale_k) / cam_up.y, plain, plain + TAG_RISE * scale_k)
	_tag_h = want if _tag_h == 0.0 else lerpf(_tag_h, want, 1.0 - exp(-delta * (7.0 if want > _tag_h else 2.0)))
	return _tag_h


## 「무력화!」 같은 알림 글: 가슴께에서 떠오르되 이름과 생명 막대 밑에서 멈춘다(작은 몸은 떠오르다 이름과 겹쳤다).
const NOTE_RISE := 0.6
const NOTE_GAP := 0.24      ## 생명 막대에서 글 가운데까지(m, 글 배율 1)

func _note_height(tall: float) -> float:
	var from := enemy.height * scale_k * 0.55
	if _name != null and not enemy.grand():
		from = minf(from, tall + 0.35 - NOTE_GAP * CameraRig.text_k - NOTE_RISE)
	return from + (1.7 - _note_t) / 1.7 * NOTE_RISE


func _update_bar(cam_basis: Basis, delta: float) -> void:
	var e := enemy
	var tall := _tag_height(cam_basis.y, delta)
	if _drop_gate:
		_sync_gate()
	if _note != null and _note.visible:
		_note_t -= delta
		_note.position = Vector3(0, _note_height(tall), 0)
		_note.modulate.a = clampf(_note_t / 0.5, 0.0, 1.0)
		_note.outline_modulate.a = 0.92 * _note.modulate.a
		_note.visible = _note_t > 0.0
	var bark_low := false
	if is_instance_valid(_fires):   # 몸이 돌아도 불빛 줄은 늘 화면 가로로 서서 수가 읽힌다
		_fires.global_basis = Basis(Vector3.UP, atan2(-cam_basis.x.z, cam_basis.x.x))
	if _bark != null and _bark.visible:
		_bark_t -= delta
		# g1.3.168: 이름과 한 줄 띄움(지적 13). 하늘로 솟은 동안엔 말은 땅 위에 남는다(카메라 코앞까지 따라 올라가 화면을 덮었다)
		_bark.position = Vector3(0, tall + 1.2 * CameraRig.text_k - maxf(e.air, 0.0), 0)
		bark_low = _keep_bark_in(cam_basis)
		_bark.modulate.a = clampf(_bark_t / 0.6, 0.0, 1.0) * minf(1.0, (_bark_len - _bark_t) / 0.2 + 0.2)
		_bark.outline_modulate.a = 0.9 * _bark.modulate.a   # 테두리는 따로 옅어져야 한다: 글자만 스러지고 검은 테두리가 남았다(g1.3.942)
		if _bark_t <= 0.0:
			_bark.visible = false
			remove_from_group(&"barking")
	var k := clampf(e.hp / maxf(e.hp_max, 1.0), 0.0, 1.0)
	var alive := e.state != Enemy.State.DEAD
	var over := not e.grand()   # 몸가짐이 있는 보스는 화면 위 큰 막대가 이름과 생명을 맡는다(머리 위 이름이 그 막대와 겹쳤다)
	var show := alive and over and e.state != Enemy.State.RETURN and (k < 0.999 or hover > 0.5 or _name != null)
	_bar.visible = show
	if _name != null:
		_name.visible = alive and over and not bark_low   # 대사가 내려와 앉은 동안엔 이름과 겹치지 않게
		_name.position = Vector3(0, tall + 0.68 * CameraRig.text_k, 0)
	if not show:
		return
	_bar.global_basis = cam_basis.scaled_local(Vector3(1.0, CameraRig.text_k, 1.0))   # 굵기만 화면에서 같은 크기로
	_bar.global_position = global_position + Vector3(0, tall + 0.35, 0)
	_bar_k = lerpf(_bar_k, k, 1.0 - exp(-delta / 0.05))   # 툭 줄지 않고 빠르게 미끄러진다
	_bar_fill.scale = Vector3(maxf(_bar_k, 0.001), 1, 1)
	_bar_fill.position.x = -BAR_W * (1.0 - _bar_k) * 0.5


## 발밑 오라(g1.3.25): 바닥에 붙은 판 하나(더하기 섞기, 그림자·깊이 쓰기 없음) — 불빛을 늘리지 않고 몸 둘레가 밝아 보이게.
## 크기는 몸 배율을 따라감.
func _add_aura(tint: Color, size: float, strength: float) -> void:
	_aura = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	_aura.mesh = q
	var m := ShaderMaterial.new()
	m.shader = AURA_SHADER
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"noise_tex", NOISE_TEX)
	m.set_shader_parameter(&"seed", float(enemy.id % 7))
	_aura.material_override = m
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.position.y = 0.04
	add_child(_aura)


## 네임드·보스의 뒤틀린 룬 기운(g1.3.60, 아트 규칙 0-4 「뒤틀린 룬 = 탁한 자주」·3-4-1 「보면 안다」·0-3 공포 = 그림자·뒤틀림):
## 발밑 둘레에서 검자주 그림자 연기가 천천히 피어올라 흩어지고(덮어 그리기 — 빛이 아니라 어둠), 자주 티끌이 몸 둘레를 떠돈다.
## 세상 좌표에 남겨(local_coords 끔) 움직이면 연기가 뒤로 끌린다. 보스는 양·크기가 더 큼.
func _add_twist_fx(boss: bool) -> void:
	if _wisp_mat == null:
		_wisp_tex = GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.45))
		_wisp_tex.gradient = g
		_wisp_tex.fill = GradientTexture2D.FILL_RADIAL
		_wisp_tex.fill_from = Vector2(0.5, 0.5)
		_wisp_tex.fill_to = Vector2(1.0, 0.5)
		_wisp_tex.width = 64
		_wisp_tex.height = 64
		_wisp_mat = StandardMaterial3D.new()
		_wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wisp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wisp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_wisp_mat.vertex_color_use_as_albedo = true
		_wisp_mat.albedo_texture = _wisp_tex
		_wisp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_spark_mat.vertex_color_use_as_albedo = true
		_spark_mat.albedo_texture = CombatFx._dot_texture()
	var k := scale_k * (1.25 if boss else 1.0)
	_wisps = CPUParticles3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(0.75, 0.75)
	wq.material = _wisp_mat
	_wisps.mesh = wq
	_wisps.amount = 26 if boss else 16
	_wisps.lifetime = 1.8
	_wisps.preprocess = 1.8
	_wisps.local_coords = false
	_wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_wisps.emission_ring_axis = Vector3.UP
	_wisps.emission_ring_radius = 0.55 * k
	_wisps.emission_ring_inner_radius = 0.3 * k
	_wisps.emission_ring_height = 0.1
	_wisps.direction = Vector3.UP
	_wisps.spread = 25.0
	_wisps.initial_velocity_min = 0.25
	_wisps.initial_velocity_max = 0.55
	_wisps.gravity = Vector3(0, 0.12, 0)
	_wisps.damping_min = 0.2
	_wisps.damping_max = 0.5
	_wisps.angle_min = -180.0
	_wisps.angle_max = 180.0
	_wisps.angular_velocity_min = -25.0
	_wisps.angular_velocity_max = 25.0
	_wisps.scale_amount_min = 0.6 * k
	_wisps.scale_amount_max = 1.2 * k
	var sc := Curve.new()
	sc.max_value = 2.0
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 1.4))
	_wisps.scale_amount_curve = sc
	var wg := Gradient.new()
	var wc := Color(str(_cfg.get("wisp", "141210")))   # wisp = 이 적의 연기 빛깔(없으면 그을음. 검자주는 들판에서 분홍 얼룩으로 떴다, g1.3.871)
	wg.set_color(0, Color(wc.r, wc.g, wc.b, 0.0))
	wg.set_color(1, Color(wc.r, wc.g, wc.b, 0.0))
	wg.add_point(0.2, Color(wc.r, wc.g, wc.b, 0.42))
	wg.add_point(0.6, Color(wc.r * 1.25, wc.g * 1.25, wc.b * 1.25, 0.22))
	_wisps.color_ramp = wg
	_wisps.position = Vector3(0, 0.15, 0)
	_wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wisps)
	_sparks = CPUParticles3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.08, 0.08)
	sq.material = _spark_mat
	_sparks.mesh = sq
	_sparks.amount = 22 if boss else 12
	_sparks.lifetime = 2.2
	_sparks.preprocess = 2.2
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.7 * k
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 0.15
	_sparks.initial_velocity_max = 0.5
	_sparks.gravity = Vector3(0, 0.1, 0)
	_sparks.scale_amount_min = 0.6
	_sparks.scale_amount_max = 1.4
	var hi := Color(TWIST_COL.r * 1.5, TWIST_COL.g * 1.4, TWIST_COL.b * 1.5)
	var sg := Gradient.new()
	sg.set_color(0, Color(hi.r, hi.g, hi.b, 0.0))
	sg.set_color(1, Color(hi.r, hi.g, hi.b, 0.0))
	sg.add_point(0.2, Color(hi.r, hi.g, hi.b, 0.95))
	sg.add_point(0.7, Color(hi.r, hi.g, hi.b, 0.5))
	_sparks.color_ramp = sg
	_sparks.position = Vector3(0, 0.9 * scale_k, 0)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)


## 공격 동작 [이름, 타격 순간, 길이]: 적 자료 atk(g1.3.129 새 몸)가 있으면 그것, 없으면 종류별 표.
func _attack_anim() -> Array:
	if enemy.attack_anim.size() >= 3:   # 이번에 고른 공격의 동작(g1.3.184)
		return enemy.attack_anim
	if _cfg.has("atk"):
		return _cfg["atk"]
	return ATTACK_ANIM.get(enemy.kind, ATTACK_ANIM["husk"])


## 나는 높이(g1.3.129 비행): 천천히 오르내림 + 공격 준비 동안 내려와 덮침 → 마무리에 다시 오름. 죽으면 떨어짐.
func _fly_y(e: Enemy) -> float:
	if _fly <= 0.0:
		return 0.0
	var bob := sin(world_time * 2.3 + float(e.id)) * 0.12 * _fly
	match e.state:
		Enemy.State.WINDUP:
			if e.shot.is_empty() and not e.lobbing:
				var f := clampf(e.state_t / maxf(e.windup, 0.05), 0.0, 1.0)
				return lerpf(_fly, 0.35, f * f) + bob * (1.0 - f)
		Enemy.State.RECOVER:
			var f := clampf(e.state_t / maxf(e.recover, 0.05), 0.0, 1.0)
			if e.shot.is_empty():
				return lerpf(0.35, _fly, f) + bob * f
		Enemy.State.DEAD:
			return maxf(_fly - _dead_t * _dead_t * 9.0, 0.0)
	return _fly + bob


## 나는 적의 땅 그림자(아트 규칙 3-3 「비행 = 바닥에 떨어진 그림자」): 몸과 따로 땅에 붙은 어두운 원판.
func _add_ground_shadow(size: float) -> void:
	_shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	_shadow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.55))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	_shadow.material_override = m
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)


## 둘레 강화 고리: 이 안의 동료가 빨라진다(먼저 잡을 표적을 바닥으로 읽게). 적 공격 색(붉은색)이 아니라 그 몹의 등불 색으로 옅게.
func _add_aura_ring(r: float) -> void:
	_aura_ring = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	_aura_ring.mesh = q
	var m := ShaderMaterial.new()
	m.shader = COLD_REACH
	m.set_shader_parameter(&"noise_tex", NOISE_TEX)
	m.set_shader_parameter(&"tint", CharacterModel.LAMP_COLD)
	m.set_shader_parameter(&"reach", r)
	_aura_ring.material_override = m
	_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_ring.top_level = true
	add_child(_aura_ring)
