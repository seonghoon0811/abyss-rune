class_name UniqueProcs
extends RefCounted
## 고대 유물 고유 룬의 「기술 밖」 효과(g1.3.222, balance gear.uniques[].proc — 시트 04 장비_고유).
## 기술 모양을 바꾸는 것(단죄 한 바퀴·사방 열두 발 …)은 Gear.apply_mods가 기술 정의를 고친다. 여기는 때가 되면 터지는 것:
##   on = dash(회피) · kill(처치, dark = 빛 밖에서만) · hit(맞힘, every = 같은 적 n번째) · auto_hit(그릇 룬이 맞힘) ·
##        drink(플라스크) · skill_end(기술이 끝남, skill = 기술 id) · lethal(쓰러질 피해 — Player가 직접 봄) ·
##        skill_tick(그 기술을 쓰는 동안 every초마다 — 내 자리) · spread(기술을 쓰는 동안 문자가 읽혀 불길이 옮겨붙은 자리, skill = 지금 기술) ·
##        zone_end(그 기술이 놓은 바닥이 시간이 다 돼 꺼진 자리) · cast(기술을 씀, slot = 칸 · 내 자리) · burn(불씨를 한꺼번에 태움, min = 몇 개부터) ·
##        dash_end(회피가 끝남 — 끝 자리, 지나온 길 from→to) · walk(걸어서 every m 갈 때마다 — 내 자리)
##   공통 조건 = slot(cast·skill_end의 칸, 예 ult) · chance(확률) · rank(kill — 쓰러진 적 등급 목록)
##   kill 조건 = in_skill = 그 기술이 놓은 바닥 안에서 쓰러짐 · frost = 언 적(얼음 또는 서리 문자 안)
##   do = zone(바닥, follow면 나를 따라옴, max = 이 고유 바닥 수 끝 — 넘으면 오래된 것부터 꺼짐) · strike(그 자리 판정) ·
##        fan(사방으로 쏨, from_enemy면 쓰러진 적 자리에서 바깥으로) · twin(자동 룬 한 번 더 — 맞은 적에게 t초 뒤 세기 k배) · undying(Player) ·
##        rune(룬빛 최대의 몫만큼 채움) · shards(가까운 적 n에게 쫓는 탄 하나씩) · line(지나온 길 위 n자리 판정) ·
##        scatter(둘레 n자리에 step초 간격으로 차례로 판정) · late(delay초 뒤 그 자리 판정) · ignite(둘레 r m 적 모두 불붙임 — 초당 k배, t초) ·
##        chain(쓰러진 적에서 가까운 n에게 사슬 — 한 번씩 배 mul) · strike_at = "player"(내 자리) | "aim"(기술 겨눈 자리)
##   cd = 다시 터지기까지(초). 고유 룬끼리 효과는 서로 다시 불러내지 않는다(src "unique"는 hit·kill 효과를 켜지 않음).
## 규칙만 — 그리기는 사건(unique_proc · delayed_strike sub "unique" · 바닥·탄은 ClassFx가 combat에서 읽음).

var w: World
var _cd: Dictionary = {}        ## 고유 id → 다시 터질 수 있는 시각
var _hits: Dictionary = {}      ## 적 id → 맞힌 수(측량대의 추)
var _dash_n := 0
var _drink_n := 0
var _end_n := 0
var _undying_n := 0
var _dmg_seen := 0.0            ## 지난 칸까지 준 피해 합(이름을 건 자의 숨: 버티는 동안 피해 → 생명)
var _procs: Array = []          ## 지금 낀 고유 룬 가운데 proc이 있는 것 [{id, proc}]
var _equip_sig := ""
var _tick_t: Dictionary = {}    ## skill_tick: 고유 id → 그 기술을 쓰는 동안 지난 초
var _twin_q: Array[Dictionary] = []   ## 두 이름의 반지: 늦게 한 번 더 {t, id, amt, key}
var twins := 0                  ## 두 이름의 반지가 낸 둘째 수(시험)
var _cast_n := 0
var _burn_n := 0
var _dash_seen := 0
var _dash_open := false
var _dash_from := Vector2.ZERO
var _walk_m := 0.0
var _walk_at := Vector2.INF
var _late: Array[Dictionary] = []   ## 늦게 터질 것 {t, id, d, at}


func _init(world: World) -> void:
	w = world


func _refresh() -> void:
	var ids := w.player.growth.unique_ids()
	var sig := ",".join(ids)
	if sig == _equip_sig:
		return
	_equip_sig = sig
	_procs.clear()
	for id: String in ids:
		var u := w.player.growth.unique_on(id)
		if u.has("proc"):
			_procs.append({"id": id, "proc": u["proc"]})


func _ready(id: String, pr: Dictionary) -> bool:
	if w.time < float(_cd.get(id, -1.0)):
		return false
	_cd[id] = w.time + float(pr.get("cd", 0.0))
	return true


## 지도를 바꿀 때.
func reset() -> void:
	_twin_q.clear()
	_tick_t.clear()
	_late.clear()
	_dash_open = false
	_walk_at = Vector2.INF


## 매 칸(World.step, 플레이어 움직인 뒤): 회피·플라스크·기술 끝·버티기 피흡을 본다.
func tick() -> void:
	var p := w.player
	_refresh()
	if p.undying_n != _undying_n:
		_undying_n = p.undying_n
		w.events.push(&"unique_proc", {"id": p.undying_id, "on": "lethal", "pos": p.pos})
	var total := 0.0
	for k: String in w.dmg_by:
		total += float(w.dmg_by[k])
	if p.undying_t > 0.0 and p.undying_leech > 0.0 and total > _dmg_seen:
		p.hp = minf(p.hp + (total - _dmg_seen) * p.undying_leech, p.hp_max)
	_dmg_seen = total
	if _procs.is_empty():
		_dash_n = p.dash_n
		_drink_n = p.drink_n
		_end_n = p.skill_end_n
		_cast_n = p.cast_n
		_burn_n = p.burn_n
		_dash_seen = p.dash_n
		_dash_open = false
		_walk_at = Vector2.INF
		return
	if p.cast_n != _cast_n:
		_cast_n = p.cast_n
		if p.act == Player.Act.SKILL:
			_fire("cast", p.pos, {"slot": str(p.skill_key), "skill": Gear.skill_id(p.skills.get(p.skill_key, {}))})
	if p.burn_n != _burn_n:
		_burn_n = p.burn_n
		_fire("burn", p.pos, {"n": p.burned})
	if p.dash_n != _dash_seen:
		if _dash_open:
			_fire("dash_end", p.dash_from, {"from": _dash_from, "to": p.dash_from})
		_dash_seen = p.dash_n
		_dash_open = true
		_dash_from = p.dash_from
	if _dash_open and p.act != Player.Act.DASH:
		_dash_open = false
		_fire("dash_end", p.pos, {"from": _dash_from, "to": p.pos})
	if p.act == Player.Act.FREE and p.cur_speed > 0.5:   # 걸어서 간 거리(회피·기술 이동은 안 셈)
		if _walk_at != Vector2.INF:
			_walk_m += minf(p.pos.distance_to(_walk_at), 2.0)
		_walk_at = p.pos
		for pe: Dictionary in _procs:
			var pw: Dictionary = pe["proc"]
			if str(pw.get("on", "")) == "walk" and _walk_m >= float(pw.get("every", 1.2)):
				_walk_m = 0.0
				_fire("walk", p.pos, {})
				break
	else:
		_walk_at = Vector2.INF
	if p.dash_n != _dash_n:
		_dash_n = p.dash_n
		_fire("dash", p.dash_from, {})
	if p.drink_n != _drink_n:
		_drink_n = p.drink_n
		_fire("drink", p.pos, {})
	if p.skill_end_n != _end_n:
		_end_n = p.skill_end_n
		_fire("skill_end", p.pos, {"skill": p.skill_end_id, "slot": str(p.skill_key)})
	_tick_skill(p)
	_tick_twins()
	_tick_late()


func _tick_late() -> void:
	var i := 0
	while i < _late.size():
		var q: Dictionary = _late[i]
		if float(q["t"]) > w.time:
			i += 1
			continue
		_late.remove_at(i)
		do_effect(str(q["id"]), q["d"], q["at"])


## skill_tick: 그 기술을 쓰는 동안 every초마다(꺼지지 않는 잿불 심장 — 잿불 폭풍 한 바퀴마다 불고리).
func _tick_skill(p: Player) -> void:
	var sid := Gear.skill_id(p.skills.get(p.skill_key, {})) if p.act == Player.Act.SKILL else ""
	for pe: Dictionary in _procs:
		var pr: Dictionary = pe["proc"]
		if str(pr.get("on", "")) != "skill_tick":
			continue
		var id := str(pe["id"])
		if sid == "" or str(pr.get("skill", "")) != sid:
			_tick_t.erase(id)
			continue
		var t := float(_tick_t.get(id, 0.0)) + w.dt
		var every := maxf(float(pr.get("every", 0.5)), 0.05)
		if t >= every:
			t -= every
			do_effect(id, pr.get("do", {}), p.pos)
		_tick_t[id] = t


func _tick_twins() -> void:
	var i := 0
	while i < _twin_q.size():
		var q: Dictionary = _twin_q[i]
		if float(q["t"]) > w.time:
			i += 1
			continue
		_twin_q.remove_at(i)
		var e := w.enemy_by_id(int(q["id"]))
		if e == null or not e.targetable():
			continue
		var dir := (e.pos - w.player.pos).normalized() if e.pos.distance_squared_to(w.player.pos) > 1e-4 else Vector2.RIGHT
		var died := e.take_hit(float(q["amt"]), dir, 0.1, 0.0, 0.0, w.time)
		w.wake_pack(e)
		w.dmg_by["auto"] = float(w.dmg_by.get("auto", 0.0)) + e.last_dmg
		twins += 1
		w.events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": false, "pos": e.pos, "dir": dir, "died": died,
			"combo": 0, "src": "auto", "auto": q["key"], "unique": "two_names"})
		w.events.push(&"unique_proc", {"id": "two_names", "pos": e.pos, "from": w.player.pos})
		if died:
			w._on_kill(e, dir)


## 적을 맞힘(World.hit_enemy · strike_area · 평타). src "unique"는 무시.
func on_hit(e: Enemy, src: String, amount := 0.0, key: StringName = &"") -> void:
	_refresh()
	if _procs.is_empty() or src == "unique":
		return
	if src == "auto":
		_fire("auto_hit", e.pos, {"enemy": e, "amount": amount, "key": key})
		return
	var n := int(_hits.get(e.id, 0)) + 1
	_hits[e.id] = n
	_fire("hit", e.pos, {"enemy": e, "n": n})


## 적이 쓰러짐(World._on_kill).
func on_kill(e: Enemy) -> void:
	_hits.erase(e.id)
	_refresh()
	if _procs.is_empty():
		return
	_fire("kill", e.pos, {"enemy": e})


## 기술을 쓰는 동안 문자 하나가 읽혀 불길이 옮겨붙음(ClassCombat._burst_glyph — 연쇄 점화). skill = 지금 쓰는 기술.
func on_spread(at: Vector2) -> void:
	_refresh()
	if _procs.is_empty():
		return
	var p := w.player
	if p.act != Player.Act.SKILL:
		return
	_fire("spread", at, {"skill": Gear.skill_id(p.skills.get(p.skill_key, {}))})


## 바닥이 시간이 다 돼 꺼짐(ClassCombat 바닥 차례). 기술이 놓은 것만.
func on_zone_end(z: Dictionary) -> void:
	_refresh()
	if _procs.is_empty() or str(z.get("src", "")) != "skill":
		return
	_fire("zone_end", z["pos"], {"skill": Gear.skill_id(w.player.skills.get(z["key"], {}))})


## 이 기술이 놓은 바닥 안인가(in_skill).
func _in_skill_zone(at: Vector2, sid: String) -> bool:
	for z: Dictionary in w.combat.zones:
		if str(z["src"]) == "skill" and Gear.skill_id(w.player.skills.get(z["key"], {})) == sid and at.distance_to(z["pos"]) <= float(z["r"]):
			return true
	return false


## 언 적인가(frost): 얼음, 또는 서리 문자 바닥 안.
func _frosty(e: Enemy) -> bool:
	if e.frozen_t > 0.0:
		return true
	for z: Dictionary in w.combat.zones:
		if str(z["glyph"]) == "frost" and e.pos.distance_to(z["pos"]) <= float(z["r"]) + e.radius:
			return true
	return false


func _fire(on: String, at: Vector2, ctx: Dictionary) -> void:
	_refresh()
	for pe: Dictionary in _procs:
		var pr: Dictionary = pe["proc"]
		if str(pr.get("on", "")) != on:
			continue
		if pr.has("skill") and on != "kill" and str(pr["skill"]) != str(ctx.get("skill", "")):
			continue
		if pr.has("every") and int(ctx.get("n", 0)) % maxi(int(pr["every"]), 1) != 0:
			continue
		if bool(pr.get("dark", false)) and w.in_light(at):
			continue
		if pr.has("in_skill") and not _in_skill_zone(at, str(pr["in_skill"])):
			continue
		if bool(pr.get("frost", false)) and not (ctx.get("enemy") is Enemy and _frosty(ctx["enemy"])):
			continue
		if pr.has("slot") and str(pr["slot"]) != str(ctx.get("slot", "")):
			continue
		if pr.has("min") and int(ctx.get("n", 0)) < int(pr["min"]):
			continue
		if pr.has("rank") and not (ctx.get("enemy") is Enemy and (pr["rank"] as Array).has((ctx["enemy"] as Enemy).rank)):
			continue
		if pr.has("chance") and not w.rng.chance(float(pr["chance"])):
			continue
		var id := str(pe["id"])
		if not _ready(id, pr):
			continue
		do_effect(id, pr.get("do", {}), at, ctx)


## 효과 하나(시험·화면 확인이 직접 부르기도 함).
func do_effect(id: String, d: Dictionary, at: Vector2, ctx := {}) -> void:
	var key := StringName("u_" + id)
	var dir := Vector2.from_angle(w.player.facing)
	if d.has("twin"):   # 두 이름의 반지: 그 자동 룬이 맞힌 적에게 조금 뒤 한 번 더(세기 k배)
		var e: Variant = ctx.get("enemy")
		if e is Enemy and float(ctx.get("amount", 0.0)) > 0.0:
			_twin_q.append({"t": w.time + float(d.get("t", 0.12)), "id": (e as Enemy).id, "amt": float(ctx["amount"]) * float(d["twin"]),
				"key": ctx.get("key", &"")})
		return
	var p := w.player
	match str(d.get("strike_at", "")):
		"player":
			at = p.pos
		"aim":
			if (p.skills.get(p.skill_key, {}) as Dictionary).has("aim") and p.skill_to != Vector2.ZERO:
				at = p.skill_to
	if d.has("rune"):   # 쉼표 하나: 룬빛 최대의 몫
		p.add_rune(p.rune_max * float(d["rune"]))
	if d.has("late"):   # 여벌 먹통: delay초 뒤 그 자리
		var lt: Dictionary = d["late"]
		_late.append({"t": w.time + float(lt.get("delay", 1.0)), "id": id, "d": {"strike": lt["strike"]}, "at": at})
		w.events.push(&"unique_proc", {"id": id, "pos": at, "late": float(lt.get("delay", 1.0))})
		return
	if d.has("scatter"):   # 불씨 주머니: 둘레 n자리에 차례로
		var sc: Dictionary = d["scatter"]
		var n := int(sc.get("n", 8))
		for i in n:
			var ang := TAU * float(i) / float(n) + w.rng.range_f(-0.25, 0.25)
			var r := w.rng.range_f(float(sc.get("r_min", 2.0)), float(sc.get("r_max", 6.0)))
			_late.append({"t": w.time + float(sc.get("step", 0.12)) * float(i + 1), "id": id, "d": {"strike": sc["strike"]},
				"at": at + Vector2.from_angle(ang) * r})
		w.events.push(&"unique_proc", {"id": id, "pos": at})
		return
	if d.has("line"):   # 이슬에 젖은 무릎: 지나온 길 위 n자리
		var ln: Dictionary = d["line"]
		var a: Vector2 = ctx.get("from", at)
		var b: Vector2 = ctx.get("to", at)
		var n2 := maxi(int(ln.get("n", 5)), 1)
		for i in n2:
			var pt := a.lerp(b, (float(i) + 0.5) / float(n2))
			_late.append({"t": w.time + float(ln.get("step", 0.05)) * float(i), "id": id, "d": {"strike": ln["strike"]}, "at": pt})
		w.events.push(&"unique_proc", {"id": id, "pos": b, "from": a})
		return
	if d.has("shards"):   # 금 간 룬 판: 가까운 적 n에게 쫓는 탄
		var sh: Dictionary = d["shards"]
		var skip := {}
		for i in int(sh.get("n", 3)):
			var e := w.near_enemy(p.pos, float(sh.get("r", 10.0)), skip)
			if e == null:
				break
			skip[e.id] = true
			var pp: Dictionary = (sh["proj"] as Dictionary).duplicate()
			pp["homing"] = true
			var sd := (e.pos - p.pos).normalized() if e.pos.distance_squared_to(p.pos) > 1e-4 else dir
			w.combat.fire(p.pos + Vector2(0, -0.2) + sd * 0.4, sd, pp, "unique", key, e.id)
		w.events.push(&"unique_proc", {"id": id, "pos": p.pos, "n": skip.size()})
		return
	if d.has("ignite"):   # 꼬아 둔 심지: 둘레 적 모두 불붙임
		var ig: Dictionary = d["ignite"]
		var r2 := float(ig.get("r", 5.0))
		var n3 := 0
		for o in w.hash.query(p.pos, r2 + 1.2, 1.2):
			var e2 := o as Enemy
			if e2 != null and e2.targetable() and e2.pos.distance_to(p.pos) - e2.radius <= r2:
				e2.ignite(w.tree_amt(e2, float(ig.get("k", 0.5))), float(ig.get("t", 3.0)))
				n3 += 1
		w.events.push(&"unique_proc", {"id": id, "pos": p.pos, "r": r2, "hits": n3})
		return
	if d.has("chain"):   # 통행세 사슬: 쓰러진 적에서 가까운 n에게
		var ch: Dictionary = d["chain"]
		var skip2 := {}
		var pts: Array = [at]
		for i in int(ch.get("n", 6)):
			var e3 := w.near_enemy(at, float(ch.get("r", 10.0)), skip2)
			if e3 == null:
				break
			skip2[e3.id] = true
			pts.append(e3.pos)
			w.hit_enemy(e3, float(ch.get("mul", 2.0)), float(ch.get("knock", 0.6)), (e3.pos - at).normalized(), "unique", key)
		w.events.push(&"unique_proc", {"id": id, "pos": at, "pts": pts})
		return
	if d.has("zone"):
		var z: Dictionary = d["zone"]
		var zat := w.player.pos if bool(z.get("follow", false)) else at
		if z.has("max"):   # 이 고유 바닥 수 끝 — 넘으면 오래된 것부터
			var mine := w.combat.zones.filter(func(o: Dictionary) -> bool: return o["key"] == key)
			while mine.size() >= int(z["max"]):
				var old: Dictionary = mine.pop_front()
				w.combat.zones.erase(old)
				w.events.push(&"zone_end", {"id": old["id"], "kind": old["kind"], "read": false})
		w.combat.add_zone(z, zat, "unique", key, dir)
	if d.has("strike"):
		var q: Dictionary = d["strike"]
		var res := w.strike_area(q, at, dir, "unique", key, {}, false)
		w.events.push(&"delayed_strike", {"key": key, "sub": "unique", "src": "unique", "pos": at, "dir": dir,
			"center": res["center"], "radius": res["r"], "shape": str(q.get("shape", "circle")), "hits": res["hits"],
			"kills": res["kills"], "from": at})
	if d.has("fan"):
		var fd := dir
		if bool((d["fan"] as Dictionary).get("from_enemy", false)) and at.distance_squared_to(w.player.pos) > 0.01:
			fd = (at - w.player.pos).normalized()   # 쓰러진 적 자리에서 바깥으로
		w.combat.fire_fan(at, fd, d["fan"], "unique", key)
	w.events.push(&"unique_proc", {"id": id, "pos": at})
