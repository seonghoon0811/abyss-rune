extends TestCase
## 양손도끼(파수꾼 셋째 무기, 12-23 — 시트 02 무기_기술 ga.* · 무기_평타 ga.hit1~3 · 무기 ga · redesign/03_ga) 기술 열둘의 규칙.
## 몸 기술 여덟(거신의 원무·절명의 일격·대지 절개·유성 도약·분쇄륜·뒤집힌 대지·산을 쪼개는 자·천둥의 삼박) + 전직 넷
## (벌목꾼 거신의 팔·만군 분쇄, 파암꾼 돌기둥 처형장·심연 개방). 무기 바꾸기 틀(g1.3.322) 위에서 kits.ga로 쥔다.
## 새 규칙: 불씨가 많을수록 찍는 자리가 넓어짐(kits.ga.ember_area) · 쓰러진 적이 두 쪽으로 갈라져 날아감(kill_split) ·
## 박자 맞춰 다시 누르기(beat) · 맞힌 만큼 커지는 다음 휘두름(grow_hit) · 깨지며 이어 무너지는 돌기둥(zone.posts) ·
## 긴 틈 장판과 떨어져 사라짐(zone.length · fall).
## 연출 전: 도끼 모델·동작·이펙트·소리가 없어 대검 것을 빌린다 → wip로 받는 판에서 빠짐. 판정·수치만 잰다.

const IDS := ["baramgaebi", "jangjak", "gorang", "seongkeum", "maetdol", "geuruteogi", "byeorang", "ure", "areumdeuri", "supgil",
	"neodeol", "goljjagi"]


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
	w.set_weapon("ga")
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


func _strikes(evs: Array[Dictionary]) -> Array[Dictionary]:
	return _of(evs, &"skill_strike")


func _dmg_to(evs: Array[Dictionary], e: Enemy) -> float:
	var s := 0.0
	for ev in _of(evs, &"hit"):
		if int(ev["id"]) == e.id:
			s += float(ev["dmg"])
	return s


func _hits_on(evs: Array[Dictionary], e: Enemy) -> int:
	return _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == e.id).size()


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


## 한 적이 다 맞는 합(이 무기에서 쓰는 모양만 — evo_import.strike_sum과 같게).
func _sum(a: Dictionary) -> float:
	var s := 0.0
	for sp: Dictionary in a["strikes"]:
		match str(sp.get("shape", "circle")):
			"proj":
				s += float(sp["mul"]) + float(sp.get("back_mul", sp["mul"])) * (1.0 if bool(sp.get("back", false)) else 0.0)
				var hd: Dictionary = sp.get("hold", {})
				if not hd.is_empty():
					s += float(hd["mul"]) * floorf(float(hd["t"]) / float(hd["tick"]) + 1e-6)
			"zone":
				if float(sp.get("tick", 0.0)) > 0.0:
					s += float(sp.get("mul", 0.0)) * floorf(float(sp["time"]) / float(sp["tick"]) + 1e-6)
				s += float((sp.get("end_hit", {}) as Dictionary).get("mul", 0.0))
				var ps: Dictionary = sp.get("posts", {})
				if not ps.is_empty():
					s += float(ps["shatter"]["mul"]) * float((ps["pts"] as Array).size())
			_:
				s += float(sp.get("mul", 0.0))
	return s


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·피해 합) · 갈래 · 무기 · 연출 전 표시 · 빌린 동작 칸 · 처음 칸 · 평타 · 무기 칸.
func test_ga_table() -> void:
	var d := _data()
	d.weapon_id = "ga"
	var pool := d.skill_pool()
	var paths: Dictionary = d.balance["growth"]["paths"]
	for row: Array in [["baramgaebi", 1, 24, 0.4, 2.59, 6.88, ""], ["jangjak", 3, 15, 6.0, 1.18, 6.25, ""], ["gorang", 3, 20, 5.0, 1.18, 5.5, ""],
			["seongkeum", 5, 18, 7.0, 1.12, 4.75, ""], ["maetdol", 7, 22, 6.0, 1.35, 5.75, ""], ["geuruteogi", 10, 26, 8.0, 1.53, 7.38, ""],
			["byeorang", 13, 30, 10.0, 1.71, 9.5, ""], ["ure", 16, 28, 9.0, 1.59, 7.5, ""],
			["areumdeuri", 15, 30, 12.0, 1.65, 9.0, "ga.beolmokkkun/1"], ["supgil", 45, 36, 16.0, 1.88, 11.25, "ga.beolmokkkun/2"],
			["neodeol", 15, 30, 12.0, 1.65, 9.0, "ga.paamkkun/1"], ["goljjagi", 45, 36, 16.0, 1.88, 11.25, "ga.paamkkun/2"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 양손도끼 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.1f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01, "%s: 시간 %.2f" % [id, row[4]])
		near(_sum(a), float(row[5]), 0.011, "%s: 한 적이 다 맞는 합 = 시트" % id)
		check(str(a.get("weapon", "")) == "ga" and bool(a.get("wip", false)), "%s: 양손도끼 · 연출 전(wip)" % id)
		check(str(a.get("icon_new", "")) != "" and str(a.get("desc", "")) != "", "%s: 새 그림 이름 · 설명" % id)
		check(ActorView.SKILL_CLIPS.has(StringName(id)), "%s: 동작 칸(빌림)" % id)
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
	eq(str(pool["seongkeum"]["rune"]), "별내림", "유성 도약 글자 = 별내림(살별과 겹쳐 바꿈)")
	eq(pool.keys().filter(func(k: String) -> bool: return str(pool[k].get("kind", "")) == "art").size(), 12, "양손도끼 몸·전직 기술 열둘")
	check(not pool.has("hoeri") and not pool.has("hwimori") and pool.has("jat"), "대검·검과 방패 기술은 없고 E 글자는 함께")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "baramgaebi", "처음 Q = 거신의 원무")
	eq(str(lo["skill_w"]), "jangjak", "처음 W = 절명의 일격")
	var hits: Array = d.section("combo")["hits"]
	eq(hits.size(), 3, "평타 세 타")
	for i in 3:
		near(float(hits[i]["range"]), 3.6, 0.001, "평타 %d타 3.6m" % (i + 1))
		eq(int(hits[i]["arc"]), 140, "평타 %d타 140°" % (i + 1))
	near(float(hits[0]["mul"]) + float(hits[1]["mul"]) + float(hits[2]["mul"]), 2.38 + 2.56 + 4.31, 0.001, "평타 배수 = 시트")
	near(float(hits[2]["knock"]), 1.5, 0.001, "3타 밀침 1.5m")
	var kit := d.kit()
	near(float(kit.get("speed_k", 1.0)), 0.95, 0.001, "걷는 빠르기 0.95배(시트 무기)")
	check(float((kit.get("ember_area", {}) as Dictionary).get("k", 0.0)) > 0.0, "불씨만큼 넓어짐 칸")


## 받는 판(wip 꺼짐): 양손도끼 무기·기술이 없다.
func test_shipped_has_no_ga() -> void:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	check(d.kits("berserker").has("gs") and not d.kits("berserker").has("ga"), "받는 판: 양손도끼 없음")
	for id: String in IDS:
		check(not (d.balance["classes"]["berserker"]["arts"] as Dictionary).has(id), "받는 판: %s 없음" % id)
	d.class_id = "berserker"
	var w := World.new(d, 1, "test_open")
	w.player.since_fight = 99.0
	eq(w.request_weapon("ga"), "없는 무기", "받는 판: 양손도끼로 못 바꿈")


## 열둘 모두 오류 없이 써서 앞의 허수아비를 맞힌다.
func test_every_ga_art_casts() -> void:
	for id: String in IDS:
		var w := _world()
		_form(w, id)
		for at: Vector2 in [Vector2(3, 0), Vector2(5, 1), Vector2(7, -1), Vector2(9, 0)]:
			_dummy(w, w.player.pos + at)
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 5.5)
		var n := _of(evs, &"hit").size()
		check(n > 0, "%s: 써서 맞힘(%d)" % [id, n])
		check(_strikes(evs).size() + _of(evs, &"proj_fire").size() > 0, "%s: 판정이 나감" % id)


# ------------------------------------------------------------------ 무기 장치

## 불씨가 많을수록 찍는 자리가 넓어진다: 불씨 다섯이면 거신의 원무 첫 고리 3.5m → 4.55m(+30%), 4.6m 적이 그때만 맞음.
## 대검은 이 칸 대신 가진 불씨마다 칼끝이 embers.reach만큼 길어진다(직업 장치, g1.3.506).
func test_embers_widen_strikes() -> void:
	var r := {}
	for em: int in [0, 5]:
		var w := _world()
		_form(w, "baramgaebi")
		var e := _dummy(w, w.player.pos + Vector2(4.6, 0))
		w.player.embers = em
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 0.5)
		var st := _strikes(evs)
		check(st.size() == 1, "불씨 %d: 첫 고리 하나" % em)
		r[em] = [float(st[0]["radius"]) if st.size() > 0 else 0.0, _dmg_to(evs, e)]
	near(float(r[0][0]), 3.5, 0.01, "불씨 0: 3.5m")
	near(float(r[5][0]), 3.5 * 1.3, 0.01, "불씨 5: 4.55m")
	eq(float(r[0][1]), 0.0, "불씨 0: 4.6m 적은 안 닿음")
	check(float(r[5][1]) > 0.0, "불씨 5: 4.6m 적이 맞음")
	var d := default_data()
	d.class_id = "berserker"
	var gw := World.new(d, 1, "test_open")
	gw.player.embers = 5
	gw.player.rune = gw.player.rune_max
	gw.player.since_fight = 99.0
	_run(gw, _cmd(gw.player.pos + Vector2(6, 0), &"skill_q"), 0.1)
	near(gw.player.area_k, 1.0 + 5.0 * float(d.section("embers")["reach"]), 0.0001, "대검: 불씨 다섯만큼 넓어짐")


# ------------------------------------------------------------------ 기술마다

## 거신의 원무: 세 고리가 3.5 → 4.75 → 6m로 넓어지고 끝에 7m 바위가 쏟아짐. 걸으며 돈다.
func test_baramgaebi_rings_grow() -> void:
	var w := _world()
	_form(w, "baramgaebi")
	_dummy(w, w.player.pos + Vector2(3, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 2.7)
	var rs: Array = _strikes(evs).map(func(s: Dictionary) -> float: return float(s["radius"]))
	eq(rs.size(), 4, "고리 셋 + 쏟아짐")
	check(rs.size() == 4 and rs[0] < rs[1] and rs[1] < rs[2] and rs[2] < rs[3], "바퀴마다 넓어짐 %s" % str(rs))
	check(w.player.skills[&"skill_w"].has("walk_k"), "돌며 걸음")


## 절명의 일격: 쓰러뜨린 적은 두 쪽으로 갈라져 맞은 쪽으로 날아가 뒤의 적을 맞힘. 안 쓰러지면 갈라지지 않음.
func test_jangjak_split_corpse() -> void:
	for kill: bool in [true, false]:
		var w := _world()
		_form(w, "jangjak")
		var p := w.player.pos
		var weak := _dummy(w, p + Vector2(2.6, 0.9), 1.0 if kill else 50000.0)
		var back := _dummy(w, p + Vector2(4.6, 3.6))
		var evs := _run(w, _cmd(p + Vector2(6, 0), &"skill_w"), 1.4)
		var sp := _subs(evs, "kill_split")
		if kill:
			check(weak.hp <= 0.0, "약한 적이 쓰러짐")
			eq(sp.size(), 2, "두 쪽")
			check(_dmg_to(evs, back) > 0.0, "갈라진 조각이 뒤의 적을 맞힘(일격·충격 줄 밖)")
		else:
			eq(sp.size(), 0, "안 쓰러지면 갈라지지 않음")
			eq(_dmg_to(evs, back), 0.0, "뒤의 적은 안 맞음")


## 대지 절개: 11m 달려 골을 내고, 지나온 골 전체에서 녹은 바위가 솟아 한 번 더 침.
func test_gorang_furrow_erupts() -> void:
	var w := _world()
	_form(w, "gorang")
	var p0 := w.player.pos
	var on_path := _dummy(w, p0 + Vector2(5.0, 1.0))
	var evs := _run(w, _cmd(p0 + Vector2(12, 0), &"skill_w"), 1.3)
	check(w.player.pos.distance_to(p0) > 9.0, "11m 가까이 달림(%.1f)" % w.player.pos.distance_to(p0))
	var paths := _strikes(evs).filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "path")
	eq(paths.size(), 2, "골 + 솟음")
	eq(_hits_on(evs, on_path), 2, "지나온 길의 적은 골·솟음에 두 번")


## 유성 도약: 커서 쪽으로 떨어지고, 곧바로 한 번 더 튀어 더 넓게 내리꽂힘.
func test_seongkeum_two_falls() -> void:
	var w := _world()
	_form(w, "seongkeum")
	var p0 := w.player.pos
	_dummy(w, p0 + Vector2(6.5, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.2)
	var st := _strikes(evs)
	eq(st.size(), 2, "두 번 내리꽂힘")
	if st.size() == 2:
		check(float(st[1]["radius"]) > float(st[0]["radius"]), "두 번째가 더 넓음")
		check((st[1]["pos"] as Vector2).x > (st[0]["pos"] as Vector2).x + 1.0, "튀어 앞으로 나감")
	check(w.player.pos.distance_to(p0) > 6.5, "6m 도약 + 튀어 오름(%.1f)" % w.player.pos.distance_to(p0))


## 분쇄륜: 커서 자리까지 가서 1초 갈아 내고(갈림 넷 이상) 돌아오며 다시 벰.
func test_maetdol_grind_and_return() -> void:
	var w := _world()
	_form(w, "maetdol")
	var e := _dummy(w, w.player.pos + Vector2(8, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(8, 0), &"skill_w"), 3.5)
	check(_of(evs, &"proj_hold").size() == 1, "끝에서 머묾")
	check(_of(evs, &"proj_grind").size() >= 4, "1초 갈아 냄(%d)" % _of(evs, &"proj_grind").size())
	check(_of(evs, &"proj_turn").size() == 1, "돌아옴")
	check(_hits_on(evs, e) >= 6, "나가며·갈며·돌아오며 맞음(%d)" % _hits_on(evs, e))


## 뒤집힌 대지: 앞 7m를 띄운 뒤 땅덩이째 후려 멀리 날림.
func test_geuruteogi_lift_then_smash() -> void:
	var w := _world()
	_form(w, "geuruteogi")
	var e := _dummy(w, w.player.pos + Vector2(4, 0))
	var x0 := e.pos.x
	var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.6)
	eq(_hits_on(evs, e), 2, "띄움 + 후려침")
	check(_of(evs, &"hit").any(func(h: Dictionary) -> bool: return int(h["id"]) == e.id and float(h.get("launch", 0.0)) > 0.0), "첫 번에 뜸")
	check(e.pos.x - x0 > 2.0, "후려쳐 날아감(%.1fm)" % (e.pos.x - x0))


## 산을 쪼개는 자: 12m 갈라짐 뒤 3·6·9·12m에 봉우리 넷이 차례로 솟음.
func test_byeorang_peaks_rise() -> void:
	var w := _world()
	_form(w, "byeorang")
	var p0 := w.player.pos
	var far := _dummy(w, p0 + Vector2(13.0, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.8)
	var st := _strikes(evs)
	eq(st.size(), 5, "갈라짐 + 봉우리 넷")
	var xs: Array = []
	for s: Dictionary in st.slice(1):
		xs.append(snappedf((s["center"] as Vector2).x - p0.x, 0.1))
	check(xs.size() == 4 and xs[0] < xs[1] and xs[1] < xs[2] and xs[2] < xs[3], "봉우리가 앞으로 차례로 %s" % str(xs))
	check(_hits_on(evs, far) >= 1, "13m 적도 끝 봉우리에 맞음")


## 천둥의 삼박: 박자(0.95~1.3초)에 다시 누르면 셋째가 1.3배. 너무 일찍 누르면 놓쳐 박자에 눌러도 그대로.
func test_ure_beat() -> void:
	var dmg := {}
	for how: String in ["none", "beat", "early"]:
		var w := _world()
		_form(w, "ure")
		var e := _dummy(w, w.player.pos + Vector2(3, 0))
		var c := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
		var evs: Array[Dictionary] = []
		for i in int(1.6 / w.dt):
			var tt := float(i) * w.dt
			if how == "early" and absf(tt - 0.5) < w.dt * 0.5:
				c.presses[&"skill_w"] = true
			if how != "none" and absf(tt - 1.1) < w.dt * 0.5:
				c.presses[&"skill_w"] = true
			w.step(c)
			c.clear_presses()
			evs.append_array(w.events.drain())
		var hs := _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == e.id)
		check(hs.size() == 3, "%s: 세 번" % how)
		dmg[how] = float(hs[2]["dmg"]) if hs.size() == 3 else 0.0
		eq(w.player.beat_ok, how == "beat", "%s: 박자 맞음 표시" % how)
	near(dmg["beat"] / dmg["none"], 1.3, 0.01, "박자에 누르면 셋째 1.3배")
	near(dmg["early"] / dmg["none"], 1.0, 0.01, "일찍 누르면 놓침")


## 거신의 팔: 맞힌 적이 많을수록 다음 휘두름이 커짐(하나마다 +4%, 최대 +40%).
func test_areumdeuri_grows_with_hits() -> void:
	var rr := {}
	for n: int in [1, 12]:
		var w := _world()
		_form(w, "areumdeuri")
		for k in n:
			_dummy(w, w.player.pos + Vector2(2.0, 0).rotated(TAU * float(k) / float(n)))
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.5)
		var st := _strikes(evs)
		eq(st.size(), 3, "%d적: 세 휘두름" % n)
		rr[n] = float(st[2]["radius"]) if st.size() == 3 else 0.0
	check(rr[12] > rr[1] * 1.2, "많이 맞힐수록 마지막 휘두름이 큼(%.1f · %.1f)" % [rr[1], rr[12]])
	check(rr[12] <= 9.0 * 1.4 + 0.01, "최대 +40%")


## 만군 분쇄: 14m를 나아가며 좌우 넷을 후리고 마지막에 앞을 내리찍음.
func test_supgil_march() -> void:
	var w := _world()
	_form(w, "supgil")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(10, 0))
	var evs := _run(w, _cmd(p0 + Vector2(14, 0), &"skill_w"), 2.0)
	check(w.player.pos.distance_to(p0) > 12.0, "14m 가까이 나아감(%.1f)" % w.player.pos.distance_to(p0))
	eq(_strikes(evs).filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "cone").size(), 4, "후림 넷")
	check(_hits_on(evs, e) >= 2, "가는 길의 적이 여러 번 맞음(%d)" % _hits_on(evs, e))


## 돌기둥 처형장: 앞 8m에 기둥 일곱. 평타가 한 기둥에 닿으면 깨지며 뒤로 산탄, 옆 기둥이 이어 깨져 일곱 모두 무너짐.
func test_neodeol_pillars_chain() -> void:
	var w := _world()
	_form(w, "neodeol")
	var p0 := w.player.pos
	var behind := _dummy(w, p0 + Vector2(10.5, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.7)
	var zs: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["posts"] as Dictionary).is_empty())
	eq(zs.size(), 1, "돌기둥 장판 하나")
	if zs.size() != 1:
		return
	eq(w.combat.posts_up(zs[0]).size(), 7, "기둥 일곱이 섬")
	eq(_strikes(evs).filter(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "pillar_rise").size(), 7, "솟으며 꿰는 판정 일곱")
	eq(_subs(evs, "post_shatter").size(), 0, "기술 자신은 기둥을 깨지 않음")
	w.player.pos = p0 + Vector2(0.6, 0)
	var c := _cmd(p0 + Vector2(3, 0))
	c.attack_pressed = true
	c.attack_held = true
	var evs2 := _run(w, c, 1.2)
	eq(_subs(evs2, "post_shatter").size(), 7, "한 기둥을 치면 일곱 모두 이어 깨짐")
	eq(w.combat.posts_up(zs[0]).size(), 0, "선 기둥 없음")
	check(_dmg_to(evs2, behind) > 0.0, "뒤로 쏟아진 산탄이 10.5m 적을 맞힘")


## 심연 개방: 폭 6m 줄 16m 틈 — 줄 안 12m 적은 틱마다 맞고 느려짐, 옆으로 4m 비낀 적은 안 맞음. 생명 15% 아래 보통 적은
## 떨어져 사라지고, 정예는 떨어지지 않음. 닫히며 한 번 더 씹음.
func test_goljjagi_rift() -> void:
	var w := _world()
	_form(w, "goljjagi")
	var p0 := w.player.pos
	var inside := _dummy(w, p0 + Vector2(12, 0))
	var aside := _dummy(w, p0 + Vector2(12, 4.5))
	var weak := _dummy(w, p0 + Vector2(6, 1.0))
	var elite := _dummy(w, p0 + Vector2(8, -1.0))
	elite.rank = "elite"
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.65)
	weak.hp = weak.hp_max * 0.1
	elite.hp = elite.hp_max * 0.1
	evs.append_array(_run(w, _cmd(p0 + Vector2(6, 0)), 5.4))
	check(_hits_on(evs, inside) >= 10, "틈 안 12m: 열림 + 틱 + 닫힘(%d)" % _hits_on(evs, inside))
	eq(_hits_on(evs, aside), 0, "옆으로 비낀 적은 안 맞음")
	check(_of(evs, &"fall").any(func(f: Dictionary) -> bool: return int(f["id"]) == weak.id), "약한 보통 적은 떨어짐")
	check(not _of(evs, &"fall").any(func(f: Dictionary) -> bool: return int(f["id"]) == elite.id), "정예는 안 떨어짐")
	eq(_subs(evs, "rift_close").size(), 1, "닫히며 씹음")


# ------------------------------------------------------------------ 진화·룬 변화(g1.3.328)

## 진화 갈래를 입힘(a·b = 랭크 3, a2·b2 = 랭크 5).
func _evo(w: World, id: String, key: String) -> void:
	_form(w, id)
	var g := w.player.growth
	g.learned[id] = 5 if key.length() == 2 else 3
	g.evo[id] = key.substr(0, 1)
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max
	eq(str(w.player.skills[&"skill_w"].get("evo_name", "")), str(w.data.skill_pool()[id]["evo"][key]["name"]), "%s %s 입힘" % [id, key])


## 양손도끼 진화 48줄·룬 변화 60줄이 시트에서 들어옴(한 대 배 = 시트 배 × 원래 합 ÷ 새 합 ÷ 잰 몫).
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


## 불씨 넓이 상한: 진화로 1.1배 넓힌 거신의 원무 a에 불씨 열이면 1.6 ÷ 1.1까지만(끝값 1.6배).
## 진화 없이 불씨 열이면 1 + 0.06 × 10 = 1.6배 그대로.
func test_ember_area_cap_with_evo() -> void:
	var w := _world()
	_evo(w, "baramgaebi", "a")
	w.player.embers = 10
	_run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 0.1)
	near(w.player.area_k * 1.1, 1.6, 0.001, "진화 1.1배 × 불씨 = 1.6배까지")
	var w2 := _world()
	_form(w2, "baramgaebi")
	w2.player.embers = 10
	_run(w2, _cmd(w2.player.pos + Vector2(6, 0), &"skill_w"), 0.1)
	near(w2.player.area_k, 1.6, 0.001, "진화 없음: 불씨 열 = 1.6배")


## 연달아 뛰는 별(유성 도약 a): 두 번 튀어(1.5m씩) 세 번 떨어짐 · 별이 지난 길(a2): 뛴 자리부터 내린 자리까지 잇는 띠.
## 무거운 별(b): 한 번만 떨어지고 튀지 않음 · 운석(b2): 1초 넘게 하늘에 있다가(맞지 않음) 떨어짐.
func test_evo_star_falls() -> void:
	var w := _world()
	_evo(w, "seongkeum", "a2")
	var p0 := w.player.pos
	_dummy(w, p0 + Vector2(8, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.6)
	var circles := _strikes(evs).filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "circle")
	eq(circles.size(), 3, "세 번 떨어짐")
	check(w.player.pos.distance_to(p0) > 8.5, "6m 뛰고 1.5m씩 두 번 더(%.1f)" % w.player.pos.distance_to(p0))
	var path := _strikes(evs).filter(func(s: Dictionary) -> bool: return str(s["shape"]) == "path")
	eq(path.size(), 1, "지난 길 띠 하나")
	if path.size() == 1:
		check((path[0]["from"] as Vector2).distance_to(p0) < 0.5, "띠는 뛴 자리에서 시작")
	var wb := _world()
	_evo(wb, "seongkeum", "b")
	var pb := wb.player.pos
	var evb := _run(wb, _cmd(pb + Vector2(6, 0), &"skill_w"), 1.0)
	eq(_strikes(evb).size(), 1, "무거운 별: 한 번")
	near(wb.player.pos.distance_to(pb), 6.0, 0.4, "튀지 않음")
	var wm := _world()
	_evo(wm, "seongkeum", "b2")
	var foe := _dummy(wm, wm.player.pos + Vector2(6, 0))
	var evm := _run(wm, _cmd(wm.player.pos + Vector2(6, 0), &"skill_w"), 1.0)
	eq(_strikes(evm).size(), 0, "운석: 1초 동안 아직 안 떨어짐")
	check(wm.player.iframe_t > 0.0, "하늘에 있는 동안 맞지 않음")
	evm.append_array(_run(wm, _cmd(wm.player.pos), 0.6))
	check(_hits_on(evm, foe) >= 1, "떨어지며 맞힘")


## 녹은 강(대지 절개 a2): 달려온 11m 길 위에 긴 불 장판 4초 — 출발점부터 끝까지, 길에서 9m 비낀 적은 안 탐(옆 가지 밖).
func test_evo_furrow_river() -> void:
	var w := _world()
	_evo(w, "gorang", "a2")
	var p0 := w.player.pos
	var on := _dummy(w, p0 + Vector2(3, 0.5))
	var off := _dummy(w, p0 + Vector2(6.5, 9.0))
	var evs := _run(w, _cmd(p0 + Vector2(11, 0), &"skill_w"), 1.0)
	var zs: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "magma")
	eq(zs.size(), 1, "녹은 강 하나")
	if zs.size() == 1:
		check((zs[0]["pos"] as Vector2).distance_to(p0) < 0.5, "출발점에서")
		check(float(zs[0]["length"]) > 9.0, "달린 길 길이(%.1f)" % float(zs[0]["length"]))
	var before := _hits_on(evs, on)
	evs.append_array(_run(w, _cmd(w.player.pos), 3.0))
	check(_hits_on(evs, on) >= before + 4, "길 위 적은 0.5초마다(%d → %d)" % [before, _hits_on(evs, on)])
	eq(_hits_on(evs, off), 0, "옆 9m 적은 안 맞음")


## 움켜쥔 팔(거신의 팔 b): 크기는 그대로, 맞힌 적이 많을수록 다음 휘두름의 피해가 커짐(하나마다 +8%, 최대 +60%).
func test_evo_grip_grows_damage() -> void:
	var r := {}
	for n: int in [1, 9]:
		var w := _world()
		_evo(w, "areumdeuri", "b")
		var front := _dummy(w, w.player.pos + Vector2(2.0, 0))
		for k in n - 1:
			_dummy(w, w.player.pos + Vector2(2.6, 0).rotated(deg_to_rad(-40.0 + 80.0 * float(k) / maxf(float(n - 2), 1.0))))
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.5)
		var hs := _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return int(h["id"]) == front.id)
		eq(hs.size(), 3, "%d적: 세 번 맞음" % n)
		r[n] = [float(hs[2]["dmg"]) / float(hs[0]["dmg"]) if hs.size() == 3 else 0.0, float(_strikes(evs)[2]["radius"])]
	check(float(r[9][0]) > float(r[1][0]) * 1.3, "많이 맞힐수록 셋째가 셈(%.2f · %.2f)" % [r[1][0], r[9][0]])
	near(float(r[9][1]), 9.0, 0.01, "크기는 그대로 9m")


## 남은 팔(거신의 팔 a2): 4초 동안 평타를 휘두를 때마다 거신의 팔이 7m 140°로 함께 휩쓺 — 평타가 닿지 않는 6m 적이 맞음.
## 4초가 지나면 그침.
func test_evo_arm_echoes_combo() -> void:
	var w := _world()
	_evo(w, "areumdeuri", "a2")
	var p0 := w.player.pos
	var far := _dummy(w, p0 + Vector2(6.0, 0))
	_run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.9)
	var c := _cmd(p0 + Vector2(6, 0))
	c.attack_pressed = true
	c.attack_held = true
	w.player.pos = p0
	var hp0 := far.hp
	var evs := _run(w, c, 1.5)
	check(_subs(evs, "arm_echo").size() >= 1, "평타마다 팔이 함께(%d)" % _subs(evs, "arm_echo").size())
	check(far.hp < hp0, "6m 적이 팔에 맞음")
	_run(w, _cmd(w.player.pos), 3.0)
	var evs2 := _run(w, c, 1.5)
	eq(_subs(evs2, "arm_echo").size(), 0, "4초 뒤엔 그침")


## 한 봉우리(산을 쪼개는 자 b): 0.7초부터 누르고 있으면 1초까지 모아 +60% — 안 모은 쓰기보다 셈.
func test_evo_one_peak_charge() -> void:
	var dmg := {}
	for hold: bool in [false, true]:
		var w := _world()
		_evo(w, "byeorang", "b")
		var e := _dummy(w, w.player.pos + Vector2(6, 0))
		var c := _cmd(w.player.pos + Vector2(8, 0), &"skill_w")
		var evs: Array[Dictionary] = []
		for i in int(3.0 / w.dt):
			if hold:
				c.holds[&"skill_w"] = true
			w.step(c)
			c.clear_presses()
			evs.append_array(w.events.drain())
		dmg[hold] = _dmg_to(evs, e)
	near(dmg[true] / dmg[false], 1.6, 0.02, "끝까지 모으면 1.6배")


## 기둥 숲(돌기둥 처형장 a) 열둘 · 단단한 기둥(b) 셋, 깨짐이 더 셈 · 돌관(b2): 커서 자리 적을 둘러 닫힘.
func test_evo_pillar_counts_and_coffin() -> void:
	var n := {}
	for k: String in ["a", "b"]:
		var w := _world()
		_evo(w, "neodeol", k)
		_run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 1.2)
		var zs: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return not (z["posts"] as Dictionary).is_empty())
		n[k] = w.combat.posts_up(zs[0]).size() if zs.size() == 1 else 0
	eq(n["a"], 12, "기둥 숲: 열둘")
	eq(n["b"], 3, "단단한 기둥: 셋")
	var w2 := _world()
	_evo(w2, "neodeol", "b2")
	var aimed := _dummy(w2, w2.player.pos + Vector2(7.5, 3.0))
	var evs := _run(w2, _cmd(aimed.pos, &"skill_w"), 1.2)
	check(_strikes(evs).any(func(s: Dictionary) -> bool: return str(s.get("look", "")) == "stone_coffin" and int(s["hits"]) > 0),
		"커서 자리 적에 돌관")


## 심연의 숨(심연 개방 b2): 닫히기 앞서(5.3초) 틈 위로 빛기둥 — 틈 안 적이 맞음, 옆 적은 안 맞음.
func test_evo_abyss_breath() -> void:
	var w := _world()
	_evo(w, "goljjagi", "b2")
	var p0 := w.player.pos
	var inside := _dummy(w, p0 + Vector2(10, 0))
	var aside := _dummy(w, p0 + Vector2(10, 4.0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 6.0)
	var br := _subs(evs, "abyss_breath")
	eq(br.size(), 1, "빛기둥 한 번")
	check(br.size() == 1 and int(br[0]["hits"]) >= 1, "틈 안 적이 맞음")
	eq(_hits_on(evs, aside), 0, "옆 4m 적은 안 맞음")
	check(_hits_on(evs, inside) > 5, "틈 안 적은 열림·틱·빛기둥·닫힘")


## 틈에 떨어진 적도 보통으로 쓰러진 적과 같이 경험치·룬 조각·빛·떨어뜨림을 준다(쓰러짐 처리 그대로).
func test_fall_gives_rewards() -> void:
	var w := _world()
	_form(w, "goljjagi")
	var p0 := w.player.pos
	var weak := _dummy(w, p0 + Vector2(6, 0.5))
	weak.exp_value = 10
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.65)
	weak.hp = weak.hp_max * 0.1
	var xp0 := w.player.growth.xp
	var lv0 := w.player.growth.level
	evs.append_array(_run(w, _cmd(p0 + Vector2(6, 0)), 1.0))
	check(_of(evs, &"fall").any(func(f: Dictionary) -> bool: return int(f["id"]) == weak.id), "떨어짐")
	check(_of(evs, &"enemy_died").any(func(f: Dictionary) -> bool: return int(f["id"]) == weak.id), "쓰러짐으로 셈")
	check(w.player.growth.xp > xp0 or w.player.growth.level > lv0, "경험치를 받음")
	eq(w.kills, 1, "처치 수에 듦")
