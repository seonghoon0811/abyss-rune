class_name RuneTurns
extends RefCounted
## 켜진 룬(공격 순번)과 빛 끊기(g1.3.216·217, 기획서 17 2장). 숫자는 balance.json의 turns.
##
## 순번: 둘러싼 적이 한꺼번에 치지 않는다. 몸의 룬이 켜진 적만 치고, 함께 켜질 수 있는 수에 끝이 있다(전체 + 역할마다).
##       가장 오래 기다린 적부터 켜지고, 화면 밖에 있는 적은 켜지지 못한다(보이지 않는 곳에서 맞는 일이 없다).
##       못 켜진 적은 멈춰 서지 않고 둘레를 돈다(Enemy._wait_turn).
## 빛 끊기: 켜진 적을 치기 전에 쓰러뜨리면 그 빛이 가까운 적 셋에게 튀어 상처를 입히고 잠깐 묶는다.
##       튄 빛에 켜진 적이 쓰러지면 또 튄다(chain번까지).
## 네임드·보스는 순번 밖이다(기술 차례가 따로 있다). 다만 기술을 쓰는 동안은 한 자리로 세어, 그만큼 졸개가 덜 친다.
## 다가오는 박자(성훈 님 12-22 15:35 「나오자마자 몹 확 몰려와서 바로 죽냐」「존나 빨리와서 존나 빨리 공격해서」):
##       늦게 알아채고(aggro_max) · 알아챈 뒤 잠깐 살피고(notice) · 나보다 느리게 다가오고(run_k·run_max) · 닿자마자 치지 않고(settle) ·
##       잇달아 켜지는 사이를 띄우고(gap) · 치기 전 준비를 길게 보인다(windup_k). 적 레벨이 낮을수록 더 느슨하다(tiers).

const NEAR := 2.5              ## 닿는 거리에서 이만큼 안이면 곁에 온 것(순번을 바라고 둘레를 돈다)
const PASS := 2.5              ## 차례를 받고 이만큼 못 치면 다음 적이 먼저 친다(초)

var cfg: Dictionary = {}
var breaks: int = 0            ## 빛 끊기 횟수(시험·봇)
var _sparks: Array[Dictionary] = []   ## 날아가는 빛 {t, from, targets, dmg, depth}
var _asked: Array[Enemy] = []  ## 지난 칸에 순번을 바란 적(오래 기다린 차례 비교)
var _asking: Array[Enemy] = []
var _lit: Dictionary = {"all": 0}      ## 역할 → 켜진 수(이번 칸)
var _last_lit := -99.0
var _last_jeer := -99.0
var _dark_until := -1.0        ## 빛이 끊긴 뒤 새로 켜지지 못하는 시각까지


func _init(c: Dictionary) -> void:
	cfg = c


func reset() -> void:
	_sparks.clear()
	_asked.clear()
	_asking.clear()
	_dark_until = -1.0
	_last_lit = -99.0
	_last_jeer = -99.0


func covers(map_id: String, zone: String) -> bool:
	var z: Dictionary = cfg.get("zones", {})
	return z.has("*") or zone in (z.get(map_id, []) as Array)


## 이 적을 순번 규칙에 넣고, 레벨 단에 맞춰 다가오는 박자를 늦춘다.
func enlist(e: Enemy) -> void:
	if e.rank == "boss" or e.swarm:   # 재 떼는 제 차례 규칙이 따로 있다(World._swarm_turns)
		return
	var t := tier(e.level)
	if e.rank == "named":   # 순번은 안 받지만 첫 기술 전에 살피는 시간은 둔다(만나자마자 한 대 맞지 않게)
		e.settle = float(t["settle"])
		e.notice = float(cfg["notice"])
		e.run_speed = minf(e.run_speed, float(t["run_max"]))
		e.pace(float(t["named_tempo"]))
		return
	e.turns = true
	e.aggro = clampf(e.aggro, float(cfg["aggro_min"]), float(t["aggro_max"]))
	e.run_speed = minf(maxf(e.run_speed * float(t["run_k"]), minf(e.run_speed, float(cfg["run_min"]))), float(t["run_max"]))
	e.windup_k = float(t["windup_k"])
	e.windup *= e.windup_k
	e.settle = float(t["settle"])
	e.notice = float(cfg["notice"]) * (1.0 + 0.35 * float(e.id % 4))   # 무리가 한 몸처럼 튀어나오지 않게 조금씩 어긋남


static func role(e: Enemy) -> String:
	if e.blast_r > 0.0:
		return "bomb"
	if not e.shot.is_empty():
		return "shot"
	return "elite" if e.rank == "elite" else "melee"


func shot_range() -> float:
	return float(cfg["shot_range"])


## 화면 안인가(45° 쿼터뷰, 16:9). 위 10m·아래 6.1m, 아래쪽이 좁은 사다리꼴에서 몸 반지름만큼 안쪽.
func on_screen(at: Vector2, focus: Vector2) -> bool:
	var d := at - focus
	var up := -(d.x + d.y) * 0.70710678
	var side := (d.x - d.y) * 0.70710678
	var v: Dictionary = cfg["view"]
	var top := float(v["up"])
	var low := float(v["down"])
	if up > top or up < -low:
		return false
	return absf(side) <= lerpf(float(v["half_near"]), float(v["half_far"]), (up + low) / (top + low))


## 한 칸을 시작하며 지금 켜진 수를 센다.
func begin(w: World) -> void:
	_asked = _asking
	_asking = []
	_lit = {"all": 0}
	for e in w.active:
		if e.lit_t > 0.0 and e.state != Enemy.State.DEAD:
			_count(e)
		elif e.state == Enemy.State.MOVE:
			_lit["all"] = int(_lit["all"]) + 1
	if w.tick % HOLD_EVERY == 0:
		_make_room(w)
	_tick_sparks(w)


const HOLD_EVERY := 12        ## 몇 칸마다 물러설 적을 다시 고르나
const ROOM := 2.4             ## 지켜보는 이들 사이의 틈이 이보다 좁으면 벌려 선다(m)
const JEER_GAP := 0.8         ## 으르렁대는 몸짓 사이(초)
const JEER_REST := 5.0        ## 한 번 한 이가 쉬는 시간(초)
const JEER_TIME := 1.6        ## 그 몸짓의 길이(초)
const LEAD_NEAR := 16.0       ## 이 안에 이름 있는 적이 싸우고 있으면(m)

## 이름 있는 적이나 보스와 싸우는 동안에는 가까운 몇만 끼어들고 나머지는 둘레에서 지켜본다(g1.3.882).
## 광산 무리 수십이 톨에게 겹쳐 서서 톨의 몸과 붉은 자리가 보이지 않았다. 내가 다가간 적은 곧 가까운 몇에 들어 맞서 싸운다.
func _make_room(w: World) -> void:
	var lead := false
	var crowd: Array[Enemy] = []
	for e in w.active:
		if e.state in [Enemy.State.IDLE, Enemy.State.RETURN, Enemy.State.DEAD]:
			e.hold = 0.0
		elif e.rank in ["named", "boss"]:
			lead = lead or e.pos.distance_to(w.player.pos) < LEAD_NEAR
		elif e.turns and e.shot.is_empty() and e.post == "":
			crowd.append(e)
	if not lead:
		for e in crowd:
			e.hold = 0.0
		return
	var far := func(e: Enemy) -> float:   # 이미 나선 적은 웬만하면 그대로(자리가 자꾸 바뀌지 않게), 정예는 먼저
		return e.pos.distance_to(w.player.pos) - (1.2 if e.hold <= 0.0 else 0.0) - (3.0 if e.rank == "elite" else 0.0)
	crowd.sort_custom(func(a: Enemy, b: Enemy) -> bool: return far.call(a) < far.call(b))
	var ring: float = cfg["lead_ring"]
	var watch: Array[Enemy] = []
	for i in crowd.size():
		var e := crowd[i]
		e.hold = 0.0 if i < int(cfg["lead_near"]) else ring + float(e.id % 4) * 0.7
		if e.hold > 0.0 and e.pos.distance_to(w.player.pos) < e.hold + 3.0:
			watch.append(e)
	_spread(watch, w.player.pos)
	_jeer(watch, w)


## 지켜보는 무리가 한쪽에 뭉치지 않게: 둘레를 따라 옆 사람과의 틈을 재어, 좁은 쪽에서 넓은 쪽으로 옮기게 한다(g1.3.913).
static func _spread(watch: Array[Enemy], at: Vector2) -> void:
	var n := watch.size()
	if n < 2:
		return
	watch.sort_custom(func(a: Enemy, b: Enemy) -> bool: return (a.pos - at).angle() < (b.pos - at).angle())
	for i in n:
		var e := watch[i]
		var a := (e.pos - at).angle()
		var next := fposmod((watch[(i + 1) % n].pos - at).angle() - a, TAU) * e.hold
		var prev := fposmod(a - (watch[(i + n - 1) % n].pos - at).angle(), TAU) * e.hold
		e.drift = signf(next - prev) if minf(next, prev) < ROOM and absf(next - prev) > 0.6 else 0.0


## 지켜보는 이 가운데 하나씩 제 몸짓으로 으르렁댄다(_jeer 동작, g1.3.913). 방금 한 이는 한동안 쉰다.
func _jeer(watch: Array[Enemy], w: World) -> void:
	if w.time - _last_jeer < JEER_GAP:
		return
	var pick: Enemy = null
	for e in watch:
		if e.jeer_t <= 0.0 and w.time - e.jeer_at > JEER_REST and e.drift == 0.0 and on_screen(e.pos, w.player.pos) and (pick == null or e.jeer_at < pick.jeer_at):
			pick = e
	if pick == null:
		return
	_last_jeer = w.time
	pick.jeer_at = w.time + float(pick.id % 5) * 0.3   # 늘 같은 차례로 돌지 않게
	pick.jeer_t = JEER_TIME
	w.events.push(&"foe_cue", {"id": pick.id, "cue": "jeer", "t": JEER_TIME})


func _count(e: Enemy) -> void:
	var r := role(e)
	_lit["all"] = int(_lit["all"]) + 1
	_lit[r] = int(_lit.get(r, 0)) + 1


func tier(lv: int) -> Dictionary:
	var tiers: Array = cfg["tiers"]
	for t: Dictionary in tiers:
		if lv <= int(t["lv"]):
			return t
	return tiers[tiers.size() - 1]


## 지금 켜져도 되나. 된다고 하면 바로 켜진 수에 넣는다(같은 칸에 둘이 넘치지 않게).
func ask(e: Enemy, w: World) -> bool:
	if not on_screen(e.pos, w.player.pos) or not w.foe_rules.may(e):
		return false
	_asking.append(e)
	var c := tier(w.player.level)
	if w.time < _dark_until or w.time - _last_lit < float(c["gap"]):
		return false
	var r := role(e)
	if int(_lit["all"]) >= int(c["all"]) or int(_lit.get(r, 0)) >= int(c[r]):
		return false
	for o in _asked:
		if o != e and o.lit_at < e.lit_at and o.called_t < PASS and o.state == Enemy.State.CHASE and o.cd_t <= 0.0 and role(o) == r and on_screen(o.pos, w.player.pos):
			return false   # 더 오래 기다린 적이 있다
	e.called_t += w.dt
	return true


func light(e: Enemy, w: World) -> void:
	e.lit_t = e.windup + maxf(e.cooldown, e.recover)
	e.lit_at = w.time
	e.called_t = 0.0
	_last_lit = w.time
	_count(e)
	w.events.push(&"rune_lit", {"id": e.id})


## 쓰러진 적이 켜져 있었으면 빛이 튄다. depth = 이 빛이 몇 번째로 튄 것인가.
func on_kill(e: Enemy, w: World, depth := 0) -> void:
	if not e.cut or not bool(cfg["break_on"]):
		return
	e.cut = false
	breaks += 1
	_dark_until = w.time + float(cfg["dark"])
	var big := e.rank == "elite"
	var reach := float(cfg["break_r_elite"] if big else cfg["break_r"])
	var most := int(cfg["break_n_elite"] if big else cfg["break_n"])
	var near: Array[Enemy] = []
	if depth < int(cfg["chain"]):
		for o in w.enemies:
			if o != e and o.targetable() and o.pos.distance_to(e.pos) - o.radius <= reach:
				near.append(o)
		near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
			return a.pos.distance_squared_to(e.pos) < b.pos.distance_squared_to(e.pos))
		near.resize(mini(near.size(), most))
	var to: Array[Vector2] = []
	for o in near:
		to.append(o.pos)
	w.events.push(&"rune_break", {"id": e.id, "pos": e.pos, "to": to, "big": big, "depth": depth, "fly": float(cfg["spark_t"])})
	if not near.is_empty():
		_sparks.append({"t": float(cfg["spark_t"]), "from": e.pos, "targets": near, "dmg": e.hp_max * float(cfg["break_hp"]), "depth": depth})


func _tick_sparks(w: World) -> void:
	var due: Array[Dictionary] = []
	for i in range(_sparks.size() - 1, -1, -1):
		_sparks[i]["t"] = float(_sparks[i]["t"]) - w.dt
		if float(_sparks[i]["t"]) <= 0.0:
			due.append(_sparks[i])
			_sparks.remove_at(i)
	for s in due:
		for o: Enemy in s["targets"]:
			if not o.targetable():
				continue
			var dir := (o.pos - (s["from"] as Vector2)).normalized()
			var dmg := float(s["dmg"])
			var died := o.take_hit(dmg, dir, 0.0, float(cfg["stun"]), 0.0, w.time)
			w.wake_pack(o)
			w.dmg_by["break"] = float(w.dmg_by.get("break", 0.0)) + dmg
			w.events.push(&"hit", {"id": o.id, "dmg": o.last_dmg, "block": o.last_blocked, "crit": false, "pos": o.pos, "dir": dir,
				"died": died, "combo": 0, "skill": &"break", "src": "auto", "auto": &"break"})
			if died:
				w.kill_by_light(o, dir, int(s["depth"]) + 1)
