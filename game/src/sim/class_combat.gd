class_name ClassCombat
extends RefCounted
## 직업 전투 장치(g1.3.113, knowledge/claude/직업-3종-스킬-기준서-v1.md): 날아가는 판정(화살·룬 탄) · 바닥에 남는 것
## (신호 화살 빛 기둥 · 새벽 화살비 · 새긴 문자 · 등불 결계 · 불길) · 사냥감 표식 · 문자 읽기(겹치면 터짐).
## World가 하나 갖고 매 칸 tick()을 부른다. 피해 계산·사건은 World의 것을 그대로 쓴다(strike_area · hit_enemy).
## 위치는 땅 평면 Vector2(3D x, z), 시간은 초.

var w: World
var projectiles: Array[Dictionary] = []   ## {id, pos, prev, dir, speed, left, width, pierce, hit, mul, knock, stun, slow, mark, rune, src, key, style, explode_r, explode_mul, target}
var zones: Array[Dictionary] = []         ## {id, kind, key, src, pos, r, left, time, tick, tick_t, burn, mul, knock, stun, slow, light, vuln, ward_k, glyph}
var mark_id: int = -1                     ## 사냥감 표식이 붙은 적(-1 = 없음)
var mark_t: float = 0.0
var _next: int = 1
var _last_dash_n: int = 0

const HOMING_TURN := 7.0      ## 휘어 날아가는 화살·탄이 도는 빠르기(라디안/초)


func _init(world: World) -> void:
	w = world


func clear() -> void:
	projectiles.clear()
	zones.clear()
	mark_id = -1
	mark_t = 0.0
	_last_dash_n = w.player.dash_n if w.player != null else 0


func tick(dt: float) -> void:
	if mark_id >= 0:
		mark_t -= dt
		var me := w.enemy_by_id(mark_id)
		if mark_t <= 0.0 or me == null or not me.targetable():
			_drop_mark()
	_tick_projectiles(dt)
	_tick_zones(dt)
	# 등불 결계 안이면 등불막이 빨리 찬다
	var wk := 1.0
	for z: Dictionary in zones:
		if float(z.get("ward_k", 0.0)) > 0.0 and w.player.pos.distance_to(z["pos"]) <= float(z["r"]):
			wk = maxf(wk, float(z["ward_k"]))
	w.player.ward_k = wk
	if w.player.dash_n != _last_dash_n:
		_last_dash_n = w.player.dash_n
		_on_dash()


# ------------------------------------------------------------------ 날아가는 판정

## 화살·탄 하나를 쏜다. p = {speed, range, width, pierce, mul, knock, stun, slow, mark, rune, style, explode_r, explode_mul, homing}.
func fire(from: Vector2, dir: Vector2, p: Dictionary, src: String, key: StringName, target := -1) -> Dictionary:
	var pr := {
		"id": _next, "pos": from, "prev": from, "dir": dir.normalized(), "speed": float(p.get("speed", 30.0)),
		"left": float(p.get("range", 15.0)), "width": float(p.get("width", 0.5)), "pierce": int(p.get("pierce", 0)),
		"hit": {}, "mul": float(p.get("mul", 1.0)), "knock": float(p.get("knock", 0.0)), "stun": float(p.get("stun", 0.0)),
		"slow": float(p.get("slow", 0.0)), "mark": bool(p.get("mark", false)), "rune": float(p.get("rune", 0.0)),
		"src": src, "key": key, "style": str(p.get("style", "arrow")), "explode_r": float(p.get("explode_r", 0.0)),
		"explode_mul": float(p.get("explode_mul", 0.0)), "target": target, "gave_rune": false,
		# 되돌아오는 것(g1.3.181 선회검「팽이」): 사거리 끝(또는 벽)에서 몸 쪽으로 꺾어 돌아오며 다시 벤다, 손에 닿으면 끝
		"back": bool(p.get("back", false)), "back_mul": float(p.get("back_mul", p.get("mul", 1.0))), "returning": false, "age": 0.0,
		# 길잡이 몸 기술(g1.3.189): 튕김(물수제비 — 맞힌 적에서 bounce_r m 안 다음 적으로 꺾임, 한 번마다 bounce_mul배),
		# 옆으로 밀침(돌개 — 길 밖으로 쳐냄), 꼭 치명타(매눈), 쫓음(자취 — 표식 적을 따라 휘고, 놓치면 다음 표식·가까운 적)
		"bounce": int(p.get("bounce", 0)), "bounce_r": float(p.get("bounce_r", 8.0)), "bounce_mul": float(p.get("bounce_mul", 1.0)),
		"bounce_n": 0, "side_knock": bool(p.get("side_knock", false)), "crit": bool(p.get("crit", false)),
		"seek": bool(p.get("seek", false)), "turn_rate": float(p.get("turn_rate", HOMING_TURN)),
		"seek_delay": float(p.get("seek_delay", 0.0)),   # 이 초 동안은 쏜 쪽으로 곧게(하늘로 솟는 동안) — 그 뒤 휘어 쫓음
		"leave": float(p.get("leave", 0.0)),   # 룬 변형 남김(g1.3.194): 끝난 자리에 장판이 leave초
		"flown": str(p.get("flown", "")),     # 룬 변형 날림: 근접 판정이 탄이 된 것(화면이 칼 기운 탄으로 그림)
	}
	_next += 1
	projectiles.append(pr)
	w.events.push(&"proj_fire", {"id": pr["id"], "pos": from, "dir": pr["dir"], "style": pr["style"], "src": src, "skey": key})
	return pr


## count발을 spread° 부채꼴로 고르게.
## turn(°) = 한 판정만 옆으로 틀어 쏨(소나기 연사의 흩어짐·자취 셋의 좌우). seek이면 표식 적(없으면 커서 둘레 적)을 쫓는다.
func fire_fan(from: Vector2, dir: Vector2, p: Dictionary, src: String, key: StringName) -> void:
	var n := maxi(int(p.get("count", 1)), 1)
	var spread := deg_to_rad(float(p.get("spread", 0.0)))
	var turn := deg_to_rad(float(p.get("turn", 0.0)))
	var tgt := seek_target(w.player.skill_to, from) if bool(p.get("seek", false)) else -1
	for i in n:
		var a := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / float(n - 1))
		fire(from + dir * 0.5, dir.rotated(a + turn), p, src, key, tgt)


## 쫓을 적: 사냥감 표식 → 커서 9m 안 가장 가까운 적 → 몸 16m 안 가장 가까운 적. 없으면 -1(곧게 날아감).
func seek_target(aim: Vector2, from: Vector2, skip := {}) -> int:
	var me := w.enemy_by_id(mark_id) if mark_id >= 0 else null
	if me != null and me.targetable() and not skip.has(me.id):
		return me.id
	for pair: Array in [[aim, 9.0], [from, 16.0]]:
		var best: Enemy = null
		var best_d := float(pair[1])
		for c in w.hash.query(pair[0], best_d, 1.2):
			var e := c as Enemy
			if e == null or not e.targetable() or skip.has(e.id):
				continue
			var d := e.pos.distance_to(pair[0])
			if d < best_d:
				best_d = d
				best = e
		if best != null:
			return best.id
	return -1


func _tick_projectiles(dt: float) -> void:
	for j in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[j]
		var dir: Vector2 = pr["dir"]
		pr["age"] = float(pr["age"]) + dt
		if bool(pr["returning"]):   # 돌아오는 칼: 주인공 쪽으로 곧게(벽은 넘어 옴), 손에 닿거나 너무 오래면 끝
			var to: Vector2 = w.player.pos - (pr["pos"] as Vector2)
			if to.length() <= 0.9 or float(pr["age"]) > 4.0:
				w.events.push(&"proj_end", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"], "caught": true})
				projectiles.remove_at(j)
				continue
			dir = to.normalized()
			pr["dir"] = dir
			pr["left"] = maxf(to.length(), 0.5)
		var tid := int(pr["target"])
		if bool(pr["seek"]) and (tid < 0 or w.enemy_by_id(tid) == null or not w.enemy_by_id(tid).targetable()):
			tid = seek_target(pr["pos"], pr["pos"], pr["hit"])   # 쫓던 적이 쓰러짐 → 옮아간 표식·가까운 적으로
			pr["target"] = tid
			if tid >= 0:
				pr["left"] = maxf(float(pr["left"]), 12.0)
		if tid >= 0 and float(pr["age"]) >= float(pr["seek_delay"]):   # 휘어 날아감(추적 깃·떠도는 책·자취)
			var te := w.enemy_by_id(tid)
			if te != null and te.targetable():
				var want := (te.pos - (pr["pos"] as Vector2)).angle()
				dir = Vector2.from_angle(rotate_toward(dir.angle(), want, float(pr["turn_rate"]) * dt))
				pr["dir"] = dir
		var step := minf(float(pr["speed"]) * dt, float(pr["left"]))
		var a: Vector2 = pr["pos"]
		var b := a + dir * step
		pr["prev"] = a
		var ended := _sweep(pr, a, b)
		if pr.has("hop_at"):   # 튕김: 맞힌 적 자리에서 다음 적 쪽으로 다시 날아감
			pr["pos"] = pr["hop_at"]
			pr["prev"] = pr["hop_at"]
			pr.erase("hop_at")
			continue
		pr["pos"] = b
		pr["left"] = float(pr["left"]) - step
		if bool(pr["back"]) and not bool(pr["returning"]) and (float(pr["left"]) <= 0.0 or (w.nav != null and not w.nav.walkable(b))):
			_turn_back(pr)   # 사거리 끝·벽에서 꺾어 돌아옴(끝나지 않음)
			continue
		if bool(pr["returning"]):
			continue
		if not ended and w.nav != null and not w.nav.walkable(b):
			ended = true   # 벽·바위에 꽂힘
			_explode(pr, b, null)
		if not ended and float(pr["left"]) <= 0.0:
			ended = true
			if float(pr["explode_r"]) > 0.0:
				_explode(pr, b, null)   # 사거리 끝에서도 터짐(룬 탄)
		if ended:
			w.events.push(&"proj_end", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"]})
			if float(pr["leave"]) > 0.0 and str(pr["src"]) == "skill":
				w.leave_zone(pr["pos"], 1.8, float(pr["leave"]), pr["key"])
			projectiles.remove_at(j)


## 되돌아오는 것이 꺾인다: 맞은 적 기록을 비워 돌아오는 길에 다시 벤다(배수 back_mul).
func _turn_back(pr: Dictionary) -> void:
	pr["returning"] = true
	pr["hit"] = {}
	pr["mul"] = float(pr["back_mul"])
	pr["pierce"] = -1
	w.events.push(&"proj_turn", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"]})


## a → b 사이에 닿은 적을 가까운 차례로 맞힌다. 돌려줌: 이 탄이 끝났나.
func _sweep(pr: Dictionary, a: Vector2, b: Vector2) -> bool:
	var width := float(pr["width"]) * 0.5
	var hits: Array = []
	var hit: Dictionary = pr["hit"]
	for c in w.hash.query((a + b) * 0.5, a.distance_to(b) * 0.5 + width + 1.2, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or hit.has(e.id):
			continue
		var q := Geometry2D.get_closest_point_to_segment(e.pos, a, b)
		if e.pos.distance_to(q) - e.radius > width:
			continue
		hits.append([a.distance_squared_to(q), e])
	hits.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	# 지나가며 문자를 덮치면 읽힘(평타 탄·화살도 문장을 잇는다)
	_read_glyphs_on_segment(a, b, width, pr["key"])
	for h: Array in hits:
		var e: Enemy = h[1]
		hit[e.id] = true
		var dir: Vector2 = pr["dir"]
		var kdir := dir
		if bool(pr["side_knock"]):   # 회오리 화살: 길 밖으로 쳐냄(길 가운데 적은 오른쪽으로)
			var off := e.pos - a
			off -= dir * off.dot(dir)   # 날아가는 줄에서 옆으로 떨어진 만큼(줄 앞·뒤는 빼고)
			var side := off.normalized() if off.length() > 0.05 else dir.orthogonal()
			kdir = (side + dir * 0.45).normalized()
		w.hit_enemy(e, float(pr["mul"]), float(pr["knock"]), kdir, str(pr["src"]), pr["key"], float(pr["stun"]), bool(pr["crit"]))
		w.events.push(&"proj_hit", {"id": pr["id"], "pos": e.pos, "dir": dir, "style": pr["style"], "n": int(pr["bounce_n"])})
		if float(pr["slow"]) > 0.0:
			e.slow(float(pr["slow"]), 1.5)
		if bool(pr["mark"]):
			set_mark(e)
			pr["mark"] = false
		if not bool(pr["gave_rune"]) and float(pr["rune"]) > 0.0:
			w.player.add_rune(float(pr["rune"]))
			pr["gave_rune"] = true
		if float(pr["explode_r"]) > 0.0:
			_explode(pr, e.pos, e)
			return true
		if int(pr["bounce"]) > 0:   # 물수제비: 맞힌 적 둘레 bounce_r m 안의 아직 안 맞힌 적에게로 꺾임
			var nxt := _nearest(e.pos, float(pr["bounce_r"]), hit)
			if nxt == null:
				pr["pos"] = e.pos
				return true
			pr["bounce"] = int(pr["bounce"]) - 1
			pr["bounce_n"] = int(pr["bounce_n"]) + 1
			pr["mul"] = float(pr["mul"]) * float(pr["bounce_mul"])
			pr["dir"] = (nxt.pos - e.pos).normalized()
			pr["target"] = nxt.id
			pr["left"] = float(pr["bounce_r"]) + 2.0
			pr["hop_at"] = e.pos
			w.events.push(&"proj_bounce", {"id": pr["id"], "pos": e.pos, "to": nxt.pos, "n": int(pr["bounce_n"]), "style": pr["style"]})
			return false
		var left := int(pr["pierce"])
		if left == 0:
			pr["pos"] = e.pos
			return true
		if left > 0:
			pr["pierce"] = left - 1
	return false


func _nearest(at: Vector2, r: float, skip: Dictionary) -> Enemy:
	var best: Enemy = null
	var best_d := r
	for c in w.hash.query(at, r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or skip.has(e.id):
			continue
		var d := e.pos.distance_to(at)
		if d < best_d:
			best_d = d
			best = e
	return best


## 맞은 자리 폭발(룬 탄): 직접 맞은 적은 빼고 둘레만.
func _explode(pr: Dictionary, at: Vector2, direct: Enemy) -> void:
	if float(pr["explode_r"]) <= 0.0:
		return
	var once := {}
	if direct != null:
		once[direct.id] = true
	var q := {"shape": "circle", "radius": float(pr["explode_r"]), "mul": float(pr["explode_mul"]), "knock": float(pr["knock"]) * 0.6}
	var res := w.strike_area(q, at, pr["dir"], str(pr["src"]), pr["key"], once)
	w.events.push(&"proj_burst", {"pos": at, "r": float(pr["explode_r"]), "style": pr["style"], "hits": res["hits"]})


# ------------------------------------------------------------------ 바닥에 남는 것

## p = balance 스킬 판정(shape zone). at = 놓을 자리.
func add_zone(p: Dictionary, at: Vector2, src: String, key: StringName) -> Dictionary:
	var z := {
		"id": _next, "kind": str(p.get("kind", "fire")), "key": key, "src": src, "pos": at, "r": float(p.get("r", 3.0)),
		"time": float(p.get("time", 4.0)), "left": float(p.get("time", 4.0)), "tick": float(p.get("tick", 0.0)), "tick_t": 0.0,
		"burn": float(p.get("burn", p.get("time", 4.0))), "mul": float(p.get("mul", 0.0)), "knock": float(p.get("knock", 0.0)),
		"stun": float(p.get("stun", 0.0)), "slow": float(p.get("slow", 0.0)), "light": bool(p.get("light", false)),
		"vuln": float(p.get("vuln", 0.0)), "ward_k": float(p.get("ward_k", 0.0)), "glyph": str(p.get("glyph", "")),
		# 덫(g1.3.189 바람 덫): arm초 뒤부터 적이 r m 안에 들면 터져 snap 판정(둘레 피해 + 묶음) 하고 사라짐. max = 같은 종류 최대 수
		"snap": p.get("snap", {}), "arm": float(p.get("arm", 0.0)),
		"elem": str(p.get("elem", "")),   # 룬 변형 속성(g1.3.194): 장판 빛 색
	}
	_next += 1
	var cap := int(p.get("max", 0))
	if cap > 0:
		var same := zones.filter(func(o: Dictionary) -> bool: return str(o["kind"]) == str(z["kind"]) and o["key"] == key)
		while same.size() >= cap:   # 오래된 덫부터 거둠
			var old: Dictionary = same.pop_front()
			zones.erase(old)
			w.events.push(&"zone_end", {"id": old["id"], "kind": old["kind"], "read": false})
	if z["glyph"] != "":
		var mx := int(w.data.section("glyph").get("max", 3))
		var glyphs := zones.filter(func(o: Dictionary) -> bool: return str(o["glyph"]) != "")
		while glyphs.size() >= mx:   # 오래된 문자부터 지움
			var old: Dictionary = glyphs.pop_front()
			zones.erase(old)
			w.events.push(&"zone_end", {"id": old["id"], "kind": old["kind"], "read": false})
	zones.append(z)
	w.events.push(&"zone_add", {"id": z["id"], "kind": z["kind"], "glyph": z["glyph"], "pos": at, "r": z["r"], "time": z["time"],
		"skey": key, "elem": z["elem"]})
	return z


func _tick_zones(dt: float) -> void:
	for j in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[j]
		z["left"] = float(z["left"]) - dt
		var age := float(z["time"]) - float(z["left"])
		if float(z["slow"]) > 0.0:
			for c in w.hash.query(z["pos"], float(z["r"]) + 1.0, 1.2):
				var e := c as Enemy
				if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= float(z["r"]):
					e.slow(float(z["slow"]), 0.3)
		if not (z["snap"] as Dictionary).is_empty() and age >= float(z["arm"]) and _snap_trap(z):
			zones.remove_at(j)
			continue
		if float(z["tick"]) > 0.0 and float(z["mul"]) > 0.0 and age <= float(z["burn"]):
			z["tick_t"] = float(z["tick_t"]) - dt
			if float(z["tick_t"]) <= 0.0:
				z["tick_t"] = float(z["tick"])
				var q := {"shape": "circle", "radius": float(z["r"]), "mul": float(z["mul"]), "knock": float(z["knock"]),
					"stun": float(z["stun"])}
				var res := w.strike_area(q, z["pos"], Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
				w.events.push(&"zone_tick", {"id": z["id"], "kind": z["kind"], "pos": z["pos"], "r": z["r"], "hits": res["hits"]})
		if float(z["left"]) <= 0.0:
			zones.remove_at(j)
			w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": false})


## 덫: 적이 r m 안에 들었나 → 터져 둘레를 치고 묶는다. 돌려줌: 터졌나.
func _snap_trap(z: Dictionary) -> bool:
	var r := float(z["r"])
	var who: Enemy = null
	for c in w.hash.query(z["pos"], r + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= r:
			who = e
			break
	if who == null:
		return false
	var sp: Dictionary = z["snap"]
	var q := {"shape": "circle", "radius": float(sp.get("radius", r)), "mul": float(sp.get("mul", 1.0)),
		"knock": float(sp.get("knock", 0.0)), "stun": float(sp.get("stun", 0.0))}
	var res := w.strike_area(q, z["pos"], Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
	var held: Array = []
	var root := float(sp.get("root", 0.0))
	if root > 0.0:
		for c in w.hash.query(z["pos"], float(q["radius"]) + 1.0, 1.2):
			var e := c as Enemy
			if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= float(q["radius"]):
				e.root(root)
				held.append(e.id)
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": true})
	w.events.push(&"trap_snap", {"pos": z["pos"], "r": float(q["radius"]), "hits": res["hits"], "held": held, "root": root})
	return true


## 빛을 내는 바닥(신호 화살·새벽 화살비·등불 결계·대일몰 불길) 안인가 — World.in_light가 묻는다.
func lit(p: Vector2) -> bool:
	for z: Dictionary in zones:
		if bool(z["light"]) and p.distance_squared_to(z["pos"]) <= float(z["r"]) * float(z["r"]):
			return true
	return false


## 이 적이 받는 피해 배수(사냥감 표식 + 신호 화살 빛 기둥 안).
func dmg_k(e: Enemy) -> float:
	var k := 1.0
	if e.id == mark_id:
		k += float(w.data.section("mark").get("bonus", 0.25))
	var v := 0.0
	for z: Dictionary in zones:
		if float(z["vuln"]) > 0.0 and e.pos.distance_to(z["pos"]) - e.radius <= float(z["r"]):
			v = maxf(v, float(z["vuln"]))
	if e.hex_t > 0.0:   # 룬 변형 그림자(g1.3.194): 약해져 피해를 더 받음
		k += e.hex_k
	return k + v


# ------------------------------------------------------------------ 새긴 문자(마법사)

## 판정 하나가 문자를 덮치면 그 문자가 읽혀 터진다(문자를 새긴 기술 자신은 빼고).
## center·reach = 판정 모양을 둘러싼 원(부채꼴·띠는 World.strike_area가 넘겨줌).
func read_glyphs_in(center: Vector2, reach: float, key: StringName) -> void:
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) == "" or z["key"] == key:
			continue
		if center.distance_to(z["pos"]) <= reach + float(z["r"]) * 0.6:
			_burst_glyph(z)


func _read_glyphs_on_segment(a: Vector2, b: Vector2, width: float, key: StringName) -> void:
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) == "" or z["key"] == key:
			continue
		var q := Geometry2D.get_closest_point_to_segment(z["pos"], a, b)
		if q.distance_to(z["pos"]) <= width + float(z["r"]) * 0.5:
			_burst_glyph(z)


## 서리 낭독: radius m 안 문자를 모두 읽음.
func read_all(center: Vector2, radius: float) -> int:
	var n := 0
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) != "" and center.distance_to(z["pos"]) <= radius:
			_burst_glyph(z, center)
			n += 1
	return n


## from = 읊어서 한꺼번에 읽은 자리(연쇄 점화) — 화면이 그 자리에서 문자까지 불길이 댕겨 가는 호를 그린다. 아니면 INF.
func _burst_glyph(z: Dictionary, from := Vector2.INF) -> void:
	if not zones.has(z):
		return
	zones.erase(z)
	var g := w.data.section("glyph")
	var frost := str(z["glyph"]) == "frost"
	var q := {"shape": "circle", "radius": float(z["r"]) + 0.4, "mul": float(g.get("burst_mul", 2.4)),
		"knock": float(g.get("ember_knock", 1.6)) if not frost else 0.4,
		"stun": float(g.get("frost_stun", 1.0)) if frost else 0.0}
	var res := w.strike_area(q, z["pos"], Vector2.RIGHT, "glyph", &"glyph", {}, false)
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": true})
	w.events.push(&"glyph_read", {"pos": z["pos"], "r": float(z["r"]) + 0.4, "glyph": z["glyph"], "hits": res["hits"],
		"kills": res["kills"], "from": from})


# ------------------------------------------------------------------ 사냥감 표식(사냥꾼)

func set_mark(e: Enemy) -> void:
	var mk := w.data.section("mark")
	if mk.is_empty() or e == null or not e.targetable():
		return
	var changed := e.id != mark_id
	mark_id = e.id
	mark_t = float(mk.get("time", 10.0))
	if changed:
		w.events.push(&"mark_set", {"id": e.id, "pos": e.pos})


func _drop_mark() -> void:
	if mark_id >= 0:
		w.events.push(&"mark_clear", {"id": mark_id})
	mark_id = -1
	mark_t = 0.0


## 표식 적이 쓰러지면 가까운 적에게 옮아가고 룬빛이 찬다(사냥감을 바꿔 끝까지 쫓음).
func on_kill(e: Enemy) -> void:
	if e.id != mark_id:
		return
	var mk := w.data.section("mark")
	w.player.add_rune(float(mk.get("rune", 12.0)))
	var best: Enemy = null
	var best_d := float(mk.get("hop", 11.0))
	for c in w.hash.query(e.pos, best_d, 1.2):
		var o := c as Enemy
		if o == null or o == e or not o.targetable():
			continue
		var d := o.pos.distance_to(e.pos)
		if d < best_d:
			best_d = d
			best = o
	var from := e.pos
	_drop_mark()
	if best != null:
		set_mark(best)
		w.events.push(&"mark_hop", {"from": from, "to": best.pos, "id": best.id})


# ------------------------------------------------------------------ 대시 자리 룬(덫 룬 · 서린 발자국 룬)

func _on_dash() -> void:
	if not w.auto_ready("dash_mark"):   # 그릇에 담긴 룬만 터진다(성장 v2)
		return
	var au := w.data.section("auto")
	if not au.has("dash_mark"):
		return
	var dm: Dictionary = au["dash_mark"]
	var at := w.player.dash_from
	if str(dm.get("glyph", "")) != "":
		add_zone({"kind": "glyph", "glyph": str(dm["glyph"]), "r": float(dm.get("glyph_r", 2.2)),
			"time": float(dm.get("glyph_time", 6.0)), "slow": 0.2}, at, "auto", &"dash_mark")
	var q := {"shape": "circle", "radius": float(dm["radius"]), "mul": float(dm["mul"]), "knock": float(dm.get("knock", 0.0)),
		"stun": float(dm.get("stun", 0.0))}
	w.add_pending(float(dm["delay"]), q, at, w.player.dash_dir, "auto", &"dash_mark", "dash_mark")
	w.events.push(&"auto_dash_mark", {"pos": at, "delay": float(dm["delay"]), "r": float(dm["radius"]),
		"glyph": str(dm.get("glyph", ""))})
