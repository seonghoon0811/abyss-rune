extends TestCase
## 쌍석궁(길잡이 둘째 무기, 12-23 — 시트 02 무기_기술 hx.* · 무기_평타 hx.hit1~3 · 무기 hx · redesign/06_hx) 기술 열둘의 규칙.
## 몸 기술 여덟(쌍탄 폭주·유령 보법·작열 유탄·역천 강하·가시 지옥·광란 탄환·룬 과충전포·성좌 난사) + 전직 넷
## (줄달음꾼 폭풍의 질주자·백 개의 그림자, 덫사냥꾼 연쇄 뇌관·사냥터 붕괴). 무기 바꾸기 틀 위에서 kits.hx로 쥔다(첫 무기 = 장궁 bow).
## 새 규칙: 달리며 표식 적을 맞히면 표식이 옆 적으로 번짐(kits.hx.mark_spread, ClassCombat.marks2) · 쏘면 터지는 것(장판 shot —
## 유탄 hops · 뇌관 snap · 별 stars) · 잔상이 쏨(ghosts) · 가시에 꿰인 적을 쏘면 가시가 다시 자람(snap.thorn) · 커서 쪽으로 도는 줄기
## (steer, 모으는 끝에 맞춰 누르면 굵어짐 beat_r) · 달릴수록 커지는 바람(wind, 셋째 단계 회피 = 번개 이동) · 받는 순간 누르면 터지는
## 두 발(end_proj.press) · 도화선을 따라 차례로 터지는 뇌관(chain_gap · last_k) · 커지는 문양과 조여 오는 끝(pop_grow · end_pop) ·
## 물러선 자리에서 다시 커서로 뛰기(leap_here).
## 연출 전: 석궁 모델·동작·이펙트·소리가 없어 장궁 것을 빌린다 → wip로 받는 판에서 빠짐. 판정·수치만 잰다.


const IDS := ["buchaetsal", "jaengeoleum", "bulttong", "gongjungjebi", "bamsongi", "twibap", "jangdaebi", "geomijul", "juldaleum",
	"baramkkot", "olmu", "beoljip"]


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
	w.set_weapon("hx")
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


## 한 적이 다 맞는 합(이 무기의 모양만): 둘레 사방(spread 180° 넘게)으로 흩는 살은 한 적에 한 발 · 잔상은 (놓일 때 + 끝) × 수 ·
## 유탄은 튄 만큼 · 별은 틱 + 별 터짐 + 번쩍 · 바람은 달리며 단계마다 오른 틱 + 셋째 단계 끝 터짐 · 고리로 깐 뇌관은 n_ref개 ·
## 가시는 한 번(셋이 함께 솟아도) · 도화선 마지막 뇌관은 last_k배.
func _sum(a: Dictionary) -> float:
	var s := 0.0
	var thorn := 0.0
	var last := 0.0
	for sp: Dictionary in a["strikes"]:
		s += _one(sp)
		var sn: Dictionary = sp.get("snap", {})
		thorn = maxf(thorn, float((sn.get("thorn", {}) as Dictionary).get("mul", 0.0)))
		if float(sp.get("last_k", 0.0)) > 0.0:
			last = float(sn["mul"]) * (float(sp["last_k"]) - 1.0)
	return s + thorn + last


func _one(sp: Dictionary) -> float:
	var s := 0.0
	match str(sp.get("shape", "circle")):
		"proj":
			s += float(sp["mul"]) * (1.0 if float(sp.get("spread", 0.0)) > 300.0 else float(sp.get("count", 1)))
		"zone":
			var wd: Dictionary = sp.get("wind", {})
			var nt := int(floorf(float(sp["time"]) / float(sp["tick"]) + 1e-6)) if float(sp.get("tick", 0.0)) > 0.0 else 0
			if not wd.is_empty():
				var ms: Array = wd["muls"]
				for k in nt:
					s += float(ms[mini(int(float(k) * float(sp["tick"]) / float(wd["stage_t"])), 2)])
				var bm: Array = wd["burst"]["muls"]
				s += float(bm[bm.size() - 1])
			elif nt > 0:
				s += float(sp.get("mul", 0.0)) * float(nt)
			var gh: Dictionary = sp.get("ghosts", {})
			if not gh.is_empty():
				s += (float((gh.get("shot", {}) as Dictionary).get("mul", 0.0)) + float((gh.get("end", {}) as Dictionary).get("mul", 0.0))) \
					* float(gh["max"])
			var hp: Dictionary = sp.get("hops", {})
			for m: Variant in hp.get("muls", []):
				s += float(m)
			var st: Dictionary = sp.get("stars", {})
			if not st.is_empty():
				s += float(st["pop"]["mul"]) + float(st["flash"]["mul"])
			var sn: Dictionary = sp.get("snap", {})
			if not sn.is_empty():
				s += float(sn["mul"]) * float(sp.get("n_ref", 1))
			s += float((sp.get("end_hit", {}) as Dictionary).get("mul", 0.0))
			var ep: Dictionary = sp.get("end_proj", {})
			s += float(ep.get("mul", 0.0)) * float(ep.get("count", 0))
		_:
			s += float(sp.get("mul", 0.0))
	return s


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·피해 합 — 역천 강하는 셋을 담으려 0.95초) · 갈래 · 무기 · 연출 전 · 빌린 동작 · 처음 칸 · 평타 · 무기 칸.
## g1.3.351(밸런스 스레드): 룬빛·대기 ×0.7(쌍탄 폭주 대기 0.4 그대로) · 피해 ×1.097(한 대 0.62 → 0.68) · 쌍탄 폭주 마지막 한 발 2.4(합 5.3).
func test_hx_table() -> void:
	var d := _data()
	d.weapon_id = "hx"
	var pool := d.skill_pool()
	var paths: Dictionary = d.balance["growth"]["paths"]
	var clips: Dictionary = ActorView.CLASS_CLIPS["hunter"]["skills"]
	for row: Array in [["buchaetsal", 1, 17, 0.4, 1.47, 5.3, ""], ["jaengeoleum", 3, 11, 4.2, 0.67, 3.4, ""], ["bulttong", 3, 14, 3.5, 0.67, 2.99, ""],
			["gongjungjebi", 5, 13, 4.9, 0.95, 2.59, ""], ["bamsongi", 7, 15, 4.2, 0.77, 3.13, ""], ["twibap", 10, 18, 5.6, 0.87, 4.02, ""],
			["jangdaebi", 13, 21, 7.0, 0.97, 5.17, ""], ["geomijul", 16, 20, 6.3, 0.9, 4.08, ""],
			["juldaleum", 15, 21, 8.4, 0.93, 4.89, "hx.juldaleumkkun/1"], ["baramkkot", 45, 25, 11.2, 1.07, 6.12, "hx.juldaleumkkun/2"],
			["olmu", 15, 21, 8.4, 0.93, 4.89, "hx.deotsanyangkkun/1"], ["beoljip", 45, 25, 11.2, 1.07, 6.12, "hx.deotsanyangkkun/2"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 쌍석궁 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.1f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01, "%s: 시간 %.2f" % [id, row[4]])
		near(_sum(a), float(row[5]), 0.011, "%s: 한 적이 다 맞는 합 = 시트" % id)
		check(str(a.get("weapon", "")) == "hx" and not a.has("wip"), "%s: 쌍석궁 · 켜짐" % id)
		check(str(a.get("icon_new", "")) != "" and str(a.get("desc", "")) != "", "%s: 새 그림 이름 · 설명" % id)
		check(clips.has(StringName(id)), "%s: 동작 칸(장궁 것 빌림)" % id)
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
	eq(pool.keys().filter(func(k: String) -> bool: return str(pool[k].get("kind", "")) == "art").size(), 12, "쌍석궁 몸·전직 기술 열둘")
	check(not pool.has("dolgae") and not pool.has("maenun"), "장궁 기술은 없음")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "buchaetsal", "처음 Q = 쌍탄 폭주")
	eq(str(lo["skill_w"]), "jaengeoleum", "처음 W = 유령 보법")
	var cb := d.section("combo")
	var hits: Array = cb["hits"]
	eq(hits.size(), 3, "평타 세 발")
	var cyc := 0.0
	for i in 3:
		near(float(hits[i]["range"]), 10.0, 0.001, "평타 %d발 쏘기 시작 10m" % (i + 1))
		eq(int(hits[i]["arc"]), 25, "평타 %d발 25°" % (i + 1))
		check(hits[i].get("proj") is Dictionary, "평타 %d발 = 탄" % (i + 1))
		cyc += float(hits[i]["windup"]) + float(hits[i]["active"]) + float(hits[i]["recovery"])
	near(float(hits[0]["mul"]) + float(hits[1]["mul"]) + float(hits[2]["mul"]), 0.55 + 0.55 + 1.15, 0.001, "평타 배수 0.55·0.55·1.15(351 한 대 0.68)")
	check(bool(hits[2]["proj"].get("mark", false)), "셋째 발이 표식")
	near(cyc, 1.02, 0.001, "한 바퀴 1.02초")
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
	near(rune / cyc, brune / bcyc * 0.7, 0.6, "초당 룬빛 = 장궁 × 0.7(시트 무기 룬빛 배율)")
	d.weapon_id = "hx"
	var kit := d.kit()
	near(float(kit.get("speed_k", 1.0)), 1.06, 0.001, "걷는 빠르기 1.06배(시트 무기)")
	check(int((kit.get("mark_spread", {}) as Dictionary).get("max", 0)) > 0, "달리며 맞히면 표식 번짐 칸")
	eq(str(d.kits()["bow"]["kind"]), "bow", "첫 무기 = 장궁")


func _shipped() -> GameData:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	d.class_id = "hunter"
	return d


## 받는 판(12-24에 켬): 처음은 장궁, 쌍석궁과 기술 열둘이 모두 들어 있다.
func test_shipped_has_hx() -> void:
	var d := _shipped()
	check(d.kits("hunter").has("bow") and d.kits("hunter").has("hx"), "받는 판: 쌍석궁 있음")
	for id: String in IDS:
		check((d.balance["classes"]["hunter"]["arts"] as Dictionary).has(id), "받는 판: %s 있음" % id)
	eq(d.weapon(), "bow", "받는 판: 처음은 장궁")
	check(d.skill_pool().has("dolgae"), "받는 판: 장궁 기술 그대로")


## 레벨 5가 되면 쌍석궁을 한 번 받고, 끼면 3초 뒤 장비·무기·기술이 함께 바뀐다. 장궁을 다시 끼면 되돌아온다.
func test_gift_and_gear_is_weapon() -> void:
	var d := _shipped()
	var w := World.new(d, 1, "test_open")
	w.auto_on = false
	w.player.since_fight = 99.0
	var g := w.player.growth
	g.set_open_all(false)
	g.call("_grant_free_art")
	_still(w, 5.0)
	check(not g.flags.has("kit_hx"), "레벨 1엔 아직 안 줌")
	w.player.set_level(5, 0.0)
	_still(w, 13.0)
	check(g.flags.has("kit_hx"), "레벨 5에 받음")
	var at := g.bag.find_custom(func(it: Dictionary) -> bool: return str(it.get("kind", "")) == "dual_crossbow")
	check(at >= 0, "소지품에 쌍석궁")
	eq(g.bag.filter(func(it: Dictionary) -> bool: return str(it.get("kind", "")) == "dual_crossbow").size(), 1, "한 번만")
	check(not g.flags.has("kit_hvx"), "아직 만드는 무기는 안 줌")
	var bow := Gear.roll_item(d.balance["gear"], 5, "named", Rng.new(3), "hunter", d.balance["classes"], 9001, 2, "weapon", 2, {}, "bow")
	bow["kind"] = "bow"
	g.bag_add(bow)
	eq(w.equip_gear(w.bag_find(9001)), "", "장궁은 바로 낌")
	eq(int((g.equip["weapon"] as Dictionary)["uid"]), 9001, "무기 칸 = 장궁")
	var uid := int((g.bag[g.bag.find_custom(func(it: Dictionary) -> bool: return str(it.get("kind", "")) == "dual_crossbow")] as Dictionary)["uid"])
	w.player.since_fight = 0.0
	check(w.equip_gear(w.bag_find(uid)) != "", "전투 중에는 못 바꿈")
	w.player.since_fight = 99.0
	eq(w.equip_gear(w.bag_find(uid)), "", "바꿔 쥐기 시작")
	eq(str((g.equip["weapon"] as Dictionary)["kind"]), "bow", "바꾸는 동안은 장궁 그대로")
	_still(w, 3.2)
	g = w.player.growth
	eq(w.data.weapon(), "hx", "쥔 무기 = 쌍석궁")
	eq(str((g.equip["weapon"] as Dictionary)["kind"]), "dual_crossbow", "무기 칸 = 쌍석궁")
	check(w.bag_find(9001) >= 0, "장궁은 소지품으로")
	eq(str((w.player.skills.get(&"skill_q", {}) as Dictionary).get("id", "")), "buchaetsal", "Q = 쌍석궁 첫 기술")
	check(g.rank(&"buchaetsal", d.skill_pool()["buchaetsal"]) > 0, "첫 기술은 배운 채")
	eq(w.equip_gear(w.bag_find(9001)), "", "다시 장궁")
	w.player.hp -= 1.0
	_still(w, 0.2)
	eq(w.data.weapon(), "hx", "맞으면 끊김")
	eq(str((w.player.growth.equip["weapon"] as Dictionary)["kind"]), "dual_crossbow", "끊기면 장비도 그대로")
	eq(w.unequip_gear("weapon"), "", "무기 칸 비우기")
	_still(w, 3.2)
	eq(w.data.weapon(), "bow", "무기 칸이 비면 첫 무기")
	check(not w.player.growth.equip.has("weapon") and w.bag_find(uid) >= 0, "쌍석궁은 소지품으로")


func _still(w: World, secs: float) -> void:
	for i in int(ceil(secs / w.dt)) + 2:
		w.step(PlayerCmd.new())


## 쥐면: 몸이 쌍석궁, 걸음 1.06배, 처음 칸 Q·W.
func test_hold_hx() -> void:
	var w := _world()
	eq(w.player.weapon, "dual_crossbow", "쥔 무기 모양")
	eq(WorldView.weapon_kind(w.player.weapon), "dual_crossbow", "그림 = 쌍석궁(제 모델)")
	near(w.player.speed, float(w.data.class_info()["player"]["speed"]) * 1.06, 0.01, "걸음 1.06배")
	eq(str(w.player.skills[&"skill_q"]["id"]), "buchaetsal", "Q 쌍탄 폭주")


## 열둘 모두 오류 없이 써서 앞의 허수아비를 맞힌다.
func test_every_hx_art_casts() -> void:
	for id: String in IDS:
		var w := _world()
		_form(w, id)
		for at: Vector2 in [Vector2(3, 0), Vector2(5, 1), Vector2(7, -1), Vector2(9, 0), Vector2(-7, 0)]:   # 뒤(올무 뇌관 자리)에도
			_dummy(w, w.player.pos + at)
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 6.0)
		check(_of(evs, &"hit").size() > 0, "%s: 써서 맞힘(%d)" % [id, _of(evs, &"hit").size()])
		World.release_made()


# ------------------------------------------------------------------ 무기 장치

## 달리며 표식 적을 맞히면 표식이 5m 안 옆 적에게 번짐(같은 +25%) — 서서 맞히면 안 번짐.
func test_mark_spreads_when_running() -> void:
	for run: bool in [true, false]:
		var w := _world()
		_form(w, "buchaetsal")
		var p0 := w.player.pos
		var a := _dummy(w, p0 + Vector2(6.0, 0))
		var b := _dummy(w, p0 + Vector2(6.0, 3.0))
		w.combat.set_mark(a)
		var c := _cmd(p0 + Vector2(12, 0), &"skill_w")
		c.move_held = run
		var evs := _run(w, c, 1.6)
		check(_hits_on(evs, a) > 0, "표식 적을 맞힘")
		if run:
			check(w.combat.marks2.has(b.id), "달리며 맞힘 → 옆 적에게 표식")
			near(w.combat.dmg_k(b), 1.25, 0.001, "번진 표식도 +25%")
			eq(_of(evs, &"mark_spread").size(), 1, "번짐 사건 하나(옆 적 하나뿐)")
		else:
			check(not w.combat.marks2.has(b.id), "서서 맞히면 안 번짐")
		World.release_made()


## 평타 셋째 발이 표식을 붙임.
func test_combo_third_marks() -> void:
	var w := _world()
	var e := _dummy(w, w.player.pos + Vector2(7.0, 0))
	var c := _cmd(e.pos)
	c.attack_pressed = true
	c.attack_held = true
	_run(w, c, 1.3)
	eq(w.combat.mark_id, e.id, "셋째 발에 표식")


# ------------------------------------------------------------------ 기술

## 쌍탄 폭주: 걸으며 열두 발 + 굵은 한 발(두 적 꿰뚫음).
func test_buchaetsal_walks_and_fires() -> void:
	var w := _world()
	_form(w, "buchaetsal")
	var p0 := w.player.pos
	_dummy(w, p0 + Vector2(6, 0))
	var c := _cmd(p0 + Vector2(12, 0), &"skill_w")
	c.move_held = true
	var evs := _run(w, c, 1.6)
	eq(_of(evs, &"proj_fire").size(), 13, "열두 발 + 마지막 한 발")
	check(w.player.pos.x - p0.x > 3.0, "쏘면서 걸음(%.1fm)" % (w.player.pos.x - p0.x))


## 유령 보법: 3초 동안 빨라지고, 0.5초마다 잔상(여섯)이 놓이며 가까운 적에게 한 발, 끝에 잔상 모두가 한 발.
func test_jaengeoleum_ghosts() -> void:
	var w := _world()
	_form(w, "jaengeoleum")
	var e := _dummy(w, w.player.pos + Vector2(5, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(5, 0), &"skill_w"), 0.6)
	near(w.player.haste_k, 0.4, 0.001, "바람에 녹아 0.4배 빨라짐")
	evs.append_array(_run(w, _cmd(w.player.pos), 3.5))
	eq(_of(evs, &"ghost_drop").size(), 6, "잔상 여섯")
	eq(_of(evs, &"ghost_volley").size(), 1, "끝에 한꺼번에")
	check(_hits_on(evs, e) >= 6 + 6, "잔상 여섯 + 끝 여섯이 맞음(%d)" % _hits_on(evs, e))
	near(w.player.haste_k, 0.0, 0.001, "끝나면 빠르기 그대로")


## 작열 유탄: 유탄 둘이 세 번씩 튀며 터짐(점점 크게) · 쏘아 맞히면 그 자리에서 크게 한 번 터지고 끝.
func test_bulttong_hops_and_pop() -> void:
	var w := _world()
	_form(w, "bulttong")
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.5)
	var hops := _subs(evs, "grenade_hop")
	eq(hops.size(), 6, "둘 × 세 번")
	check(float(hops[hops.size() - 1]["radius"]) > float(hops[0]["radius"]), "튈수록 커짐")
	for dist: float in [3.0, 6.0]:   # 351: 튀는 자리가 커서 거리를 따름 — 가운데 튐이 커서에, 그 자리의 적은 여섯 번 모두
		var wd := _world()
		_form(wd, "bulttong")
		var pd := wd.player.pos
		var ed := _dummy(wd, pd + Vector2(dist, 0))
		var evd := _run(wd, _cmd(pd + Vector2(dist, 0), &"skill_w"), 1.5)
		var mids := _subs(evd, "grenade_hop").filter(func(x: Dictionary) -> bool: return int(x["n"]) == 1)
		eq(mids.size(), 2, "%.0fm: 가운데 튐 둘" % dist)
		for m: Dictionary in mids:
			near((m["pos"] as Vector2).distance_to(pd), dist, 0.15, "%.0fm: 가운데 튐이 커서 거리" % dist)
		eq(_hits_on(evd, ed), 6, "%.0fm 적: 둘 × 세 번 모두 맞음" % dist)
	var w2 := _world()
	_form(w2, "bulttong")
	var e := _dummy(w2, w2.player.pos + Vector2(4.0, 0.8))
	_run(w2, _cmd(w2.player.pos + Vector2(6, 0), &"skill_w"), 0.5)
	var gz := _zones(w2, "grenade")
	eq(gz.size(), 2, "유탄 둘")
	var gp: Vector2 = gz[0]["pos"]
	w2.combat._shot_zones({"src": "combo"}, gp - Vector2(1, 0), gp + Vector2(1, 0))
	eq(_zones(w2, "grenade").size(), 1, "맞힌 유탄은 끝")
	var ev2 := w2.events.drain()
	var pops := ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"delayed_strike" and str(x.get("sub", "")) == "grenade_pop")
	eq(pops.size(), 1, "공중에서 크게 터짐")
	near(float(pops[0]["radius"]), 4.5, 0.01, "4.5m")
	check(e.hp < e.hp_max, "둘레 적이 맞음")


## 역천 강하: 뒤로 7m 솟아 맞지 않는 채 쓴 순간의 커서 자리(10m까지)에 살 여섯 → 커서 쪽으로 몸을 날려 내려섬(물러선 자리에서 최대 7m).
func test_gongjungjebi_back_rain_dive() -> void:
	var w := _world()
	_form(w, "gongjungjebi")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(5.0, 0))   # 커서 자리 — 살비만
	var e2 := _dummy(w, p0 + Vector2(-0.5, 1.5))   # 내려서는 자리 곁 — 내려섬만
	var evs: Array[Dictionary] = []
	var c := _cmd(p0 + Vector2(5, 0), &"skill_w")
	var back := 0.0
	var safe := true
	for i in int(1.0 / w.dt):
		w.step(c)
		c.clear_presses()
		evs.append_array(w.events.drain())
		back = minf(back, w.player.pos.x - p0.x)
		if w.player.act_t > 0.05 and w.player.act_t < 0.8 and w.player.iframe_t <= 0.0:
			safe = false
	check(back < -6.0, "뒤로 솟음(%.1fm)" % back)
	check(safe, "도는 동안 맞지 않음")
	near(w.player.pos.x - p0.x, 0.0, 0.8, "물러선 자리에서 7m 앞(커서 쪽)으로 내려섬")
	eq(_hits_on(evs, e), 6, "커서 자리(5m)에 살 여섯")
	eq(_hits_on(evs, e2), 1, "내려선 자리 둘레")
	var w2 := _world()
	_form(w2, "gongjungjebi")
	var q0 := w2.player.pos
	_run(w2, _cmd(q0 + Vector2(16, 0), &"skill_w"), 0.1)
	near(w2.player.skill_spot.distance_to(q0), 10.0, 0.05, "커서가 멀면 10m에서 자름")


## 가시 지옥: 쐐기 셋 — 하나를 밟으면 셋이 함께 솟고(묶음), 꿰인 적을 쏘면 가시가 한 번 더 자라 둘레까지.
func test_bamsongi_chain_and_thorn() -> void:
	var w := _world()
	_form(w, "bamsongi")
	var p0 := w.player.pos
	_run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.0)
	eq(_zones(w, "trap").size(), 3, "쐐기 셋")
	var e := _dummy(w, p0 + Vector2(4.0, 0))
	var side := _dummy(w, p0 + Vector2(4.0, 2.5))
	var evs := _run(w, _cmd(w.player.pos), 0.3)
	eq(_of(evs, &"trap_snap").size(), 3, "셋이 함께 솟음")
	eq(_hits_on(evs, e), 3, "가운데 적은 셋 모두")
	check(e.root_t > 0.0, "묶임")
	check(w.combat.thorns.has(e.id), "꿰인 적")
	var pr := w.combat.fire(w.player.pos, (e.pos - w.player.pos).normalized(), {"mul": 0.5, "speed": 60, "range": 12}, "combo", &"combo")
	evs = _run(w, _cmd(w.player.pos), 0.3)
	eq(_subs(evs, "thorn_grow").size(), 1, "가시가 다시 자람")
	check(_hits_on(evs, side) >= 1, "옆 적까지")
	check(not w.combat.thorns.has(e.id), "한 번만")
	check(pr != null, "")


## 광란 탄환: 2초 동안 0.1초마다 한 발(스물) → 받아서 두 발. 받는 순간 누르면 두 발이 터짐.
func test_twibap_spin_and_catch() -> void:
	for press: bool in [false, true]:
		var w := _world()
		_form(w, "twibap")
		var e := _dummy(w, w.player.pos + Vector2(5, 0))
		var evs := _run(w, _cmd(w.player.pos + Vector2(5, 0), &"skill_w"), 2.15)
		if press:
			evs.append_array(_run(w, _cmd(w.player.pos, &"skill_w"), 0.05))
		evs.append_array(_run(w, _cmd(w.player.pos), 1.0))
		var nt := _of(evs, &"zone_tick").size()   # g1.3.350부터 장판 틱이 설계 간격 그대로
		eq(nt, 20, "2초 동안 0.1초마다 스무 발")
		var cs := _of(evs, &"catch_shots")
		eq(cs.size(), 1, "받아서 쏨")
		eq(bool(cs[0]["pressed"]), press, "받는 순간 누름 = %s" % press)
		check(_hits_on(evs, e) >= nt + 2, "돌며 쏜 것 + 받아 쏜 두 발(%d)" % _hits_on(evs, e))
		World.release_made()


## 룬 과충전포: 0.86초부터 1.5초 동안 14m 줄기(15틱), 커서 쪽으로 돈다. 모으는 끝(0.6~0.85초)에 다시 누르면 너비 두 배.
func test_jangdaebi_beam() -> void:
	var w := _world()
	_form(w, "jangdaebi")
	var p0 := w.player.pos
	var far := _dummy(w, p0 + Vector2(12, 0))
	var side := _dummy(w, p0 + Vector2(7, 7))
	var evs := _run(w, _cmd(p0 + Vector2(12, 0), &"skill_w"), 1.2)
	var bz := _zones(w, "rune_beam")
	eq(bz.size(), 1, "줄기")
	near(float(bz[0]["r"]), 1.5, 0.001, "너비 3m")
	evs.append_array(_run(w, _cmd(p0 + Vector2(7, 7)), 1.4))
	check(_hits_on(evs, far) >= 2, "앞 적이 맞음")
	check(_hits_on(evs, side) >= 3, "커서를 따라 돌아 옆 적도(%d)" % _hits_on(evs, side))
	var w2 := _world()
	_form(w2, "jangdaebi")
	_run(w2, _cmd(w2.player.pos + Vector2(12, 0), &"skill_w"), 0.7)
	_run(w2, _cmd(w2.player.pos + Vector2(12, 0), &"skill_w"), 0.3)
	var bz2 := _zones(w2, "rune_beam")
	check(bz2.size() == 1 and absf(float(bz2[0]["r"]) - 3.0) < 0.001, "딱 맞춰 누름 → 너비 6m")


## 성좌 난사: 둘레 7m에 별 열둘 · 다섯 칸 건너 줄 열둘 — 줄에 닿은 적을 0.25초마다, 별을 쏘면 터지며 줄 전체가 번쩍.
func test_geomijul_stars() -> void:
	var w := _world()
	_form(w, "geomijul")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(1.9, 0))
	var e6 := _dummy(w, p0 + Vector2(6.0, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.0)
	var sz := _zones(w, "stars")
	eq(sz.size(), 1, "별자리")
	eq((sz[0]["star_pts"] as Array).size(), 12, "별 열둘")
	eq(w.combat.star_segs(sz[0]).size(), 18, "줄 열여덟(다섯 칸 건너 열둘 + 가운데를 지나는 여섯, 351)")
	check((sz[0]["star_pts"] as Array).any(func(sp: Vector2) -> bool: return sp.distance_to(p0 + Vector2(7, 0)) < 0.1), "별 하나가 커서 쪽 7m")
	evs.append_array(_run(w, _cmd(w.player.pos), 1.0))
	check(_hits_on(evs, e) >= 4, "줄에 닿은 적을 계속(%d)" % _hits_on(evs, e))
	check(_hits_on(evs, e6) >= 5, "커서 쪽 6m 적 = 빛 살 + 가운데 줄(%d)" % _hits_on(evs, e6))
	var sp: Vector2 = (sz[0]["star_pts"] as Array)[0]
	w.combat._shot_zones({"src": "combo"}, sp - Vector2(0, 2), sp + Vector2(0, 2))
	var ev2 := w.events.drain()
	var pops := ev2.filter(func(x: Dictionary) -> bool: return x["kind"] == &"star_pop")
	eq(pops.size(), 1, "별 하나가 터짐")
	check(int(pops[0]["flash"]) >= 1, "줄 전체가 번쩍(줄 위 적이 맞음)")
	w.combat._shot_zones({"src": "combo"}, sp - Vector2(0, 2), sp + Vector2(0, 2))
	eq(w.events.drain().filter(func(x: Dictionary) -> bool: return x["kind"] == &"star_pop").size(), 0, "같은 별은 한 번")


## 폭풍의 질주자: 달린 만큼 바람이 세 단계로 커짐(셋째 = 회피가 번개 이동) → 멈추면 쌓인 바람이 앞으로 터지고 첫 단계로.
func test_juldaleum_wind_stages() -> void:
	var w := _world()
	_form(w, "juldaleum")
	var p0 := w.player.pos
	var c := _cmd(p0 + Vector2(20, 0), &"skill_w")
	c.move_held = true
	var evs := _run(w, c, 1.6)   # 들판 끝 벽에 막혀 서지 않게 갔다가 돌아옴
	c.cursor = p0 + Vector2(-20, 0)
	evs.append_array(_run(w, c, 1.8))
	var wz := _zones(w, "run_wind")
	eq(wz.size(), 1, "바람")
	eq(int(wz[0]["stage"]), 3, "달린 만큼 셋째 단계")
	near(float(wz[0]["r"]), 5.0, 0.001, "둘레 5m")
	check(w.player.wind_blink, "셋째: 회피가 번개 이동")
	check(w.player.haste_k > 0.3, "빨라짐 %.2f" % w.player.haste_k)
	var fw := Vector2.from_angle(w.player.facing)
	var e := _dummy(w, w.player.pos + fw * 4.0)
	var stop := _cmd(w.player.pos)   # 제자리를 찍어 멈춤(찍은 곳까지 걸어가는 이동이라 손을 떼도 계속 감)
	stop.move_pressed = true
	stop.move_held = true
	evs = _run(w, stop, 0.05)
	evs.append_array(_run(w, _cmd(w.player.pos), 0.5))
	var bs := _subs(evs, "wind_burst")
	eq(bs.size(), 1, "멈추면 앞으로 터짐")
	if not bs.is_empty():
		eq(int(bs[0]["stage"]), 3, "셋째 단계 터짐")
	check(_hits_on(evs, e) >= 1, "앞 적이 맞음")
	eq(int(wz[0]["stage"]), 1, "첫 단계로")
	check(not w.player.wind_blink, "번개 이동 거둠")
	_run(w, _cmd(w.player.pos), 1.5)
	check(_zones(w, "run_wind").is_empty() and not w.player.wind_blink, "5초 뒤 끝")


## 백 개의 그림자: 4초 동안 맞지 않고, 0.2초마다 잔상(스물) → 끝에 잔상 모두가 내 쪽으로 쏘고 둘레 4m 터짐.
func test_baramkkot_shadows() -> void:
	var w := _world()
	_form(w, "baramkkot")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(1.5, 0))
	var c := _cmd(p0 + Vector2(-6, 0), &"skill_w")
	var evs := _run(w, c, 0.2)
	c.move_held = true
	evs.append_array(_run(w, c, 2.0))
	check(w.player.iframe_t > 1.5, "맞지 않음")
	c.move_held = false
	c.cursor = p0
	c.move_held = true
	evs.append_array(_run(w, c, 1.4))
	c.move_held = false
	var e6 := _dummy(w, p0 + Vector2(6, 0))
	c.cursor = p0 + Vector2(6, 0)   # 351: 끝날 때 커서 자리로 일제 사격(내 자리에서 10m까지)
	evs.append_array(_run(w, c, 1.2))
	eq(_of(evs, &"ghost_drop").size(), 20, "잔상 스물")
	var vo := _of(evs, &"ghost_volley")
	eq(vo.size(), 1, "한꺼번에")
	eq(str(vo[0]["to"]), "cursor", "커서 자리로")
	near((vo[0]["pos"] as Vector2).distance_to(p0 + Vector2(6, 0)), 0.0, 1.0, "모이는 자리 = 커서(6m)")
	var sn := _subs(evs, "finger_snap")
	eq(sn.size(), 1, "손가락을 튕겨 터짐")
	check(int(sn[0]["hits"]) >= 1 if not sn.is_empty() else false, "커서 자리 적이 터짐에 맞음")
	check(_hits_on(evs, e6) >= 10, "커서 자리 적 = 잔상 살 + 터짐(%d)" % _hits_on(evs, e6))
	check(_hits_on(evs, e) >= 10, "잔상 살이 사이의 적을 꿰뚫음(%d)" % _hits_on(evs, e))


## g1.3.365 백 개의 그림자 「넓게」(end.spread, 밸런스 스레드 12-23): 끝 일제 사격에서 잔상마다 아직 안 겨눈 가까운 적을 하나씩 —
## 커서 줄에서 비켜 선 흩어진 적에게도 닿는다(전엔 모두 커서 자리로만 쏴 0발).
func test_baramkkot_spread_volley() -> void:
	for spread: bool in [false, true]:
		var w := _world()
		_form(w, "baramkkot")
		var en: Dictionary = w.player.skills[&"skill_w"]["strikes"][0]["ghosts"]["end"]
		en["spread"] = spread
		en["over"] = 6.0
		var p0 := w.player.pos
		var side: Array[Enemy] = [_dummy(w, p0 + Vector2(0, 5)), _dummy(w, p0 + Vector2(0, -5)), _dummy(w, p0 + Vector2(-5, 0))]
		var evs := _run(w, _cmd(p0 + Vector2(9, 0), &"skill_w"), 4.8)
		var n := 0
		for e: Enemy in side:
			n += 1 if _hits_on(evs, e) >= 3 else 0
		if spread:
			eq(n, 3, "흩어 쏘면 비켜 선 셋 모두 잔상 살을 셋 넘게 맞음")
		else:
			eq(n, 0, "커서로만 쏘면 비켜 선 셋은 못 맞음(견줌)")
		World.release_made()


## 연쇄 뇌관: 뒤로 14m 미끄러지며 뇌관 여섯 — 하나를 쏘면 도화선을 따라 0.12초마다 차례로, 마지막이 가장 큼.
func test_olmu_fuse_chain() -> void:
	var w := _world()
	_form(w, "olmu")
	var p0 := w.player.pos
	_run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.0)
	check(w.player.pos.x - p0.x < -12.0, "뒤로 미끄러짐(%.1fm)" % (w.player.pos.x - p0.x))
	var tz := _zones(w, "trap")
	eq(tz.size(), 6, "뇌관 여섯")
	tz.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).x > (b["pos"] as Vector2).x)
	var first: Vector2 = tz[0]["pos"]
	w.combat._shot_zones({"src": "combo"}, first - Vector2(0, 2), first + Vector2(0, 2))
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_run(w, _cmd(w.player.pos), 1.0))
	var sn := _of(evs, &"trap_snap")
	eq(sn.size(), 6, "여섯이 차례로")
	check(bool(sn[0]["shot"]), "처음 것은 쏘아서")
	check(bool(sn[5]["last"]) and float(sn[5]["r"]) > float(sn[0]["r"]) * 1.4, "마지막이 가장 큼(%.1fm)" % float(sn[5]["r"]))
	eq(_of(evs, &"trap_chain").size(), 5, "도화선 다섯")


## 사냥터 붕괴: 둘레에 뇌관 문양 스물넷 — 하나 터질 때마다 남은 것이 커짐, 끝에 남은 문양이 조여 와 터지고 사냥터 전체가 무너짐.
func test_beoljip_hunting_ground() -> void:
	var w := _world()
	_form(w, "beoljip")
	var p0 := w.player.pos
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.7)
	var tz := _zones(w, "trap")
	eq(tz.size(), 24, "문양 스물넷")
	var r0 := float(tz[5]["snap"]["radius"])
	var e := _dummy(w, tz[0]["pos"])
	evs.append_array(_run(w, _cmd(w.player.pos), 0.3))
	eq(_of(evs, &"trap_snap").size(), 1, "밟은 문양이 터짐")
	near(float(_zones(w, "trap")[4]["snap"]["radius"]), r0 * 1.08, 0.001, "남은 문양이 8% 커짐")
	# 많이 터져도 처음 크기의 1.8배·+0.2(×1.097)까지(곱해 쌓던 때는 스물셋째에 6배 — 판정 그림에서 들판 전체를 덮음)
	var w3 := _world()
	_form(w3, "beoljip")
	_run(w3, _cmd(w3.player.pos + Vector2(6, 0), &"skill_w"), 0.7)
	var tz3 := _zones(w3, "trap")
	var keep: Dictionary = tz3[tz3.size() - 1]
	for i in 20:
		w3.combat._fire_trap(_zones(w3, "trap")[0])
	near(float(keep["snap"]["radius"]), 2.5 * 1.8, 0.001, "커지는 끝 1.8배")
	near(float(keep["snap"]["mul"]), (0.35 + 0.2) * 1.097, 0.002, "세지는 끝 +0.2(351 피해 ×1.097)")
	near(float(keep["r"]), 1.5 * 1.8, 0.001, "밟는 둘레도 1.8배까지")
	var far := _dummy(w, p0 + Vector2(-11.0, 0.0))
	evs.append_array(_run(w, _cmd(w.player.pos), 5.0))
	check(_of(evs, &"trap_snap").size() >= 20, "끝에 남은 것이 모두 터짐(%d)" % _of(evs, &"trap_snap").size())
	eq(_subs(evs, "ground_collapse").size(), 1, "사냥터 전체가 무너짐")
	check(_hits_on(evs, far) >= 1 and _hits_on(evs, e) >= 2, "둘레 14m 안이 맞음")
	check(_zones(w, "trap").is_empty(), "남은 문양 없음")
