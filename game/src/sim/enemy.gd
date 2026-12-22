class_name Enemy
extends Entity
## 적 개체(몹). 작은 상태 기계(설계서 4장): 대기 → 추격 → 공격 준비 → (타격 순간 판정) → 마무리 → 추격 …,
## 맞으면 움찔(정예·네임드는 버팀), 멀리 끌려가면 제자리로 돌아감(돌아가는 동안 무적, 도착하면 체력 다 참).
## 피해는 공격 동작의 타격 순간에만 준다(게임 규칙: 닿기만 해서는 피해 없음). 예고 장판은 네임드·보스만.
## 수치는 balance.json enemies.<종류>. 규칙 세계(World)가 매 칸 tick()을 부르고, 타격·소식은 World가 처리한다.

enum State { IDLE, CHASE, WINDUP, RECOVER, HURT, RETURN, DEAD, MOVE, GROGGY }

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
## 일반 몹 공격 여러 가지(g1.3.184, 지적 14 「패턴이 다 똑같고 터무니없이 먼 돌진만」): balance enemies.<종류>.attacks =
## [{id, w 무게, d [가까이,멀리] 몸 사이 거리, windup, reach, arc, dmg_k, lunge, recover, cd 이 공격만의 대기, anim [동작, 타격 순간, 길이]}].
## 고른 공격 값이 reach·arc·windup·dmg·lunge·recover를 잠깐 바꾸고, 다시 쫓을 때 기본으로 돌아간다.
var attacks: Array = []
var attack_id: String = ""
var attack_anim: Array = []     ## 보기 쪽이 쓸 동작(비면 종류 기본 동작)
var _base: Dictionary = {}
var near_d: float = 1.65          ## 이 거리(몸 사이)까지 다가가 멈춘다
const LUNGE_T := 0.16           ## 뛰어드는 데 드는 시간(준비 마지막 구간, 초)
var exp_value: int = 0
var level: int = 1               ## 적 레벨(5단계 성장 v2 8-3 — World.level_enemy가 지도 범위로 정함)

var hurt_t: float = 0.0
var slow_t: float = 0.0          ## 남은 느려짐 시간(g1.3.113 — 신호 화살·서리 문자·등불 결계·물러서며 쏘기)
var slow_k: float = 0.0          ## 느려짐 정도(0~0.8, 이동 빠르기에서 뺌)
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
## 보스·네임드 기술 패턴(g1.3.110, 성훈 님 12-21 「보스 패턴이 멍때리다 한 대 크게 휘두르는 것 말곤 없다」):
## balance boss.moves의 기술 여럿을 거리·대기·단계로 골라 쓴다. 기술 = 시간표(판정마다 예고 시간 lead·모양·피해 배수 +
## 내딛기·돌진·도약 구간 + 동작). 판정은 '예고를 띄운 순간' 자리가 굳고(lead초 뒤 그 자리에 떨어짐) — 로스트아크·디아블로4 보스처럼
## 붉은 장판이 차오르는 걸 보고 대시로 피한다. 기술 사이는 쉬지 않고 옆걸음으로 거리를 잰다(멍하게 서 있지 않음).
## 체력이 phase2 비율 아래로 내려가면 포효(2단계) — 빨라지고 새 기술(충격파 고리·룬 분출)이 열린다.
## 무력화(로아): 큰 기술·연타로 쌓인 무력화 수치가 차면 groggy초 동안 무릎 꿇고 아무것도 못 한다.
var moves: Array = []            ## 쓸 수 있는 기술 정의(이름 붙은 사전)
var move: Dictionary = {}        ## 지금 하는 기술
var move_cd: Dictionary = {}     ## 기술 이름 → 남은 대기(초)
var phase: int = 1
var phase2_at: float = 0.0       ## 0이면 2단계 없음
var tempo: float = 1.0           ## 기술 시간 배율(2단계 = 더 빠름)
var min_lead: float = 0.0        ## 예고가 판정보다 적어도 이만큼 먼저(초, g1.3.143)
var _p2_gap := 0.55              ## 2단계 쉬는 틈 배율
var _p2_tempo := 0.86            ## 2단계 기술 시간 배율
var stagger: float = 0.0
var stagger_max: float = 0.0     ## 0이면 무력화 없음
var groggy_time: float = 2.5
var orders: Array = []           ## 이번 칸에 낸 공격(World가 예고를 띄우고 lead초 뒤 판정)
var summoner := -1               ## 불러낸 보스 id(부르기로 나온 졸개, g1.3.129)
var requests: Array = []         ## 이번 칸에 낸 기술 행동(부르기·순간이동 — World가 처리, g1.3.129)
var _acted := 0                  ## 지금 기술에서 낸 행동 수(acts)
var _last_center := Vector2.ZERO ## 앞 판정 자리(on = prev)
var air: float = 0.0             ## 도약 높이(m, 화면)
var move_n: int = 0              ## 지금까지 시작한 기술 수(화면이 새 기술을 알아봄)
var _gap: float = 0.0
var _gap_range := Vector2(0.4, 0.9)
var _strafe: float = 1.0
var _lunge_done: Array = []
var _sent: int = 0               ## 이번 기술에서 낸 판정 수
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _locked := false
var _wander_goal := Vector2.INF
var _wander_wait: float = 0.0

const HURT_TIME := 0.18          ## Q3 4-2: 맞으면 짧게 움찔
const KNOCK_DECAY := 14.0
const REPATH := 0.35             ## 설계서 4장: 적은 0.35초마다만 길을 다시 찾는다
const REACH_SLACK := 0.15        ## 닿는 거리 여유(m): 몸 밀어내기에 조금 밀려도 다시 걷지 않게(타격 판정은 +0.25까지 닿음)
const TURN_MOVE := 10.0          ## 걸으며 몸 돌리는 빠르기(라디안/초, g1.3.163 — 가는 쪽과 몸이 어긋나면 그만큼 느리게 걷는다)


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
	attacks = cfg.get("attacks", []) as Array
	_base = {}
	near_d = 99.0 if not attacks.is_empty() else reach + REACH_SLACK
	for a: Dictionary in attacks:   # 붙어서 쓰는 공격(d가 0부터) 가운데 가장 짧은 거리까지 다가간다
		var d: Array = a.get("d", [0.0, float(a.get("reach", reach)) + REACH_SLACK])
		if float(d[0]) <= 0.0:
			near_d = minf(near_d, float(d[1]))
	if near_d > 90.0:
		near_d = reach + REACH_SLACK
	exp_value = int(cfg.get("exp", 0))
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
		air = 0.0
		_enter(State.DEAD)
		return true
	if stagger_max > 0.0 and state != State.GROGGY:
		stagger += amount * (1.0 + stun * 2.0 + launch)
		if stagger >= stagger_max:
			stagger = 0.0
			air = 0.0
			move = {}
			_enter(State.GROGGY)
			hurt_t = groggy_time
			return false
	if state == State.GROGGY or state == State.MOVE:
		return false
	if stun > HURT_TIME and not poise:   # 굳센 몸(정예·네임드·보스)은 묶이지 않는다
		_enter(State.HURT)
		hurt_t = stun
		return false
	if not poise or state == State.IDLE:
		_enter(State.HURT)
		hurt_t = HURT_TIME
	return false


## 무리가 깨움(플레이어를 봤거나 맞았다).
## 느려짐(더 센 쪽·더 긴 쪽을 남김).
func slow(k: float, t: float) -> void:
	if state == State.DEAD:
		return
	slow_k = maxf(slow_k if slow_t > 0.0 else 0.0, clampf(k, 0.0, 0.8))
	slow_t = maxf(slow_t, t)


func wake() -> void:
	if state == State.IDLE:
		_enter(State.CHASE)


## 쫓던 것을 그만두고 집으로(플레이어가 쓰러졌을 때 등).
func go_home() -> void:
	air = 0.0
	move = {}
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


## 레벨을 정하고 체력·피해에 배수를 곱한다(종류·순위 값 위에). 한 번만 부른다.
func set_level(lv: int, hp_k: float, dmg_k: float) -> void:
	level = maxi(lv, 1)
	hp_max *= hp_k
	hp = hp_max
	dmg *= dmg_k


## 주인공이 몸으로 밀 수 없는 무거운 몸: 정예(거구)·네임드·보스(g1.3.34).
func heavy() -> bool:
	return poise or rank != "normal"


func targetable() -> bool:
	return state != State.DEAD and state != State.RETURN


func tick(dt: float, w: World) -> void:
	strike_now = false
	slow_t = maxf(slow_t - dt, 0.0)
	orders.clear()
	requests.clear()
	for k: String in move_cd:
		move_cd[k] = maxf(float(move_cd[k]) - dt, 0.0)
	state_t += dt
	cd_t = maxf(cd_t - dt, 0.0)
	speed_now = 0.0
	_knock(dt, w.nav)
	var pl := w.player
	var to_pl := pl.pos - pos
	var dist := to_pl.length() - radius - pl.radius
	match state:
		State.IDLE:
			if pl.alive and dist < aggro and not w.in_safe(pl.pos) and w.nav.line_clear(pos, pl.pos):
				w.wake_pack(self)
			elif wander_r > 0.0:
				_wander(dt, w)
			elif leader != null and leader.state == State.IDLE:
				_follow_leader(dt, w)
		State.CHASE:
			if not pl.alive or pos.distance_to(home) > leash or w.in_safe(pos):
				_enter(State.RETURN)
			elif not moves.is_empty():
				_boss_think(dt, w, dist, to_pl)
			elif not attacks.is_empty() and cd_t <= 0.0 and _try_attack(w, dist, to_pl):
				pass
			elif attacks.is_empty() and dist <= reach + REACH_SLACK and cd_t <= 0.0:
				attack_dir = to_pl.normalized()
				_enter(State.WINDUP)
			elif dist > near_d:
				# g1.3.163: 닿는 거리 안에서는 걷지 않는다(예전 0.85배 — 붙은 채 밀치며 제자리걸음 = 문워크).
				# 가까우면 둘러싸는 자리(슬롯)로 — 앞 몹 뒤에 줄 서지 않고 옆으로 돌아 다가온다(디아블로·로아 무리 움직임)
				_go_toward(_surround_goal(w, pl, dist), run_speed, dt, w.nav)
			else:
				_turn(to_pl.angle(), dt, 10.0)
		State.WINDUP:
			# 준비 동작 동안 몸을 상대 쪽으로 천천히 튼다(마지막 30%는 고정 — 피할 틈)
			if state_t < windup * 0.7 and pl.alive:
				attack_dir = attack_dir.slerp(to_pl.normalized(), clampf(dt * 6.0, 0.0, 1.0))
			_turn(attack_dir.angle(), dt, 12.0)
			# 뛰어들기: 준비 끝 LUNGE_T초 동안 미끄러지듯 앞으로(g1.3.142 — 예전엔 판정 순간 한 틱에 1.4~1.8m를 옮겨
			# 「공격할 때 순간이동」으로 보였다, QA 12-21). 막히면 거기서 멈춘다.
			if lunge > 0.0:
				var lt := minf(LUNGE_T, windup * 0.5)
				var t0 := maxf(state_t - dt, windup - lt)
				var t1 := minf(state_t, windup)
				if t1 > t0:
					var to := pos + attack_dir * lunge * (t1 - t0) / lt
					if w.nav.walkable(to) and w.nav.line_clear(pos, to):
						pos = to
			if state_t >= windup:
				strike_now = true
				cd_t = cooldown
				_enter(State.RECOVER)
		State.RECOVER:
			if state_t >= recover:
				_enter(State.CHASE)
		State.MOVE:
			_tick_move(dt, w)
		State.GROGGY:
			hurt_t -= dt
			if hurt_t <= 0.0:
				_gap = 0.2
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


# ------------------------------------------------------------------ 보스·네임드 기술(g1.3.110)

## 기술 묶음을 단다. defs = 이름 → 정의(balance boss.moves), names = 이 개체가 쓰는 기술 이름들.
func set_moves(defs: Dictionary, names: Array, cfg: Dictionary) -> void:
	moves.clear()
	for n: String in names:
		if defs.has(n):
			var d: Dictionary = (defs[n] as Dictionary).duplicate()
			d["id"] = n
			moves.append(d)
			move_cd[n] = float(d.get("first_cd", 0.0))
	phase2_at = float(cfg.get("phase2_at", 0.0))
	tempo = float(cfg.get("tempo", 1.0))
	min_lead = float(cfg.get("min_lead", 0.0))
	_p2_gap = float(cfg.get("phase2_gap", 0.55))
	_p2_tempo = float(cfg.get("phase2_tempo", 0.86))
	var g: Array = cfg.get("gap", [0.4, 0.9])
	_gap_range = Vector2(float(g[0]), float(g[1]))
	stagger_max = hp_max * float(cfg.get("stagger", 0.0))
	groggy_time = float(cfg.get("groggy", 2.5))


## 쫓는 중(기술 쓰는 개체): 2단계 문턱 → 포효. 쉬는 틈이면 옆걸음, 아니면 거리에 맞는 기술을 고른다(없으면 다가감).
func _boss_think(dt: float, w: World, dist: float, to_pl: Vector2) -> void:
	if phase == 1 and phase2_at > 0.0 and hp < hp_max * phase2_at:
		phase = 2
		tempo *= _p2_tempo
		_gap_range *= _p2_gap
		var roar := _move_def("roar")
		if not roar.is_empty():
			_start_move(roar, w)
			return
	_gap -= dt
	if _gap > 0.0:
		# 옆걸음: 상대를 보며 둘레를 돈다(너무 멀면 다가가며, 너무 가까우면 물러나며)
		var n := to_pl.normalized() if to_pl.length_squared() > 1e-4 else Vector2.RIGHT
		var side := Vector2(-n.y, n.x) * _strafe
		var want := side * 0.8 + n * clampf((dist - 2.6) * 0.5, -0.6, 0.8)
		var goal := pos + want.normalized() * 1.5
		if not w.nav.walkable(goal):
			_strafe = -_strafe
		else:
			# g1.3.163(성훈 님 「대각선으로 미끄러지는 문워크」): 옆걸음 동작이 없으니 옆으로 걸을 땐 몸을 가는 쪽으로 돌려
			# 걷는다(상대를 본 채 옆으로 미끄러지면 앞으로 걷는 다리가 옆으로 가 문워크가 된다). 거리를 재는 원을 도는 모습.
			var wd := want.normalized()
			_turn(wd.angle(), dt, 9.0)
			var k := clampf(cos(angle_difference(facing, wd.angle())), 0.0, 1.0)
			var step := wd * walk_speed * 1.1 * k * dt
			if k > 0.05 and w.nav.walkable(pos + step):
				pos += step
				speed_now = walk_speed * 1.1 * k
		return
	var pick := _pick_move(w, dist)
	if pick.is_empty():
		if dist > 1.0:
			_go_toward(w.player.pos, run_speed, dt, w.nav)
		else:
			_turn(to_pl.angle(), dt, 10.0)
		return
	_start_move(pick, w)


## 일반 몹 공격 고르기(g1.3.184): 거리(d)·대기(cd)가 맞는 것 가운데 무게로 하나, 방금 쓴 것은 무게 절반.
## 고른 게 없으면 false(계속 다가감).
func _try_attack(w: World, dist: float, to_pl: Vector2) -> bool:
	if _base.is_empty():   # 순위·레벨 배율이 다 곱해진 뒤의 값을 기본으로(처음 공격할 때 한 번)
		_base = {"reach": reach, "arc": arc, "windup": windup, "recover": recover, "dmg": dmg, "lunge": lunge}
	var cands: Array = []
	var total := 0.0
	for a: Dictionary in attacks:
		var id := str(a.get("id", ""))
		if float(move_cd.get("a_" + id, 0.0)) > 0.0:
			continue
		var r := float(a.get("reach", _base["reach"]))
		var d: Array = a.get("d", [0.0, r + REACH_SLACK])
		if dist < float(d[0]) or dist > float(d[1]):
			continue
		var wt := float(a.get("w", 1.0)) * (0.5 if id == attack_id else 1.0)
		cands.append([a, wt])
		total += wt
	if cands.is_empty():
		return false
	var x := w.rng.range_f(0.0, total)
	var pick: Dictionary = cands[cands.size() - 1][0]
	for c: Array in cands:
		x -= float(c[1])
		if x <= 0.0:
			pick = c[0]
			break
	attack_id = str(pick.get("id", ""))
	reach = float(pick.get("reach", _base["reach"]))
	arc = float(pick.get("arc", _base["arc"]))
	windup = float(pick.get("windup", _base["windup"]))
	recover = float(pick.get("recover", _base["recover"]))
	dmg = float(_base["dmg"]) * float(pick.get("dmg_k", 1.0))
	lunge = float(pick.get("lunge", 0.0))
	attack_anim = pick.get("anim", []) as Array
	if pick.has("cd"):
		move_cd["a_" + attack_id] = float(pick["cd"])
	attack_dir = to_pl.normalized()
	_enter(State.WINDUP)
	return true


func _reset_attack() -> void:
	if _base.is_empty() or attacks.is_empty():
		return
	reach = float(_base["reach"])
	arc = float(_base["arc"])
	windup = float(_base["windup"])
	recover = float(_base["recover"])
	dmg = float(_base["dmg"])
	lunge = float(_base["lunge"])
	attack_anim = []


func _move_def(id: String) -> Dictionary:
	for m: Dictionary in moves:
		if str(m["id"]) == id:
			return m
	return {}


## 거리·대기·단계가 맞는 기술 가운데 무게(weight)로 하나(같은 기술 연달아 덜 나오게 무게 절반).
func _pick_move(w: World, dist: float) -> Dictionary:
	var cands: Array = []
	var total := 0.0
	for m: Dictionary in moves:
		if str(m["id"]) == "roar" or float(move_cd.get(m["id"], 0.0)) > 0.0 or int(m.get("phase", 1)) > phase:
			continue
		var r: Array = m.get("range", [0.0, 99.0])
		if dist < float(r[0]) or dist > float(r[1]):
			continue
		var wt := float(m.get("weight", 1.0)) * (0.5 if not move.is_empty() and str(move.get("id", "")) == str(m["id"]) else 1.0)
		cands.append([m, wt])
		total += wt
	if cands.is_empty():
		return {}
	var x := w.rng.range_f(0.0, total)
	for c: Array in cands:
		x -= float(c[1])
		if x <= 0.0:
			return c[0]
	return cands[cands.size() - 1][0]


func _start_move(m: Dictionary, w: World) -> void:
	move = m
	move_cd[str(m["id"])] = float(m.get("cd", 4.0))
	_sent = 0
	_acted = 0
	_lunge_done = []
	_locked = false
	air = 0.0
	move_n += 1
	attack_dir = (w.player.pos - pos).normalized() if w.player.pos.distance_squared_to(pos) > 1e-4 else Vector2.from_angle(facing)
	_enter(State.MOVE)


## 기술 진행: 시간(tempo 배율)에 따라 몸 돌리기 → 내딛기·돌진·도약 → 판정마다 lead초 앞서 예고를 낸다 → 끝나면 쉬는 틈.
func _tick_move(dt: float, w: World) -> void:
	var t := state_t / tempo
	var t0 := (state_t - dt) / tempo
	var pl := w.player
	var strikes: Array = move.get("strikes", [])
	# 몸 돌리기: 판정 예고가 굳은 동안(예고 ~ 판정 + 0.1초)은 그 방향 그대로, 나머지는 상대 쪽으로
	var frozen := false
	for st: Dictionary in strikes:
		var hit := float(st["t"])
		if t >= hit - _lead(st) and t <= hit + 0.1:
			frozen = true
	if not frozen and not _locked and pl.alive:
		var want := (pl.pos - pos).normalized()
		attack_dir = Vector2.from_angle(rotate_toward(attack_dir.angle(), want.angle(), float(move.get("turn", 5.0)) * dt))
	_turn(attack_dir.angle(), dt, 14.0)
	# 내딛기·돌진(lunges: [[시작, 끝, 거리]])
	for lg: Array in move.get("lunges", []):
		var a := float(lg[0])
		var b := float(lg[1])
		if t > a and t0 < b:
			var span := (minf(t, b) - maxf(t0, a)) / maxf(b - a, 0.01)
			var step := attack_dir * float(lg[2]) * span
			if w.nav.walkable(pos + step):
				pos += step
				speed_now = float(lg[2]) / maxf((b - a) * tempo, 0.01)
	# 도약(leap: {lock, from, to, max, h}): lock 순간 상대 자리로 내릴 곳을 굳히고, from~to 동안 날아간다
	if move.has("leap"):
		var lp: Dictionary = move["leap"]
		if not _locked and t >= float(lp.get("lock", 0.4)):
			_locked = true
			_leap_from = pos
			var goal := pl.pos
			var d := goal - pos
			if d.length() > float(lp.get("max", 11.0)):
				goal = pos + d.normalized() * float(lp.get("max", 11.0))
			if not w.nav.walkable(goal):
				var nw := w.nav.nearest_walkable(goal, 3.0)
				goal = nw if nw != Vector2.INF else pos
			_leap_to = goal
			if goal.distance_squared_to(pos) > 0.01:
				attack_dir = (goal - pos).normalized()
		var a := float(lp.get("from", 0.5))
		var b := float(lp.get("to", 1.1))
		if _locked and t >= a and t <= b + dt:
			var u := clampf((t - a) / maxf(b - a, 0.01), 0.0, 1.0)
			pos = _leap_from.lerp(_leap_to, u)
			air = float(lp.get("h", 2.0)) * 4.0 * u * (1.0 - u)
		elif t > b:
			air = 0.0
	# 기술 행동(g1.3.129, acts: [{t, do: summon·blink, ...}]): 부르기·순간이동은 World가 처리
	var acts: Array = move.get("acts", [])
	while _acted < acts.size():
		var ac: Dictionary = acts[_acted]
		if t < float(ac["t"]):
			break
		requests.append(ac)
		_acted += 1
	# 판정 예고: hit - lead 순간에 모양·자리를 굳혀 World에 넘긴다
	while _sent < strikes.size():
		var st: Dictionary = strikes[_sent]
		var at := float(st["t"]) - _lead(st)
		if t < at:
			break
		orders.append(_order(st, pl, w.rng))
		_sent += 1
	if t >= float(move.get("time", 2.0)):
		air = 0.0
		var nxt := str(move.get("next", ""))
		if nxt != "" and w.rng.chance(float(move.get("next_p", 0.0))):
			var nd := _move_def(nxt)
			if not nd.is_empty() and int(nd.get("phase", 1)) <= phase:
				_start_move(nd, w)
				return
		_gap = w.rng.range_f(_gap_range.x, _gap_range.y)
		_strafe = 1.0 if w.rng.chance(0.5) else -1.0
		_enter(State.CHASE)


## 예고 시간(기술 시간 기준): 기술마다 정한 lead, 단 min_lead보다 짧지 않게(g1.3.143 — 성훈 님 「너무 빠르다」).
func _lead(st: Dictionary) -> float:
	return maxf(float(st.get("lead", 0.4)), min_lead)


## 판정 하나를 굳힌다: on = self(내 앞 at m) · player(상대 발밑) · leap(내릴 자리).
## g1.3.129: ang = 내 앞에서 돌린 각도(도 — 도는 빛줄기·부채꼴 여러 갈래), side = 옆으로(m), scatter = 이 반지름 안 아무 데나
## (무너지는 바위), linger = 남는 장판(초, tick마다 다시 판정), pull = 맞으면 나 쪽으로 끌어옴(m), on = prev는 앞 판정 자리.
func _order(st: Dictionary, pl: Player, rng: Rng = null) -> Dictionary:
	var shape := str(st.get("shape", "circle"))
	var on := str(st.get("on", "self"))
	var dir := attack_dir.rotated(deg_to_rad(float(st.get("ang", 0.0))))
	var center := pos + dir * float(st.get("at", 0.0)) + Vector2(-dir.y, dir.x) * float(st.get("side", 0.0))
	if on == "player":
		center = pl.pos + dir * float(st.get("at", 0.0))
	elif on == "leap":
		center = _leap_to
	elif on == "prev":
		center = _last_center
	var sc := float(st.get("scatter", 0.0))
	if sc > 0.0 and rng != null:
		center += Vector2.from_angle(rng.range_f(-PI, PI)) * rng.range_f(0.0, sc)
	_last_center = center
	var o := {"shape": shape, "center": center, "dir": dir, "delay": _lead(st) * tempo,
		"linger": float(st.get("linger", 0.0)), "tick": float(st.get("tick", 0.5)), "pull": float(st.get("pull", 0.0)),
		"from": pos,
		"dmg": dmg * float(st.get("dmg", 1.0)), "r": float(st.get("r", 2.5)), "r0": float(st.get("r0", 0.0)),
		"length": float(st.get("length", 4.0)), "width": float(st.get("width", 2.0)), "angle": float(st.get("angle", 120.0)),
		"fx": str(st.get("fx", "slam"))}
	if shape == "cone":
		o["length"] = float(st.get("length", reach + radius + 1.0))
	return o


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
	if s != State.WINDUP and s != State.RECOVER and not _base.is_empty():
		_reset_attack()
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
		# 지난 꺾임점 버리기(g1.3.163): 가까이 왔고 '다음 점이 곧게 보일 때만'. 예전엔 0.3m 안이면 그냥 버려
		# 벽에 막힌 직선으로 가려다 제자리걸음했다(모든 지도 몹 약 5%, 성훈 님 「몹이 끼어 안 온다」).
		while _path.size() >= 2 and pos.distance_squared_to(_path[0]) < 0.36 and nav.line_clear(pos, _path[1]):
			_path.remove_at(0)
		if _path.size() == 1 and pos.distance_squared_to(_path[0]) < 0.01:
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
	if slow_t > 0.0:
		spd *= 1.0 - slow_k
	# 몸 방향 먼저(g1.3.163 문워크): 가려는 쪽과 몸이 많이 어긋나면 돌면서 느리게 — 몸이 보는 쪽으로 걷는다
	_turn(d.angle(), dt, TURN_MOVE)
	var k := clampf(cos(angle_difference(facing, d.angle())), 0.2, 1.0)
	var step := minf(spd * k * dt, ln)
	var before := pos
	var nxt := pos + d / ln * step
	if nav.walkable(nxt):
		pos = nxt
	else:
		# 벽을 따라 미끄러지기(주인공 _slide와 같은 규칙) — 그래도 막히면 바로 길을 다시 찾는다
		var sx := pos + Vector2(nxt.x - pos.x, 0.0)
		var sy := pos + Vector2(0.0, nxt.y - pos.y)
		if nav.walkable(sx) and absf(nxt.x - pos.x) > 1e-4:
			pos = sx
		elif nav.walkable(sy) and absf(nxt.y - pos.y) > 1e-4:
			pos = sy
		_repath = 0.0
	# 걷기 동작 빠르기 = 실제로 움직인 만큼(막혀 못 가면 서 있는 동작 — 제자리걸음 없음)
	speed_now = pos.distance_to(before) / maxf(dt, 1e-4)


## 둘러싸는 자리(g1.3.163, 성훈 님 12-21 「몹이 막히면 옆으로 돌아 자연스럽게 다가오게」): 상대에게 4.5m 안이면
## 같은 무리 몹이 내 앞길(상대 쪽 1.3m 폭)을 막고 있을 때 상대 둘레의 옆 자리(몹마다 정해진 쪽, 35~70°)를 노린다.
func _surround_goal(w: World, pl: Player, dist: float) -> Vector2:
	if dist > 4.5:
		return pl.pos
	var to_me := pos - pl.pos
	if to_me.length_squared() < 1e-4:
		return pl.pos
	var dir := -to_me.normalized()
	var blocked := false
	for o in w.hash.query(pos, dist + radius, 1.2):
		if o == self or (o as Enemy).state == State.DEAD:
			continue
		var rel := (o as Entity).pos - pos
		var along := rel.dot(dir)
		if along > 0.0 and along < dist + radius and absf(rel.cross(dir)) < (o as Entity).radius + radius * 0.8:
			blocked = true
			break
	if not blocked:
		return pl.pos
	var side := 1.0 if id % 2 == 0 else -1.0
	var ang := deg_to_rad(35.0 + float(id % 3) * 17.0) * side
	var ring := pl.radius + radius + minf(reach, near_d) * 0.8
	var slot := pl.pos + to_me.normalized().rotated(ang) * ring
	if not w.nav.walkable(slot):
		slot = pl.pos + to_me.normalized().rotated(-ang) * ring
		if not w.nav.walkable(slot):
			return pl.pos
	return slot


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
