extends RefCounted
## 걸어서 피하는 사람 한 판(dodge_bot 측정과 test_dodge 시험이 같이 씀, g1.3.242, 성훈 님 12-22 「결국 다 맞을 수 밖에 없는 패턴들 아냐?」).
## 진짜 규칙(World)을 그대로 돌린다: 적의 공격 순번·겹침·벽·쫓아오며 겨눔이 다 들어 있다.
## 이 사람은 대시를 쓰지 않고, 예고가 뜬 지 react초가 지나야 알아채고, 걷기 speed로 가장 덜 위험한 쪽으로 간다. 위험이 없으면 가장 가까운 적 곁(1.6m)에 붙는다.

const Hand := preload("res://tests/human_hand.gd")
const DIRS := 16
const HOLDS: Array[float] = [0.2, 0.4, 0.7, 1.1]
const LOOK := 1.5      ## 내다보는 시간(초)
const STEP := 0.075


## human = 사람 손(tests/human_hand.gd)으로 피할 자리를 한 곳씩 눌러 걷는다. 끄면 몸을 마음대로 모는 이론값 = 「공격 자체에 피할 자리와 틈이 있나」만 본다.
## 돌려줌: {hits 맞은 수, by {무엇: 수}, struck 받은 공격 수(예고가 뜬 것), kinds}
static func run(w: World, foes: Array[Enemy], secs: float, react: float, speed: float, stay := 1.6, human := false) -> Dictionary:
	var pl := w.player
	pl.speed = speed
	pl._speed_base = speed
	var cmd := PlayerCmd.new()
	var hand := Hand.new(foes.size() + 1)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var seen := {}          # 위협 → 처음 보인 때
	var by := {}
	var hits := 0
	var struck := 0
	var plan: Array = [Vector2.ZERO, 0.0]
	var trace: Array = []
	for i in int(secs / w.dt):
		pl.hp = pl.hp_max
		for e in foes:
			e.hp = e.hp_max
		var all := _threats(w, foes)
		var now: Array = []
		var keys := {}
		for t: Dictionary in all:
			keys[t["key"]] = true
		for k: Variant in seen.keys():   # 끝난 위협은 잊는다(같은 적의 다음 공격은 새로 알아채야 한다)
			if not keys.has(k):
				seen.erase(k)
		for t: Dictionary in all:
			if not seen.has(t["key"]):
				seen[t["key"]] = w.time
				struck += 1
			if w.time - float(seen[t["key"]]) >= react:
				now.append(t)
		if i % 2 == 0:
			plan = _choose(w, now, speed, stay, foes, plan)
		var go: Vector2 = plan[0] if float(plan[1]) > 0.0 else Vector2.ZERO
		plan[1] = maxf(float(plan[1]) - w.dt, 0.0)
		cmd.move_held = go != Vector2.ZERO
		cmd.move_pressed = false
		cmd.cursor = pl.pos + go * 6.0
		if human:
			cmd.cursor = pl.pos + go * maxf(speed * float(plan[1]), 1.0)   # 사람은 방향이 아니라 설 자리를 누른다
			w.step(hand.act(w, cmd))
		else:
			w.step(cmd)
		for ev: Dictionary in w.events.drain():
			if ev["kind"] == &"player_hurt":
				hits += 1
				var why := _why(w, all, ev)
				by[why] = int(by.get(why, 0)) + 1
				trace.append([snappedf(w.time, 0.01), why, ev["dmg"], ev["from"], pl.pos])
	return {"hits": hits, "struck": struck, "by": by, "trace": trace}


static func _why(w: World, all: Array, ev: Dictionary) -> String:
	var best := "?"
	var bd := 1e9
	for t: Dictionary in all:
		var d := float(t["left"]) + (t["at"] as Vector2).distance_to(ev["from"])
		if d < bd:
			bd = d
			best = str(t["name"])
	return best


static func _threats(w: World, foes: Array[Enemy]) -> Array:
	var out: Array = []
	for pd: Dictionary in w._enemy_pending:
		var o: Dictionary = pd["o"]
		var e := w.enemy_by_id(int(pd["id"]))
		out.append({"key": hash([pd["id"], o["center"], o["dir"], o["delay"], e.move_n if e != null else 0]), "k": "o", "o": o, "left": float(pd["left"]), "at": o["center"],
			"name": "%s·%s" % [e.kind if e != null else "?", str(e.move.get("id", "lob")) if e != null and e.state == Enemy.State.MOVE else "lob"]})
	for wl: Dictionary in w._enemy_walls:
		var o: Dictionary = wl["o"]
		if not bool(wl["hit"]):
			out.append({"key": hash([wl["id"], o["center"], "w"]), "k": "w", "o": o, "left": 0.0, "gone": float(wl["at"]), "at": o["center"], "name": "벽"})
	for e in w.enemies:   # 부른 졸개까지
		if e.state == Enemy.State.WINDUP and not e.lobbing and e.shot.is_empty():
			out.append({"key": "m%d" % e.id, "k": "m", "e": e, "left": maxf(e.windup - e.state_t, 0.0), "at": e.pos, "name": "%s·%s" % [e.kind, e.attack_id if e.attack_id != "" else "기본"]})
		elif e.state == Enemy.State.WINDUP and not e.lobbing and e.state_t >= e.aim_lock():   # 겨눔이 굳은 뒤(활·지팡이를 치켜든 몸이 보인다)
			out.append({"key": "a%d" % e.id, "k": "a", "e": e, "left": maxf(e.windup - e.state_t, 0.0), "at": e.pos, "name": "%s·겨눔" % e.kind})
	for s: Dictionary in w.shots:
		out.append({"key": "a%d" % int(s["from"]), "k": "s", "s": s, "left": 0.0, "at": s["pos"], "name": "%s·쏨" % str(s["kind"])})
	return out


## 그 자리(p, 앞으로 t초)에서 이 위협에 맞나
static func _hit(w: World, t: Dictionary, p: Vector2, at: float) -> bool:
	var pr := w.player.radius + 0.12
	match str(t["k"]):
		"o":
			return absf(float(t["left"]) + STEP * 0.5 - at) <= STEP * 0.75 and World.order_hits(t["o"], p, pr)
		"w":
			var o: Dictionary = t["o"]
			var d := float(t["gone"]) + float(o["speed"]) * at
			return d <= float(o["length"]) and World.wall_hits(o, d - float(o["speed"]) * STEP, d, p, pr)
		"m":
			if absf(float(t["left"]) + STEP * 0.5 - at) > STEP * 0.75:
				return false
			var e: Enemy = t["e"]
			var body := e.pos + e.attack_dir * e.lunge * clampf(float(t["left"]) / e.lunge_t, 0.0, 1.0)
			var v := p - body
			return v.length() - e.radius - pr <= e.reach + 0.3 and absf(angle_difference(e.attack_dir.angle(), v.angle())) <= deg_to_rad(e.arc) * 0.5 + 0.25
		"a":
			var e: Enemy = t["e"]
			var fly := at - float(t["left"])
			var v := float(e.shot["speed"])
			var q := e.pos + e.attack_dir.normalized() * (e.radius + 0.35 + v * fly)
			return fly > 0.0 and fly <= float(e.shot["life"]) \
				and Geometry2D.get_closest_point_to_segment(p, q - e.attack_dir.normalized() * v * STEP, q).distance_to(p) <= float(e.shot["r"]) + pr
		"s":
			var s: Dictionary = t["s"]
			var q: Vector2 = (s["pos"] as Vector2) + (s["vel"] as Vector2) * at
			return at <= float(s["life"]) and Geometry2D.get_closest_point_to_segment(p, q - (s["vel"] as Vector2) * STEP, q).distance_to(p) <= float(s["r"]) + pr
	return false


## 갈 쪽과 갈 시간 [dir, hold]. 지금 가던 길(keep)이 아직 안전하면 그대로 간다(갈팡질팡하지 않게).
static func _choose(w: World, ts: Array, speed: float, stay: float, foes: Array[Enemy], keep: Array) -> Array:
	var pos := w.player.pos
	if ts.is_empty():
		var foe: Enemy = null
		for e in foes:
			if e.targetable() and (foe == null or e.pos.distance_squared_to(pos) < foe.pos.distance_squared_to(pos)):
				foe = e
		if foe != null and foe.pos.distance_to(pos) > stay + foe.radius:
			return [(foe.pos - pos).normalized(), STEP]
		return [Vector2.ZERO, 0.0]
	if _cost(w, ts, pos, keep[0], keep[1], speed, foes) < 0.6:
		return keep
	var best: Array = [Vector2.ZERO, 0.0]
	var best_c := _cost(w, ts, pos, Vector2.ZERO, 0.0, speed, foes)
	for k in DIRS:
		var d := Vector2.from_angle(TAU * float(k) / float(DIRS))
		for h: float in HOLDS:
			var c := _cost(w, ts, pos, d, h, speed, foes)
			if c < best_c - 1e-4:
				best_c = c
				best = [d, h]
	return best


static func _cost(w: World, ts: Array, pos: Vector2, d: Vector2, h: float, speed: float, foes: Array[Enemy]) -> float:
	var c := h * 0.05
	var p := pos
	var t := 0.0
	while t < LOOK:
		if t < h:
			var nx := p + d * speed * minf(STEP, h - t)
			if w.nav.walkable(nx):
				p = nx
		t += STEP
		for th: Dictionary in ts:
			if _hit(w, th, p, t):
				c += 1.0 + 0.2 / t
	for e in foes:   # 몸 사이에 끼는 자리는 피한다
		c += maxf(1.4 - p.distance_to(e.pos), 0.0) * 0.12
	return c
