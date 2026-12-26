class_name DeepLaws
extends RefCounted
## 깊은 던전 넷의 하나뿐인 규칙(기획서 19 「던전_법칙」). 지도 칸 law = tools/maps/deep_maps.py, 수치 = balance laws.
##  knock (무너진 룬 광산) 두드리면 대답한다 — 광맥 벽에 내 공격이 닿으면 벽 너머의 적이 잠깐 비치고, answer초 뒤 벽 속 광부들이 그 자리로
##    뚫고 나온다. 벽 하나에 한 번. 나올 자리를 내가 고르는 셈이다.
##  edict (가라앉은 룬 공방) 아직 근무 시간이다 — 규정이 every초마다 바뀌고, 어긴 자는 warn초 뒤 천장 빛줄기에 맞는다. 적도 같다.
##    still 멈춰 서지 말 것 · crowd 모여 서지 말 것 · groove 홈을 밟지 말 것 · quiet 룬을 쓰지 말 것.
##    빛줄기는 어긴 그 자리에 떨어지므로 비키면 안 맞는다. 싸움이 벌어진 일터에서만 잰다(읽느라 서 있는 사람을 때리지 않게).
##  shadow (속삭이는 균열) 늦은 그림자 — 내 공격을 after초 뒤 그림자가 그 자리에서 되풀이한다(피해 k배). 깊은 층(foes)에서는 굳센 적의
##    큰 공격도 되풀이되고, 보스는 체력이 절반 아래면 steal_every초에 한 번 내 그림자를 빼앗아 나를 친다.
##  hold (결정 균열) 결정은 소리를 가둔다 — 큰 결정이 r m 안에서 난 타격을 keep초 동안 담는다. 결정의 등(자란 쪽의 반대편)에서 치면
##    담긴 피해의 k배가 자란 쪽으로 쏟아진다. breaks번 쏟으면 깨진다. 내가 그 곁에서 맞으면 붉게 차고, 가득하면 내 쪽으로 쏟는다.
## World를 쥐지 않는다(부를 때마다 받는다) — 세계가 풀리지 않는 일을 막는다.

const EDICTS: Array[String] = ["still", "crowd", "quiet", "groove"]

var kind := ""
var walls: Array[Dictionary] = []      ## knock: {p, out 안쪽 방향, state 0 조용 · 1 대답하는 중 · 2 뚫림, t}
var edict := ""
var left := 0.0
var grooves: Array = []                ## edict: [a, b] 선분
var beams: Array[Dictionary] = []      ## {p, r, t, id}
var stones: Array[Dictionary] = []     ## hold: {p, dir, sound: [[때, 피해]], red, red_n, n 쏟은 횟수, cool}
var on_duty := false                   ## 지금 규정을 재고 있나(화면용)
var beams_n := 0                       ## 떨어진 빛줄기(시험·봇용)
var _law: Dictionary = {}
var _cfg: Dictionary = {}
var _still: Dictionary = {}            ## 몸 id → [자리, 멈춘 초]
var _cool: Dictionary = {}             ## 몸 id → 다시 잴 때까지
var _late: Array[Dictionary] = []      ## shadow: 되풀이될 적의 공격 {t, id, o}
var _steal_at := 0.0                   ## shadow: 보스가 내 그림자를 다시 빼앗을 수 있는 때
var _born: Array[Enemy] = []
var _seen := 0


func reset(w: World) -> void:
	_law = w.map.law
	kind = str(_law.get("kind", ""))
	_cfg = w.data.section("laws").get(kind, {})
	walls.clear()
	grooves.clear()
	beams.clear()
	stones.clear()
	_still.clear()
	_cool.clear()
	_late.clear()
	_steal_at = 0.0
	_born.clear()
	edict = ""
	on_duty = false
	beams_n = 0
	_seen = w.events.pushed
	match kind:
		"knock":
			for d: Dictionary in _law["walls"]:
				walls.append({"p": _vec(d["at"]), "out": _vec(d["to"]), "state": 0, "t": 0.0})
		"edict":
			left = float(_cfg["every"])
			edict = EDICTS[0]
			for g: Array in _law.get("grooves", []):
				grooves.append([_vec(g[0]), _vec(g[1])])
		"hold":
			for d: Dictionary in _law["stones"]:
				stones.append({"p": _vec(d["at"]), "dir": _vec(d["to"]), "sound": [], "red": 0.0, "red_n": 0, "n": 0, "cool": 0.0, "aim": -1.0, "aim_dir": Vector2.ZERO})


func save() -> Dictionary:
	return {"walls": walls.duplicate(true), "stones": stones.duplicate(true), "edict": edict, "left": left}


func restore(w: World, d: Dictionary) -> void:
	reset(w)
	if d.is_empty():
		return
	walls.assign(d["walls"])
	stones.assign(d["stones"])
	edict = str(d["edict"])
	left = float(d["left"])


func tick(w: World) -> void:
	if kind == "":
		return
	if w.player.act == Player.Act.DOWN:
		beams.clear()
		_late.clear()
		return
	match kind:
		"knock":
			_tick_walls(w)
		"edict":
			_tick_edict(w)
		"shadow":
			_tick_shadow(w)
		"hold":
			_tick_stones(w)


## 내 공격이 닿은 자리(World가 평타·기술마다 부른다). key = &"combo"면 평타.
func struck(w: World, center: Vector2, reach: float, key: StringName) -> void:
	w.rules.struck(center, reach, key)
	match kind:
		"knock":
			for wl in walls:
				if int(wl["state"]) == 0 and (wl["p"] as Vector2).distance_to(center) <= reach + float(_cfg["touch"]):
					_knock(w, wl)
		"edict":
			if edict == "quiet" and key != &"combo" and on_duty:
				_beam(w, w.player, w.player.pos)
		"hold":
			for s in stones:
				if float(s["cool"]) <= 0.0 and int(s["n"]) < int(_cfg["breaks"]) and (s["p"] as Vector2).distance_to(center) <= reach + float(_cfg["touch"]) \
						and (w.player.pos - (s["p"] as Vector2)).dot(s["dir"]) < 0.0 and stored(s) > 0.0:
					_pour(w, s)


# ------------------------------------------------------------------ 광산: 두드리면 대답한다

func _knock(w: World, wl: Dictionary) -> void:
	wl["state"] = 1
	wl["t"] = float(_cfg["answer"])
	var foes: Array[int] = []
	for e: Enemy in w.enemies:
		if e.targetable() and e.pos.distance_to(wl["p"]) <= float(_cfg["see"]):
			foes.append(e.id)
	w.events.push(&"law_knock", {"pos": wl["p"], "out": wl["out"], "foes": foes, "time": float(_cfg["answer"]), "show": float(_cfg["show"])})


func _tick_walls(w: World) -> void:
	for wl in walls:
		if int(wl["state"]) != 1:
			continue
		wl["t"] = float(wl["t"]) - w.dt
		if float(wl["t"]) > 0.0:
			continue
		_born = _born.filter(func(e: Enemy) -> bool: return e.alive and e.state != Enemy.State.DEAD)
		if _born.size() >= int(_cfg["cap"]):
			continue   # 방이 가득하면 벽 속에서 기다린다
		wl["state"] = 2
		var mouth: Vector2 = (wl["p"] as Vector2) + (wl["out"] as Vector2) * 1.4
		w.events.push(&"law_burst", {"pos": wl["p"], "out": wl["out"]})
		if not w.spawn_enabled:
			continue
		var side := (wl["out"] as Vector2).orthogonal()
		var mobs: Array = _cfg["mobs"]
		for i in mobs.size():
			var at := w.nav.nearest_walkable(mouth + side * (float(i) - float(mobs.size() - 1) * 0.5) * 1.1, 3.0)
			if at == Vector2.INF:
				continue
			var e := w.add_enemy(str(mobs[i]), at)
			w.level_enemy(e, w._lv_far)
			e.faction = str(w.map.faction)
			e.leash = float(_cfg["leash"])
			e.facing = (wl["out"] as Vector2).angle()
			e.prev_facing = e.facing
			e.rise(float(_cfg["rise"]))
			_born.append(e)


# ------------------------------------------------------------------ 공방: 아직 근무 시간이다

func _tick_edict(w: World) -> void:
	var was := left
	left -= w.dt
	var warn := float(_cfg["tell"])
	if was > warn and left <= warn:
		w.events.push(&"law_edict_soon", {"id": next_edict()})
	if left <= 0.0:
		left += float(_cfg["every"])
		edict = next_edict()
		_still.clear()
		w.events.push(&"law_edict", {"id": edict, "duty": on_duty})
	on_duty = _working(w)
	for id: int in _cool.keys():
		_cool[id] = float(_cool[id]) - w.dt
		if float(_cool[id]) <= 0.0:
			_cool.erase(id)
	if on_duty and left < float(_cfg["every"]) - float(_cfg["grace"]):   # 막 바뀐 규정은 읽을 틈을 준다
		_watch(w)
	for i in range(beams.size() - 1, -1, -1):
		var b := beams[i]
		b["t"] = float(b["t"]) - w.dt
		if float(b["t"]) <= 0.0:
			beams.remove_at(i)
			_burn(w, b)


func next_edict() -> String:
	var list := EDICTS if not grooves.is_empty() else EDICTS.slice(0, 3)
	return list[(list.find(edict) + 1) % list.size()]


## 싸움이 벌어진 일터인가: 깨어서 덤비는 적이 가까이 있고, 불 켜진 쉼터가 아닐 때.
func _working(w: World) -> bool:
	if w.in_safe(w.player.pos):
		return false
	for e: Enemy in w.enemies:
		if e.targetable() and e.state in [Enemy.State.CHASE, Enemy.State.WINDUP, Enemy.State.RECOVER, Enemy.State.MOVE] \
				and e.pos.distance_squared_to(w.player.pos) < 324.0:
			return true
	return false


func _watch(w: World) -> void:
	var near: Array[Entity] = [w.player]
	for e: Enemy in w.enemies:
		if near.size() >= 40:
			break
		if e.targetable() and e.state != Enemy.State.IDLE and e.pos.distance_squared_to(w.player.pos) < 324.0:
			near.append(e)
	for b in near:
		if _cool.has(b.id):
			continue
		match edict:
			"still":
				var s: Array = _still.get(b.id, [b.pos, 0.0])
				if b.pos.distance_to(s[0]) > 0.6:
					s = [b.pos, 0.0]
				s[1] = float(s[1]) + w.dt
				_still[b.id] = s
				if float(s[1]) >= float(_cfg["still_t"]):
					s[1] = 0.0
					_beam(w, b, b.pos)
			"crowd":
				var n := 0
				for o in near:
					if o != b and o.pos.distance_squared_to(b.pos) < float(_cfg["crowd_r"]) * float(_cfg["crowd_r"]):
						n += 1
				if n >= int(_cfg["crowd_n"]) - 1:
					for o in near:
						if o.pos.distance_squared_to(b.pos) < float(_cfg["crowd_r"]) * float(_cfg["crowd_r"]):
							_cool[o.id] = float(_cfg["again"])
					_beam(w, b, b.pos)
			"groove":
				for g: Array in grooves:
					if Geometry2D.get_closest_point_to_segment(b.pos, g[0], g[1]).distance_to(b.pos) < float(_cfg["groove_w"]):
						_beam(w, b, b.pos)
						break


func _beam(w: World, who: Entity, at: Vector2) -> void:
	if _cool.has(who.id) and edict != "crowd" or beams.size() >= int(_cfg["max"]):
		return
	_cool[who.id] = float(_cfg["again"])
	var b := {"p": at, "r": float(_cfg["r"]), "t": float(_cfg["warn"]), "mine": who == w.player}
	beams.append(b)
	w.events.push(&"law_beam_warn", {"pos": at, "r": b["r"], "time": b["t"], "mine": b["mine"]})


func _burn(w: World, b: Dictionary) -> void:
	beams_n += 1
	var at: Vector2 = b["p"]
	w.events.push(&"law_beam", {"pos": at, "r": b["r"]})
	for e: Enemy in w.enemies.duplicate():
		if e.targetable() and e.pos.distance_to(at) <= float(b["r"]) + e.radius:
			w.rider_hit(e, e.hp_max * float(_cfg["foe_boss" if e.rank == "boss" else "foe_named" if e.rank in ["named", "elite"] else "foe"]), at, &"law", "burn")
	if w.player.pos.distance_to(at) <= float(b["r"]) + w.player.radius:
		_hurt(w, at)


func _hurt(w: World, from: Vector2) -> void:
	var amount := w.player.hp_max * float(_cfg["me"])
	if w.player.take_hit(amount, -1, from):
		w._hurt_by_order({"dmg": amount, "center": from})


# ------------------------------------------------------------------ 속삭이는 균열: 늦은 그림자

## 내 공격 하나가 났다. p = 판정 칸, a·b = 지나온 길(path일 때).
func echo(w: World, p: Dictionary, origin: Vector2, dir: Vector2, center: Vector2, reach: float, a := Vector2.INF, b := Vector2.INF) -> void:
	if kind != "shadow":
		return
	var thief := _thief(w)
	if thief != null:
		if w.time >= _steal_at:
			_steal_at = w.time + float(_cfg["steal_every"])
			_late.append({"t": float(_cfg["after"]) - float(_cfg["foe_warn"]), "id": thief.id, "o": {"shape": "circle", "center": center, "dir": dir,
				"r": clampf(reach, 1.4, 2.6), "dmg": thief.dmg * float(_cfg["steal_k"]), "delay": float(_cfg["foe_warn"]), "shadow": true}})
		return
	var q := p.duplicate(true)
	q.erase("then")
	q.erase("gather")
	q["mul"] = float(p.get("mul", 1.0)) * float(_cfg["k"])
	q["knock"] = float(p.get("knock", 0.0)) * 0.5
	if str(p.get("shape", "")) == "path":
		q["shape"] = "seg"
		q["pa"] = a
		q["pb"] = b
	w.add_pending(float(_cfg["after"]), q, origin, dir, "auto", &"late_shadow", "late_shadow")


## 화살·탄도 그림자가 다시 쏜다.
func echo_shot(w: World, proj: Dictionary, from: Vector2, dir: Vector2) -> void:
	if kind != "shadow" or _thief(w) != null:
		return
	var q := proj.duplicate(true)
	q["mul"] = float(q.get("mul", 1.0)) * float(_cfg["k"])
	q["mark"] = false
	q["rune"] = 0.0
	w.schedule({"t": float(_cfg["after"]), "proj": q, "origin": from, "dir": dir, "src": "auto", "key": &"late_shadow", "kind": "late_shadow"})


## 내 그림자를 빼앗은 보스(체력 steal 아래, 싸우는 중).
func _thief(w: World) -> Enemy:
	if w.rules.boss != null and w.rules.boss.alive and w.rules.boss.hp < w.rules.boss.hp_max * float(_cfg["steal"]) \
			and w.rules.boss.pos.distance_to(w.player.pos) < 40.0:
		return w.rules.boss
	return null


## 굳센 적의 큰 공격이 떨어졌다(깊은 층에서만 되풀이).
func foe_struck(w: World, e: Enemy, o: Dictionary) -> void:
	if kind != "shadow" or not bool(_law.get("foes", false)) or e == null or bool(o.get("shadow", false)) or bool(o.get("lingering", false)) \
			or not str(o["shape"]) in ["circle", "cone", "line"] or not (e.rank in ["elite", "named"]) or _late.size() >= int(_cfg["max"]):
		return
	var q := {"shadow": true, "delay": float(_cfg["foe_warn"]), "dmg": float(o["dmg"]) * float(_cfg["k"])}
	for key: String in ["shape", "center", "dir", "r", "length", "width", "angle"]:
		if o.has(key):
			q[key] = o[key]
	_late.append({"t": float(_cfg["after"]) - float(_cfg["foe_warn"]), "id": e.id, "o": q})
	w.events.push(&"law_shadow_kept", {"id": e.id, "pos": q["center"]})


func _tick_shadow(w: World) -> void:
	for i in range(_late.size() - 1, -1, -1):
		_late[i]["t"] = float(_late[i]["t"]) - w.dt
		if float(_late[i]["t"]) > 0.0:
			continue
		var one := _late[i]
		_late.remove_at(i)
		var e := w.enemy_by_id(int(one["id"]))
		if e != null and e.alive and e.state != Enemy.State.DEAD:
			w._enemy_order(e, one["o"])


# ------------------------------------------------------------------ 결정 균열: 결정은 소리를 가둔다

func stored(s: Dictionary) -> float:
	var sum := 0.0
	for one: Array in s["sound"]:
		sum += float(one[1])
	return sum


## 화면용: 얼마나 찼나 0~1(내 평타 fill번 몫이면 가득).
func charge(w: World, s: Dictionary) -> float:
	return clampf(stored(s) / maxf(w.player.base_dmg * float(_cfg["fill"]), 1.0), 0.0, 1.0)


func _tick_stones(w: World) -> void:
	var fresh := mini(w.events.pushed - _seen, w.events.size())
	_seen = w.events.pushed
	for i in fresh:
		var ev := w.events.peek(w.events.size() - fresh + i)
		match ev["kind"]:
			&"hit":
				if StringName(ev.get("skill", &"")) != &"law":
					_hear(ev["pos"], float(ev["dmg"]), w.time, false)
			&"player_hurt":
				_hear(w.player.pos, float(ev["dmg"]), w.time, true)
	for s in stones:
		s["cool"] = maxf(float(s["cool"]) - w.dt, 0.0)
		var sound: Array = s["sound"]
		while not sound.is_empty() and w.time - float(sound[0][0]) > float(_cfg["keep"]):
			sound.remove_at(0)
		if float(s["aim"]) > 0.0:
			s["aim"] = float(s["aim"]) - w.dt
			if float(s["aim"]) <= 0.0:
				s["red_n"] = 0
				s["cool"] = float(_cfg["red_cool"])
				var o := _red_line(s)
				w.events.push(&"law_red", {"pos": s["p"], "dir": s["aim_dir"], "length": o["length"], "width": o["width"]})
				if World.order_hits(o, w.player.pos, w.player.radius):
					_hurt(w, s["p"])
		elif int(s["red_n"]) >= int(_cfg["red_n"]) and float(s["cool"]) <= 0.0 and int(s["n"]) < int(_cfg["breaks"]):
			var d: Vector2 = w.player.pos - (s["p"] as Vector2)
			if d.length() < float(_cfg["length"]) and d.length() > 0.2:
				s["aim"] = float(_cfg["red_warn"])
				s["aim_dir"] = d.normalized()
				w.events.push(&"law_red_warn", {"o": _red_line(s), "time": float(_cfg["red_warn"]), "i": stones.find(s)})


func _red_line(s: Dictionary) -> Dictionary:
	return {"shape": "line", "center": s["p"], "dir": s["aim_dir"], "length": float(_cfg["length"]), "width": float(_cfg["width"]) * 0.7}


func _hear(at: Vector2, dmg: float, now: float, mine: bool) -> void:
	for s in stones:
		if int(s["n"]) >= int(_cfg["breaks"]) or (s["p"] as Vector2).distance_to(at) > float(_cfg["r"]):
			continue
		if mine:
			s["red_n"] = int(s["red_n"]) + 1
		else:
			(s["sound"] as Array).append([now, dmg])


func _pour(w: World, s: Dictionary) -> void:
	var amount := stored(s) * float(_cfg["k"])
	s["sound"] = []
	s["n"] = int(s["n"]) + 1
	s["cool"] = float(_cfg["again"])
	var from: Vector2 = s["p"]
	var to: Vector2 = from + (s["dir"] as Vector2) * float(_cfg["length"])
	var hits := 0
	for e: Enemy in w.enemies.duplicate():
		if e.targetable() and Geometry2D.get_closest_point_to_segment(e.pos, from, to).distance_to(e.pos) <= float(_cfg["width"]) * 0.5 + e.radius:
			w.rider_hit(e, amount, from, &"law", "burn")
			hits += 1
	w.events.push(&"law_pour", {"pos": from, "to": to, "width": float(_cfg["width"]), "hits": hits, "broken": int(s["n"]) >= int(_cfg["breaks"]), "i": stones.find(s)})


static func _vec(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## 지도 칸 law 검사(지도 읽을 때).
static func check(d: Dictionary, id: String) -> PackedStringArray:
	var bad: PackedStringArray = []
	if d.is_empty():
		return bad
	if not str(d.get("kind", "")) in ["knock", "edict", "shadow", "hold"]:
		bad.append("map %s.law: 모르는 규칙 '%s'" % [id, d.get("kind", "")])
	for key: String in {"knock": ["walls"], "hold": ["stones"]}.get(str(d.get("kind", "")), []):
		if (d.get(key, []) as Array).is_empty():
			bad.append("map %s.law: %s가 비었음" % [id, key])
		for one: Dictionary in d.get(key, []):
			if not (one.has("at") and one.has("to")):
				bad.append("map %s.law.%s: at·to 필요" % [id, key])
	return bad
