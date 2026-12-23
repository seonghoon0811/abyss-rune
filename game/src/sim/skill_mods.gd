class_name SkillMods
extends RefCounted
## 기술 진화·룬 변화가 싸움에서 하는 일(g1.3.195, 성훈 님 12-22 14:00 「스킬 진화 형태, 룬에 따라서 바뀐다던지 전부 진행」).
## ArtForge가 입힌 정의(player.skills)의 칸을 읽어 World·ClassCombat 판정 사이사이에 끼어든다.
##
## 한 번 쓰기 기록: 누구를 몇 번 얼마나 맞혔나(hits) — 「마지막」(셋을 다 맞으면 언다)·「끝에 한꺼번에」·쌓임(자취 b)·늘어남(소나기 b2)이 읽는다.
## 룬 변화 줄(fam_row, 시트 「기술_룬변화」): when = hit 맞힐 때 · last 마지막(need번째로 맞거나 마지막 판정) · end 끝난 자리 · zone 장판 안.
##   eff = burn 불탐 · burn_spread 옮겨붙는 불 · ground_fire 바닥 불길 · echo 다시 베기 · edge_wave 여덟 칼금 · crit 치명타 ·
##         slow 느려짐 · freeze 얼음 · shatter 얼음 깨짐 · chain_bolt 번개 튐 · bolt_drop 벼락 · stagger 무력화 벼락 ·
##         weaken 약해짐(최대 25%) · root 묶음 · delay_hit 늦은 한 번 더.
##   v = 비율(그 판정 피해의 몇 배) 또는 초(unit 「초」). r = 넓이(m). 덧칸(evo_import.py F): every n번째마다 · n 수 · need 몇 번째에 ·
##   at 자리(self 내 자리 · strikes 판정마다 · top3 가장 크게 다친 셋 · each 맞은 적마다 · path 지나온 길 · mirror 반대쪽 · turn 꺾인 자리) ·
##   delay 늦음(초) · dur 지속(초) · time 장판 시간.
## 속성 돌 기본 효과(elems): ember 불탐 · frost 느려짐 · bolt 곁 적 번개 · shadow 약해짐 · blade 반 박자 뒤 다시 베기.

const WEAKEN_CAP := 0.25
const ZONE_EVERY := 0.5

var w: World
var cast_n := -1
var key: StringName = &""
var active := false
var hits: Dictionary = {}       ## 적 id → [맞은 수, 받은 피해]
var hit_total := 0
var kill_total := 0   ## 이번 쓰기로 쓰러뜨린 수(Player.cast_kills — 쌍탄 폭주 a2 늘어남)
var fam_done: Dictionary = {}   ## 「마지막」 효과를 이미 받은 적
var counter := 0                ## every 셈(이 쓰기에서 맞힌 수)
var paid_rune := false
var paid_ember := false
var claimed: Dictionary = {}    ## 흩어진 자취: 이미 쫓는 적
var orbit: Dictionary = {}      ## 맴도는 불기둥(회리 a2) {key, t, tick, def}
var _path_last := Vector2.INF
var _zone_t := 0.0
var _zone_stay: Dictionary = {} ## 적 id → 장판 안에 머문 초(봉화 서리)
var _zone_bolt: Dictionary = {} ## 장판 id → 다음 벼락까지
var ctx: Dictionary = {}        ## 지금 판정의 맥락 {i, last, proj, returning, zone, off, snap, glyph} — 부르는 쪽이 채우고 비움
var _later: Array = []          ## [남은 초, 룬 변화 줄, 기술 키, 쓰기 번호] — 쓰기가 끝난 뒤 맞은 적 모두에게(소나기 그늘비)
var _delay_done := false
var cast_t0 := 0.0              ## 이 쓰기를 시작한 때(World.time) — 별의 무덤이 모두 한꺼번에 터지는 때
var _spawn_done: Dictionary = {} ## 맞힐 때 바닥 불·칼바람을 이미 낸 적(한 쓰기에 적마다 한 번)
var _grave: Array = []          ## 별의 무덤: 꽂힌 별마다 터질 판정(화살이 다 꽂히면 한꺼번에)
var _grave_until := 0.0


func _init(world: World) -> void:
	w = world


func sd(k: StringName) -> Dictionary:
	return w.player.skills.get(k, {})


func fam(k: StringName) -> Dictionary:
	return sd(k).get("fam_row", {})


# ------------------------------------------------------------------ 칸마다

func tick(dt: float) -> void:
	var pl := w.player
	if pl.cast_n != cast_n:
		if active:
			_cast_end()
		_new_cast()
	elif active and not (pl.act == Player.Act.SKILL and pl.skill_key == key):
		_cast_end()
	if active:
		pl.cast_hits = hit_total
		pl.cast_kills = kill_total
	_tick_later(dt)
	_tick_grave()
	_tick_orbit(dt)
	_tick_path_fire()
	_tick_zone_effects(dt)
	pl.haste_k = w.combat.haste_at(pl.pos) if w.combat != null else 0.0


func _new_cast() -> void:
	var pl := w.player
	cast_n = pl.cast_n
	key = pl.skill_key
	active = pl.act == Player.Act.SKILL
	hits.clear()
	fam_done.clear()
	claimed.clear()
	hit_total = 0
	kill_total = 0
	counter = 0
	paid_rune = false
	paid_ember = false
	_delay_done = false
	_spawn_done.clear()
	cast_t0 = w.time
	_path_last = Vector2.INF
	var d := sd(key)
	if d.get("orbit") is Dictionary:
		orbit = {"key": key, "t": 0.0, "tick": 0.0, "def": d["orbit"]}
		w.events.push(&"orbit_on", {"skey": key, "n": int(d["orbit"]["n"]), "r": float(d["orbit"]["r"]),
			"w": float(d["orbit"].get("w", 4.5)), "elem": str(d.get("elem", ""))})
	for a: Variant in d.get("after", []):
		_schedule_after(a as Dictionary)


## 쓰기가 끝남(동작이 끝나거나 다른 것으로 끊김): 「마지막」(회오리 — 다 돈 뒤 맞은 적 모두) · 「끝에 한꺼번에」.
func _cast_end() -> void:
	active = false
	var d := sd(key)
	var fr := fam(key)
	if not fr.is_empty():
		var eff := str(fr.get("eff", ""))
		var when := str(fr.get("when", ""))
		if str(d.get("shape", "")) == "spin" and (when == "last" or when == "end"):
			if when == "last":
				for id: Variant in hits:
					var e := w.enemy_by_id(int(id))
					if e != null and e.targetable():
						_apply(fr, e, e.pos, float(hits[id][1]) / maxf(float(hits[id][0]), 1.0), key)
			else:
				_end_at(fr, w.player.pos, d, key)
		elif eff == "delay_hit" and when != "hit" and not (when == "end" and _has_proj(d)):
			_later.append([0.5 if _has_proj(d) else 0.0, fr, key, cast_n])   # 탄이 마저 닿을 틈
	if not orbit.is_empty() and orbit["key"] == key:
		_orbit_fly()


func _has_proj(d: Dictionary) -> bool:
	for s: Dictionary in d.get("strikes", []):
		if str(s.get("shape", "")) == "proj":
			return true
	return false


func _tick_later(dt: float) -> void:
	for j in range(_later.size() - 1, -1, -1):
		var it: Array = _later[j]
		it[0] = float(it[0]) - dt
		if float(it[0]) > 0.0:
			continue
		_later.remove_at(j)
		if int(it[3]) == cast_n:
			_delay_all(it[1], it[2])


## 이 쓰기에 맞은 적 모두에게 받은 만큼 × v를 delay초 뒤(늦은 한 번 더 — 끝·마지막).
func _delay_all(fr: Dictionary, k: StringName) -> void:
	if _delay_done:
		return
	_delay_done = true
	for id: Variant in hits:
		_delayed_rider(int(id), float(hits[id][1]) * float(fr.get("v", 0.3)), float(fr.get("delay", 2.0)), k, "shadow")


# ------------------------------------------------------------------ 맞힐 때(World.skill_rider가 부름)

func on_hit(e: Enemy, k: StringName, amount: float) -> void:
	var d := sd(k)
	if d.is_empty():
		return
	if k == key:
		var hv: Array = hits.get(e.id, [0, 0.0])
		hits[e.id] = [int(hv[0]) + 1, float(hv[1]) + amount]
		hit_total += 1
		counter += 1
	# 속성 돌 기본 효과(돌마다)
	var elems: Dictionary = d.get("elems", {})
	for el: String in elems:
		var v := float(elems[el])
		match el:
			"ember":
				e.ignite(amount * v / 3.0, 3.0)
			"frost":
				e.slow(clampf(v, 0.0, 0.8), 2.0)
			"shadow":
				e.hex(minf(v, WEAKEN_CAP), 4.0)
			"bolt":
				var nb := w.near_enemy(e.pos, 5.0, {e.id: true})
				if nb != null:
					w.rider_hit(nb, amount * v, e.pos, k, "bolt")
			"blade":
				_delayed_rider(e.id, amount * v, 0.25, k, "blade")
	var fr: Dictionary = d.get("fam_row", {})
	if fr.is_empty():
		return
	var when := str(fr.get("when", ""))
	var eff := str(fr.get("eff", ""))
	if eff == "crit":
		return   # 치명타는 맞히기 전에 crit_bonus가 셈
	var i := int(ctx.get("i", -1))
	if fr.has("from_i") and i >= 0 and i < int(fr["from_i"]):
		return
	if bool(ctx.get("zone", false)) and when != "hit":
		return
	if (bool(ctx.get("fam", false)) or (bool(ctx.get("tick", false)) and not bool(ctx.get("zone", false)))) and eff in ["ground_fire", "edge_wave"]:
		return   # 룬 변화가 낸 판정·남긴 바닥은 다시 바닥 불·칼바람을 내지 않음(번지지 않게) — 기술의 주 장판 틱(광휘의 비 빗발)은 냄(적마다 한 번)
	if fr.has("mark_t") and e.id == w.combat.mark_id:   # 표식이 오래 남음(매눈 밤매)
		w.combat.mark_t = maxf(w.combat.mark_t, float(fr["mark_t"]) + 5.0)
	match when:
		"hit":
			if fr.has("every"):
				var cnt := int((hits.get(e.id, [0, 0.0]) as Array)[0]) if bool(fr.get("per_enemy", false)) else counter
				if k != key or cnt % int(fr["every"]) != 0:
					return
			if eff == "freeze" and fr.has("center") and float(ctx.get("off", 0.0)) > float(fr["center"]):
				e.slow(float(fr.get("slow", 0.3)), 1.5)   # 가운데서 맞아야 언다(눈회오리), 스치면 느려짐만
				return
			if bool(fr.get("marked", false)) and e.id != w.combat.mark_id:
				return
			_apply(fr, e, e.pos, amount, k)
		"last":
			if fam_done.has(e.id):
				return
			var need := int(fr.get("need", 0))
			var n := int((hits.get(e.id, [0, 0.0]) as Array)[0])
			if need > 0:
				if eff == "freeze" and fr.has("slow_step"):   # 맞을수록 느려지다 need번째에 언다(소나기·물수제비 서리)
					e.slow(minf(float(fr["slow_step"]) * n, 0.7), 1.5)
				elif fr.has("slow"):
					e.slow(float(fr["slow"]), 1.5)
				if n < need:
					return
			elif not bool(ctx.get("last", false)):
				if fr.has("slow"):
					e.slow(float(fr["slow"]), 1.5)
				elif fr.has("slow_step"):
					e.slow(minf(float(fr["slow_step"]) * float(n), 0.7), 1.5)
				return
			fam_done[e.id] = true
			_apply(fr, e, e.pos, amount, k)


## 이 적을 이 기술로 칠 때 치명타 확률 더함(룬 변화 crit).
func crit_bonus(e: Enemy, k: StringName) -> float:
	var fr := fam(k)
	if str(fr.get("eff", "")) != "crit":
		return 0.0
	var v := float(fr.get("v", 0.0))
	match str(fr.get("when", "")):
		"hit":
			if bool(fr.get("marked", false)):
				return v if e.id == w.combat.mark_id else 0.0
			return v
		"last":
			return v if bool(ctx.get("last", false)) or bool(ctx.get("returning", false)) else 0.0
		"zone":
			return v if w.combat.in_zone_of(e.pos, k) else 0.0
	return 0.0


## 피해 배(World.out_k): 처형(생명이 below 아래면 k배) · 쌓임(자취 b — 이 쓰기에서 같은 적을 맞힌 만큼).
func dmg_k(e: Enemy, k: StringName) -> float:
	var d := sd(k)
	var m := 1.0
	if d.get("execute") is Dictionary:
		var ex: Dictionary = d["execute"]
		if e.hp < e.hp_max * float(ex.get("below", 0.33)):
			m *= float(ex.get("k", 2.0))
	if d.get("charge") is Dictionary:   # 끝까지 당긴 활: 더 당긴 만큼(최대 max초) 1 + k배
		var ch: Dictionary = d["charge"]
		m *= 1.0 + float(ch.get("k", 0.5)) * clampf(w.player.charge_t / maxf(float(ch.get("max", 1.0)), 0.01), 0.0, 1.0)
	if d.has("stack_k") and k == key:
		m *= 1.0 + float(d["stack_k"]) * float((hits.get(e.id, [0, 0.0]) as Array)[0])
	return m


## 무력화 배(언 적의 무력화가 더 잘 쌓임 — 메 서리).
func break_k(e: Enemy, k: StringName) -> float:
	var fr := fam(k)
	return float(fr.get("break_k", 1.0)) if fr.has("break_k") and e.frozen() else 1.0


## 표식이 옮아감(자취 번개 — 표식을 옮길 때 번개가 함께 건너감).
func on_mark_move(from: Vector2, to: Enemy) -> void:
	var k := w.player.skill_key
	var fr := fam(k)
	if str(fr.get("when", "")) != "mark":
		return
	if from == Vector2.INF or from.distance_to(to.pos) > float(fr.get("r", 10.0)):
		return
	var amt := w.player.base_dmg * w.player.dmg_mul() * 2.6 * float(fr.get("v", 0.4))
	w.rider_hit(to, amt, from, k, "bolt")


## 쓰러뜨림(이 기술로): 룬빛 돌려받기 · 불씨 돌려받기(일도양단 「쓰러뜨리면 셋을 돌려받는다」) — 한 번 쓰기에 한 번.
func on_kill(_e: Enemy, k: StringName) -> void:
	if active and k == key:
		kill_total += 1
	var d := sd(k)
	if d.has("kill_rune") and not paid_rune and k == key:
		paid_rune = true
		w.player.add_rune(float(d["kill_rune"]))
		w.events.push(&"rune_refund", {"pos": w.player.pos, "v": float(d["kill_rune"]), "skey": k})
	if d.has("kill_ember") and not paid_ember and k == key:
		paid_ember = true
		w.player.add_ember(int(d["kill_ember"]))
		w.events.push(&"ember_refund", {"pos": w.player.pos, "v": int(d["kill_ember"]), "skey": k})


## 어떤 까닭으로든 적이 쓰러짐: 옮겨붙는 불 · 얼음 깨짐.
func on_death(e: Enemy) -> void:
	if e.burn_t > 0.0 and e.burn_spread > 0.0:
		var n := 0
		for c in w.hash.query(e.pos, e.burn_spread + 1.0, 1.2):
			var o := c as Enemy
			if o == null or o == e or not o.targetable() or o.pos.distance_to(e.pos) > e.burn_spread:
				continue
			o.ignite(e.burn_dps, 3.0)
			o.burn_spread = e.burn_spread
			w.events.push(&"skill_link", {"from": e.pos, "to": o.pos, "how": "burn", "elem": "ember", "skey": w.player.skill_key})
			n += 1
			if n >= 3:
				break
	if e.frozen_t > 0.0 and e.shatter_amt > 0.0:
		var r := maxf(e.shatter_r, 2.0)
		for c in w.hash.query(e.pos, r + 1.0, 1.2):
			var o := c as Enemy
			if o == null or o == e or not o.targetable() or o.pos.distance_to(e.pos) > r:
				continue
			w.rider_hit(o, e.shatter_amt, e.pos, w.player.skill_key, "shatter")
		w.events.push(&"shatter", {"pos": e.pos, "r": r})
		e.shatter_amt = 0.0


# ------------------------------------------------------------------ 판정이 끝날 때

## 근접 판정 하나가 끝남(World._resolve_skill_strike). 성벽(너설 a2) · 내린 자리 불(메 b2) · 끝 효과.
func on_strike(d: Dictionary, p: Dictionary, i: int, res: Dictionary, k: StringName, sdir: Vector2) -> void:
	if d.get("wall") is Dictionary and _branch_end(d, p):
		var wl: Dictionary = d["wall"]
		var at: Vector2 = res["center"]
		w.events.push(&"wall_add", {"pos": at, "r": float(wl.get("r", 2.4)), "t": float(wl.get("t", 3.0)), "skey": k})
		var q := {"shape": "circle", "radius": float(wl.get("r", 2.4)), "mul": float(wl.get("mul", 1.0)),
			"knock": float(wl.get("knock", 1.0)), "launch": float(wl.get("launch", 0.0))}
		w.schedule({"t": float(wl.get("t", 3.0)), "p": q, "origin": at, "dir": sdir, "src": "skill", "key": k, "kind": "wall_fall"})
	if i == 0 and d.get("land_fire") is Dictionary:
		w.combat.add_zone(d["land_fire"], res["center"], "skill", k)
	var fr: Dictionary = d.get("fam_row", {})
	if fr.is_empty() or str(d.get("shape", "")) == "spin":
		return
	if str(fr.get("when", "")) == "zone" and i == int(d.get("last_i", -1)) and not d.has("dash") and str(p.get("shape", "")) != "path":
		match str(fr.get("at", "")):
			"main_zone":   # 그 기술의 주 장판(잿불 제단)이 효과를 낸다 — 따로 남기지 않음
				pass
			"along":   # 긴 줄을 따라 여럿(천지 양단 그림자)
				for pt: Vector2 in _along(p, res):
					drop_zone(pt, k, _ref_mul(d), maxf(float(fr.get("r", 2.0)), 1.2))
			_:
				drop_zone(res["center"], k, _ref_mul(d), maxf(float(fr.get("r", 2.0)), 1.2))   # 무너진 자리(메 그림자)
		return
	if str(fr.get("when", "")) != "end":
		return
	var at_mode := str(fr.get("at", ""))
	if at_mode == "strikes":
		_end_point(fr, res["center"], float(p.get("mul", 1.0)), k, p, sdir)
	elif i == int(d.get("last_i", -1)) and not bool(p.get("split_of", false)):
		_end_at(fr, res["center"], d, k, p, sdir)


## 탄이 끝남(ClassCombat): 끝 효과(바깥 화살만 · 꺾인 자리 등).
func on_proj_end(pr: Dictionary, at: Vector2) -> void:
	if str(pr["src"]) != "skill":
		return
	var k: StringName = pr["key"]
	var fr := fam(k)
	if fr.is_empty() or str(fr.get("when", "")) != "end":
		return
	if str(fr.get("eff", "")) == "delay_hit":
		if bool(pr.get("is_last", true)):
			_delay_all(fr, k)   # 맞은 적 모두가 끝에 한꺼번에(물수제비 밤물결)
		return
	var mode := str(fr.get("at", ""))
	if mode == "first" and not (pr["path"] as Array).is_empty():   # 처음 꿰인 적 자리(하늘눈 — 눈빛이 비춘 곳)
		at = (pr["path"] as Array)[0]
	if mode == "turn" or mode == "mirror" or mode == "path" or mode == "self":
		if mode == "path":
			_end_path(fr, pr, at, k)
		return
	if mode == "proj_outer" and not bool(pr.get("outer", true)):
		return
	_end_point(fr, at, float(pr.get("mul0", pr["mul"])), k, {}, pr["dir"])


## 되돌아오는 칼이 꺾임(팽이 서리 — 꺾이는 자리에서 서리가 터짐).
func on_proj_turn(pr: Dictionary) -> void:
	var fr := fam(pr["key"])
	if str(fr.get("at", "")) == "turn" and str(fr.get("when", "")) == "end":
		_end_point(fr, pr["pos"], float(pr["mul"]), pr["key"], {}, pr["dir"])


## 탄을 쏠 때: 반대쪽 그림자 칼(팽이 그림자).
func on_fire(p: Dictionary, from: Vector2, dir: Vector2, k: StringName) -> void:
	var fr := fam(k)
	if str(fr.get("at", "")) == "mirror" and str(fr.get("eff", "")) == "echo":
		var q := p.duplicate(true)
		q["mul"] = float(p.get("mul", 1.0)) * float(fr.get("v", 0.35))
		q["style"] = "shadow_" + str(p.get("style", "blade"))
		q.erase("then_proj")
		w.combat.fire_fan(from, -dir, q, "skill", k)


## 장판·덫이 끝남(봉화 그림자 — 꺼질 때 안의 적이 묶임 · 덫 불씨·번개).
func on_zone_end(z: Dictionary) -> void:
	if str(z["src"]) != "skill":
		return
	var fr := fam(z["key"])
	if fr.is_empty() or str(fr.get("when", "")) != "end" or bool(z.get("fam_zone", false)) or bool(z.get("drag", false)):
		return
	if str(fr.get("at", "")) in ["strikes", "along", "pillars", "srcs"]:   # 판정마다·줄을 따라·불기둥 자리에서 이미 냄
		return
	var ref := maxf(float(z.get("ref_mul", 1.0)), 0.5)
	if str(fr.get("at", "")) == "traps":   # 번개 덫: 터진 덫에서 가까운 덫 자리로 번개가 이어짐
		var n := 0
		for o: Dictionary in w.combat.zones:
			if o == z or o["key"] != z["key"] or str(o["kind"]) != "trap" or (o["pos"] as Vector2).distance_to(z["pos"]) > float(fr.get("r", 8.0)):
				continue
			var to: Vector2 = o["pos"]
			var q := {"shape": "seg", "pa": z["pos"], "pb": to, "width": 1.4, "mul": ref * float(fr.get("v", 0.35)), "knock": 0.3}
			w.schedule({"t": 0.08 * (n + 1), "p": q, "origin": z["pos"], "dir": (to - (z["pos"] as Vector2)).normalized(), "src": "skill",
				"key": z["key"], "kind": "bolt_line", "quiet": true, "elem": "bolt"})
			n += 1
			if n >= int(fr.get("n", 3)):
				break
		return
	_end_point(fr, z["pos"], ref, z["key"], {"radius": float(z["r"])}, Vector2.RIGHT)


## 지팡이 장치(StaffArts)가 끝난 자리: 룬 변화 「끝」을 그 자리에(빛 줄기 끝 · 큰 진 · 문장의 마침표 · 글자 폭풍 가운데).
func end_here(k: StringName, at: Vector2, ref: float, dir: Vector2) -> void:
	var fr := fam(k)
	if fr.is_empty() or str(fr.get("when", "")) != "end":
		return
	if str(fr.get("eff", "")) == "delay_hit":
		_delay_all(fr, k)
		return
	_end_point(fr, at, maxf(ref, 0.5), k, {}, dir)


## 문자가 읽혀 터짐(점등사 된서리·잉걸): 끝 효과(서리 속 불씨 · 얼음칼).
func on_glyph_burst(z: Dictionary) -> void:
	if str(z["src"]) != "skill":
		return
	var fr := fam(z["key"])
	if str(fr.get("when", "")) == "end":
		_end_point(fr, z["pos"], 2.4, z["key"], {"radius": float(z["r"])}, Vector2.RIGHT)


# ------------------------------------------------------------------ 효과 하나

## 「끝」 효과를 그 기술 꼴에 맞는 자리에(self 내 자리 · top3 가장 크게 다친 셋 · path 지나온 길 · last_strike 마지막 휩쓸기를 반대로).
func _end_at(fr: Dictionary, at: Vector2, d: Dictionary, k: StringName, p := {}, dir := Vector2.ZERO) -> void:
	var mode := str(fr.get("at", ""))
	var sdir := dir if dir != Vector2.ZERO else w.player.skill_dir
	var ref := _ref_mul(d)
	match mode:
		"zone_end":   # 주 장판이 꺼질 때만(잿불 제단 서리 — on_zone_end)
			pass
		"along":   # 긴 줄을 따라 pts곳(천지 양단)
			var pts := _along(p, {"a": w.player.pos, "center": at})
			for pt: Vector2 in pts:
				_end_point(fr, pt, ref * 2.0 / float(maxi(pts.size(), 1)), k, {}, sdir)
		"self":
			_end_point(fr, w.player.pos, ref, k, p, sdir)
		"zig":   # 꺾인 자리마다(삼연 돌파 — 문마다 벼락·불·칼금)
			var zp := w.player.zig_pts
			for zi in range(1, zp.size()):
				_end_point(fr, zp[zi], ref * 2.0 / float(maxi(zp.size() - 1, 1)), k, {}, sdir)
		"top3":
			var ids := hits.keys()
			ids.sort_custom(func(a: Variant, b: Variant) -> bool: return float(hits[a][1]) > float(hits[b][1]))
			for j in mini(int(fr.get("n", 3)), ids.size()):
				var e := w.enemy_by_id(int(ids[j]))
				if e != null and e.targetable():
					_end_point(fr, e.pos, float(p.get("mul", ref)), k, {}, sdir)
		"path":
			var q := {"shape": "seg", "pa": w.player.skill_from, "pb": w.player.pos, "width": 2.6,
				"mul": ref * float(fr.get("v", 0.3)), "knock": 0.6, "look": "shadow_run"}
			w.schedule({"t": 0.45, "p": q, "origin": w.player.skill_from, "dir": sdir, "src": "skill", "key": k,
				"kind": "fam_echo", "quiet": true, "elem": str(fr.get("fam", ""))})
		"last_strike":
			if not p.is_empty():
				var q := p.duplicate()
				q["mul"] = float(p.get("mul", 1.0)) * float(fr.get("v", 0.3))
				q.erase("then")
				w.schedule({"t": 0.3, "p": q, "origin": w.player.pos, "dir": -sdir, "src": "skill", "key": k,
					"kind": "fam_echo", "quiet": true, "elem": str(fr.get("fam", ""))})
		"cone":
			if not p.is_empty() and str(p.get("shape", "")) == "cone":
				var ln := float(p.get("length", 4.0))
				var half := deg_to_rad(float(p.get("angle", 120.0))) * 0.5
				for j in 5:   # 부채꼴을 따라 불길 다섯
					var a := lerpf(-minf(half, PI * 0.95), minf(half, PI * 0.95), float(j) / 4.0)
					_end_point(fr, w.player.pos + sdir.rotated(a) * ln * 0.6, float(p.get("mul", ref)) / 5.0 * 2.0, k, {}, sdir)
			else:
				_end_point(fr, at, ref, k, p, sdir)
		_:
			_end_point(fr, at, ref, k, p, sdir)


## 긴 줄 판정을 따라 고른 자리 pts곳(fr.pts, 없으면 5) — 줄이 아니면 가운데 한 곳.
func _along(p: Dictionary, res: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var fr := fam(w.player.skill_key)
	var n := maxi(int(fr.get("pts", 5)), 1)
	if str(p.get("shape", "")) != "line":
		out.append(res.get("center", w.player.pos))
		return out
	var dir := w.player.skill_dir.rotated(deg_to_rad(float(p.get("turn", 0.0))))
	var a: Vector2 = w.player.pos + dir * float(p.get("from", 0.0))
	var ln := float(p.get("length", 6.0))
	for j in n:
		out.append(a + dir * ln * (float(j) + 0.5) / float(n))
	return out


## 겁화(wake_fires): 룬 변화 — 끝 효과는 불의 벽이 나간 자리마다(at pillars = 불기둥 자리), 장판은 불마다.
func on_wake(d: Dictionary, p: Dictionary, srcs: Array, mids: Array, k: StringName) -> void:
	var fr: Dictionary = d.get("fam_row", {})
	if fr.is_empty():
		return
	match str(fr.get("when", "")):
		"end":
			if str(fr.get("at", "")) == "pillars":
				var pl: Dictionary = p.get("pillar", {})
				for m: Vector2 in mids:
					_end_point(fr, m, float(pl.get("mul", 1.5)), k, {}, w.player.skill_dir)
			else:
				for c: Vector2 in srcs:
					_end_point(fr, c, float(p.get("mul", 3.0)), k, {}, w.player.skill_dir)
		"zone":
			for c: Vector2 in srcs:
				drop_zone(c, k, float(p.get("mul", 3.0)), maxf(float(fr.get("r", 4.0)), 1.2))


## 판정 합(끝 효과의 기준 피해): 근접은 마지막 판정, 회오리는 틱 하나 × 틱 수.
func _ref_mul(d: Dictionary) -> float:
	var st: Array = d.get("strikes", [])
	if st.is_empty():
		return 1.0
	if str(d.get("shape", "")) == "spin":
		var s0: Dictionary = st[0]
		var ticks := floorf((float(d.get("time", 2.0)) - float(d.get("first", 0.08))) / float(s0.get("gap", d.get("tick", 0.2))) + 1e-6) + 1.0
		return float(s0.get("mul", 0.5)) * ticks
	var tot := 0.0
	for s: Dictionary in st:
		if not bool(s.get("split_of", false)) and not bool(s.get("spin_end", false)):
			tot += float(s.get("mul", 1.0))
	return tot


func _end_point(fr: Dictionary, at: Vector2, ref: float, k: StringName, p: Dictionary, dir: Vector2) -> void:
	var eff := str(fr.get("eff", ""))
	var v := float(fr.get("v", 0.0))
	var r := float(fr.get("r", float(p.get("radius", 2.4))))
	var el := str(fr.get("fam", ""))
	match eff:
		"ground_fire":
			var t := float(fr.get("time", 3.0))
			var ticks := maxf(t / ZONE_EVERY, 1.0)
			w.combat.add_zone({"kind": "fire", "elem": "ember", "r": maxf(r, 1.2), "time": t, "tick": ZONE_EVERY, "burn": t,
				"mul": ref * v / ticks, "light": true}, at, "skill", k)
		"echo":
			var q := {"shape": "circle", "radius": maxf(r, 1.5), "mul": ref * v, "knock": 0.6}
			var org := at
			if not p.is_empty() and str(p.get("shape", "")) in ["cone", "line"]:   # 같은 자리를 한 번 더 긋는다(가름 두 번째 날)
				q = p.duplicate()
				q.erase("then")
				q["mul"] = float(p.get("mul", 1.0)) * v
				org = w.player.pos
			w.schedule({"t": 0.4, "p": q, "origin": org, "dir": dir, "src": "skill", "key": k, "kind": "fam_echo", "quiet": true, "elem": el})
		"edge_wave":
			for j in int(fr.get("n", 8)):
				var d8 := Vector2.RIGHT.rotated(TAU * float(j) / float(int(fr.get("n", 8))))
				var q := {"shape": "line", "from": 0.3, "length": maxf(r, 3.0), "width": 1.0, "mul": ref * v, "knock": 0.5}
				w.schedule({"t": 0.12, "p": q, "origin": at, "dir": d8, "src": "skill", "key": k, "kind": "edge_wave", "quiet": true, "elem": el})
		"bolt_drop", "stagger":
			var q := {"shape": "circle", "radius": maxf(r, 1.5), "mul": ref * v, "knock": 0.4,
				"break": 3.0 if eff == "stagger" else 1.0, "stun": 0.2}
			w.schedule({"t": 0.18, "p": q, "origin": at, "dir": dir, "src": "skill", "key": k, "kind": "bolt_drop", "quiet": true, "elem": "bolt"})
		"freeze", "shatter":
			for e: Enemy in _in_r(at, maxf(r, 2.0)):
				_apply(fr, e, e.pos, w.player.base_dmg * ref, k)
			w.events.push(&"frost_burst", {"pos": at, "r": maxf(r, 2.0)})
		"root":
			for e: Enemy in _in_r(at, maxf(r, 1.5)):
				e.root(v)
			w.events.push(&"root_burst", {"pos": at, "r": maxf(r, 1.5), "skey": k})
		"burn":
			for e: Enemy in _in_r(at, maxf(r, 2.0)):
				e.ignite(w.player.base_dmg * ref * v / 3.0, 3.0)
			w.events.push(&"ember_burst", {"pos": at, "r": maxf(r, 2.0)})
		"weaken", "slow":
			w.combat.add_zone({"kind": "rune", "elem": el, "r": maxf(r, 1.5), "time": float(fr.get("time", 3.0)), "light": true,
				"vuln": minf(v, WEAKEN_CAP) if eff == "weaken" else 0.0, "slow": v if eff == "slow" else 0.0}, at, "skill", k)
		"chain_bolt":
			var src := _near_in(at, 2.5)
			if src != null:
				_chain(fr, src, w.player.base_dmg * ref * w.player.dmg_mul(), k)


## 지나온 탄 줄을 따라 칼금(매눈 칼날 — 꿰뚫린 줄을 따라 칼금 셋).
func _end_path(fr: Dictionary, pr: Dictionary, at: Vector2, k: StringName) -> void:
	var from: Vector2 = pr.get("from", at)
	var v := float(fr.get("v", 0.3))
	for j in int(fr.get("n", 3)):
		var q := {"shape": "seg", "pa": from, "pb": at, "width": float(fr.get("r", 1.6)), "mul": float(pr.get("mul0", pr["mul"])) * v / 3.0 * 3.0 / float(int(fr.get("n", 3))), "knock": 0.3}
		w.schedule({"t": 0.2 + 0.12 * j, "p": q, "origin": from, "dir": pr["dir"], "src": "skill", "key": k, "kind": "fam_echo",
			"quiet": true, "elem": "blade"})


## 효과를 적 하나에.
func _apply(fr: Dictionary, e: Enemy, at: Vector2, amount: float, k: StringName) -> void:
	var v := float(fr.get("v", 0.0))
	match str(fr.get("eff", "")):
		"burn":
			e.ignite(amount * v / 3.0 * (1.0 + float(fr.get("pop", 0.0))), 3.0)
			if fr.has("pop"):   # 불화살이 작게 터짐(소나기 잿불)
				for o: Enemy in _in_r(e.pos, float(fr["pop"])):
					if o != e:
						o.ignite(amount * v / 3.0, 3.0)
				w.events.push(&"ember_burst", {"pos": e.pos, "r": float(fr["pop"])})
		"burn_spread":
			e.ignite(amount * v / 3.0, 3.0)
			e.burn_spread = maxf(e.burn_spread, float(fr.get("r", 3.0)))
		"echo":
			var n := int(fr.get("n", 1))
			for j in n:
				_delayed_rider(e.id, amount * v, float(fr.get("delay", 0.25)) + 0.18 * j, k, "blade" if str(fr.get("fam", "")) == "blade" else "shadow")
		"delay_hit":
			_delayed_rider(e.id, amount * v, float(fr.get("delay", 0.8)), k, "shadow")
		"freeze":
			if e.freeze(v if str(fr.get("unit", "")) == "초" else float(fr.get("dur", 1.0))):
				w.events.push(&"freeze", {"id": e.id, "pos": e.pos, "t": v})
		"shatter":
			if e.freeze(float(fr.get("dur", 1.0))):
				e.shatter_amt = amount * v
				e.shatter_r = float(fr.get("r", 3.0))
				w.events.push(&"freeze", {"id": e.id, "pos": e.pos, "t": float(fr.get("dur", 1.0))})
		"chain_bolt":
			_chain(fr, e, amount, k)
		"bolt_drop":
			var q := {"shape": "circle", "radius": float(fr.get("r", 1.5)), "mul": v * 2.0, "knock": 0.3, "stun": 0.2}
			w.schedule({"t": 0.18, "p": q, "origin": e.pos, "dir": Vector2.RIGHT, "src": "skill", "key": k, "kind": "bolt_drop",
				"quiet": true, "elem": "bolt", "follow": e.id})
		"weaken":
			e.hex(minf(v, WEAKEN_CAP), float(fr.get("dur", 3.0)))
			w.events.push(&"weaken", {"id": e.id, "pos": e.pos, "t": float(fr.get("dur", 3.0))})
		"root":
			e.root(v)
		"slow":
			e.slow(v, 1.5)
		"stagger":
			e.take_hit(0.0, Vector2.ZERO, 0.0, 0.0, 0.0, w.time, 1.0 + v * 10.0)
		"ground_fire":   # 맞힌 적 발밑에 불길(적마다 한 쓰기에 한 번)
			if _spawn_done.has("g%d" % e.id):
				return
			_spawn_done["g%d" % e.id] = true
			var t := float(fr.get("time", 2.0))
			w.combat.add_zone({"kind": "fire", "elem": "ember", "r": maxf(float(fr.get("r", 1.5)), 1.2), "time": t, "tick": ZONE_EVERY,
				"burn": t, "mul": _ref_of(amount) * v / maxf(t / ZONE_EVERY, 1.0), "light": true, "fam_zone": true}, e.pos, "skill", k)
		"edge_wave":   # 맞힌 적에서 칼바람이 바깥으로 n줄(적마다 한 쓰기에 한 번)
			if _spawn_done.has("w%d" % e.id):
				return
			_spawn_done["w%d" % e.id] = true
			var n := int(fr.get("n", 2))
			var side := w.player.skill_dir.orthogonal()
			for j in n:
				var dj := side.rotated(TAU * float(j) / float(n)) if n > 2 else (side if j == 0 else -side)
				var q := {"shape": "line", "from": 0.3, "length": maxf(float(fr.get("r", 3.0)), 2.0), "width": 1.0,
					"mul": _ref_of(amount) * v, "knock": 0.5}
				w.schedule({"t": 0.1, "p": q, "origin": e.pos, "dir": dj, "src": "skill", "key": k, "kind": "edge_wave", "quiet": true,
					"elem": "blade", "fam": true})


## 별의 무덤: 꽂힌 별 자리를 모아 둔다(늦어도 쓴 뒤 wait초).
func grave_add(pd: Dictionary, wait: float) -> void:
	if _grave.is_empty():
		_grave_until = cast_t0 + wait
	_grave.append(pd)


func _tick_grave() -> void:
	if _grave.is_empty():
		return
	var k: StringName = _grave[0]["key"]
	var flying := false
	for pr: Dictionary in w.combat.projectiles:
		if pr["key"] == k and str(pr["src"]) == "skill":
			flying = true
			break
	if flying and w.time < _grave_until:
		return
	for pd: Dictionary in _grave:
		pd["t"] = 0.15
		w.schedule(pd)
	_grave.clear()


## 맞은 피해를 기술 배수로(바닥 불·칼바람 피해의 기준).
func _ref_of(amount: float) -> float:
	return amount / maxf(w.player.base_dmg * w.player.dmg_mul(), 0.01)


## 번개 튐: 맞은 적에서 n마리(r m 안)로, 하나마다 피해 × v.
func _chain(fr: Dictionary, from: Enemy, amount: float, k: StringName) -> void:
	var skip := {from.id: true}
	var at := from.pos
	var r := float(fr.get("r", 5.0))
	for j in int(fr.get("n", 1)):
		var nx := w.near_enemy(at, r, skip)
		if nx == null:
			break
		skip[nx.id] = true
		w.rider_hit(nx, amount * float(fr.get("v", 0.3)), at, k, "bolt")
		at = nx.pos if not bool(fr.get("side", false)) else from.pos


func _delayed_rider(eid: int, amount: float, delay: float, k: StringName, how: String) -> void:
	w.schedule({"t": maxf(delay, 0.01), "rider": amount, "follow": eid, "key": k, "how": how, "src": "rider", "kind": "rider",
		"origin": Vector2.ZERO, "dir": Vector2.RIGHT})


func _in_r(at: Vector2, r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for c in w.hash.query(at, r + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(at) - e.radius <= r:
			out.append(e)
	return out


func _near_in(at: Vector2, r: float) -> Enemy:
	return w.near_enemy(at, r, {})


# ------------------------------------------------------------------ 장판 안의 효과(봉화 · 지나온 길 · 무너진 자리)

func _tick_zone_effects(dt: float) -> void:
	if w.combat == null:
		return
	_zone_t -= dt
	var every := _zone_t <= 0.0
	if every:
		_zone_t = ZONE_EVERY
	for z: Dictionary in w.combat.zones:
		if str(z["src"]) != "skill" or str(z["kind"]) == "trap":
			continue
		var fr := fam(z["key"])
		if fr.is_empty() or str(fr.get("when", "")) != "zone":
			continue
		if not bool(z.get("fam_zone", false)) and not bool(z.get("main", false)):
			continue
		var eff := str(fr.get("eff", ""))
		var v := float(fr.get("v", 0.0))
		if eff == "echo":   # 타는 자리 위로 칼금이 1초마다(잉걸 칼날)
			var et := float(_zone_bolt.get(z["id"], float(fr.get("every_s", 1.0)))) - dt
			if et <= 0.0:
				et = float(fr.get("every_s", 1.0))
				var d2 := Vector2.RIGHT.rotated(w.rng.roll() * TAU)
				var q2 := {"shape": "line", "from": -float(z["r"]), "length": float(z["r"]), "width": 1.0,
					"mul": maxf(float(z.get("ref_mul", 0.75)), 0.5) * v, "knock": 0.2}
				w.schedule({"t": 0.01, "p": q2, "origin": z["pos"], "dir": d2, "src": "skill", "key": z["key"], "kind": "fam_echo",
					"quiet": true, "elem": "blade"})
			_zone_bolt[z["id"]] = et
			continue
		if eff == "chain_bolt":   # every_s초마다 안의 적 하나에서 번개가 n번 튐(잿불 제단 벼락)
			var cb := float(_zone_bolt.get(z["id"], float(fr.get("every_s", 1.0)))) - dt
			if cb <= 0.0:
				cb = float(fr.get("every_s", 1.0))
				var tg2 := _in_r(z["pos"], float(z["r"]))
				if not tg2.is_empty():
					var e2: Enemy = tg2[w.rng.range_i(0, tg2.size() - 1)]
					_chain(fr, e2, w.player.base_dmg * maxf(float(z.get("ref_mul", 1.0)), 0.5) * w.player.dmg_mul(), z["key"])
			_zone_bolt[z["id"]] = cb
			continue
		if eff == "bolt_drop":   # 2초마다 안의 적 하나에 벼락
			var bt := float(_zone_bolt.get(z["id"], float(fr.get("every_s", 2.0)))) - dt
			if bt <= 0.0:
				bt = float(fr.get("every_s", 2.0))
				var tg := _in_r(z["pos"], float(z["r"]))
				if not tg.is_empty():
					var e: Enemy = tg[w.rng.range_i(0, tg.size() - 1)]
					var q := {"shape": "circle", "radius": float(fr.get("r", 1.5)), "mul": maxf(float(z.get("ref_mul", 1.6)), 1.0) * v, "knock": 0.3, "stun": 0.2}
					w.schedule({"t": 0.18, "p": q, "origin": e.pos, "dir": Vector2.RIGHT, "src": "skill", "key": z["key"],
						"kind": "bolt_drop", "quiet": true, "elem": "bolt", "follow": e.id})
			_zone_bolt[z["id"]] = bt
			continue
		if not every:
			continue
		for e: Enemy in _in_r(z["pos"], float(z["r"])):
			match eff:
				"burn":
					e.ignite(w.player.base_dmg * maxf(float(z.get("ref_mul", 1.0)), 0.5) * v / 3.0, 1.5)
				"ground_fire":
					e.ignite(w.player.base_dmg * maxf(float(z.get("ref_mul", 1.0)), 0.5) * v / 3.0, 1.0)
				"weaken":
					e.hex(minf(v, WEAKEN_CAP), 1.0)
				"slow":
					e.slow(v, 0.8)
				"root":   # 장판 하나에 적마다 한 번 묶임(잿불 제단·천지 양단 그림자)
					var rk := "%d:%d" % [int(z["id"]), e.id]
					if not _zone_stay.has(rk):
						_zone_stay[rk] = 1.0
						e.root(v)
						w.events.push(&"root_burst", {"pos": e.pos, "r": 1.0, "skey": z["key"]})
				"freeze":
					e.slow(float(fr.get("slow", 0.2)), 0.8)
					var st := float(_zone_stay.get(e.id, 0.0)) + ZONE_EVERY
					_zone_stay[e.id] = st
					if st >= float(fr.get("stay", 3.0)):
						_zone_stay[e.id] = 0.0
						if e.freeze(v):
							w.events.push(&"freeze", {"id": e.id, "pos": e.pos, "t": v})


## 지나온 길에 남는 장판(룬 변화 when zone — 탄·돌진이 지난 자리). ClassCombat 탄이 1.4m마다 부른다.
func drop_zone(at: Vector2, k: StringName, ref_mul: float, r := -1.0) -> void:
	var fr := fam(k)
	if fr.is_empty() or str(fr.get("when", "")) != "zone":
		return
	var el := str(fr.get("fam", ""))
	var eff := str(fr.get("eff", ""))
	var t := float(fr.get("time", 2.0))
	var z := {"kind": "fire" if el == "ember" else "rune", "elem": el, "r": r if r > 0.0 else float(fr.get("r", 1.2)), "time": t,
		"light": true, "fam_zone": true, "ref_mul": ref_mul}
	if eff == "ground_fire":
		var ticks := maxf(t / ZONE_EVERY, 1.0)
		z["tick"] = ZONE_EVERY
		z["burn"] = t
		z["mul"] = ref_mul * float(fr.get("v", 0.3)) / ticks
	w.combat.add_zone(z, at, "skill", k)


## 돌진 길(치달음): 룬 변화 장판 · 세 번의 돌격 불 자국.
func _tick_path_fire() -> void:
	var pl := w.player
	if pl.act != Player.Act.SKILL or not active:
		return
	var d := sd(key)
	if d.has("dash"):
		var t0 := float(d.get("dash_from", 0.0))
		var t1 := float(d.get("dash_to", 0.2))
		if pl.act_t < t0 or pl.act_t > t1 + 0.05:
			return
	elif d.get("zig") is Dictionary:   # 꺾어 달린 길(삼연 돌파)
		var zg: Dictionary = d["zig"]
		var z0 := float(zg.get("from", 0.1))
		if pl.act_t < z0 or pl.act_t > z0 + float(zg.get("seg", 0.2)) * float(zg.get("n", 3)) + 0.05:
			return
	elif str(d.get("shape", "")) == "spin":   # 미끄러져 달린 길(빛길 활강)
		if pl.act_t > float(d.get("time", 2.0)):
			return
	else:
		return
	if _path_last == Vector2.INF:
		_path_last = pl.skill_from
	if pl.pos.distance_to(_path_last) < 1.4:
		return
	_path_last = pl.pos
	if d.get("path_fire") is Dictionary:
		var pf: Dictionary = d["path_fire"]
		w.combat.add_zone({"kind": "fire", "elem": "ember", "r": float(pf.get("r", 1.3)), "time": float(pf.get("time", 2.5)),
			"tick": 0.5, "burn": float(pf.get("time", 2.5)), "mul": float(pf.get("mul", 0.0)), "light": true}, pl.pos, "skill", key)
	drop_zone(pl.pos, key, _ref_mul(d))


# ------------------------------------------------------------------ 맴도는 불기둥(회리 a2)

func _tick_orbit(dt: float) -> void:
	if orbit.is_empty():
		return
	var pl := w.player
	if not active or orbit["key"] != pl.skill_key:
		return
	var od: Dictionary = orbit["def"]
	orbit["t"] = float(orbit["t"]) + dt
	orbit["tick"] = float(orbit["tick"]) - dt
	if float(orbit["tick"]) > 1e-6:
		return
	orbit["tick"] = maxf(float(orbit["tick"]) + float(od.get("every", 0.25)), 0.0)   # g1.3.350 남은 몫을 이어 더함(1/60초 눈금만큼 늦던 것)
	for pos: Vector2 in orbit_points():
		var q := {"shape": "circle", "radius": float(od.get("hit_r", 1.3)), "mul": float(od.get("mul", 0.25)), "knock": 0.3}
		w.strike_area(q, pos, Vector2.RIGHT, "skill", orbit["key"], {}, false)


func orbit_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if orbit.is_empty():
		return out
	var od: Dictionary = orbit["def"]
	var n := int(od.get("n", 4))
	for j in n:
		var a := float(orbit["t"]) * float(od.get("w", 4.5)) + TAU * float(j) / float(n)
		out.append(w.player.pos + Vector2.RIGHT.rotated(a) * float(od.get("r", 3.4)))
	return out


func _orbit_fly() -> void:
	var od: Dictionary = orbit["def"]
	var fly: Dictionary = od.get("fly", {})
	for pos: Vector2 in orbit_points():
		var dir := (pos - w.player.pos).normalized()
		w.combat.fire(pos, dir, fly, "skill", orbit["key"])
	w.events.push(&"orbit_end", {"skey": orbit["key"], "pos": w.player.pos})
	orbit = {}


# ------------------------------------------------------------------ 뒤 판정(봉화대 빛 줄 · 별똥) · 퍼지는 고리

func _schedule_after(a: Dictionary) -> void:
	var pl := w.player
	var dir := pl.skill_dir
	var side := Vector2(-dir.y, dir.x)
	var base: Vector2 = pl.skill_to if str(a.get("at", "aim")) == "aim" else pl.pos
	var off: Array = a.get("off", [0.0, 0.0])
	var amk := pl.meet_k if bool(a.get("meet", false)) else 1.0   # 쌍익 투척: 만나는 자리
	var at := base + dir * float(off[0]) * amk + side * float(off[1])
	var p: Dictionary = a["p"]
	var sdir := side if bool(p.get("side_dir", false)) else dir
	var n := int(a.get("n", 1))
	for j in n:
		w.schedule({"t": float(a.get("t", 0.5)) + float(a.get("every", 0.0)) * j, "p": p, "origin": at, "dir": sdir,
			"src": "skill", "key": pl.skill_key, "kind": str(p.get("look", "after"))})


## 멸망의 화살비(g1.3.297): 하늘이 어두운 동안(주 장판 dark_sky) 기다렸다가 화살 물결이 앞 from m → 뒤 to m로 speed m/s로 훑음
## (옆 너비 half×2, 한 물결에 한 적은 한 번, n물결 every초 사이) → 가장 센 적에게 기둥 화살(pillars, World._drop_picks) →
## 쉬지 않는 비(linger: 둘레 r 바닥) → 하늘이 무너진 날(final: 가장 센 적 하나에 산만 한 화살).
func storm(p: Dictionary, origin: Vector2, dir: Vector2, k: StringName) -> void:
	var side := Vector2(-dir.y, dir.x)
	var wv: Dictionary = p.get("wave", {})
	var step := 0.05
	var end_t := 0.0
	if not wv.is_empty():
		var a := float(wv.get("from", 16.0))
		var b := float(wv.get("to", -16.0))
		var spd := maxf(float(wv.get("speed", 24.0)), 1.0)
		var half := float(wv.get("half", 16.0))
		var steps := int(ceilf(absf(a - b) / (spd * step))) + 1
		for n in maxi(int(wv.get("n", 1)), 1):
			var t0 := float(wv.get("delay", 1.0)) + float(wv.get("every", 0.6)) * n
			var once := {}
			for j in steps:
				var c := origin + dir * (a - signf(a - b) * minf(spd * step * j, absf(a - b)))
				var q := {"shape": "seg", "pa": c - side * half, "pb": c + side * half, "width": float(wv.get("depth", 2.0)),
					"mul": float(wv.get("mul", 1.5)), "knock": float(wv.get("knock", 0.5)), "stun": float(wv.get("stun", 0.15))}
				w.schedule({"t": t0 + step * j + 0.001, "p": q, "origin": c, "dir": -dir, "src": "skill", "key": k, "kind": "arrow_wave",
					"once": once, "silent": true})
			end_t = t0 + step * steps
			w.events.push(&"sky_wave", {"pos": origin, "dir": dir, "from": a, "to": b, "half": half, "speed": spd, "delay": t0, "skey": k})
	if p.get("pillars") is Dictionary:
		var pl: Dictionary = p["pillars"]
		w.schedule({"t": maxf(float(pl.get("delay", 2.5)), end_t + 0.1), "pick": pl, "origin": origin, "dir": dir, "src": "skill", "key": k})
	if p.get("linger") is Dictionary:
		var lg: Dictionary = (p["linger"] as Dictionary).duplicate()
		lg["burn"] = float(lg.get("time", 3.0))
		w.schedule({"t": float(lg.get("delay", end_t)), "zone": lg, "origin": origin, "dir": dir, "src": "skill", "key": k})
	if p.get("final") is Dictionary:
		var fn: Dictionary = (p["final"] as Dictionary).duplicate()
		fn["n"] = 1
		w.schedule({"t": float(fn.get("delay", 3.4)), "pick": fn, "origin": origin, "dir": dir, "src": "skill", "key": k})


## 기둥 화살이 꽂힌 자리들: 룬 변화 「끝」 at pillars(살의 숲 — 박힌 화살이 사라질 때 한 번 더).
func on_spots(spots: Array[Vector2], ref: float, k: StringName, last: bool) -> void:
	var fr := fam(k)
	if fr.is_empty() or not last or str(fr.get("when", "")) != "end" or str(fr.get("at", "")) != "pillars":
		return
	for at: Vector2 in spots:
		_end_point(fr, at, ref, k, {}, w.player.skill_dir)


## 퍼지는 고리(가름 달무리·도리깨 타작마당): r0 → r1을 speed m/s로, 한 적은 한 번만.
func ring_wave(p: Dictionary, origin: Vector2, dir: Vector2, k: StringName) -> void:
	var r0 := float(p.get("r0", 2.0))
	var r1 := float(p.get("r1", 8.0))
	var spd := maxf(float(p.get("speed", 16.0)), 1.0)
	var once := {}
	var step := 0.05
	var sgn := 1.0 if r1 >= r0 else -1.0   # 거꾸로(r1 < r0) = 바깥에서 안으로 조여 옴(겁화 a 되돌아오는 벽)
	var delay := float(p.get("delay", 0.0))
	var n := int(ceilf(absf(r1 - r0) / (spd * step))) + 1
	for j in n:
		var r := r0 + sgn * minf(spd * step * j, absf(r1 - r0))
		var q := {"shape": "ring", "radius": r, "width": float(p.get("width", 1.4)), "mul": float(p.get("mul", 1.0)),
			"knock": float(p.get("knock", 0.6)) if sgn > 0.0 else 0.0}
		for kk: String in ["angle", "freeze", "stun", "slow", "break", "launch"]:   # 얼음골 부채꼴 파도·온글 물결(g1.3.308)
			if p.has(kk):
				q[kk] = p[kk]
		w.schedule({"t": delay + step * j + 0.001, "p": q, "origin": origin, "dir": dir, "src": "skill", "key": k, "kind": "ring",
			"once": once, "silent": j > 0})
	w.events.push(&"ring_wave", {"pos": origin, "r0": r0, "r1": r1, "speed": spd, "look": str(p.get("look", "")), "skey": k, "delay": delay,
		"elem": str(sd(k).get("elem", ""))})


## 성벽(너설 a2): 갈래마다 가장 먼 바위인가.
func _branch_end(d: Dictionary, p: Dictionary) -> bool:
	var turn := float(p.get("turn", 0.0))
	var at := float(p.get("at", 0.0))
	for s: Dictionary in d.get("strikes", []):
		if absf(float(s.get("turn", 0.0)) - turn) < 0.5 and float(s.get("at", 0.0)) > at + 0.01 and str(s.get("shape", "")) == str(p.get("shape", "")):
			return false
	return true
