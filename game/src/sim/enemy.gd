class_name Enemy
extends Entity
## 적 개체(몹). 작은 상태 기계(설계서 4장): 대기 → 추격 → 공격 준비 → (타격 순간 판정) → 마무리 → 추격 …,
## 맞으면 움찔(정예·네임드는 버팀), 멀리 끌려가면 제자리로 돌아감(돌아가는 동안 무적, 도착하면 체력 다 참).
## 피해는 공격 동작의 타격 순간에만 준다(게임 규칙: 닿기만 해서는 피해 없음). 예고 장판은 네임드·보스만.
## 수치는 balance.json enemies.<종류>. 규칙 세계(World)가 매 칸 tick()을 부르고, 타격·소식은 World가 처리한다.

enum State { IDLE, CHASE, WINDUP, RECOVER, HURT, RETURN, DEAD }

var kind: String = "husk"
var name: String = ""
var rank: String = "normal"     ## normal | elite | named
var pack: int = -1              ## 무리 번호(하나가 깨면 무리 전체가 깬다)
var height: float = 1.8
var hp: float = 100.0
var hp_max: float = 100.0
var state: State = State.IDLE
var home := Vector2.ZERO
var respawn: float = -1.0       ## 0 이상이면 죽은 뒤 이 시간 후 되살아남(허수아비)

var walk_speed: float = 2.0
var run_speed: float = 4.0
var aggro: float = 10.0
var leash: float = 24.0
var reach: float = 1.5          ## 내 몸 가장자리에서 상대 몸 가장자리까지 닿는 거리(m)
var arc: float = 100.0          ## 공격 부채꼴(도)
var windup: float = 0.5
var recover: float = 0.7
var cooldown: float = 1.2
var dmg: float = 6.0
var poise: bool = false         ## true면 맞아도 공격 준비가 끊기지 않음(정예·네임드)
var lunge: float = 0.0          ## 공격 준비 끝에 앞으로 뛰어드는 거리(m)
var exp_value: int = 0
## 역할(g1.3.129, 몬스터 설정 2-0 — 돌격·도약·버팀만 있던 것에 원거리·자폭·비행을 더함, 6단계 월드 v1 6장 세력표):
## shot = 원거리 {range 쏘는 거리, speed 투사체 빠르기, r 투사체 반지름, life 날아가는 시간, keep 이보다 가까우면 물러섬}.
## 타격 순간에 World가 투사체를 띄운다(적 색 + 꼬리, 대시로 피함). blast = 자폭 반지름(타격 순간 둘레를 치고 스스로 부서짐).
## fly = 나는 높이(m, 화면만 — 규칙상 걷는 곳은 같다: 쿼터뷰에서 떠 있는 몸 + 땅에 따로 떨어진 그림자로 읽힘).
var shot: Dictionary = {}
var blast_r: float = 0.0
var fly: float = 0.0

var hurt_t: float = 0.0
var launch_t: float = -1.0       ## 띄워진 순간의 세계 시각(화면이 몸을 띄움). 띄워진 동안은 움찔(HURT)로 묶임
var launch_h: float = 0.0        ## 띄운 높이(m)
var dead_t: float = 0.0
var state_t: float = 0.0        ## 지금 상태로 들어온 뒤 지난 시간
var cd_t: float = 0.0
var knock_v := Vector2.ZERO
var last_hit_dir := Vector2.ZERO
var hits_taken: int = 0
var speed_now: float = 0.0      ## 화면이 걷기·뛰기 동작을 고르는 데 쓰는 지금 속도
var attack_dir := Vector2.RIGHT
var strike_now := false         ## 이번 칸에 타격 순간(World가 판정)
var _path := PackedVector2Array()
var _repath: float = 0.0
## 배회(g1.3.38): wander_r > 0이면 대기 중에 집 둘레 이 반지름 안을 걷다 서다 한다. leader가 있으면 그 곁을 따른다.
var wander_r: float = 0.0
var faction: String = ""        ## 적 집단(g1.3.71 대사 고르기): raiders · miners · vault · rift · beasts · "" = 감염자
var barked: int = 0             ## 대사 한 것(비트): 1 = 알아챔 · 2 = 반 꺾임
var leader: Enemy = null
var _wander_goal := Vector2.INF
var _wander_wait: float = 0.0

const HURT_TIME := 0.18          ## Q3 4-2: 맞으면 짧게 움찔
const KNOCK_DECAY := 14.0
const REPATH := 0.35             ## 설계서 4장: 적은 0.35초마다만 길을 다시 찾는다


func setup(kind_name: String, cfg: Dictionary, at: Vector2) -> void:
	kind = kind_name
	name = str(cfg.get("name", kind_name))
	rank = str(cfg.get("rank", "normal"))
	radius = float(cfg["radius"])
	height = float(cfg["height"])
	hp_max = float(cfg["hp"])
	hp = hp_max
	respawn = float(cfg.get("respawn", -1.0))
	walk_speed = float(cfg.get("speed", 2.0))
	run_speed = float(cfg.get("run", walk_speed * 1.6))
	aggro = float(cfg.get("aggro", 10.0))
	leash = float(cfg.get("leash", 24.0))
	reach = float(cfg.get("reach", 1.5))
	arc = float(cfg.get("arc", 100.0))
	windup = float(cfg.get("windup", 0.5))
	recover = float(cfg.get("recover", 0.7))
	cooldown = float(cfg.get("cd", 1.2))
	dmg = float(cfg.get("dmg", 6.0))
	poise = bool(cfg.get("poise", false))
	lunge = float(cfg.get("lunge", 0.0))
	exp_value = int(cfg.get("exp", 0))
	shot = cfg.get("shot", {}) as Dictionary
	blast_r = float(cfg.get("blast", 0.0))
	fly = float(cfg.get("fly", 0.0))
	home = at
	teleport(at)


## 맞음. 돌려주는 것: 이번에 죽었나.
## stun = 묶어 둘 시간(초, 굳센 몸(poise)은 안 묶임), launch = 띄울 높이(m, 굳센 몸은 안 뜸), now = 세계 시각(띄운 순간 기록).
func take_hit(amount: float, from_dir: Vector2, knock: float, stun := 0.0, launch := 0.0, now := 0.0) -> bool:
	if state == State.DEAD or state == State.RETURN:
		return false
	hp -= amount
	hits_taken += 1
	last_hit_dir = from_dir
	if knock > 0.0 and not poise:
		knock_v = from_dir * knock * KNOCK_DECAY
	if launch > 0.0 and not poise:
		launch_t = now
		launch_h = launch
		stun = maxf(stun, 0.35 + launch * 0.4)
	if hp <= 0.0:
		hp = 0.0
		_enter(State.DEAD)
		return true
	if stun > HURT_TIME and not poise:   # 굳센 몸(정예·네임드·보스)은 묶이지 않는다
		_enter(State.HURT)
		hurt_t = stun
		return false
	if not poise or state == State.IDLE:
		_enter(State.HURT)
		hurt_t = HURT_TIME
	return false


## 무리가 깨움(플레이어를 봤거나 맞았다).
func wake() -> void:
	if state == State.IDLE:
		_enter(State.CHASE)


## 쫓던 것을 그만두고 집으로(플레이어가 쓰러졌을 때 등).
func go_home() -> void:
	if state != State.DEAD and state != State.IDLE:
		_enter(State.RETURN)


## 순위(정예·네임드·보스) 배율. 정예는 종류 자체가 정예(거구)라 배율 없음.
func apply_rank(r: String, s: Dictionary, label: String) -> void:
	if r == "":
		return
	rank = r
	if r == "named":
		hp_max *= float(s.get("named_hp", 2.5))
		dmg *= float(s.get("named_dmg", 1.3))
		poise = true
		name = label if label != "" else "이름 있는 " + name
	elif r == "boss":
		hp_max *= float(s.get("boss_hp", 5.0))
		dmg *= float(s.get("boss_dmg", 1.5))
		poise = true
		name = label if label != "" else "묘역의 문지기"
	hp = hp_max


## 주인공이 몸으로 밀 수 없는 무거운 몸: 정예(거구)·네임드·보스(g1.3.34).
func heavy() -> bool:
	return poise or rank != "normal"


func targetable() -> bool:
	return state != State.DEAD and state != State.RETURN


func tick(dt: float, w: World) -> void:
	strike_now = false
	state_t += dt
	cd_t = maxf(cd_t - dt, 0.0)
	speed_now = 0.0
	_knock(dt, w.nav)
	var pl := w.player
	var to_pl := pl.pos - pos
	var dist := to_pl.length() - radius - pl.radius
	match state:
		State.IDLE:
			if pl.alive and dist < aggro and w.nav.line_clear(pos, pl.pos):
				w.wake_pack(self)
			elif wander_r > 0.0:
				_wander(dt, w)
			elif leader != null and leader.state == State.IDLE:
				_follow_leader(dt, w)
		State.CHASE:
			if not pl.alive or pos.distance_to(home) > leash:
				_enter(State.RETURN)
			else:
				_chase(dist, to_pl, dt, w)
		State.WINDUP:
			# 준비 동작 동안 몸을 상대 쪽으로 천천히 튼다(마지막 30%는 고정 — 피할 틈)
			if state_t < windup * 0.7 and pl.alive:
				attack_dir = attack_dir.slerp(to_pl.normalized(), clampf(dt * 6.0, 0.0, 1.0))
			_turn(attack_dir.angle(), dt, 12.0)
			if state_t >= windup:
				if lunge > 0.0:
					var to := pos + attack_dir * lunge
					if w.nav.walkable(to) and w.nav.line_clear(pos, to):
						pos = to
				strike_now = true
				cd_t = cooldown
				_enter(State.RECOVER)
		State.RECOVER:
			if state_t >= recover:
				_enter(State.CHASE)
		State.HURT:
			hurt_t -= dt
			if hurt_t <= 0.0:
				_enter(State.CHASE)
		State.RETURN:
			if pos.distance_to(home) < 1.0:
				hp = hp_max
				_wander_goal = Vector2.INF
				_enter(State.IDLE)
			else:
				_go_toward(home, run_speed * 1.2, dt, w.nav)
		State.DEAD:
			dead_t += dt
			if respawn >= 0.0 and dead_t >= respawn:
				_revive()


## 쫓기(g1.3.129): 근접 = 닿으면 공격 준비. 원거리 = 쏘는 거리 안이고 곧게 보이면 멈춰 겨눔, 너무 가까우면 뒤로 물러섬,
## 벽에 가려 안 보이면 보이는 곳까지 다가감.
func _chase(dist: float, to_pl: Vector2, dt: float, w: World) -> void:
	var r := attack_reach()
	var clear := shot.is_empty() or w.nav.line_clear(pos, w.player.pos)
	if dist <= r and cd_t <= 0.0 and clear:
		attack_dir = to_pl.normalized()
		_enter(State.WINDUP)
	elif not shot.is_empty() and clear and dist < float(shot.get("keep", 0.0)):
		var back := pos - to_pl.normalized() * 2.0
		if w.nav.walkable(back) and w.nav.line_clear(pos, back):
			_go_toward(back, walk_speed * 1.3, dt, w.nav)
		_turn(to_pl.angle(), dt, 10.0)
	elif dist > r * 0.85 or not clear:
		_go_toward(w.player.pos, run_speed, dt, w.nav)
	else:
		_turn(to_pl.angle(), dt, 10.0)


## 공격을 시작하는 거리: 원거리면 쏘는 거리, 아니면 닿는 거리.
func attack_reach() -> float:
	return float(shot.get("range", reach)) if not shot.is_empty() else reach


## 자폭(g1.3.129): 터진 뒤 그 자리에서 바로 부서진다(경험치는 World가 처치처럼 준다).
func blow_up() -> void:
	hp = 0.0
	_enter(State.DEAD)


## 집 둘레를 걷다 서다(걷기 빠르기). 다음 자리는 집에서 wander_r 안, 지금 자리에서 곧게 보이는 걷는 곳.
func _wander(dt: float, w: World) -> void:
	if _wander_goal == Vector2.INF:
		_wander_wait -= dt
		if _wander_wait > 0.0:
			return
		for _try in 6:
			var g := home + Vector2.from_angle(w.wander_rng.range_f(-PI, PI)) * w.wander_rng.range_f(wander_r * 0.3, wander_r)
			if g.distance_to(pos) > 2.0 and w.nav.walkable(g) and w.nav.line_clear(pos, g):
				_wander_goal = g
				break
		if _wander_goal == Vector2.INF:
			_wander_wait = 1.0
			return
	_go_toward(_wander_goal, walk_speed, dt, w.nav)
	if pos.distance_to(_wander_goal) < 0.4 or speed_now == 0.0:
		_wander_goal = Vector2.INF
		_wander_wait = w.wander_rng.range_f(1.5, 4.5)


## 배회하는 앞 개체 곁(2m 안팎)을 따라 걷는다.
func _follow_leader(dt: float, w: World) -> void:
	var side := Vector2.from_angle(leader.facing + PI * 0.75) * 1.8
	var goal := leader.pos + side
	if not w.nav.walkable(goal):
		# g1.3.69: 좁은 길(광산 입구·목책 틈)에선 옆자리가 막혀 따르는 개체가 멈춰 서 뒤처졌다 → 뒤에 붙고, 그것도 막히면 앞 개체 쪽으로
		goal = leader.pos + Vector2.from_angle(leader.facing + PI) * 1.6
		if not w.nav.walkable(goal):
			goal = leader.pos
	if pos.distance_to(goal) > 1.2:
		_go_toward(goal, walk_speed * (1.4 if pos.distance_to(goal) > 4.0 else 1.0), dt, w.nav)


func _enter(s: State) -> void:
	state = s
	state_t = 0.0
	_path.clear()
	if s == State.DEAD:
		dead_t = 0.0
		alive = true   # 몸은 쓰러진 채 잠깐 남는다(화면이 dead_t로 사라짐을 그림)


func _go_toward(goal: Vector2, spd: float, dt: float, nav: NavGrid) -> void:
	var target := goal
	if not nav.line_clear(pos, goal):
		_repath -= dt
		if _path.is_empty() or _repath <= 0.0:
			_path = nav.find_path(pos, goal)
			_repath = REPATH
		while not _path.is_empty() and pos.distance_squared_to(_path[0]) < 0.09:
			_path.remove_at(0)
		if _path.is_empty():
			return
		target = _path[0]
	else:
		_path.clear()
	var d := target - pos
	var ln := d.length()
	if ln < 1e-4:
		return
	var step := minf(spd * dt, ln)
	var nxt := pos + d / ln * step
	if nav.walkable(nxt):
		pos = nxt
	speed_now = spd
	_turn(d.angle(), dt, 8.0)


func _turn(target_angle: float, dt: float, rate: float) -> void:
	facing = rotate_toward(facing, target_angle, rate * dt)


func _knock(dt: float, nav: NavGrid) -> void:
	if knock_v.length_squared() > 0.0001:
		var step := knock_v * dt
		if nav.walkable(pos + step):
			pos += step
		knock_v *= exp(-KNOCK_DECAY * dt)
	else:
		knock_v = Vector2.ZERO


func _revive() -> void:
	hp = hp_max
	_enter(State.IDLE)
	knock_v = Vector2.ZERO
	teleport(home)


## 몸을 겹치지 않게 밀어냄(World가 공간 해시로 이웃을 골라 부른다).
func separate(other: Entity, strength: float) -> void:
	var d := pos - other.pos
	var min_d := radius + other.radius
	var l2 := d.length_squared()
	if l2 >= min_d * min_d or l2 < 1e-8:
		return
	var l := sqrt(l2)
	pos += d / l * (min_d - l) * strength   # 걷는 곳 검사는 World가 한다(밀린 자리가 벽이면 되돌림)
