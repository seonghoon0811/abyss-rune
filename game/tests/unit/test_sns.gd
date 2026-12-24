extends TestCase
## 검과 방패(파수꾼 둘째 무기, 12-23 — 시트 02 무기_기술 sns.* · 무기_평타 sns.hit1~3 · redesign/02_sns) 기술 열둘의 규칙.
## 몸 기술 여덟(성광 연격·파쇄 원반·반격의 섬광·성문 돌진·천벽·백광 천격·거인의 방패·백벽 검무) + 전직 넷
## (성벽지기 불락의 성벽·봉쇄 성채, 선봉꾼 빛길 활강·삼연 돌파). 무기 바꾸기 틀(g1.3.322) 위에서 kits.sns로 쥔다.
## 새 규칙: 막기(guard)와 막은 직후 몸 기술이 불씨를 태워 1.5배 · 막지 못하면 짧아지는 칼(no_block) · 막은 만큼 두꺼워지는 성벽(per_block) ·
## 탄을 막고 내 공격에 쏟아지는 빛의 벽(zone.wall) · 다 튀고 돌아와 받는 방패(proj.catch) · 꺾어 달리기(zig).

const IDS := ["hwimori", "dolpalmae", "doechigi", "milmul", "barammaki", "songgot", "dadeumi", "moli", "doldam", "bitjang", "bitgil", "mulkko"]


func _data() -> GameData:
	var d := default_data()
	d.class_id = "berserker"
	return d


func _world() -> World:
	var w := World.new(_data(), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.crit = 0.0
	w.auto_on = false
	w.player.since_fight = 99.0
	w.set_weapon("sns")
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


func _dmg_to(evs: Array[Dictionary], e: Enemy) -> float:
	var s := 0.0
	for ev in _of(evs, &"hit"):
		if int(ev["id"]) == e.id:
			s += float(ev["dmg"])
	return s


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


## 한 적이 다 맞는 합(이 무기에서 쓰는 모양만).
func _sum(a: Dictionary) -> float:
	var s := 0.0
	var st: Array = a["strikes"]
	if str(a.get("shape", "")) == "spin":
		var ticks := floorf((float(a["time"]) - float(a.get("first", 0.08))) / float((st[0] as Dictionary).get("gap", a["tick"])) + 1e-6) + 1.0
		for sp: Dictionary in st:
			s += float(sp["mul"]) * (1.0 if bool(sp.get("spin_end", false)) else ticks)
		return s
	for sp: Dictionary in st:
		match str(sp.get("shape", "circle")):
			"proj":
				s += float(sp["mul"]) * float(int(sp.get("bounce", 0)) + 1) + float((sp.get("catch", {}) as Dictionary).get("mul", 0.0))
			"zone":
				if float(sp.get("tick", 0.0)) > 0.0:
					s += float(sp.get("mul", 0.0)) * floorf(float(sp["time"]) / float(sp["tick"]) + 1e-6)
				s += float((sp.get("end_hit", {}) as Dictionary).get("mul", 0.0))
				var wl: Dictionary = sp.get("wall", {})
				if not wl.is_empty():
					s += float(wl["shatter"]["mul"]) * float(wl.get("n", 3))
			"zig":
				s += float(sp["mul"]) * float(a["zig"]["n"])
			_:
				s += float(sp.get("mul", 0.0))
	return s


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·피해 합) · 갈래 · 무기 · 연출 전 표시 · 빌린 동작 칸 · 처음 칸 · 평타.
func test_sns_table() -> void:
	var d := _data()
	d.weapon_id = "sns"
	var pool := d.skill_pool()
	var paths: Dictionary = d.balance["growth"]["paths"]
	for row: Array in [["hwimori", 1, 24, 0.4, 1.76, 4.13, ""], ["dolpalmae", 3, 15, 6.0, 0.8, 3.75, ""], ["doechigi", 3, 20, 5.0, 0.8, 3.3, ""],
			["milmul", 5, 18, 7.0, 0.76, 2.85, ""], ["barammaki", 7, 22, 6.0, 0.92, 3.45, ""], ["songgot", 10, 26, 8.0, 1.04, 4.43, ""],
			["dadeumi", 13, 30, 10.0, 1.16, 5.7, ""], ["moli", 16, 28, 9.0, 1.08, 4.5, ""],
			["doldam", 15, 30, 12.0, 1.12, 5.4, "sns.seongbyeokjigi/1"], ["bitjang", 45, 36, 16.0, 1.28, 6.75, "sns.seongbyeokjigi/2"],
			["bitgil", 15, 30, 12.0, 4.0, 5.4, "sns.seonbongkkun/1"], ["mulkko", 45, 36, 16.0, 1.28, 6.75, "sns.seonbongkkun/2"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 검과 방패 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.1f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01, "%s: 시간 %.2f" % [id, row[4]])
		near(_sum(a), float(row[5]), 0.011, "%s: 한 적이 다 맞는 합 = 시트" % id)
		check(str(a.get("weapon", "")) == "sns" and not a.has("wip"), "%s: 검과 방패 · 켜짐" % id)
		check(str(a.get("icon_new", "")) != "" and str(a.get("desc", "")) != "", "%s: 새 그림 이름 · 설명" % id)
		check(ActorView.SKILL_CLIPS.has(StringName(id)), "%s: 동작 칸(빌림)" % id)
		if str(row[6]) != "":
			var pid := str(row[6]).get_slice("/", 0)
			var n := int(str(row[6]).get_slice("/", 1))
			check(str(a.get("path", "")) == pid and int(a.get("adv", 0)) == n, "%s: 갈래 %s %d" % [id, pid, n])
			check(str((paths[pid] as Dictionary)["adv%d" % n]) == id, "%s: 갈래 표의 adv%d" % [id, n])
		if a.has("cancel"):
			var last := 0.0
			for sp: Dictionary in a["strikes"]:
				last = maxf(last, float(sp.get("t", 0.0)))
			check(float(a["cancel"]) > last, "%s: 끊기 %.2f > 마지막 판정 %.2f" % [id, a["cancel"], last])
	eq(pool.keys().filter(func(k: String) -> bool: return str(pool[k].get("kind", "")) == "art").size(), 12, "검과 방패 몸·전직 기술 열둘(대검 기술 없음)")
	check(not pool.has("hoeri") and pool.has("jat"), "대검 회리는 없고 E 글자는 함께")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "hwimori", "처음 Q = 성광 연격")
	eq(str(lo["skill_w"]), "dolpalmae", "처음 W = 파쇄 원반")
	var hits: Array = d.section("combo")["hits"]
	eq(hits.size(), 3, "평타 세 타")
	for i in 3:
		near(float(hits[i]["range"]), 2.8, 0.001, "평타 %d타 2.8m" % (i + 1))
		eq(int(hits[i]["arc"]), 110, "평타 %d타 110°" % (i + 1))
	near(float(hits[0]["mul"]) + float(hits[1]["mul"]) + float(hits[2]["mul"]), 1.43 + 1.54 + 2.59, 0.001, "평타 배수 = 시트")


## 받는 판(12-24에 켬): 처음은 대검, 검과 방패와 기술 열둘이 모두 들어 있고 바꿔 쥘 수 있다.
func test_shipped_has_sns() -> void:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	d.class_id = "berserker"
	check(d.kits("berserker").has("gs") and d.kits("berserker").has("sns"), "받는 판: 검과 방패 있음")
	for id: String in IDS:
		check((d.balance["classes"]["berserker"]["arts"] as Dictionary).has(id), "받는 판: %s 있음" % id)
	eq(d.weapon(), "gs", "받는 판: 처음은 대검")
	var w := World.new(d, 1, "test_open")
	w.player.since_fight = 99.0
	eq(w.request_weapon("sns"), "", "받는 판: 검과 방패로 바꿈")


## 열둘 모두 오류 없이 써서 앞의 허수아비를 맞힌다.
func test_every_sns_art_casts() -> void:
	for id: String in IDS:
		var w := _world()
		_form(w, id)
		var foes: Array[Enemy] = []
		for at: Vector2 in [Vector2(3, 0), Vector2(5, 1), Vector2(7, -1), Vector2(9, 0)]:
			foes.append(_dummy(w, w.player.pos + at))
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 5.5)
		var n := _of(evs, &"hit").size()
		check(n > 0, "%s: 써서 맞힘(%d)" % [id, n])
		check(_of(evs, &"skill_strike").size() + _of(evs, &"proj_fire").size() > 0, "%s: 판정이 나감" % id)


# ------------------------------------------------------------------ 막기

## 반격의 섬광: 막으면 7m 칼, 막지 못하면 절반(3.5m). 막은 피해는 85% 줄어듦.
func test_doechigi_block_and_short_blade() -> void:
	var w := _world()
	_form(w, "doechigi")
	var far := _dummy(w, w.player.pos + Vector2(6.0, 0))
	var near_e := _dummy(w, w.player.pos + Vector2(2.5, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.0)
	check(_dmg_to(evs, near_e) > 0.0, "막지 않음: 2.5m 적은 맞음")
	eq(_dmg_to(evs, far), 0.0, "막지 않음: 6m 적은 안 닿음(칼 절반)")
	var w2 := _world()
	_form(w2, "doechigi")
	var far2 := _dummy(w2, w2.player.pos + Vector2(6.0, 0))
	var cmd := _cmd(w2.player.pos + Vector2(6, 0), &"skill_w")
	var evs2 := _run(w2, cmd, 0.1)
	var hp0 := w2.player.hp
	w2.player.take_hit(100.0)
	check(hp0 - w2.player.hp <= 100.0 * 0.15 + 0.01, "막은 피해 85%% 줄어듦 (%.1f)" % (hp0 - w2.player.hp))
	eq(w2.player.guard_hits, 1, "막은 수 1")
	evs2.append_array(_run(w2, cmd, 1.0))
	check(_dmg_to(evs2, far2) > 0.0, "막음: 6m 적도 7m 칼에 맞음")


## 방패 막기는 앞쪽 180°에서 온 공격만: 앞·바로 옆은 막고, 뒤·비스듬한 뒤는 그대로 맞는다. 둘러싼 성벽(진화 a)은 뒤도 막는다.
func test_block_only_from_front() -> void:
	for id: String in ["doechigi", "doldam"]:
		for deg: float in [0.0, 60.0, 89.0, 100.0, 135.0, 180.0, -89.0, -100.0]:
			var w := _world()
			_form(w, id)
			var cmd := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
			cmd.holds[&"skill_w"] = true
			_run(w, cmd, 0.1)
			var hp0 := w.player.hp
			w.player.take_hit(100.0, -1, w.player.pos + Vector2.from_angle(w.player.facing + deg_to_rad(deg)) * 3.0)
			var front := absf(deg) <= 90.0
			eq(w.player.guard_hits, 1 if front else 0, "%s %d° 막음 %s" % [id, int(deg), front])
			if front:
				check(hp0 - w.player.hp <= 15.01, "%s %d° 피해 줄어듦(%.1f)" % [id, int(deg), hp0 - w.player.hp])
			else:
				check(hp0 - w.player.hp > 50.0, "%s %d° 그대로 맞음(%.1f)" % [id, int(deg), hp0 - w.player.hp])
	for br: String in ["a", "a2"]:
		var w2 := _world()
		_evo(w2, "doldam", br)
		var c2 := _cmd(w2.player.pos + Vector2(6, 0), &"skill_w")
		c2.holds[&"skill_w"] = true
		_run(w2, c2, 0.1)
		w2.player.take_hit(100.0, -1, w2.player.pos + Vector2.from_angle(w2.player.facing + PI) * 3.0)
		eq(w2.player.guard_hits, 1, "성벽 진화 %s는 뒤에서 온 것도 막음" % br)


## 실제 적으로: 뒤에 선 적의 공격은 맞고, 앞에 선 적의 공격은 막는다.
func test_block_real_foe_front_and_back() -> void:
	for side: float in [1.0, -1.0]:
		var w := _world()
		_form(w, "doechigi")
		var e := _dummy(w, w.player.pos + Vector2(1.3 * side, 0))
		e.dmg = 40.0
		var cmd := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
		_run(w, cmd, 0.1)
		check(w.player.guarding(), "방패를 세움")
		e.attack_dir = (w.player.pos - e.pos).normalized()
		e.reach = 3.0
		w._resolve_enemy_strike(e)
		eq(w.player.guard_hits, 1 if side > 0.0 else 0, "%s에 선 적" % ("앞" if side > 0.0 else "뒤"))


## 막은 직후 2초 안에 쓰는 몸 기술은 불씨를 다 태워 1.5배, 지나면 보통.
func test_after_block_burns_embers() -> void:
	var w := _world()
	_form(w, "doechigi")
	var cmd := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
	_run(w, cmd, 0.1)
	w.player.take_hit(50.0)
	check(w.player.embers > 0, "막으면 불씨가 참(%d)" % w.player.embers)
	_run(w, _cmd(w.player.pos + Vector2(6, 0)), 0.9)
	for k: StringName in w.player.skill_cd:
		w.player.skill_cd[k] = 0.0
	w.player.rune = w.player.rune_max
	_run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_q"), 0.1)
	eq(w.player.skill_key, &"skill_q", "막은 뒤 Q(성광 연격)")
	near(w.player.burn_k, 1.5, 0.001, "막은 직후: 피해 1.5배")
	eq(w.player.embers, 0, "불씨를 다 태움")
	var w2 := _world()
	_form(w2, "doechigi")
	var c2 := _cmd(w2.player.pos + Vector2(6, 0), &"skill_w")
	_run(w2, c2, 0.1)
	w2.player.take_hit(50.0)
	_run(w2, _cmd(w2.player.pos + Vector2(6, 0)), 2.6)
	for k: StringName in w2.player.skill_cd:
		w2.player.skill_cd[k] = 0.0
	_run(w2, _cmd(w2.player.pos + Vector2(6, 0), &"skill_q"), 0.1)
	near(w2.player.burn_k, 1.0, 0.001, "2초가 지나면 보통")


## 불락의 성벽: 누르고 있는 동안 막고(피해 없음), 막은 만큼 끝의 성벽이 세다(한 번에 +20%).
func test_doldam_holds_and_grows() -> void:
	var dmg := []
	for blocks: int in [0, 3]:
		var w := _world()
		_form(w, "doldam")
		var e := _dummy(w, w.player.pos + Vector2(6.0, 0))
		var cmd := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
		cmd.holds[&"skill_w"] = true
		var evs := _run(w, cmd, 0.5)
		var hp0 := w.player.hp
		for k in blocks:
			w.player.take_hit(80.0)
		eq(w.player.hp, hp0, "막는 동안 피해 없음(%d번)" % blocks)
		evs.append_array(_run(w, cmd, 1.0))
		cmd.holds.clear()
		evs.append_array(_run(w, cmd, 1.6))
		dmg.append(_dmg_to(evs, e))
	check(float(dmg[0]) > 0.0, "막지 않아도 성벽은 나감")
	near(float(dmg[1]) / maxf(float(dmg[0]), 1.0), 1.6, 0.05, "세 번 막으면 끝 성벽 1.6배(6m 적은 끝 성벽만 맞음)")


# ------------------------------------------------------------------ 벽·방패·달리기

## 천벽: 빛의 벽이 적 탄을 막고, 내 공격이 벽에 닿으면 앞으로 쏟아진다(세 번까지).
func test_wall_blocks_shots_and_shatters() -> void:
	var w := _world()
	_form(w, "barammaki")
	var e := _dummy(w, w.player.pos + Vector2(6.0, 0))
	_run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 0.7)
	var walls: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["wall"] as Dictionary).is_empty())
	eq(walls.size(), 1, "벽 하나")
	var hp0 := w.player.hp
	var at: Vector2 = w.player.pos + Vector2(5.0, 0.3)
	w.shots.append({"id": 999, "from": e.id, "kind": "dummy", "pos": at, "prev": at, "vel": Vector2(-14, 0), "r": 0.25, "dmg": 40.0,
		"life": 1.6, "fly": false})
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0)), 0.6)
	eq(w.player.hp, hp0, "벽 뒤에선 탄을 안 맞음")
	check(_of(evs, &"shot_end").any(func(s: Dictionary) -> bool: return str(s["why"]) == "wall"), "탄이 벽에 막힘")
	var c := _cmd(w.player.pos + Vector2(6, 0))
	c.attack_pressed = true
	c.attack_held = true
	var evs2 := _run(w, c, 2.0)
	var sh := _subs(evs2, "wall_shatter")
	check(sh.size() >= 1 and sh.size() <= 3, "평타가 벽에 닿아 쏟아짐(%d번, 셋까지)" % sh.size())
	check(_dmg_to(evs2, e) > 0.0, "쏟아진 조각이 6m 적을 맞힘")


## 파쇄 원반: 적 사이를 튀고, 손으로 돌아와 받는 순간 둘레 충격.
func test_shield_bounces_and_catch() -> void:
	var w := _world()
	_form(w, "dolpalmae")
	for at: Vector2 in [Vector2(4, 0), Vector2(6, 2), Vector2(8, -1), Vector2(2.0, 1.2)]:
		_dummy(w, w.player.pos + at)
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 3.0)
	check(_of(evs, &"proj_bounce").size() >= 2, "튐 %d번" % _of(evs, &"proj_bounce").size())
	check(_of(evs, &"proj_end").any(func(p: Dictionary) -> bool: return bool(p.get("caught", false))), "손으로 돌아옴")
	var ct := _subs(evs, "catch")
	check(ct.size() == 1 and int(ct[0]["hits"]) >= 1, "받는 순간 둘레 충격(2m 적이 맞음)")


## 삼연 돌파: 세 번 꺾어 달려 마디 넷을 남기고, 두 판정이 마디마다 나가며 꺾인 자리에 빠르기 바닥.
func test_mulkko_zigzag() -> void:
	var w := _world()
	_form(w, "mulkko")
	var p0 := w.player.pos
	for at: Vector2 in [Vector2(4, 2), Vector2(12, -2), Vector2(18, 2)]:
		_dummy(w, p0 + at)
	var evs := _run(w, _cmd(p0 + Vector2(20, 0), &"skill_w"), 1.6)
	eq(w.player.zig_pts.size(), 4, "꺾인 자리 넷(마디 셋)")
	var ahead := (w.player.pos - p0).dot(Vector2.RIGHT)
	check(ahead > 15.0, "앞으로 나아감(%.1fm)" % ahead)
	var zs := _of(evs, &"skill_strike").filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "zig")
	eq(zs.size(), 2, "지나며 한 번 · 터지며 한 번")
	check(int(zs[1]["hits"]) >= 2, "터질 때 여럿(%d)" % int(zs[1]["hits"]))
	eq(w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "haste").size(), 3, "빠르기 바닥 셋")


## 삼연 돌파: 겨눈 적이 바로 앞 어느 거리에 있든 맞는다.
func test_mulkko_hits_what_it_aims_at() -> void:
	for d: float in [2.0, 4.5, 7.0, 9.0]:
		var w := _world()
		_form(w, "mulkko")
		var p0 := w.player.pos
		var foe := _dummy(w, p0 + Vector2(d, 0))
		_run(w, _cmd(p0 + Vector2(d, 0), &"skill_w"), 1.6)
		check(foe.hp < foe.hp_max, "%.1fm 앞의 겨눈 적이 맞음" % d)


## 빛길 활강: 4초 동안 커서 쪽으로 빠르게 달리며 부딪힌 적을 띄우고, 끝에 방패를 앞으로 찬다.
func test_bitgil_ride() -> void:
	var w := _world()
	_form(w, "bitgil")
	var p0 := w.player.pos
	_dummy(w, p0 + Vector2(6, 0.8))
	var cmd := _cmd(p0 + Vector2(25, 0), &"skill_w")
	var evs := _run(w, cmd, 1.2)
	var went := (w.player.pos - p0).dot(Vector2.RIGHT)
	check(went > w.player.speed * 1.0 * 1.6, "1.2초에 걷는 것보다 빨리 달림(%.1fm, 걸음 %.1fm/s)" % [went, w.player.speed])
	evs.append_array(_run(w, cmd, 3.6))
	check(_of(evs, &"hit").size() >= 1, "부딪힌 적이 맞음")
	check(_of(evs, &"proj_fire").size() == 1, "끝에 방패를 찬다")


## 빛길 활강(밸런스 스레드 12-23): 스치면 0.6 한 번, 붙어 있으면 같은 적은 0.8초마다 — 4초 내내 붙어도 다섯 번(합 3.0).
func test_bitgil_gap() -> void:
	var w := _world()
	_form(w, "bitgil")
	var p0 := w.player.pos
	var near := _dummy(w, p0 + Vector2(0.8, 0))
	var evs := _run(w, _cmd(p0, &"skill_w"), 4.0)
	var n := 0
	for ev in _of(evs, &"hit"):
		if int(ev["id"]) == near.id:
			n += 1
	check(n >= 1 and n <= 5, "제자리에서 4초 내내 붙어 있어도 다섯 번까지(%d번)" % n)
	var w2 := _world()
	_form(w2, "bitgil")
	var q0 := w2.player.pos
	var row: Array[Enemy] = []
	for k in 4:
		row.append(_dummy(w2, q0 + Vector2(4.0 + 3.0 * k, 0.4)))
	var evs2 := _run(w2, _cmd(q0 + Vector2(28, 0), &"skill_w"), 2.2)
	var hit_ids := {}
	for ev in _of(evs2, &"hit"):
		hit_ids[int(ev["id"])] = int(hit_ids.get(int(ev["id"]), 0)) + 1
	var crossed := 0
	for e in row:
		if hit_ids.has(e.id):
			crossed += 1
	check(crossed >= 3, "줄지어 선 넷을 꿰뚫고 지나가며 맞힘(%d)" % crossed)
	for e in row:
		check(int(hit_ids.get(e.id, 0)) <= 2, "스친 적은 한두 번(%d)" % int(hit_ids.get(e.id, 0)))


## 봉쇄 성채: 성문 여덟이 둘레에 떨어지고, 4초 가둔 뒤 안으로 쓰러지며 크게.
func test_bitjang_cage() -> void:
	var w := _world()
	_form(w, "bitjang")
	var e := _dummy(w, w.player.pos + Vector2(5, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(5, 0), &"skill_w"), 5.6)
	var gates := _of(evs, &"skill_strike").filter(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "gate")
	eq(gates.size(), 8, "성문 여덟")
	check(_of(evs, &"zone_tick").size() >= 7, "가둔 동안 빛줄기(%d)" % _of(evs, &"zone_tick").size())
	check(_subs(evs, "zone_end_hit").size() == 1, "끝에 쓰러지며 한 번")
	check(_dmg_to(evs, e) > 0.0, "안의 적이 맞음")


# ------------------------------------------------------------------ 진화(g1.3.326, 시트 기술_진화 48줄)

## 진화 갈래를 입힘(a·b = 랭크 3, a2·b2 = 랭크 5).
func _evo(w: World, id: String, key: String) -> void:
	_form(w, id)
	var g := w.player.growth
	g.learned[id] = 5 if key.length() == 2 else 3
	g.evo[id] = key.substr(0, 1)
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max
	eq(str(w.player.skills[&"skill_w"].get("evo_name", "")), str(w.data.skill_pool()[id]["evo"][key]["name"]), "%s %s 입힘" % [id, key])


## 검과 방패 진화 48줄·룬 변화 60줄이 시트에서 들어옴(한 대 배 = 시트 배 × 원래 합 ÷ 새 합 ÷ 잰 몫).
func test_evo_rows() -> void:
	var pool := _world().data.skill_pool()
	var n := 0
	var m := 0
	for id: String in IDS:
		var a: Dictionary = pool[id]
		for k: String in ["a", "b", "a2", "b2"]:
			var e: Dictionary = a["evo"][k]
			check(float(e["hit_k"]) > 0.15 and float(e["hit_k"]) < 3.5, "%s %s %s 한 대 배 %.3f" % [id, k, e["name"], e["hit_k"]])
			n += 1
		m += (a["fam"] as Dictionary).size()
	eq(n, 48, "진화 48줄")
	eq(m, 60, "룬 변화 60줄")


## 천벽 a 둘러선 벽: 옆에서 오는 탄도 막는 반원 · b2: 4초 안에 한 번 더 쓰면 벽이 앞으로 넘어지며 사라짐.
func test_evo_wall_arc_and_fall() -> void:
	var w := _world()
	_evo(w, "barammaki", "a")
	var e := _dummy(w, w.player.pos + Vector2(0, 7.0))
	_run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 0.7)
	var hp0 := w.player.hp
	var at: Vector2 = w.player.pos + Vector2(0.5, 6.0)
	w.shots.append({"id": 998, "from": e.id, "kind": "dummy", "pos": at, "prev": at, "vel": Vector2(0, -14), "r": 0.25, "dmg": 40.0,
		"life": 1.6, "fly": false})
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0)), 0.6)
	check(_of(evs, &"shot_end").any(func(s: Dictionary) -> bool: return str(s["why"]) == "wall"), "옆(왼쪽 6m)에서 온 탄도 휜 벽에 막힘")
	eq(w.player.hp, hp0, "맞지 않음")
	var w2 := _world()
	_evo(w2, "barammaki", "b2")
	var f := _dummy(w2, w2.player.pos + Vector2(5.0, 0))
	var c := _cmd(w2.player.pos + Vector2(6, 0), &"skill_w")
	_run(w2, c, 1.2)
	eq(w2.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["wall"] as Dictionary).is_empty()).size(), 2, "두 겹 벽")
	var hp1 := f.hp
	var evs2 := _run(w2, _cmd(w2.player.pos + Vector2(6, 0), &"skill_w"), 1.0)
	check(_of(evs2, &"skill_strike").any(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "wall_fall"), "다시 쓰면 벽이 넘어짐")
	check(f.hp < hp1, "넘어진 벽이 앞의 적을 깔아뭉갬")
	eq(w2.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["wall"] as Dictionary).is_empty()).size(), 0, "넘어진 벽은 사라짐")


## 천벽(g1.3.330): 빛의 벽은 몸도 막음 — 벽 앞에서 나에게 오려는 적이 벽을 넘지 못하고, 벽 옆으로 돌아오면 지나감.
func test_wall_blocks_bodies() -> void:
	var w := _world()
	_form(w, "barammaki")
	var p0 := w.player.pos
	_run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.7)
	var e := _dummy(w, p0 + Vector2(4.0, 0))
	_run(w, _cmd(p0 + Vector2(6, 0)), 0.1)
	e.knock_v = Vector2(-45.0, 0.0)   # 벽 쪽으로 세게 밀려 옴(벽이 없으면 0.8m까지)
	_run(w, _cmd(p0 + Vector2(6, 0)), 0.4)
	check((e.pos - p0).x > 1.8, "벽(1.8m)을 넘어오지 못함(%.2fm)" % (e.pos - p0).x)
	var f := _dummy(w, p0 + Vector2(4.0, 6.0))
	_run(w, _cmd(p0 + Vector2(6, 0)), 0.1)
	f.knock_v = Vector2(-45.0, 0.0)   # 벽 끝(옆 4m) 바깥
	_run(w, _cmd(p0 + Vector2(6, 0)), 0.4)
	check((f.pos - p0).x < 1.8, "벽 옆은 지나감(%.2fm)" % (f.pos - p0).x)


## 파쇄 원반 b 박힌 톱날: 첫 적에 박혀 갈고(proj_grind) 돌아와 받음 · b2 받는 순간 둘레 4.5m 내리찍기.
func test_evo_disc_grind_and_catch() -> void:
	var w := _world()
	_evo(w, "dolpalmae", "b2")
	var e := _dummy(w, w.player.pos + Vector2(5.0, 0))
	var near := _dummy(w, w.player.pos + Vector2(-3.5, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 3.0)
	check(_of(evs, &"proj_hold").size() == 1, "첫 적에 박힘")
	check(_of(evs, &"proj_grind").size() >= 4, "1초 동안 갈아 냄(%d)" % _of(evs, &"proj_grind").size())
	check(_subs(evs, "catch_slam").size() == 1 or _subs(evs, "catch").size() == 1, "돌아와 받음")
	check(_dmg_to(evs, near) > 0.0, "받는 순간 뒤 3.5m 적도 맞음(둘레 4.5m)")
	check(_dmg_to(evs, e) > 0.0, "박힌 적이 맞음")


## 반격의 섬광 a2 거울 방패: 막았을 때만 조각 여섯이 쏟아짐.
func test_evo_mirror_needs_block() -> void:
	for blocked: bool in [false, true]:
		var w := _world()
		_evo(w, "doechigi", "a2")
		_dummy(w, w.player.pos + Vector2(5.0, 0))
		var evs: Array[Dictionary] = []
		var c := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
		for i in int(0.8 / w.dt):
			if blocked and w.player.act == Player.Act.SKILL:
				w.player.guard_hits = maxi(w.player.guard_hits, 1)
			w.step(c)
			c.clear_presses()
			evs.append_array(w.events.drain())
		var shards := _of(evs, &"proj_fire").size()
		if blocked:
			check(shards >= 1, "막으면 조각이 쏟아짐(%d)" % shards)
		else:
			eq(shards, 0, "막지 못하면 조각 없음")


## 성문 돌진 b2: 9m 달린 끝에서 4m 더 뛰어 내리찍음.
func test_evo_gate_hop() -> void:
	var w := _world()
	_evo(w, "milmul", "b2")
	var p0 := w.player.pos
	var evs := _run(w, _cmd(p0 + Vector2(20, 0), &"skill_w"), 1.3)
	var went := (w.player.pos - p0).x
	check(went > 11.5 and went < 14.5, "9m + 4m 나아감(%.1fm)" % went)
	check(_of(evs, &"skill_strike").any(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "gate_slam"), "내리찍기")


## 삼연 돌파 a 다섯 갈래(마디 다섯) · a2 번개의 별(하나 건너 이은 줄) · b 곧은 돌파(한 줄).
func test_evo_zig_five_star_straight() -> void:
	var w := _world()
	_evo(w, "mulkko", "a2")
	w.player.pos = Vector2(-28, 0)   # 시험 지도 끝에 걸리지 않게 왼쪽 끝에서
	var evs := _run(w, _cmd(w.player.pos + Vector2(30, 0), &"skill_w"), 1.7)
	var zs := _of(evs, &"skill_strike").filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "zig")
	check(zs.size() == 2 and (zs[0]["pts"] as Array).size() == 6, "마디 다섯(꺾인 자리 여섯 = %d)" % ((zs[0]["pts"] as Array).size() if zs.size() > 0 else 0))
	var w2 := _world()
	_evo(w2, "mulkko", "b")
	var q0 := w2.player.pos
	_run(w2, _cmd(q0 + Vector2(30, 0), &"skill_w"), 1.0)
	check(absf(w2.player.pos.y - q0.y) < 0.6, "곧은 돌파는 꺾지 않음(옆으로 %.2fm)" % absf(w2.player.pos.y - q0.y))


## 삼연 돌파 번개의 별: 꺾인 자리 사이 안쪽 적이 이은 줄에 맞음(길 자체엔 안 닿는 자리).
func test_evo_zig_star_hits_inside() -> void:
	var dmg := {}
	for key: String in ["a", "a2"]:
		var w := _world()
		_evo(w, "mulkko", key)
		w.player.pos = Vector2(-28, 0)
		var p0 := w.player.pos
		var e := _dummy(w, p0 + Vector2(14.7, 0))   # 둘째 꺾인 자리 가까이(길 마디 둘 사이 골짜기 안)
		dmg[key] = _dmg_to(_run(w, _cmd(p0 + Vector2(30, 0), &"skill_w"), 1.7), e)
	check(float(dmg["a2"]) > float(dmg["a"]), "별 줄이 안쪽 적을 더 벰(a %.0f → a2 %.0f)" % [dmg["a"], dmg["a2"]])


## 빛길 활강 a2 도는 빛길: 고리를 그리면 안이 터짐 · b2 유성 방패: 끝에 4m 뛰어 내리찍음.
func test_evo_ride_loop_and_meteor() -> void:
	var w := _world()
	_evo(w, "bitgil", "a2")
	var e := _dummy(w, w.player.pos + Vector2(0, 5.0))
	var c := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
	var ctr: Vector2 = w.player.pos + Vector2(0, 5.0)
	var evs: Array[Dictionary] = []
	for i in int(4.6 / w.dt):
		var ang := -PI * 0.5 + w.time * 1.9   # 반지름 5m 둘레를 돎(커서를 앞으로 끌고)
		c.cursor = ctr + Vector2.from_angle(ang + 0.6) * 5.0
		w.step(c)
		c.clear_presses()
		evs.append_array(w.events.drain())
	check(_subs(evs, "loop_burst").size() + _of(evs, &"delayed_strike").filter(func(s: Dictionary) -> bool: return str(s.get("sub", "")) == "loop_burst" or str(s.get("look", "")) == "loop_burst").size() >= 1,
		"고리 안이 터짐")
	check(_dmg_to(evs, e) > 0.0, "고리 가운데 적이 맞음")
	var w2 := _world()
	_evo(w2, "bitgil", "b2")
	var p0 := w2.player.pos
	var evs2 := _run(w2, _cmd(p0 + Vector2(40, 0), &"skill_w"), 4.8)
	check(_of(evs2, &"skill_strike").any(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "meteor_shield"), "끝에 방패째 떨어짐")
	eq(_of(evs2, &"proj_fire").size(), 0, "차 올림 대신")


## 백벽 검무 b2: 커서 자리(7m까지)에서 닫힘 · 봉쇄 성채 b2: 안의 적이 더 아픔(어스름).
func test_evo_close_at_cursor_and_dark_cage() -> void:
	var w := _world()
	_evo(w, "moli", "b2")
	var far := _dummy(w, w.player.pos + Vector2(7.0, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(7.0, 0), &"skill_w"), 1.2)
	var cl := _of(evs, &"skill_strike").filter(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "fortress_close")
	check(cl.size() == 1 and ((cl[0]["center"] as Vector2) - far.pos).length() < 1.5, "커서 자리에서 닫힘")
	check(_dmg_to(evs, far) > 0.0, "7m 적이 맞음")
	var w2 := _world()
	_evo(w2, "bitjang", "b2")
	_dummy(w2, w2.player.pos + Vector2(3.0, 0))
	_run(w2, _cmd(w2.player.pos + Vector2(3, 0), &"skill_w"), 1.2)
	var cage: Array = w2.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "cage")
	check(cage.size() == 1 and absf(float(cage[0]["vuln"]) - 0.15) < 1e-4, "어스름(받는 피해 +15%)")


## 천벽 a2 걸어가는 벽(밸런스 12-23): 벽 앞의 적을 함께 밀고 가며 0.5초마다 침 — 3m 적이 벽과 같이 가며 계속 맞음.
## 무거운 몸(정예)에 닿으면 벽이 그 자리에 서서 짓누름(밀지 않음, 벽을 넘어오지도 못함). 벽 제 틱은 제 벽을 쏟지 않음.
func test_evo_walking_wall_carries() -> void:
	var w := _world()
	_evo(w, "barammaki", "a2")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(3.0, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 3.6)
	check((e.pos - p0).x > 8.0, "3m 적이 벽과 함께 밀려 감(%.1fm)" % (e.pos - p0).x)
	var ticks := _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == e.id).size()
	check(ticks >= 6, "가는 동안 계속 맞음(%d번)" % ticks)
	eq(_subs(evs, "wall_shatter").size(), 0, "벽 제 틱으로는 쏟아지지 않음")
	var w2 := _world()
	_evo(w2, "barammaki", "a2")
	var q0 := w2.player.pos
	var big := _dummy(w2, q0 + Vector2(5.0, 0))
	big.rank = "elite"
	var evs2 := _run(w2, _cmd(q0 + Vector2(6, 0), &"skill_w"), 3.6)
	check((big.pos - q0).x < 6.0, "정예는 밀리지 않음(%.1fm)" % (big.pos - q0).x)
	var wall: Array = w2.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["wall"] as Dictionary).is_empty())
	check(wall.size() == 1 and ((wall[0]["pos"] as Vector2) - q0).x < 8.0, "벽이 정예 앞에 섬(다 가면 12m)")
	check(wall.size() == 1 and (big.pos - (wall[0]["pos"] as Vector2)).x > 0.0, "정예가 선 벽을 넘어 들어오지 못함")
	check(_of(evs2, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == big.id).size() >= 5, "선 벽 앞에서 계속 맞음")


## 삼연 돌파 b 곧은 돌파(밸런스 12-23): 몸이 적을 떠밀지 않고 꿰뚫고 지나감 · 처음 부딪힌 적만 세 마디 몫(판정마다 세 번), 뒤의 적은 한 번.
func test_evo_straight_charge_rams_first() -> void:
	var w := _world()
	_evo(w, "mulkko", "b")
	w.player.pos = Vector2(-28, 0)
	var p0 := w.player.pos
	var first := _dummy(w, p0 + Vector2(3.0, 0))
	var second := _dummy(w, p0 + Vector2(12.0, 0.5))
	var evs := _run(w, _cmd(p0 + Vector2(30, 0), &"skill_w"), 1.3)
	check((first.pos - p0).x < 8.0, "첫 적을 몸으로 떠밀고 가지 않음(%.1fm — 밀쳐 내기만)" % (first.pos - p0).x)
	var n1 := _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == first.id).size()
	var n2 := _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == second.id).size()
	eq(n1, 6, "처음 부딪힌 적은 두 판정 × 세 번")
	eq(n2, 2, "뒤의 적은 판정마다 한 번")


## 삼연 돌파 b2 세 문의 처형(밸런스 12-23): 세 문이 끝자리가 아니라 겨눈 자리(커서)로 모여 부딪침.
func test_evo_three_gates_on_aim() -> void:
	var w := _world()
	_evo(w, "mulkko", "b2")
	w.player.pos = Vector2(-28, 0)
	var p0 := w.player.pos
	var foe := _dummy(w, p0 + Vector2(6.0, 0))
	var evs := _run(w, _cmd(foe.pos, &"skill_w"), 1.3)
	var tg := _of(evs, &"skill_strike").filter(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "three_gates")
	check(tg.size() == 1 and ((tg[0]["center"] as Vector2) - (p0 + Vector2(6.0, 0))).length() < 1.0, "겨눈 자리에서 부딪침")
	check(tg.size() == 1 and int(tg[0]["hits"]) == 1, "겨눈 적이 맞음")


## 룬 변화: 삼연 돌파 벼락 문(끝) = 꺾인 자리마다 벼락 · 빛길 활강 타는 길(장판) = 달린 길에 불.
func test_fam_zig_points_and_ride_fire() -> void:
	var w := _world()
	_form(w, "mulkko")
	w.player.growth.mods["mulkko"] = [{"id": "t_bolt", "kind": "rune_mod", "mod": "bolt", "val": 0.22, "lv": 40}]
	w.player.rebuild_skills()
	w.player.pos = Vector2(-28, 0)
	var evs := _run(w, _cmd(w.player.pos + Vector2(30, 0), &"skill_w"), 1.8)
	var drops := _of(evs, &"delayed_strike").filter(func(s: Dictionary) -> bool: return str(s.get("sub", "")).contains("bolt"))
	check(drops.size() >= 3, "꺾인 자리마다 벼락(%d)" % drops.size())
	var w2 := _world()
	_form(w2, "bitgil")
	w2.player.growth.mods["bitgil"] = [{"id": "t_ember", "kind": "rune_mod", "mod": "ember", "val": 0.15, "lv": 40}]
	w2.player.rebuild_skills()
	_run(w2, _cmd(w2.player.pos + Vector2(25, 0), &"skill_w"), 2.0)
	var fires: Array = w2.combat.zones.filter(func(z: Dictionary) -> bool: return bool(z.get("fam_zone", false)))
	check(fires.size() >= 3, "달린 길에 불 자리(%d)" % fires.size())
