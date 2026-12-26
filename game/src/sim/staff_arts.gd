class_name StaffArts
extends RefCounted
## 점등사(등불 지팡이) 기술 장치(g1.3.308 몸 기술 · g1.3.309 전직, 시트 02 무기_기술 mage.*·staff.*).
## 그래픽 멈춤(12-23) 동안 규칙·판정만 — 화면에는 사건만 내고 그림은 「연출 전」.
## ClassCombat이 하나 갖고 매 칸 tick()을 부른다. 바닥에 남는 것(탑·달)은 ClassCombat.zones의 staff 칸(tick_zone·zone_end),
## 떠다니는 것(반디 등불·햇귀 빛 줄기·글월 문장·온글 글자)과 징검다리 건너뛰기는 여기 목록.
## 피해는 World.strike_area를 그대로 쓴다(read = false — 이 장치들이 남의 문자를 덮쳐 터뜨리지 않게. 문자와 엮는 법은 기술마다 따로).

var w: World
var lights: Array[Dictionary] = []      ## 반디: 떠오른 등불 {pos, t, key, p, g(같은 쓰기 몫), orbit, a}
var beams: Array[Dictionary] = []       ## 햇귀: 빛 줄기 {key, p, dir, left, tick_t, used}
var hops: Array[Dictionary] = []        ## 징검다리: {key, p, left, t, used, visited, done, cast}
var sentences: Array[Dictionary] = []   ## 글월: 떠오른 문장 {key, p, n, w, t, left, ext, cd}
var letters: Array[Dictionary] = []     ## 온글: 휘갈긴 글자 {key, p, c, pts, end_t, t}
var _next := 1

const SHAPES := ["lanterns", "beam", "hops", "sentence", "letters"]


func _init(world: World) -> void:
	w = world


func clear() -> void:
	lights.clear()
	beams.clear()
	hops.clear()
	sentences.clear()
	letters.clear()


## World._resolve_skill_strike: 이 꼴의 판정을 맡는다.
func cast(p: Dictionary, key: StringName) -> void:
	match str(p.get("shape", "")):
		"lanterns":
			_lanterns(p, key)
		"beam":
			_beam(p, key)
		"hops":
			_hops(p, key)
		"sentence":
			_sentence(p, key)
		"letters":
			_letters(p, key)


func tick(dt: float) -> void:
	_tick_lights(dt)
	_tick_beams(dt)
	_tick_hops(dt)
	_tick_sentences(dt)
	_tick_letters(dt)


## 판정 하나(read = false). ctx = 룬 변화 때(장판 틱 = 「맞힐 때」만, snap = 다 붙음, last = 마지막).
func _hit(q: Dictionary, at: Vector2, dir: Vector2, key: StringName, ctx: Dictionary, once := {}) -> Dictionary:
	w.mods.ctx = ctx
	var res := w.strike_area(q, at, dir, "skill", key, once, false)
	w.mods.ctx = {}
	return res


func _walkable(at: Vector2, fallback: Vector2) -> Vector2:
	if w.nav == null or w.nav.walkable(at):
		return at
	var na := w.nav.nearest_walkable(at, 3.0)
	return na if na != Vector2.INF else fallback


# ------------------------------------------------------------------ 반디(만등 유성): 지나간 길에 등불 스물넷 → 0.4초 뒤 적에게 날아감

## p = {n, delay, side, mul, speed, range, width, knock, seek_r, max, one?, orbit?{t, r, reach, every}, merge?{proj}}.
## 한 적에게는 max개까지(둘레 적에게 나눠 감), one = 모두 한 적(한 등), orbit = 내 둘레를 돌며 적을 찾음(떠도는 등),
## merge = 하나로 모여 앞으로 날아가 터짐(등불의 새벽).
func _lanterns(p: Dictionary, key: StringName) -> void:
	var a: Vector2 = w.player.skill_from
	var b: Vector2 = w.player.pos
	var dir := w.player.skill_dir
	var n := maxi(int(p.get("n", 24)), 1)
	var delay := float(p.get("delay", 0.4))
	if p.get("merge") is Dictionary:   # 등불의 새벽: 지나온 길 가운데에 모여 가장 가까운 적에게 날아가 터짐
		var mid := a.lerp(b, 0.5)
		lights.append({"id": _next, "pos": mid, "t": delay, "key": key, "p": p, "g": {"cnt": {}, "one": -1, "cd": 0.0, "fired": 0},
			"orbit": 0.0, "a": 0.0, "sd": 1.0, "dir": dir, "merge": true})
		_next += 1
		w.events.push(&"lanterns_up", {"pts": [mid], "skey": key, "delay": delay, "merge": true})
		return
	var side := Vector2(-dir.y, dir.x)
	var pts: Array[Vector2] = []
	var moved := a.distance_to(b) >= 1.0
	for j in n:
		if moved:
			var u := (float(j) + 0.5) / float(n)
			var off := (1.0 if j % 2 == 0 else -1.0) * float(p.get("side", 1.2)) * (0.4 + 0.6 * fposmod(float(j) * 0.618, 1.0))
			pts.append(a.lerp(b, u) + side * off)
		else:   # 막혀 못 흘렀으면 내 둘레에
			pts.append(b + Vector2.RIGHT.rotated(TAU * float(j) / float(n)) * 1.5)
	var g := {"cnt": {}, "one": -1, "cd": 0.0, "fired": 0}
	var orb: Dictionary = p.get("orbit", {})
	for j in n:
		lights.append({"id": _next, "pos": pts[j], "t": delay + 0.02 * float(j), "key": key, "p": p, "g": g,
			"orbit": float(orb.get("t", 0.0)), "a": TAU * float(j) / float(n), "sd": 1.0 if j % 2 == 0 else -1.0, "dir": dir})
		_next += 1
	w.events.push(&"lanterns_up", {"pts": pts, "skey": key, "delay": delay, "merge": false, "orbit": not orb.is_empty()})


func _tick_lights(dt: float) -> void:
	for j in range(lights.size() - 1, -1, -1):
		if j >= lights.size():
			continue
		var lt: Dictionary = lights[j]
		var p: Dictionary = lt["p"]
		var g: Dictionary = lt["g"]
		g["cd"] = float(g["cd"]) - dt / float(maxi(_group_size(g), 1))
		lt["t"] = float(lt["t"]) - dt
		var orb: Dictionary = p.get("orbit", {})
		if float(lt["orbit"]) > 0.0 and float(lt["t"]) <= 0.0:   # 떠도는 등: 내 둘레를 돌다 reach m 안에 적이 들면 하나씩 날아감
			lt["orbit"] = float(lt["orbit"]) - dt
			lt["a"] = float(lt["a"]) + float(orb.get("w", 3.0)) * dt
			lt["pos"] = w.player.pos + Vector2.RIGHT.rotated(float(lt["a"])) * float(orb.get("r", 2.6))
			if float(g["cd"]) > 0.0:
				continue
			var tg := _light_target(lt, float(orb.get("reach", 8.0)), w.player.pos)
			if tg == null and float(lt["orbit"]) > 0.0:
				continue
			g["cd"] = float(orb.get("every", 0.15))
			_launch(lt, tg)
			lights.remove_at(j)
			continue
		if float(lt["t"]) > 0.0:
			continue
		if bool(lt.get("merge", false)):
			_launch_merge(lt)
		else:
			_launch(lt, _light_target(lt, float(p.get("seek_r", 12.0)), lt["pos"]))
		lights.remove_at(j)


func _group_size(g: Dictionary) -> int:
	var n := 0
	for lt: Dictionary in lights:
		if lt["g"] == g:
			n += 1
	return n


## 등불이 갈 적: one이면 처음 고른 적 하나에 모두, 아니면 아직 max개 못 받은 적 가운데 가장 가까운 적.
func _light_target(lt: Dictionary, r: float, from: Vector2) -> Enemy:
	var p: Dictionary = lt["p"]
	var g: Dictionary = lt["g"]
	if bool(p.get("one", false)):
		var oe := w.enemy_by_id(int(g["one"]))
		if oe != null and oe.targetable():
			return oe
	var cnt: Dictionary = g["cnt"]
	var cap := 99999 if bool(p.get("one", false)) else int(p.get("max", 8))
	var best: Enemy = null
	var bd := r
	for c in w.hash.query(from, r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or int(cnt.get(e.id, 0)) >= cap:
			continue
		var d := e.pos.distance_to(from)
		if d <= bd:
			bd = d
			best = e
	if best != null and bool(p.get("one", false)):
		g["one"] = best.id
	return best


## 하나로 모인 등불: 모인 자리에서 seek_r m 안 가장 가까운 적을 쫓아 날아가 닿으면 터짐(없으면 겨눈 쪽으로).
func _launch_merge(lt: Dictionary) -> void:
	var p: Dictionary = lt["p"]
	var q: Dictionary = (p["merge"] as Dictionary).duplicate()
	q["is_last"] = true
	var from: Vector2 = lt["pos"]
	var tg: Enemy = null
	var bd := float(p.get("seek_r", 12.0))
	for c in w.hash.query(from, bd, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(from) <= bd:
			bd = e.pos.distance_to(from)
			tg = e
	var dir: Vector2 = lt["dir"]
	var tid := -1
	if tg != null:
		dir = (tg.pos - from).normalized() if tg.pos.distance_squared_to(from) > 1e-4 else dir
		tid = tg.id
		q["seek"] = true
		q["turn_rate"] = 9.0
	w.combat.fire(from, dir, q, "skill", lt["key"], tid)


func _launch(lt: Dictionary, tg: Enemy) -> void:
	var p: Dictionary = lt["p"]
	var g: Dictionary = lt["g"]
	var from: Vector2 = lt["pos"]
	var q := {"speed": float(p.get("speed", 16.0)), "range": float(p.get("range", 16.0)), "width": float(p.get("width", 0.7)),
		"pierce": 0, "mul": float(p.get("mul", 0.475)), "knock": float(p.get("knock", 0.1)), "style": str(p.get("style", "lantern")),
		"seek": tg != null, "turn_rate": 9.0, "is_last": false}
	# 받을 적이 없는 등불은 옆으로 흩어져 날아감(앞의 한 적에게 몰리지 않게 — 한 적에 max개 규칙)
	var dir: Vector2 = (lt["dir"] as Vector2).rotated(float(lt["sd"]) * 1.25)
	if float((p.get("orbit", {}) as Dictionary).get("t", 0.0)) > 0.0 and from.distance_squared_to(w.player.pos) > 1e-4:
		dir = (from - w.player.pos).normalized()
	var tid := -1
	if tg != null:
		dir = (tg.pos - from).normalized() if tg.pos.distance_squared_to(from) > 1e-4 else dir
		tid = tg.id
		(g["cnt"] as Dictionary)[tg.id] = int((g["cnt"] as Dictionary).get(tg.id, 0)) + 1
	g["fired"] = int(g["fired"]) + 1
	w.combat.fire(from, dir, q, "skill", lt["key"], tid)


# ------------------------------------------------------------------ 햇귀(태양의 창): 지팡이 앞 빛 줄기 time초 — 커서 쪽으로 천천히 돎

## p = {length, width, time, tick, mul, open_mul, turn(°/초), knock, break, n?, spread?, glyph_beam{length, width, mul, n, spread}, sun?{proj}}.
## 땅의 문자를 지나면 그 문자가 같은 쪽으로 빛 줄기를 쏜다(문자마다 한 번, 문자는 그대로). 줄기 여럿(쪼갠 태양)이어도 한 틱에 한 적은 한 번.
func _beam(p: Dictionary, key: StringName) -> void:
	var bm := {"id": _next, "key": key, "p": p, "dir": w.player.skill_dir, "left": float(p.get("time", 1.5)),
		"tick_t": float(p.get("tick", 0.25)), "used": {}, "ticks": 0,
		"n_ticks": maxi(int(floorf(float(p.get("time", 1.5)) / maxf(float(p.get("tick", 0.25)), 0.01) + 1e-6)), 1)}
	_next += 1
	beams.append(bm)
	w.events.push(&"beam_on", {"id": bm["id"], "skey": key, "pos": w.player.pos, "dir": bm["dir"], "n": int(p.get("n", 1)),
		"spread": float(p.get("spread", 0.0)), "length": float(p.get("length", 18.0)), "width": float(p.get("width", 4.0)),
		"time": float(p.get("time", 1.5))})
	_beam_strike(bm, float(p.get("open_mul", 1.0)), {"snap": true})


func beam_lines(bm: Dictionary) -> Array:
	var p: Dictionary = bm["p"]
	var n := maxi(int(p.get("n", 1)), 1)
	var dir: Vector2 = bm["dir"]
	var org := w.player.pos + dir * 0.6
	var out: Array = []
	for j in n:
		var a := deg_to_rad(float(p.get("spread", 20.0))) * (float(j) - float(n - 1) * 0.5)
		var d := dir.rotated(a)
		out.append([org, org + d * float(p.get("length", 18.0)), d])
	return out


func _beam_strike(bm: Dictionary, mul: float, ctx: Dictionary) -> int:
	var p: Dictionary = bm["p"]
	var once := {}
	var hits := 0
	for ln: Array in beam_lines(bm):
		var q := {"shape": "seg", "pa": ln[0], "pb": ln[1], "width": float(p.get("width", 4.0)), "mul": mul,
			"knock": float(p.get("knock", 0.3)), "break": float(p.get("break", 0.5))}
		hits += int(_hit(q, ln[0], ln[2], bm["key"], ctx, once)["hits"])
	return hits


func _tick_beams(dt: float) -> void:
	for j in range(beams.size() - 1, -1, -1):
		var bm: Dictionary = beams[j]
		var p: Dictionary = bm["p"]
		var cur := w.player.cursor
		if cur != Vector2.ZERO and cur.distance_to(w.player.pos) > 1.0:   # 커서 쪽으로 천천히(초당 turn°)
			var want := (cur - w.player.pos).angle()
			var have := (bm["dir"] as Vector2).angle()
			var step := deg_to_rad(float(p.get("turn", 50.0))) * dt
			bm["dir"] = Vector2.RIGHT.rotated(have + clampf(angle_difference(have, want), -step, step))
		_beam_glyphs(bm)
		bm["left"] = float(bm["left"]) - dt
		bm["tick_t"] = float(bm["tick_t"]) - dt
		var last := false
		if float(bm["tick_t"]) <= 1e-4:   # 틱 수는 time/tick 그대로(끝 장면에 하나 더 치지 않게) — 마지막 틱이 끝
			bm["tick_t"] = float(bm["tick_t"]) + float(p.get("tick", 0.25))
			bm["ticks"] = int(bm["ticks"]) + 1
			last = int(bm["ticks"]) >= int(bm["n_ticks"])
			var hits := _beam_strike(bm, float(p.get("mul", 1.1)), {"snap": true, "last": true} if last else {"zone": true, "tick": true})
			w.events.push(&"beam_tick", {"id": bm["id"], "skey": bm["key"], "dir": bm["dir"], "hits": hits})
		if last:
			beams.remove_at(j)
			var lines := beam_lines(bm)
			var tip: Vector2 = (lines[0] as Array)[1]
			if p.get("sun") is Dictionary:   # 작은 태양: 줄기 끝에 모은 빛이 앞으로 굴러가 터짐
				var sp: Dictionary = (p["sun"] as Dictionary).duplicate()
				sp["is_last"] = true
				w.combat.fire(w.player.pos + (bm["dir"] as Vector2) * 0.6, bm["dir"], sp, "skill", bm["key"])
			w.mods.end_here(bm["key"], tip, float(p.get("mul", 1.1)), bm["dir"])
			w.events.push(&"beam_off", {"id": bm["id"], "skey": bm["key"]})


## 줄기가 지나간 문자: 그 문자가 줄기와 같은 쪽으로 빛 줄기를 쏜다(문자의 합창 = 둘).
func _beam_glyphs(bm: Dictionary) -> void:
	var p: Dictionary = bm["p"]
	var gb: Dictionary = p.get("glyph_beam", {})
	if gb.is_empty():
		return
	var used: Dictionary = bm["used"]
	for ln: Array in beam_lines(bm):
		for z: Dictionary in w.combat.zones:
			if str(z["glyph"]) == "" or used.has(z["id"]):
				continue
			var q0 := Geometry2D.get_closest_point_to_segment(z["pos"], ln[0], ln[1])
			if q0.distance_to(z["pos"]) > float(p.get("width", 4.0)) * 0.5 + float(z["r"]) * 0.5:
				continue
			used[z["id"]] = true
			var n := maxi(int(gb.get("n", 1)), 1)
			for k in n:
				var a := deg_to_rad(float(gb.get("spread", 24.0))) * (float(k) - float(n - 1) * 0.5)
				var d: Vector2 = (ln[2] as Vector2).rotated(a)
				var q := {"shape": "line", "from": 0.0, "length": float(gb.get("length", 12.0)), "width": float(gb.get("width", 2.0)),
					"mul": float(gb.get("mul", 0.6)), "knock": 0.4, "look": "glyph_beam"}
				w.schedule({"t": 0.05, "p": q, "origin": z["pos"], "dir": d, "src": "skill", "key": bm["key"], "kind": "glyph_beam",
					"quiet": true, "elem": str(z["glyph"])})


# ------------------------------------------------------------------ 징검다리(문자 도약): 문자에서 문자로 n번 건너뛰며 터뜨리고 끝에 큰 진

## p = {n, every, reach, step, radius, mul, knock, end{rmin, rmax, mul, knock, launch}, linger?{time, tick, mul}, rain?{delay, every, radius, mul}}.
## 건널 문자 = reach m 안에서 커서에 가까운 차례(같은 쓰기에 한 번씩). 문자가 없으면 커서 쪽 step m에 새로 새겨 딛는다.
## 디딘 문자는 터지지 않고 걷혀(읽히지 않음) 그 자리가 radius m(문자의 두 배)로 터진다 — 서리 문자면 얼려 묶고 잿불이면 밀쳐 냄.
func _hops(p: Dictionary, key: StringName) -> void:
	var hp := {"key": key, "p": p, "left": maxi(int(p.get("n", 4)), 1), "t": 0.0, "used": {}, "visited": [], "done": false,
		"cast": w.player.cast_n, "first": w.player.pos}
	hops.append(hp)
	_hop_step(hp)


func _tick_hops(dt: float) -> void:
	for j in range(hops.size() - 1, -1, -1):
		var hp: Dictionary = hops[j]
		if w.player.act == Player.Act.DOWN or w.player.cast_n != int(hp["cast"]):
			hops.remove_at(j)   # 쓰러지거나 다른 기술로 끊김: 남은 건너뛰기·진은 없음
			continue
		hp["t"] = float(hp["t"]) - dt
		if float(hp["t"]) > 1e-6:
			continue
		if int(hp["left"]) > 0:
			_hop_step(hp)
		else:
			hops.remove_at(j)
			_hop_end(hp)


func _hop_step(hp: Dictionary) -> void:
	var p: Dictionary = hp["p"]
	var pl := w.player
	var aim := pl.cursor if pl.cursor != Vector2.ZERO else pl.pos + pl.skill_dir * 8.0
	var used: Dictionary = hp["used"]
	var best: Dictionary = {}
	var bs := INF
	for z: Dictionary in w.combat.zones:
		if str(z["glyph"]) == "" or used.has(z["id"]):
			continue
		var d := (z["pos"] as Vector2).distance_to(pl.pos)
		if d > float(p.get("reach", 12.0)):
			continue
		if p.has("near") and (z["pos"] as Vector2).distance_to(aim) > float(p["near"]):   # 자리 바꾸기: 커서 곁의 글자만(방금 떠난 자리로 되돌아가지 않게)
			continue
		var s := (z["pos"] as Vector2).distance_to(aim) + d * 0.5
		if s < bs:
			bs = s
			best = z
	var from := pl.pos
	var to: Vector2
	var gk := "bolt"
	if not best.is_empty():
		used[best["id"]] = true
		to = best["pos"]
		gk = str(best["glyph"])
		w.combat.lift_glyph(best)
	else:   # 문자가 없으면 커서 쪽으로 step m — 커서에 닿았으면 커서 둘레 2.5m를 돌며 딛음(앞뒤로 널뛰지 않게)
		var dv := aim - pl.pos
		var stp := float(p.get("step", 4.0))
		if dv.length() > 1.0:
			to = pl.pos + dv.normalized() * minf(stp, dv.length())
		else:
			to = aim + Vector2.RIGHT.rotated(pl.skill_dir.angle() + 2.1 * float(hp["left"])) * 2.5
	to = _walkable(to, pl.pos)
	pl.pos = to
	(hp["visited"] as Array).append(to)
	hp["left"] = int(hp["left"]) - 1
	hp["t"] = maxf(float(hp["t"]) + float(p.get("every", 0.2)), 0.0)   # g1.3.350 남은 몫을 이어 더함
	var q := {"shape": "circle", "radius": float(p.get("radius", 4.0)), "mul": float(p.get("mul", 1.0)),
		"knock": float(p.get("knock", 1.0)) * (1.6 if gk == "ember" else 1.0), "stun": 0.8 if gk == "frost" else 0.0,
		"break": float(p.get("break", 1.0))}
	var res := _hit(q, to, (to - from).normalized() if to.distance_squared_to(from) > 1e-4 else pl.skill_dir, hp["key"], {"snap": true})
	w.events.push(&"glyph_hop", {"skey": hp["key"], "from": from, "to": to, "glyph": gk, "hits": res["hits"],
		"radius": float(p.get("radius", 4.0)), "new": best.is_empty()})


func _hop_end(hp: Dictionary) -> void:
	var p: Dictionary = hp["p"]
	if bool(p.get("no_end", false)):   # 글자와 자리 바꾸기: 큰 진 없이, 떠난 자리에 글자를 남김
		w.combat.forms.hop_done(p, hp)
		return
	var ed: Dictionary = p.get("end", {})
	var pts: Array = hp["visited"]
	pts = pts.duplicate()
	pts.append(hp["first"])
	var c := Vector2.ZERO
	for v: Vector2 in pts:
		c += v
	c /= float(pts.size())
	var far := 0.0
	for v: Vector2 in pts:
		far = maxf(far, c.distance_to(v))
	var r := clampf(far + 2.5, float(ed.get("rmin", 4.0)), float(ed.get("rmax", 9.0)))
	var q := {"shape": "circle", "radius": r, "mul": float(ed.get("mul", 2.0)), "knock": float(ed.get("knock", 1.6)),
		"launch": float(ed.get("launch", 0.6)), "break": float(ed.get("break", 1.5))}
	var res := _hit(q, c, w.player.skill_dir, hp["key"], {"snap": true, "last": true})
	w.events.push(&"glyph_array", {"skey": hp["key"], "pos": c, "r": r, "pts": pts, "hits": res["hits"]})
	if p.get("linger") is Dictionary:   # 남는 진: 큰 진이 남아 적을 태움
		var lg: Dictionary = p["linger"]
		w.combat.add_zone({"kind": "glyph_array", "r": r, "time": float(lg.get("time", 3.0)), "tick": float(lg.get("tick", 0.5)),
			"burn": float(lg.get("time", 3.0)), "mul": float(lg.get("mul", 0.3)), "light": true, "main": true,
			"ref_mul": float(ed.get("mul", 2.0))}, c, "skill", hp["key"])
	if p.get("rain") is Dictionary:   # 문자의 비: 디딘 자리마다 문자가 솟았다 떨어짐
		var rn: Dictionary = p["rain"]
		var vis: Array = hp["visited"]
		for k in vis.size():   # 솟은 문자는 그 자리 곁(radius + seek m) 가장 가까운 적 위로 떨어짐(밀려난 적도 따라감), 없으면 그 자리
			var rq := {"shape": "circle", "radius": float(rn.get("radius", 3.0)), "mul": float(rn.get("mul", 1.0)), "knock": 0.8,
				"stun": 0.2, "look": "glyph_rain"}
			var pd := {"t": float(rn.get("delay", 0.6)) + float(rn.get("every", 0.1)) * float(k), "p": rq, "origin": vis[k],
				"dir": w.player.skill_dir, "src": "skill", "key": hp["key"], "kind": "glyph_rain", "last": true}
			var near := w.combat._nearest(vis[k], float(rn.get("radius", 3.0)) + float(rn.get("seek", 2.0)), {})
			if near != null:
				pd["follow"] = near.id
			w.schedule(pd)
	w.mods.end_here(hp["key"], c, float(ed.get("mul", 2.0)), w.player.skill_dir)


# ------------------------------------------------------------------ 글월(살아 있는 문장): 땅의 문자가 떠올라 내 둘레를 time초 휘감아 돎

## p = {time, r, inner, w(라디안/초), band(리본 폭), hit_r, mul, cd, min, n_add, reach, grow_w, end{radius, mul, knock}, extend?{per, max}, slam?{radius, mul}}.
## 글자 수 = 둘레 reach m의 문자 수(그 문자는 걷힘, 셋이 안 되면 셋). 글자에 닿은 적은 한 적마다 cd초에 한 번.
## 문장이 떠 있는 동안 새로 새긴 문자는 땅에 남지 않고 문장에 붙음(글자 +1, 빨라짐 · 끝나지 않는 글이면 시간 +per초, 최대 max초).
func _sentence(p: Dictionary, key: StringName) -> void:
	var pl := w.player
	var n := 0
	var kinds: Array = []
	for z: Dictionary in w.combat.zones.duplicate():
		if str(z["glyph"]) != "" and (z["pos"] as Vector2).distance_to(pl.pos) <= float(p.get("reach", 16.0)):
			kinds.append(str(z["glyph"]))
			w.combat.lift_glyph(z)
			n += 1
	n = maxi(n, int(p.get("min", 3))) + int(p.get("n_add", 0))
	var sn := {"id": _next, "key": key, "p": p, "n": n, "w": float(p.get("w", 2.4)), "t": 0.0, "left": float(p.get("time", 5.0)),
		"ext": 0.0, "cd": {}}
	_next += 1
	sentences.append(sn)
	w.events.push(&"sentence_on", {"id": sn["id"], "skey": key, "n": n, "r": float(p.get("r", 5.0)), "kinds": kinds,
		"time": float(p.get("time", 5.0))})


## 글자 자리: 바깥 고리(r)와 안 고리(r × inner)를 번갈아 — 글자를 잇는 리본이 몸 곁부터 바깥까지 쓸며 돎.
func sentence_points(sn: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var p: Dictionary = sn["p"]
	var n := int(sn["n"])
	var r := float(p.get("r", 5.0))
	for j in n:
		var a := float(sn["t"]) * float(sn["w"]) + TAU * float(j) / float(n)
		out.append(w.player.pos + Vector2.RIGHT.rotated(a) * (r if j % 2 == 0 else r * float(p.get("inner", 0.4))))
	return out


## ClassCombat.add_zone: 문장이 떠 있으면 새 문자를 붙인다 — 붙였으면 true(땅에 남기지 않음).
func absorb(glyph: String) -> bool:
	for sn: Dictionary in sentences:
		var p: Dictionary = sn["p"]
		sn["n"] = int(sn["n"]) + 1
		sn["w"] = float(sn["w"]) * (1.0 + float(p.get("grow_w", 0.15)))
		var ex: Dictionary = p.get("extend", {})
		if not ex.is_empty() and float(sn["ext"]) < float(ex.get("max", 3.0)):
			var add := minf(float(ex.get("per", 1.0)), float(ex.get("max", 3.0)) - float(sn["ext"]))
			sn["ext"] = float(sn["ext"]) + add
			sn["left"] = float(sn["left"]) + add
		w.events.push(&"sentence_grow", {"id": sn["id"], "skey": sn["key"], "n": sn["n"], "glyph": glyph})
		return true
	return false


func _tick_sentences(dt: float) -> void:
	for j in range(sentences.size() - 1, -1, -1):
		var sn: Dictionary = sentences[j]
		var p: Dictionary = sn["p"]
		sn["t"] = float(sn["t"]) + dt
		sn["left"] = float(sn["left"]) - dt
		var cd: Dictionary = sn["cd"]
		var once := {}
		for id: Variant in cd:
			if float(cd[id]) > w.time:
				once[id] = true
		var before := once.size()
		var pts := sentence_points(sn)
		var hits := 0
		for k in pts.size():   # 글자와 글자 사이 리본(폭 band m) + 글자 둘레 hit_r — 한 장면에 한 적은 한 번
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[(k + 1) % pts.size()]
			var q := {"shape": "seg", "pa": a, "pb": b, "width": float(p.get("band", 2.0)), "mul": float(p.get("mul", 0.5)), "knock": 0.3}
			hits += int(_hit(q, a, (b - a).normalized() if a.distance_squared_to(b) > 1e-4 else Vector2.RIGHT, sn["key"],
				{"zone": true, "tick": true}, once)["hits"])
			var qc := {"shape": "circle", "radius": float(p.get("hit_r", 1.0)), "mul": float(p.get("mul", 0.5)), "knock": 0.3}
			hits += int(_hit(qc, a, (a - w.player.pos).normalized(), sn["key"], {"zone": true, "tick": true}, once)["hits"])
		if hits > 0 and once.size() > before:
			for id: Variant in once:
				if not cd.has(id) or float(cd[id]) <= w.time:
					cd[id] = w.time + float(p.get("cd", 0.5))
		if float(sn["left"]) > 0.0:
			continue
		sentences.remove_at(j)
		var ed: Dictionary = p.get("end", {})
		var q2 := {"shape": "circle", "radius": float(ed.get("radius", 6.0)), "mul": float(ed.get("mul", 2.2)),
			"knock": float(ed.get("knock", 1.2)), "break": 1.5}
		var res2 := _hit(q2, w.player.pos, w.player.skill_dir, sn["key"], {"snap": true, "last": p.get("slam") == null})
		w.events.push(&"sentence_end", {"id": sn["id"], "skey": sn["key"], "pos": w.player.pos, "r": q2["radius"], "hits": res2["hits"]})
		if p.get("slam") is Dictionary:   # 한 글자: 문장이 뭉쳐 큰 글자로 내려찍힘
			var sl: Dictionary = p["slam"]
			var q3 := {"shape": "circle", "radius": float(sl.get("radius", 8.0)), "mul": float(sl.get("mul", 5.0)), "knock": 2.0,
				"launch": 0.8, "break": 3.0, "look": "great_letter"}
			w.schedule({"t": float(sl.get("delay", 0.4)), "p": q3, "origin": w.player.pos, "dir": w.player.skill_dir, "src": "skill",
				"key": sn["key"], "kind": "great_letter", "last": true})
		w.mods.end_here(sn["key"], w.player.pos, float(ed.get("mul", 2.2)), w.player.skill_dir)


# ------------------------------------------------------------------ 온글(천 글자의 폭풍): 둘레에 글자 n을 휘갈기고 네 물결이 차례로 지나 모두 터짐

## p = {n, r, write, waves[계열…], wave{speed, width, mul, every}, letter{radius, mul, cap}, again?{delay}, one?{radius, mul}}.
## 물결 = 퍼지는 고리(SkillMods.ring_wave) — 불(밀침)·얼음(느려짐)·번개(멈칫)·어둠. 마지막 물결이 지나는 순간 그 자리 글자가 터진다.
## 두 번 읽는 글 = 바깥부터 거꾸로 한 번 더, 하나의 글자 = 글자 대신 하늘만 한 글자 하나.
func _letters(p: Dictionary, key: StringName) -> void:
	var c := w.player.pos
	var dir := w.player.skill_dir
	var n := maxi(int(p.get("n", 24)), 1)
	var r := float(p.get("r", 12.0))
	var pts: Array[Vector2] = []
	for j in n:
		var rr := r * sqrt((float(j) + 0.5) / float(n))
		pts.append(c + Vector2.RIGHT.rotated(float(j) * 2.39996) * rr)
	_aim_letters(pts, c, r, float((p.get("letter", {}) as Dictionary).get("radius", 2.2)), int((p.get("letter", {}) as Dictionary).get("cap", 3)))
	var write := float(p.get("write", 0.72))
	var wv: Dictionary = p.get("wave", {})
	var spd := maxf(float(wv.get("speed", 30.0)), 1.0)
	var every := float(wv.get("every", 0.25))
	var waves: Array = p.get("waves", ["ember", "frost", "bolt", "shadow"])
	for k in waves.size():
		var q := {"r0": 0.5, "r1": r + 1.0, "speed": spd, "width": float(wv.get("width", 2.4)), "mul": float(wv.get("mul", 0.75)),
			"knock": 0.0, "delay": write + every * float(k), "look": "letter_wave_" + str(waves[k])}
		match str(waves[k]):
			"ember":
				q["knock"] = 1.0
			"frost":
				q["slow"] = 0.5
			"bolt":
				q["stun"] = 0.25
		w.mods.ring_wave(q, c, dir, key)
	var t_last := write + every * float(waves.size() - 1)
	var lt := {"key": key, "p": p, "c": c, "pts": pts, "t": 0.0, "end_t": t_last + (r + 1.0) / spd + 0.1}
	letters.append(lt)
	w.events.push(&"letters_write", {"skey": key, "pos": c, "pts": pts, "write": write, "waves": waves})
	if p.get("one") is Dictionary:   # 하나의 글자: 모든 글자가 모여 하늘만 한 글자
		var on: Dictionary = p["one"]
		var q1 := {"shape": "circle", "radius": float(on.get("radius", r)), "mul": float(on.get("mul", 5.0)), "knock": 2.0,
			"launch": 0.8, "break": 3.0, "look": "sky_letter"}
		w.schedule({"t": float(lt["end_t"]), "p": q1, "origin": c, "dir": dir, "src": "skill", "key": key, "kind": "sky_letter", "last": true})
		return
	var ld: Dictionary = p.get("letter", {})
	var lq := {"shape": "circle", "radius": float(ld.get("radius", 2.2)), "mul": float(ld.get("mul", 2.0)), "knock": 0.8,
		"break": 1.0, "look": "letter_burst"}
	var again: Dictionary = p.get("again", {})
	var cap1 := {"n": int(ld.get("cap", 3)), "cnt": {}}   # 한 적은 글자 터짐에 cap번까지(겹친 글자가 한 적을 몰아 치지 않게)
	var cap2 := {"n": int(ld.get("cap", 3)), "cnt": {}}
	for j in n:
		var tb := t_last + c.distance_to(pts[j]) / spd + 0.02
		w.schedule({"t": tb, "p": lq, "origin": pts[j], "dir": dir, "src": "skill", "key": key, "kind": "letter_burst",
			"last": again.is_empty(), "cap": cap1})
		if not again.is_empty():   # 두 번 읽는 글: 바깥부터 거꾸로 한 번 더
			var tb2 := float(lt["end_t"]) + float(again.get("delay", 0.6)) + (r - c.distance_to(pts[j])) / spd
			w.schedule({"t": tb2, "p": lq, "origin": pts[j], "dir": dir, "src": "skill", "key": key, "kind": "letter_burst", "last": true,
				"cap": cap2})


## 글자는 적이 선 자리부터 쓴다(g1.3.321): 고르게만 흩으면 한 적이 글자 셋 가운데 0~1개만 맞아, 레벨 45 큰 기술이 레벨 1 기술보다 약했다.
## 가까운 적부터 한 바퀴씩 돌며, 글자가 모자란 적 곁으로 가장 가까운 글자를 옮긴다. 셋 가운데 하나는 늘 흩어 둔다(둘레가 비지 않게).
func _aim_letters(pts: Array[Vector2], c: Vector2, r: float, lr: float, cap: int) -> void:
	var foes: Array[Enemy] = []
	for e: Enemy in w.enemies:
		if e.alive and e.targetable() and e.pos.distance_to(c) <= r:
			foes.append(e)
	foes.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.pos.distance_squared_to(c) < b.pos.distance_squared_to(c))
	var held: Dictionary = {}   # 이미 어느 적을 맡은 글자(다시 옮기지 않음)
	var most := ceili(float(pts.size()) * 2.0 / 3.0)
	for k in cap:
		for e in foes:
			var on := 0
			for j in pts.size():
				if pts[j].distance_to(e.pos) <= lr * 0.3:   # 불의 물결에 1m쯤 밀려도 맞을 만큼 가까운 글자만 셈
					on += 1
					held[j] = true
			if on > k:
				continue
			if held.size() >= most:
				return
			var best := -1
			for j in pts.size():
				if not held.has(j) and (best < 0 or pts[j].distance_squared_to(e.pos) < pts[best].distance_squared_to(e.pos)):
					best = j
			held[best] = true
			pts[best] = e.pos + Vector2.RIGHT.rotated((e.pos - c).angle() + TAU * float(k) / float(cap)) * lr * 0.25


func _tick_letters(dt: float) -> void:
	for j in range(letters.size() - 1, -1, -1):
		var lt: Dictionary = letters[j]
		lt["t"] = float(lt["t"]) + dt
		if float(lt["t"]) < float(lt["end_t"]):
			continue
		letters.remove_at(j)
		var ld: Dictionary = (lt["p"] as Dictionary).get("letter", {})
		w.mods.end_here(lt["key"], lt["c"], float(ld.get("mul", 2.0)), w.player.skill_dir)


# ------------------------------------------------------------------ 바닥에 남는 것(ClassCombat.zones의 staff 칸)

## 벼락(뇌전 각인): 새긴 문자에서 번개가 둘레 적 n에게 뛴다.
func jolt(at: Vector2, jd: Dictionary, key: StringName, src: String) -> void:
	var cands: Array[Enemy] = []
	for c in w.hash.query(at, float(jd.get("r", 6.0)) + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(at) <= float(jd.get("r", 6.0)):
			cands.append(e)
	cands.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	var ids: Array = []
	for k in mini(cands.size(), int(jd.get("n", 8))):
		var e := cands[k]
		ids.append(e.id)
		var q := {"shape": "circle", "radius": 0.7, "mul": float(jd.get("mul", 0.4)), "knock": 0.2, "stun": 0.1}
		w.schedule({"t": float(jd.get("step", 0.03)) * float(k + 1), "p": q, "origin": e.pos, "dir": Vector2.RIGHT, "src": src,
			"key": key, "kind": "jolt", "quiet": true, "silent": true, "follow": e.id, "elem": "bolt"})
	w.events.push(&"glyph_jolt", {"pos": at, "ids": ids, "skey": key})


## 탑(태양탑)·달(만월 강림)·벼락 문자가 칸마다: 도는 빛 줄기 · 내 기술마다 같은 쪽 빛 줄기 · 벼락의 정원 · 빛 고리 · 저절로 떨어지는 달빛 기둥.
func tick_zone(z: Dictionary, dt: float) -> void:
	var st: Dictionary = z["staff"]
	if st.get("sweep") is Dictionary:
		_sweep(z, st["sweep"], dt)
	if st.get("echo") is Dictionary:
		var ec: Dictionary = st["echo"]
		var pl := w.player
		if pl.cast_n != int(z["cast_seen"]):
			z["cast_seen"] = pl.cast_n
			if pl.skill_key != z["key"] and int(z["echo_n"]) < int(ec.get("max", 6)):
				z["echo_n"] = int(z["echo_n"]) + 1
				var to := pl.skill_to - (z["pos"] as Vector2)
				var d := to.normalized() if to.length() > 1.0 else pl.skill_dir
				var q := {"shape": "line", "from": 0.5, "length": float(ec.get("length", 14.0)), "width": float(ec.get("width", 2.5)),
					"mul": float(ec.get("mul", 0.5)), "knock": 0.6, "look": "tower_echo"}
				w.schedule({"t": 0.15, "p": q, "origin": z["pos"], "dir": d, "src": "skill", "key": z["key"], "kind": "tower_echo",
					"quiet": true, "elem": "ember"})
	if st.get("jolts") is Dictionary:   # 벼락의 정원(벼락 a2): 새긴 뒤 time초 동안 every초마다 문자에서 둘레 적 n에게 벼락
		var jl: Dictionary = st["jolts"]
		if float(z["time"]) - float(z["left"]) <= float(jl.get("time", 4.0)) + 1e-3:
			z["pulse_t"] = float(z["pulse_t"]) + dt
			if float(z["pulse_t"]) >= float(jl.get("every", 0.5)):
				z["pulse_t"] = float(z["pulse_t"]) - float(jl.get("every", 0.5))
				jolt(z["pos"], jl, z["key"], str(z["src"]))
	if st.get("pulse") is Dictionary:   # 탑의 고동: every초마다 빛 고리
		var pu: Dictionary = st["pulse"]
		z["pulse_t"] = float(z["pulse_t"]) + dt
		if float(z["pulse_t"]) >= float(pu.get("every", 2.0)):
			z["pulse_t"] = float(z["pulse_t"]) - float(pu.get("every", 2.0))
			w.mods.ring_wave({"r0": 1.0, "r1": float(z["r"]), "speed": 18.0, "width": 1.8, "mul": float(pu.get("mul", 0.6)),
				"knock": 0.6, "look": "tower_pulse"}, z["pos"], Vector2.RIGHT, z["key"])
	if st.get("moon") is Dictionary:
		var mo: Dictionary = st["moon"]
		if float(mo.get("auto", 0.0)) > 0.0:   # 달비: auto초마다 저절로 기둥(가장 센 적)
			z["auto_t"] = float(z["auto_t"]) + dt
			if float(z["auto_t"]) >= float(mo["auto"]):
				z["auto_t"] = float(z["auto_t"]) - float(mo["auto"])
				var tg := w.combat.pick_strong(z["pos"], float(z["r"]), 1)
				if not tg.is_empty():
					_moon_pillar(z, mo, tg[0].pos, tg[0].id)


## 도는 빛 줄기: n줄기가 speed°/초로 돌며 줄기에 닿은 적을 친다(한 바퀴에 한 적은 한 번). aim이면 돌지 않고 커서 쪽을 따라 every초마다.
func _sweep(z: Dictionary, sw: Dictionary, dt: float) -> void:
	var n := maxi(int(sw.get("n", 1)), 1)
	var once := {}
	var cd: Dictionary = z["sw_cd"]
	for id: Variant in cd:
		if float(cd[id]) > w.time:
			once[id] = true
	var gap := 0.0
	if bool(sw.get("aim", false)):
		var cur := w.player.cursor
		if cur != Vector2.ZERO and cur.distance_to(z["pos"]) > 1.0:
			var want := (cur - (z["pos"] as Vector2)).angle()
			var stp := deg_to_rad(float(sw.get("turn", 120.0))) * dt
			z["sw_a"] = float(z["sw_a"]) + clampf(angle_difference(float(z["sw_a"]), want), -stp, stp)
		gap = float(sw.get("every", 1.0))
	else:
		z["sw_a"] = float(z["sw_a"]) + deg_to_rad(float(sw.get("speed", 90.0))) * dt
		gap = 180.0 / maxf(float(sw.get("speed", 90.0)), 1.0) / float(n)   # 반 바퀴(줄기 사이) 안에 같은 적을 두 번 치지 않게
	var before := once.size()
	var hits := 0
	for j in n:
		var d := Vector2.RIGHT.rotated(float(z["sw_a"]) + TAU * float(j) / float(n))
		var q := {"shape": "seg", "pa": z["pos"], "pb": (z["pos"] as Vector2) + d * float(sw.get("length", 9.0)),
			"width": float(sw.get("width", 2.0)), "mul": float(sw.get("mul", 1.5)), "knock": float(sw.get("knock", 0.8))}
		hits += int(_hit(q, z["pos"], d, z["key"], {"zone": true, "tick": true}, once)["hits"])
	if hits > 0 and once.size() > before:
		for id: Variant in once:
			if not cd.has(id) or float(cd[id]) <= w.time:
				cd[id] = w.time + gap
		w.events.push(&"tower_sweep", {"id": z["id"], "skey": z["key"], "a": z["sw_a"], "hits": hits})


## 달빛 기둥 하나(문자가 터질 때 · 달비).
func _moon_pillar(z: Dictionary, mo: Dictionary, at: Vector2, follow := -1) -> void:
	var q := {"shape": "circle", "radius": float(mo.get("radius", 3.0)), "mul": float(mo.get("mul", 1.0)), "knock": 0.5, "stun": 0.2,
		"look": "moon_pillar"}
	var pd := {"t": float(mo.get("delay", 0.25)), "p": q, "origin": at, "dir": Vector2.RIGHT, "src": "skill", "key": z["key"],
		"kind": "moon_pillar", "quiet": true, "elem": "frost"}
	if follow >= 0:
		pd["follow"] = follow
	w.schedule(pd)


## 문자가 읽혀 터짐(ClassCombat._burst_glyph): 떠 있는 달이 그 자리에 달빛 기둥을 떨어뜨림(달마다 max개).
func on_glyph_burst(gz: Dictionary) -> void:
	for z: Dictionary in w.combat.zones:
		var st: Dictionary = z.get("staff", {})
		if not (st.get("moon") is Dictionary):
			continue
		var mo: Dictionary = st["moon"]
		if int(z["moon_n"]) >= int(mo.get("max", 4)):
			continue
		z["moon_n"] = int(z["moon_n"]) + 1
		_moon_pillar(z, mo, gz["pos"])


## 탑·달이 끝남: 무너지는 탑(커서 쪽으로 쓰러져 깔아뭉갬) · 부서진 달(조각이 둘레 적에게).
func zone_end(z: Dictionary) -> void:
	var st: Dictionary = z["staff"]
	if st.get("fall") is Dictionary:
		var fl: Dictionary = st["fall"]
		var to := w.player.cursor - (z["pos"] as Vector2)
		var d := to.normalized() if w.player.cursor != Vector2.ZERO and to.length() > 1.0 else w.player.skill_dir
		var q := {"shape": "line", "from": 0.0, "length": float(fl.get("length", 14.0)), "width": float(fl.get("width", 5.0)),
			"mul": float(fl.get("mul", 4.0)), "knock": 2.0, "launch": 0.6, "break": 3.0, "look": "tower_fall"}
		w.schedule({"t": float(fl.get("delay", 0.3)), "p": q, "origin": z["pos"], "dir": d, "src": "skill", "key": z["key"],
			"kind": "tower_fall", "last": true})
	if st.get("shards") is Dictionary:
		var sh: Dictionary = (st["shards"] as Dictionary).duplicate()
		sh["is_last"] = true
		w.combat.fire_fan(z["pos"], w.player.skill_dir, sh, "skill", z["key"])
