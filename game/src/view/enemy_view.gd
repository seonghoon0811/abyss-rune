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
}
## 종류별 걸음 보폭(동작 1배 속도의 실제 속도 m/s, 몸 배율 1 기준) — 밤짐승은 네발이라 따로(g1.3.27).
## 값 = 디딘 발이 몸 뒤로 미끄러지는 속도를 동작에서 잰 것(g1.3.28: 걷기 앞발 1.13·뒷발 1.47, 달리기 7.3·10.1)
const STRIDE := {"beast": [1.3, 8.7]}
const STRIDE_WALK := 0.98    ## z_walk 1배 속도의 실제 걸음 속도(m/s)
const STRIDE_RUN := 3.86
const FREEZE_AT := 0.62      ## 죽음 동작을 이 시간(초)에 멈추고 굳힌다(쓰러지는 도중)
const PETRIFY_TIME := 0.35   ## 굳는 데 걸리는 시간(번쩍 → 잿빛)
const CRUMBLE_TIME := 1.1    ## 부서져 사라지는 시간
const BAR_W := 0.9
const SHOW_DIST := 42.0      ## 이보다 멀면 그리지도 동작을 돌리지도 않는다

static var world_time := 0.0   ## 세계 시각(WorldView가 매 프레임 넣음 — 띄우기 포물선)
var enemy: Enemy
var model: CharacterModel
var scale_k := 1.0
var hover := 0.0              ## 커서가 올라가 있음(0~1, 화면이 부드럽게)
var hovered := false
var _flash := 0.0
var _last_state := -1
var _dead_t := -1.0
var _petrified := false
var _death_anim := "death_a"
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _name: Label3D           ## 정예·네임드·보스만: 머리 위 이름(디아블로식 — 강한 적을 멀리서도 알아봄)
var _fx: CombatFx
var _aura: MeshInstance3D     ## 정예·네임드·보스 발밑 오라(g1.3.25)
const AURA_SHADER: Shader = preload("res://src/view/shaders/rank_aura.gdshader")


func setup(e: Enemy, cfg: Dictionary, fx: CombatFx) -> void:
	enemy = e
	_fx = fx
	scale_k = float(cfg.get("scale", 1.0))
	if e.rank == "named":
		scale_k *= 1.12
	elif e.rank == "boss":
		scale_k *= 1.25
	model = CharacterModel.new()
	add_child(model)
	model.setup(false, "beast" if e.kind == "beast" else "ghoul")
	model.scale = Vector3.ONE * scale_k
	# 종류마다 실루엣(g1.3.7): 거구 = 등에 솟은 룬 결정, 뛰어드는 자 = 마르고 길쭉하게(옆 폭 88%)
	if e.kind == "beast":
		model.add_beast_shards()
	elif e.kind == "brute" or e.rank == "named" or e.rank == "boss":
		model.add_rune_crystals()
	elif e.kind == "lunger":
		model.scale = Vector3(0.88, 1.0, 0.88) * scale_k
	# 등급 표식(g1.3.25, 아트 규칙 3-4-1 「보면 안다」): 정예 = 잿불빛 결정 왕관 + 몸 주위 오라,
	# 네임드·보스 = 뒤틀린 룬(자주) 왕관 + 금빛 룬 눈금 고리. 실루엣 크기 → 빛 개수·색 → 표식 순서로 읽힘
	if e.rank == "elite":
		model.add_rune_crown(false)
		_add_aura(Color(1.0, 0.48, 0.18), 2.3, 0.42, false)
	elif e.rank == "named" or e.rank == "boss":
		model.add_rune_crown(true)
		_add_aura(Color(0.95, 0.68, 0.3), 2.9 if e.rank == "named" else 3.6, 0.45, true)
	_death_anim = "death_a" if e.id % 2 == 0 else "death_b"
	_build_bar()


## dist: 플레이어까지 거리(멀면 그리지 않음). cam_basis: 체력 막대를 카메라 쪽으로 돌리는 데 쓴다.
func render(alpha: float, delta: float, dist: float, cam_basis: Basis) -> void:
	var e := enemy
	var near := dist < SHOW_DIST
	visible = near and (e.state != Enemy.State.DEAD or _dead_t < PETRIFY_TIME + CRUMBLE_TIME + FREEZE_AT)
	model.anim.active = visible
	if not visible:
		return
	var p := e.interp_pos(alpha)
	position = Vector3(p.x, _launch_y(e), p.y)
	if e.state != Enemy.State.DEAD:
		rotation.y = -e.interp_facing(alpha)
	_drive_anim(delta)
	if _aura != null:
		_aura.visible = e.state != Enemy.State.DEAD
	_flash = maxf(_flash - delta * 7.0, 0.0)
	hover = move_toward(hover, 1.0 if hovered and e.targetable() else 0.0, delta * 8.0)
	if not _petrified:
		model.set_overlay(_flash, hover)
	_update_bar(cam_basis, delta)


## 띄우기(대지 가르기·룬 해방, g1.3.53): 맞은 순간부터 포물선으로 떴다 떨어진다(규칙의 묶임 시간 안).
func _launch_y(e: Enemy) -> float:
	if e.launch_t < 0.0 or e.launch_h <= 0.0:
		return 0.0
	var dur := 0.3 + sqrt(e.launch_h) * 0.32
	var f := (world_time - e.launch_t) / dur
	if f >= 1.0 or f < 0.0:
		return 0.0
	return e.launch_h * 4.0 * f * (1.0 - f)


func on_hit(crit: bool, died: bool) -> void:
	_flash = 1.0 if not crit else 1.3
	model.hitstop(0.09 if crit or died else 0.06)


func _drive_anim(delta: float) -> void:
	var e := enemy
	var st := int(e.state)
	var entered := st != _last_state
	_last_state = st
	match e.state:
		Enemy.State.IDLE:
			model.play("z_idle", 0.3)
		Enemy.State.CHASE, Enemy.State.RETURN:
			var v := e.speed_now
			var sw: Array = STRIDE.get(e.kind, [STRIDE_WALK, STRIDE_RUN])
			var k := scale_k if e.kind == "beast" else 1.0
			if v > 2.4:
				model.play("z_run", 0.2, clampf(v / (float(sw[1]) * k), 0.7, 1.5))
			elif v > 0.15:
				model.play("z_walk", 0.2, clampf(v / (float(sw[0]) * k), 0.6, 1.8))
			else:
				model.play("z_idle", 0.25)
		Enemy.State.WINDUP:
			if entered:
				var a: Array = ATTACK_ANIM.get(e.kind, ATTACK_ANIM["husk"])
				var peak := float(a[1])
				# 준비 시간 안에 타격 순간까지: 앞부분을 조금 건너뛰어 너무 느리지 않게(최소 0.75배 속도)
				var speed := clampf(peak / maxf(e.windup, 0.05), 0.75, 2.2)
				var offset := maxf(peak - e.windup * speed, 0.0)
				model.play_from(str(a[0]), offset, speed, 0.1)
				if e.rank == "named" or e.rank == "boss":
					_fx.telegraph(e.id, position, e.attack_dir, e.reach + e.radius + 0.25, e.arc, e.windup)
		Enemy.State.RECOVER:
			if entered:
				var a: Array = ATTACK_ANIM.get(e.kind, ATTACK_ANIM["husk"])
				var rest := float(a[2]) - float(a[1])
				model.play(str(a[0]), 0.1, clampf(rest / maxf(e.recover, 0.1), 0.8, 2.4))
		Enemy.State.HURT:
			if entered:
				model.restart("hit_chest", 0.05, 1.5)
				_fx.cancel_telegraph(e.id)
		Enemy.State.DEAD:
			_drive_death(entered, delta)


## 죽음: 쓰러지기 시작 → FREEZE_AT에 멈추며 잿빛 돌로 굳음 → 위에서부터 부서져 재가 흩날림.
func _drive_death(entered: bool, delta: float) -> void:
	if entered:
		_dead_t = 0.0
		_fx.cancel_telegraph(enemy.id)
		model.restart(_death_anim, 0.06, 1.2)
		_bar.visible = false
		return
	_dead_t += delta
	if not _petrified and _dead_t >= FREEZE_AT:
		_petrified = true
		model.anim.pause()
		model.petrify(global_position.y - 0.1, global_position.y + enemy.height * scale_k * 0.95)
		_fx.ash_burst(global_position, enemy.height * scale_k * 0.8, scale_k)
	if _petrified:
		var t := _dead_t - FREEZE_AT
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
		_name.pixel_size = 0.006
		_name.font_size = 40
		_name.outline_size = 10
		_name.outline_modulate = Color(0.04, 0.03, 0.03, 0.85)
		_name.modulate = Color(1.0, 0.8, 0.42) if enemy.rank != "elite" else Color(0.86, 0.66, 0.4)
		_name.render_priority = 7
		add_child(_name)


func _update_bar(cam_basis: Basis, delta: float) -> void:
	var e := enemy
	var k := clampf(e.hp / maxf(e.hp_max, 1.0), 0.0, 1.0)
	var alive := e.state != Enemy.State.DEAD
	var show := alive and e.state != Enemy.State.RETURN and (k < 0.999 or hover > 0.5 or _name != null)
	_bar.visible = show
	if _name != null:
		_name.visible = alive
		_name.position = Vector3(0, e.height * scale_k + 0.68, 0)
	if not show:
		return
	_bar.global_basis = cam_basis
	_bar.global_position = global_position + Vector3(0, e.height * scale_k + 0.35, 0)
	_bar_fill.scale = Vector3(maxf(k, 0.001), 1, 1)
	_bar_fill.position.x = -BAR_W * (1.0 - k) * 0.5


## 발밑 오라(g1.3.25): 바닥에 붙은 판 하나(더하기 섞기, 그림자·깊이 쓰기 없음) — 불빛을 늘리지 않고 몸 둘레가 밝아 보이게.
## glyphs = 네임드·보스의 천천히 도는 룬 눈금 고리. 크기는 몸 배율을 따라감.
func _add_aura(tint: Color, size: float, strength: float, glyphs: bool) -> void:
	_aura = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	_aura.mesh = q
	var m := ShaderMaterial.new()
	m.shader = AURA_SHADER
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"glyphs", 1.0 if glyphs else 0.0)
	m.set_shader_parameter(&"seed", float(enemy.id % 7))
	_aura.material_override = m
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.position.y = 0.04
	add_child(_aura)
