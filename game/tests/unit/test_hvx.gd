extends TestCase
## 대쇠뇌(길잡이 셋째 무기, 12-23 — 시트 02 무기_기술 hvx.* · 무기_평타 hvx.hit1~3 · 무기 hvx · redesign/07_hvx) 기술 열둘의 규칙.
## 몸 기술 여덟(섬멸 산탄·관통 철추·혼불 유도포·폭렬 도약·전격 봉쇄망·천공 폭격·심장 파쇄탄·여명포) + 전직 넷
## (포수 용광로 포탄·종말 포격, 작살꾼 거수 포박·신살의 창). 무기 바꾸기 틀 위에서 kits.hvx로 쥔다.
## 새 규칙: 표식 적이 쓰러지면 둘레 적 셋에게 표식(kits.hvx.mark_burst) · 포격이 닿으면 터지는 장판(zone.struck — 박힌 쇠못·쇳물 못) ·
## 커서 자리에서 멈춰 박힘(proj.aim_stop·stick) · 꿴 적 매달기(carry) · 쏘아 올린 포탄(lob) · 몸속 고동(pulses) · 그물 번짐(zone.net) ·
## 사슬 묶음(root·bind·zone.bound) · 꿴 적마다 터짐(pierced_pop) · 지나간 줄이 끝에 솟구침(zone.melt) · 박은 자리에서 도는 줄기(steer) ·
## 지금 커서를 따라 떨어지는 포탄(판정 cursor) · 날며 다시 눌러야 나가는 판정(need_beat).
## 연출 전: 대쇠뇌 모델·동작·이펙트·소리가 없어 장궁 것을 빌린다 → wip로 받는 판에서 빠짐. 판정·수치만 잰다.


const IDS := ["ubak", "daemot", "dokkaebibul", "dwitgeoleum", "geumul", "hambaknun", "sswaegi", "sanulrim", "bulgama", "bulbada",
	"jaksal", "kkochi"]


func _data() -> GameData:
	var d := default_data()
	d.class_id = "hunter"
	return d


func _world() -> World:
	var w := World.new(_data(), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.crit = 0.0
	w.auto_on = false
	w.player.since_fight = 99.0
	w.set_weapon("hvx")
	w.player.rune = w.player.rune_max
	return w


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 50000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in evs:
		if e["kind"] == kind:
			out.append(e)
	return out


func _subs(evs: Array[Dictionary], sub: String) -> Array[Dictionary]:
	return _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e.get("sub", "")) == sub)


func _hits_on(evs: Array[Dictionary], e: Enemy) -> int:
	return _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == e.id).size()


func _zones(w: World, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for z: Dictionary in w.combat.zones:
		if str(z["kind"]) == kind:
			out.append(z)
	return out


## W에 끼움(레벨 45, 전직 기술이면 그 갈래).
func _form(w: World, id: String) -> void:
	var g := w.player.growth
	var pool := w.data.skill_pool()
	g.set_open_all(false)
	g.level = 45
	g.path = str((pool.get(id, {}) as Dictionary).get("path", ""))
	g.learned[id] = 1
	check(w.player.equip_skill(&"skill_w", id), "W에 %s" % id)
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max


## 한 적이 다 맞는 합: 탄은 (맞은 배 + 터짐 배) × 수 + 고동 + 박힌 자리 터짐 + 꿴 적 터짐 · 장판은 틱 수 × 배 + 포격 터짐 + 줄 솟구침 +
## 묶인 적 번개(셋) · 붙는 장판·남는 장판의 틱도.
func _sum(a: Dictionary) -> float:
	var s := 0.0
	for sp: Dictionary in a["strikes"]:
		match str(sp.get("shape", "circle")):
			"proj":
				s += (float(sp["mul"]) + float(sp.get("explode_mul", 0.0))) * float(sp.get("count", 1))
				for pv: Dictionary in sp.get("pulses", []):
					s += float(pv["mul"])
				s += _zone_sum(sp.get("stick", {}))
				s += float((sp.get("pierced_pop", {}) as Dictionary).get("mul", 0.0))
				if not (sp.get("bind", {}) as Dictionary).is_empty() and float(sp["t"]) == float((a["strikes"] as Array)[0]["t"]):
					s += _zone_sum(sp["bind"])   # 붙는 사슬은 하나(뒤 작살은 시간만 채움)
			"zone":
				s += _zone_sum(sp)
			_:
				s += float(sp.get("mul", 0.0))
	return s


func _zone_sum(z: Dictionary) -> float:
	if z.is_empty():
		return 0.0
	var s := 0.0
	if float(z.get("tick", 0.0)) > 0.0:
		s += float(z.get("mul", 0.0)) * floorf(float(z["time"]) / float(z["tick"]) + 1e-6)
	var st: Dictionary = z.get("struck", {})
	s += float(st.get("mul", 0.0)) * float(st.get("n", 1)) if not st.is_empty() else 0.0
	s += float((z.get("melt", {}) as Dictionary).get("mul", 0.0))
	var bd: Dictionary = z.get("bound", {})
	s += float(bd.get("mul", 0.0)) * float(bd.get("max", 0))
	return s


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·피해 합) · 갈래 · 무기 · 연출 전 · 빌린 동작 · 처음 칸 · 평타 · 무기 칸.
func test_hvx_table() -> void:
	var d := _data()
	d.weapon_id = "hvx"
	var pool := d.skill_pool()
	var paths: Dictionary = d.balance["growth"]["paths"]
	var clips: Dictionary = ActorView.CLASS_CLIPS["hunter"]["skills"]
	for row: Array in [["ubak", 1, 24, 0.4, 2.93, 7.43, ""], ["daemot", 3, 15, 6.0, 1.33, 6.75, ""], ["dokkaebibul", 3, 20, 5.0, 1.33, 5.94, ""],
			["dwitgeoleum", 5, 18, 7.0, 1.27, 5.13, ""], ["geumul", 7, 22, 6.0, 1.53, 6.21, ""], ["hambaknun", 10, 26, 8.0, 1.73, 7.97, ""],
			["sswaegi", 13, 30, 10.0, 1.93, 10.26, ""], ["sanulrim", 16, 28, 9.0, 1.8, 8.1, ""],
			["bulgama", 15, 30, 12.0, 1.87, 9.72, "hvx.posu/1"], ["bulbada", 45, 36, 16.0, 2.13, 12.15, "hvx.posu/2"],
			["jaksal", 15, 30, 12.0, 1.87, 9.72, "hvx.jaksalkkun/1"], ["kkochi", 45, 36, 16.0, 2.13, 19.44, "hvx.jaksalkkun/2"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 대쇠뇌 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.1f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01, "%s: 시간 %.2f" % [id, row[4]])
		near(_sum(a), float(row[5]), 0.011, "%s: 한 적이 다 맞는 합 = 시트" % id)
		check(str(a.get("weapon", "")) == "hvx" and not a.has("wip"), "%s: 대쇠뇌 · 켜짐" % id)
		check(str(a.get("icon_new", "")) != "" and str(a.get("desc", "")) != "", "%s: 새 그림 이름 · 설명" % id)
		check(clips.has(StringName(id)), "%s: 동작 칸" % id)
		if str(row[6]) != "":
			var pid := str(row[6]).get_slice("/", 0)
			var n := int(str(row[6]).get_slice("/", 1))
			check(str(a.get("path", "")) == pid and int(a.get("adv", 0)) == n, "%s: 갈래 %s %d" % [id, pid, n])
			check(str((paths[pid] as Dictionary)["adv%d" % n]) == id, "%s: 갈래 표의 adv%d" % [id, n])
		var last := 0.0
		for sp: Dictionary in a["strikes"]:
			last = maxf(last, float(sp.get("t", 0.0)))
		check(float(a.get("cancel", 0.0)) > last and float(a.get("cancel", 0.0)) < float(a["time"]) + 0.001,
			"%s: 마지막 판정 %.2f < 끊기 %.2f ≤ 시간" % [id, last, a.get("cancel", 0.0)])
	eq(pool.keys().filter(func(k: String) -> bool: return str(pool[k].get("kind", "")) == "art").size(), 12, "대쇠뇌 몸·전직 기술 열둘")
	check(not pool.has("buchaetsal") and not pool.has("dolgae"), "쌍석궁·장궁 기술은 없음")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "ubak", "처음 Q = 섬멸 산탄")
	eq(str(lo["skill_w"]), "daemot", "처음 W = 관통 철추")
	var hits: Array = d.section("combo")["hits"]
	eq(hits.size(), 3, "평타 세 발")
	var cyc := 0.0
	for i in 3:
		near(float(hits[i]["range"]), 13.0, 0.001, "평타 %d발 쏘기 시작 13m" % (i + 1))
		eq(int(hits[i]["arc"]), 35, "평타 %d발 35°" % (i + 1))
		check(hits[i].get("proj") is Dictionary, "평타 %d발 = 탄" % (i + 1))
		cyc += float(hits[i]["windup"]) + float(hits[i]["active"]) + float(hits[i]["recovery"])
	near(float(hits[0]["mul"]) + float(hits[1]["mul"]) + float(hits[2]["mul"]), 1.08 + 1.08 + 2.3, 0.001, "평타 배수 1.08·1.08·2.3(시트)")
	check(bool(hits[2]["proj"].get("mark", false)) and float(hits[2]["proj"].get("explode_r", 0.0)) > 0.0, "셋째 발이 표식 · 터짐")
	near(cyc, 1.92, 0.001, "한 바퀴 1.92초")
	var rune := 0.0
	for h: Dictionary in hits:
		rune += float(h["proj"]["rune"])
	d.weapon_id = ""
	var bh: Array = d.section("combo")["hits"]
	var brune := 0.0
	var bcyc := 0.0
	for h: Dictionary in bh:
		brune += float(h["proj"]["rune"])
		bcyc += float(h["windup"]) + float(h["active"]) + float(h["recovery"])
	near(rune / cyc, brune / bcyc * 1.3, 0.6, "초당 룬빛 = 장궁 × 1.3(시트 무기 룬빛 배율)")
	d.weapon_id = "hvx"
	var kit := d.kit()
	near(float(kit.get("speed_k", 1.0)), 0.94, 0.001, "걷는 빠르기 0.94배(시트 무기)")
	eq(int((kit.get("mark_burst", {}) as Dictionary).get("max", 0)), 3, "표식 적이 터지면 셋에게")


## 받는 판(wip 꺼짐)에도 대쇠뇌가 있고, 첫 무기는 그대로 장궁.
func test_shipped_has_hvx() -> void:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	check(d.kits("hunter").has("hvx"), "받는 판: 대쇠뇌 있음")
	for id: String in IDS:
		check((d.balance["classes"]["hunter"]["arts"] as Dictionary).has(id), "받는 판: %s 있음" % id)
	d.class_id = "hunter"
	eq(World.new(d, 1, "test_open").player.weapon, "bow", "받는 판: 첫 무기는 장궁")


## 쥐면: 몸이 대쇠뇌, 걸음 0.94배, 처음 칸 Q 섬멸 산탄.
func test_hold_hvx() -> void:
	var w := _world()
	eq(w.player.weapon, "heavy_crossbow", "쥔 무기 모양")
	eq(WorldView.weapon_kind(w.player.weapon), "heavy_crossbow", "그림도 대쇠뇌")
	near(w.player.speed, float(w.data.class_info()["player"]["speed"]) * 0.94, 0.01, "걸음 0.94배")
	eq(str(w.player.skills[&"skill_q"]["id"]), "ubak", "Q 섬멸 산탄")
	eq(w.data.weapon_trait("hunter", "hvx").get("name", ""), "터지는 표식", "무기 특성 글")


## 열둘 모두 오류 없이 써서 앞의 허수아비를 맞힌다.
func test_every_hvx_art_casts() -> void:
	for id: String in IDS:
		var w := _world()
		_form(w, id)
		for at: Vector2 in [Vector2(3, 0), Vector2(5, 1), Vector2(7, -1), Vector2(9, 0)]:
			_dummy(w, w.player.pos + at)
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 6.0)
		check(_of(evs, &"hit").size() > 0, "%s: 써서 맞힘(%d)" % [id, _of(evs, &"hit").size()])
		World.release_made()


# ------------------------------------------------------------------ 무기 장치

## 표식(번진 표식 포함) 적이 쓰러지면 5m 안 가까운 적 셋에게 4초 표식(같은 +25%) — 먼 적·넷째는 안 받음.
func test_mark_burst_on_kill() -> void:
	var w := _world()
	var p0 := w.player.pos + Vector2(8, 0)
	var a := _dummy(w, p0, 10.0)
	var near_e: Array[Enemy] = []
	for off: Vector2 in [Vector2(1.5, 0), Vector2(0, 2), Vector2(-2.5, 0), Vector2(0, -4.0)]:
		near_e.append(_dummy(w, p0 + off))
	var far_e := _dummy(w, p0 + Vector2(0, 7))
	_run(w, _cmd(w.player.pos), 0.05)   # 자리 표(hash)가 한 번 지어지게
	w.combat.set_mark(a)
	w.hit_enemy(a, 50.0, 0.0, Vector2.RIGHT, "combo", &"combo")
	check(not a.targetable(), "표식 적이 쓰러짐")
	var n := 0
	for e in near_e:
		if w.combat.marks2.has(e.id):
			n += 1
	eq(n, 3, "가까운 셋에게 번진 표식")
	check(not w.combat.marks2.has(near_e[3].id), "넷째(가장 먼 4m)는 못 받음")
	check(not w.combat.marks2.has(far_e.id), "5m 밖은 못 받음")
	near(w.combat.dmg_k(near_e[0]), 1.25, 0.001, "번진 표식도 +25%")
	eq(_of(w.events.drain(), &"mark_burst").size(), 1, "번짐 사건 하나")
	w.hit_enemy(near_e[0], 1e6, 0.0, Vector2.RIGHT, "combo", &"combo")   # 번진 표식 적이 쓰러져도 다시 번짐
	check(w.combat.marks2.has(near_e[3].id), "번진 표식 적이 터져 넷째에게도")


# ------------------------------------------------------------------ 기술

## 섬멸 산탄: 걸으며 네 번 앞 80° 9m — 6m 적이 네 번 맞고 크게 밀림.
func test_ubak_four_blasts() -> void:
	var w := _world()
	w.player.equip_skill(&"skill_q", "ubak")
	w.player.rebuild_skills()
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(6, 0))
	var c := _cmd(p0 + Vector2(12, 0), &"skill_q")
	c.move_held = true
	var evs := _run(w, c, 3.0)
	eq(_of(evs, &"skill_strike").filter(func(x: Dictionary) -> bool: return str(x["shape"]) == "cone").size(), 4, "네 번")
	eq(_hits_on(evs, e), 4, "앞 적이 네 번 맞음")
	check(w.player.pos.x - p0.x > 1.5, "쏘면서 걸음(%.1fm)" % (w.player.pos.x - p0.x))


## 관통 철추: 커서 자리(6m 아래면 6m)까지 날며 줄의 적을 꿰고 매달고 가 박힘 → 다른 포격이 닿으면 둘레 4m 터지고 쇠못은 끝.
func test_daemot_spike_carry_and_struck() -> void:
	var w := _world()
	_form(w, "daemot")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(3, 0))
	var evs := _run(w, _cmd(p0 + Vector2(9, 0), &"skill_w"), 1.2)
	var sp := _zones(w, "iron_spike")
	eq(sp.size(), 1, "박힌 쇠못 하나")
	var at: Vector2 = sp[0]["pos"]
	near(at.distance_to(p0), 9.0, 0.6, "커서 자리(9m)에 박힘")
	check(e.pos.distance_to(at) < 1.5, "꿴 적이 매달려 쇠못 자리로(%.1fm)" % e.pos.distance_to(at))
	eq(_hits_on(evs, e), 1, "지나며 한 번")
	w.strike_area({"shape": "circle", "radius": 1.0, "mul": 0.1}, at + Vector2(2.5, 0), Vector2.RIGHT, "combo", &"combo", {})
	var ev2 := w.events.drain()
	var bursts := ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"delayed_strike" and str(x.get("sub", "")) == "spike_burst")
	eq(bursts.size(), 1, "포격이 닿아 터짐")
	near(float(bursts[0]["radius"]), 4.0, 0.01, "둘레 4m")
	_run(w, _cmd(p0), 0.1)
	eq(_zones(w, "iron_spike").size(), 0, "터진 쇠못은 끝")
	var w2 := _world()   # 6m보다 가까이 겨누면 6m에
	_form(w2, "daemot")
	_run(w2, _cmd(w2.player.pos + Vector2(3, 0), &"skill_w"), 1.2)
	near((_zones(w2, "iron_spike")[0]["pos"] as Vector2).distance_to(w2.player.pos), 6.0, 0.6, "가까이 겨누면 6m")
	World.release_made()


## 혼불 유도포: 다섯이 떠오른 뒤 둘레 적들에게 나눠 내리꽂혀 터짐(4m).
func test_dokkaebibul_wisps() -> void:
	var w := _world()
	_form(w, "dokkaebibul")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(6, 4))
	var b := _dummy(w, p0 + Vector2(6, -4))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 3.0)
	eq(_of(evs, &"proj_fire").size(), 5, "혼불 다섯")
	eq(_of(evs, &"proj_burst").size(), 5, "다섯 모두 터짐")
	check(_hits_on(evs, a) >= 2 and _hits_on(evs, b) >= 2, "두 적 모두 맞음(%d·%d)" % [_hits_on(evs, a), _hits_on(evs, b)])


## 폭렬 도약: 발밑 터짐 → 커서 쪽으로 날아감(4~9m) → 다시 누르면 아래로 한 발 → 내리찍음. 안 누르면 아래 쏘기는 없음.
func test_dwitgeoleum_leap_and_press() -> void:
	for press: bool in [false, true]:
		var w := _world()
		_form(w, "dwitgeoleum")
		var p0 := w.player.pos
		var evs := _run(w, _cmd(p0 + Vector2(8, 0), &"skill_w"), 0.3)
		if press:
			evs.append_array(_run(w, _cmd(p0 + Vector2(8, 0), &"skill_w"), 0.05))
		evs.append_array(_run(w, _cmd(p0 + Vector2(8, 0)), 1.2))
		near(w.player.pos.distance_to(p0), 8.0, 0.6, "커서 쪽으로 8m")
		var looks := _of(evs, &"skill_strike").map(func(x: Dictionary) -> String: return str(x.get("look", "")))
		check(looks.has("blast_off") and looks.has("barrel_slam"), "발밑 터짐 · 내리찍음")
		eq(looks.has("down_shot"), press, "다시 눌렀을 때만 아래로 쏨" if press else "안 누르면 아래 쏘기 없음")
		World.release_made()


## 전격 봉쇄망: 커서 자리 둘레 7m 그물(3초 여섯 번, 느려짐) — 그물 위 적을 다른 포격이 맞히면 그물 안 다른 적도 35%.
func test_geumul_net_spreads() -> void:
	var w := _world()
	_form(w, "geumul")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(6, 3))
	var b := _dummy(w, p0 + Vector2(6, -3))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.6)
	eq(_zones(w, "shock_net").size(), 1, "그물")
	var zid := int(_zones(w, "shock_net")[0]["id"])
	check(b.slow_t > 0.0, "그물 안 적이 느려짐")
	var hb := b.hp
	w.strike_area({"shape": "circle", "radius": 1.0, "mul": 2.0}, a.pos, Vector2.RIGHT, "combo", &"combo", {})
	var ev2 := w.events.drain()
	eq(ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"net_spread").size(), 1, "그물을 타고 번짐")
	var hb_ev: Array = ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"hit" and int(x["id"]) == b.id)
	eq(hb_ev.size(), 1, "그물 안 다른 적이 한 번 맞음")
	var ck := w.player.crit_mul if bool(hb_ev[0]["crit"]) else 1.0   # 느려진 적 치명 덤이 있을 수 있음
	near(hb - b.hp, w.player.base_dmg * 2.0 * 0.35 * w.player.dmg_mul() * w.combat.dmg_k(b) * w.out_k(b, "skill", &"skill_w") * ck, 1.0,
		"다른 적이 35%(그물 기술의 피해로)")
	evs.append_array(_run(w, _cmd(p0), 3.2))
	var ticks := _of(evs, &"zone_tick").filter(func(x: Dictionary) -> bool: return int(x["id"]) == zid)
	eq(ticks.size(), 6, "3초 동안 0.5초마다 여섯")


## 천공 폭격: 포탄이 그때의 커서 자리에 떨어짐 — 커서를 옮기면 뒤 포탄은 새 자리로. 여섯째가 가장 큼.
func test_hambaknun_follows_cursor() -> void:
	var w := _world()
	_form(w, "hambaknun")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(6, 0))
	var b := _dummy(w, p0 + Vector2(0, 6))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.8)
	evs.append_array(_run(w, _cmd(p0 + Vector2(0, 6)), 1.2))
	var falls := _of(evs, &"skill_strike").filter(func(x: Dictionary) -> bool: return str(x["shape"]) == "circle")
	eq(falls.size(), 6, "여섯 발")
	eq(_hits_on(evs, a), 2, "처음 두 발은 처음 커서 자리")
	eq(_hits_on(evs, b), 4, "커서를 옮긴 뒤 네 발은 새 자리")
	check(float(falls[5]["radius"]) > float(falls[0]["radius"]), "여섯째가 큼")
	near((falls[0]["center"] as Vector2).distance_to(p0), 6.0, 0.05, "커서 자리")


## 심장 파쇄탄: 1초 겨눔 → 쐐기 → 그 적 몸속 고동 둘 → 셋째에 둘레 6m 터짐. 옆 적은 터짐에만.
func test_sswaegi_heartbeats() -> void:
	var w := _world()
	_form(w, "sswaegi")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(8, 0))
	var o := _dummy(w, p0 + Vector2(8, 3))
	var evs := _run(w, _cmd(e.pos, &"skill_w"), 0.95)
	eq(_of(evs, &"proj_fire").size(), 0, "1초 동안 겨눔")
	evs.append_array(_run(w, _cmd(e.pos), 2.0))
	eq(_hits_on(evs, e), 4, "쐐기 + 고동 셋")
	eq(_hits_on(evs, o), 1, "옆 적은 셋째 터짐에만")
	eq(_subs(evs, "heart_burst").size(), 1, "안에서 터짐 하나")


## 겨눈 적이 나무·벽 뒤면 커서에서 다음으로 가까운, 줄이 트인 적을 겨눈다(12-24 화면 확인: 과녁은 뜨는데 앞 나무에 꽂혀 한 번도 안 맞았음).
func test_sswaegi_skips_hidden() -> void:
	var w := _world()
	var p0 := w.player.pos
	var hidden := _dummy(w, p0 + Vector2(8, 0))
	var clear := _dummy(w, p0 + Vector2(7, 3))
	w.step(_cmd(hidden.pos))
	eq(w.combat.aimed_target(hidden.pos, p0), hidden.id, "트였으면 커서의 적")
	check(w.nav != null, "지도 격자 있음")
	if w.nav != null:
		var c := w.nav.cell_of(p0 + Vector2(4, 0))
		w.nav.walk[c.y * w.nav.w + c.x] = 0
		eq(w.combat.aimed_target(hidden.pos, p0), clear.id, "가렸으면 옆의 트인 적")


## 여명포: 박은 자리에서 1.8초 줄기(0.1초마다, 열여덟) — 커서 쪽으로 초당 40° 돈다(45° 옆 적까지 닿음). 끝나는 순간 지나간 줄들이 솟구침(한 적은 한 번).
func test_sanulrim_sweep_and_melt() -> void:
	var w := _world()
	_form(w, "sanulrim")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(10, 0))
	var b := _dummy(w, p0 + Vector2(7, 7))
	var evs := _run(w, _cmd(p0 + Vector2(10, 0), &"skill_w"), 0.5)
	var zid := int(_zones(w, "dawn_beam")[0]["id"])
	evs.append_array(_run(w, _cmd(p0 + Vector2(0, 10)), 2.5))
	var ticks := _of(evs, &"zone_tick").filter(func(x: Dictionary) -> bool: return int(x["id"]) == zid)
	eq(ticks.size(), 18, "줄기 열여덟 번")
	check(_hits_on(evs, a) >= 2 and _hits_on(evs, b) >= 2, "돌아가며 앞 적과 옆 적을 훑음(%d·%d)" % [_hits_on(evs, a), _hits_on(evs, b)])
	var melt := _of(evs, &"melt_burst")
	eq(melt.size(), 1, "끝에 솟구침")
	eq(int(melt[0]["hits"]), 2, "훑은 두 적이 한 번씩")


## 용광로 포탄: 날아가는 동안 안 맞힘 → 커서 자리 둘레 6m 터짐 → 쇳물 못(5초) → 다른 포격이 못에 닿으면 솟구침(한 번, 못은 남음).
func test_bulgama_lob_pool_geyser() -> void:
	var w := _world()
	_form(w, "bulgama")
	var p0 := w.player.pos
	var on_path := _dummy(w, p0 + Vector2(2.5, 0))
	var e := _dummy(w, p0 + Vector2(10, 0))
	var evs := _run(w, _cmd(p0 + Vector2(10, 0), &"skill_w"), 1.6)
	eq(_hits_on(evs, on_path), 0, "지나는 길의 적은 안 맞음")
	check(_hits_on(evs, e) >= 1, "떨어진 자리 적이 맞음")
	var pool := _zones(w, "molten_pool")
	eq(pool.size(), 1, "쇳물 못")
	near((pool[0]["pos"] as Vector2).distance_to(p0), 10.0, 0.6, "커서 자리")
	w.strike_area({"shape": "circle", "radius": 1.0, "mul": 0.1}, e.pos, Vector2.RIGHT, "combo", &"combo", {})
	w.strike_area({"shape": "circle", "radius": 1.0, "mul": 0.1}, e.pos, Vector2.RIGHT, "combo", &"combo", {})
	var ev2 := w.events.drain()
	eq(ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"delayed_strike" and str(x.get("sub", "")) == "molten_geyser").size(), 1,
		"솟구침은 한 번")
	eq(_zones(w, "molten_pool").size(), 1, "못은 남음")


## 종말 포격: 커서 자리에 떨어짐 → 빛의 벽(13m) → 불기둥 넷. 가운데 적은 여섯 번, 9m 적은 빛의 벽에만.
func test_bulbada_center_takes_all() -> void:
	var w := _world()
	_form(w, "bulbada")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(8, 0))
	var o := _dummy(w, p0 + Vector2(8, 9))
	var evs := _run(w, _cmd(e.pos, &"skill_w"), 2.2)
	eq(_hits_on(evs, e), 6, "떨어짐 + 빛의 벽 + 불기둥 넷")
	eq(_hits_on(evs, o), 1, "9m 적은 빛의 벽만")


## 거수 포박: 겨눈 자리 둘레의 가장 큰 적에게 작살 셋 — 묶음 · 사슬 번개(3초) · 뒤 작살 둘이 칠 때 둘레 번개 · 쓰러지면 사슬도 끝.
## 보스는 묶이지 않고 느려짐.
func test_jaksal_binds_strongest() -> void:
	var w := _world()
	_form(w, "jaksal")
	var p0 := w.player.pos
	var small := _dummy(w, p0 + Vector2(7, 1.5), 5000.0)
	var big := _dummy(w, p0 + Vector2(8, -1.5), 90000.0)
	var evs := _run(w, _cmd(p0 + Vector2(7.5, 0), &"skill_w"), 1.3)
	eq(_hits_on(evs, big) >= 3, true, "큰 적에게 작살 셋")
	check(big.root_t > 1.5, "묶임(%.1f초)" % big.root_t)
	var bz := _zones(w, "chain_bind")
	eq(bz.size(), 1, "사슬 하나(뒤 작살은 시간만 채움)")
	eq(int(bz[0]["chase_id"]), big.id, "큰 적에 붙음")
	eq(_subs(evs, "bound_bolt").size(), 2, "뒤 작살 둘이 칠 때 둘레 번개")
	check(_hits_on(evs, small) >= 2, "옆 적이 번개에 맞음")
	big.hp = 1.0
	w.hit_enemy(big, 1.0, 0.0, Vector2.RIGHT, "combo", &"combo")
	_run(w, _cmd(p0), 0.1)
	eq(_zones(w, "chain_bind").size(), 0, "쓰러지면 사슬도 끝")
	var w2 := _world()
	_form(w2, "jaksal")
	var boss := _dummy(w2, w2.player.pos + Vector2(7, 0), 90000.0)
	boss.rank = "boss"
	_run(w2, _cmd(boss.pos, &"skill_w"), 1.3)
	check(boss.root_t <= 0.0 and boss.slow_t > 0.0, "보스는 묶이지 않고 느려짐")
	World.release_made()


## 신살의 창: 30m를 꿰며 굵어지고 보통 적을 8m 매달고 감(정예는 그 자리) → 꿴 적마다 그 자리에서 한 번 터짐.
func test_kkochi_carry_and_pop() -> void:
	var w := _world()
	_form(w, "kkochi")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(3, 0))
	var b := _dummy(w, p0 + Vector2(5, 0.5))
	var el := _dummy(w, p0 + Vector2(7, 0))
	el.rank = "elite"
	var evs := _run(w, _cmd(p0 + Vector2(10, 0), &"skill_w"), 2.5)
	for e: Enemy in [a, b, el]:
		eq(_hits_on(evs, e), 2, "꿰임 + 꿴 적 터짐 한 번")
	check(a.pos.distance_to(p0) > 9.0 and b.pos.distance_to(p0) > 11.0, "보통 적은 8m 매달려 감(%.0f·%.0fm)" % [a.pos.distance_to(p0), b.pos.distance_to(p0)])
	check(a.pos.distance_to(p0) < 13.0 and b.pos.distance_to(p0) < 15.0, "8m보다 더는 안 끎(적이 제 집에서 너무 멀어지지 않게)")
	near(el.pos.distance_to(p0), 7.0, 2.0, "정예는 그 자리(조금 밀림)")
	eq(_subs(evs, "spear_burst").size(), 3, "꿴 적마다 터짐")
