extends TestCase
## 활 전직 기술 넷(g1.3.297, 시트 02 무기_기술·기술_동작 59~62행 · 기술 다시 짬 redesign/05_bow):
## 별잡이 샛별 저격(15)·하늘을 매는 시위(45), 빗발꾼 광휘의 비(15)·멸망의 화살비(45). 동작·이펙트·소리는 빌려 씀(연출 전) — 판정·수치만 잰다.


func _data(cid := "hunter") -> GameData:
	var d := default_data()
	d.class_id = cid
	return d


func _world() -> World:
	var w := World.new(_data(), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	w.player.crit = 0.0
	w.auto_on = false   # 자동 기술(검기 파동 등)이 맞힌 수를 흐리지 않게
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
			e["_f"] = i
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


func _hits(evs: Array[Dictionary], e: Enemy) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in evs:
		if ev["kind"] == &"hit" and int(ev.get("id", -1)) == e.id:
			out.append(ev)
	return out


func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 40}


## W에 끼우고 진화(a·b 랭크 3, a2·b2 랭크 5)·돌 — 레벨·갈래는 그 기술이 열리게.
func _form(w: World, id: String, key := "", stones := []) -> void:
	var g := w.player.growth
	check(w.player.equip_skill(&"skill_w", id), "W에 %s" % id)
	if key != "":
		g.evo[id] = key.substr(0, 1)
		if key.length() == 1:
			var def: Dictionary = w.player.skills[&"skill_w"]
			g.set_open_all(false)
			g.level = maxi(45, int(def.get("lv", 1)))
			g.path = str(def.get("path", ""))
			g.learned[id] = 3
	g.mods[id] = stones
	w.player.rebuild_skills()


func _zones(w: World, kind: String) -> Array:
	return w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == kind)


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(전직 대표 15 · 둘째 45: 룬빛 30/36 · 대기 12/16 · 시간 1.4/1.6 · 끊기 1.17/1.34) · 갈래 · 빌린 동작의 타격 = 첫 판정.
func test_adv_table() -> void:
	var pool := _data().skill_pool("hunter")
	var paths: Dictionary = default_data().balance["growth"]["paths"]
	var sc: Dictionary = ActorView.CLASS_CLIPS["hunter"]["skills"]
	for row: Array in [["saetbyeol", "bow.byeoljapi", 1, "샛별 저격", "샛별"], ["oejul", "bow.byeoljapi", 2, "하늘을 매는 시위", "시위"],
			["yeoubi", "bow.bitbalkkun", 1, "광휘의 비", "여우비"], ["eoksu", "bow.bitbalkkun", 2, "멸망의 화살비", "억수"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 길잡이 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		var n := int(row[2])
		check(str(a.get("path", "")) == str(row[1]) and int(a.get("adv", 0)) == n, "%s: 갈래 %s · 전직 %d" % [id, row[1], n])
		check(str((paths[str(row[1])] as Dictionary)["adv%d" % n]) == id, "%s: 갈래 표의 adv%d" % [id, n])
		check(int(a.get("lv", 0)) == (15 if n == 1 else 45), "%s: 레벨" % id)
		check(str(a.get("name", "")) == str(row[3]) and str(a.get("rune", "")) == str(row[4]), "%s: 이름·글자" % id)
		check(int(a["cost"]) == (30 if n == 1 else 36) and absf(float(a["cd"]) - (12.0 if n == 1 else 16.0)) < 0.01, "%s: 룬빛·대기" % id)
		check(absf(float(a["time"]) - (1.4 if n == 1 else 1.6)) < 0.01 and absf(float(a["cancel"]) - (1.17 if n == 1 else 1.34)) < 0.01,
			"%s: 시간·끊기" % id)
		check(str(a.get("icon_new", "")) != "", "%s: 새 그림 이름(빌린 그림 위)" % id)
		check(sc.has(StringName(id)), "%s: 동작 칸(빌림)" % id)
		var t0 := float((a["strikes"] as Array)[0]["t"])
		var lo := 0.35 if n == 1 else 0.48
		check(t0 >= lo and t0 <= lo + (0.7 if n == 1 else 0.72), "%s: 첫 판정 %.2f초가 시트 타격 구간 안" % [id, t0])
		var sum0 := float((a["evo"] as Dictionary)["a"]["sum0"])
		check(absf(sum0 - (7.2 if n == 1 else 9.0)) < 0.01, "%s: 한 적이 다 맞는 합 %.2f = 시트 %.1f" % [id, sum0, 7.2 if n == 1 else 9.0])


# ------------------------------------------------------------------ 샛별 저격

## 별은 날아갈수록 굵어지고(앞 3m에선 비켜 가던 옆 적을 25m에선 맞힘) 멀리 맞을수록 아프다.
## 꿰뚫은 적 가운데 가장 단단한 적에게서 별이 터져, 줄 밖 3m 옆 적도 맞는다.
func test_saetbyeol_grows_and_bursts() -> void:
	var w := _world()
	_form(w, "saetbyeol")
	var p := w.player.pos
	var probe := _dummy(w, p + Vector2(40, 30))
	var r := probe.radius
	var side := r + 0.85   # 앞 3m 반너비 0.6, 25m 반너비 1.33
	var near := _dummy(w, p + Vector2(3.5, side))
	var mid := _dummy(w, p + Vector2(8.0, 0.0))
	var hard := _dummy(w, p + Vector2(15.0, 0.0), 300000.0)
	var by := _dummy(w, p + Vector2(15.0, 3.0))
	var far := _dummy(w, p + Vector2(25.5, side))
	var evs := _run(w, _cmd(p + Vector2(30, 0), &"skill_w"), 2.4)
	check(_hits(evs, near).is_empty(), "앞 3.5m 옆 %.2fm 적은 비켜 감(아직 가는 별)" % side)
	check(_hits(evs, far).size() == 1, "25m 옆 %.2fm 적은 맞음(굵어진 별) (%d)" % [side, _hits(evs, far).size()])
	var dm := float(_hits(evs, mid)[0]["dmg"]) if not _hits(evs, mid).is_empty() else 0.0
	var df := float(_hits(evs, far)[0]["dmg"]) if not _hits(evs, far).is_empty() else 0.0
	check(df > dm * 1.25, "멀리 맞을수록 아픔 (8m %.0f · 25m %.0f)" % [dm, df])
	var sm := _of(evs, &"star_mark")
	check(sm.size() == 1 and int(sm[0]["id"]) == hard.id, "가장 단단한 적에게서 별이 터짐")
	check(_hits(evs, by).size() == 1, "줄 밖 3m 옆 적은 터짐에만 한 번 (%d)" % _hits(evs, by).size())
	check(_hits(evs, hard).size() == 2, "단단한 적 = 꿰뚫림 + 터짐 (%d)" % _hits(evs, hard).size())


## 세쌍별(a): 나란히 난 별 셋이 저마다 다른 적에게서 터지고, 적이 하나뿐이면 셋 다 그 적에게서 터진다.
func test_saetbyeol_three_stars_share_out() -> void:
	var w := _world()
	_form(w, "saetbyeol", "a")
	var p := w.player.pos
	for i in 3:
		_dummy(w, p + Vector2(4.0 + 1.5 * i, 0.0))
	var ids := {}
	for e: Dictionary in _of(_run(w, _cmd(p + Vector2(30, 0), &"skill_w"), 2.4), &"star_mark"):
		ids[int(e["id"])] = true
	check(ids.size() == 3, "별 셋이 서로 다른 적에게서 (%d)" % ids.size())
	var w2 := _world()
	_form(w2, "saetbyeol", "a")
	var one := _dummy(w2, w2.player.pos + Vector2(4.0, 0.0))
	var sm := _of(_run(w2, _cmd(w2.player.pos + Vector2(30, 0), &"skill_w"), 2.4), &"star_mark")
	check(sm.size() == 3 and sm.all(func(e: Dictionary) -> bool: return int(e["id"]) == one.id), "하나뿐이면 겹침 (%d)" % sm.size())


# ------------------------------------------------------------------ 하늘을 매는 시위

## 줄 위 적: 내가 쏜 만큼 떨림(한 장면 여러 발 = 한 번) + 끝에 한꺼번에 튕김. 줄 굵기 2m라 줄 사이도 닿고, 줄 밖 적은 안 맞음. 떨림은 많아야 여덟.
func test_oejul_plucks_and_snap() -> void:
	var w := _world()
	_form(w, "oejul")
	var p := w.player.pos
	var on := _dummy(w, p + Vector2(8.0, 1.3))     # 넷째 줄(옆 +1.3m)
	var on2 := _dummy(w, p + Vector2(16.0, -6.5))   # 둘째 줄
	var gap := _dummy(w, p + Vector2(4.0, 2.6))     # 1.3m·3.9m 줄 사이(줄 굵기 2m라 닿음)
	var mid := _dummy(w, p + Vector2(5.0, 0.0))     # 겨눈 줄 가운데(줄 사이)도 닿음
	var out := _dummy(w, p + Vector2(8.0, 15.0))
	var evs := _run(w, _cmd(p + Vector2(20, 0), &"skill_w"), 0.7)
	check(_zones(w, "sky_strings").size() == 1, "빛 줄 장판")
	for k in 4:   # 뒤로 쏘는 평타 넷(적에게 닿지 않게)
		w.combat.fire(w.player.pos, Vector2.LEFT, {"range": 1.0}, "combo", &"combo")
		evs.append_array(_run(w, _cmd(p + Vector2(20, 0)), 0.3))
	for k in 3:   # 한 장면에 셋 = 한 떨림
		w.combat.fire(w.player.pos, Vector2.LEFT, {"range": 1.0}, "combo", &"combo")
	evs.append_array(_run(w, _cmd(p + Vector2(20, 0)), 3.6))
	var pl := _of(evs, &"strings_pluck")
	check(pl.size() == 5, "떨림 다섯(평타 넷 + 한꺼번에 셋) (%d)" % pl.size())
	check(_of(evs, &"strings_snap").size() == 1, "4초 끝에 한꺼번에 튕김")
	check(_hits(evs, on).size() == 6 and _hits(evs, on2).size() == 6, "줄 위 적 = 떨림 5 + 튕김 1 (%d · %d)" % [_hits(evs, on).size(), _hits(evs, on2).size()])
	check(_hits(evs, gap).size() == 6 and _hits(evs, mid).size() == 6, "줄 사이에 선 적도 닿음(굵기 2m) (%d · %d)" % [_hits(evs, gap).size(), _hits(evs, mid).size()])
	check(_hits(evs, out).is_empty(), "줄 밖 적은 안 맞음")
	check(_zones(w, "sky_strings").is_empty(), "4초 뒤 줄이 풀림")
	# 많아야 여덟
	var w2 := _world()
	_form(w2, "oejul")
	var p2 := w2.player.pos
	_run(w2, _cmd(p2 + Vector2(20, 0), &"skill_w"), 0.7)
	var ev2: Array[Dictionary] = []
	for k in 12:
		w2.combat.fire(w2.player.pos, Vector2.LEFT, {"range": 1.0}, "combo", &"combo")
		ev2.append_array(_run(w2, _cmd(p2 + Vector2(20, 0)), 0.25))
	check(_of(ev2, &"strings_pluck").size() == 8, "열두 번 쏴도 떨림은 여덟 (%d)" % _of(ev2, &"strings_pluck").size())


# ------------------------------------------------------------------ 광휘의 비

## 빛기둥이 커서를 따라가며(초당 7m) 아래 적을 친다. 그동안 다른 기술을 쓸 수 있다. 끝에 굵은 한 줄기.
func test_yeoubi_follows_cursor() -> void:
	var w := _world()
	_form(w, "yeoubi")
	check(w.player.equip_skill(&"skill_q", "bitsal"), "Q에 빛살")
	var p := w.player.pos
	var tgt := _dummy(w, p + Vector2(8.0, 8.0))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 0.45)
	var zs := _zones(w, "light_rain")
	check(zs.size() == 1, "빛기둥 하나")
	if zs.is_empty():
		return
	var z: Dictionary = zs[0]
	var z0: Vector2 = z["pos"]
	check(z0.distance_to(p + Vector2(8, 0)) < 0.6, "커서 자리에 섬")
	evs.append_array(_run(w, _cmd(p + Vector2(8, 8)), 1.0))
	var moved := (z["pos"] as Vector2).distance_to(z0)
	check(moved > 6.0 and moved < 7.6, "1초에 약 7m 따라옴 (%.2f)" % moved)
	evs.append_array(_run(w, _cmd(p + Vector2(8, 8), &"skill_q"), 0.3))
	check(w.player.act == Player.Act.SKILL and w.player.skill_key == &"skill_q" and _zones(w, "light_rain").size() == 1,
		"비가 내리는 동안 다른 기술")
	evs.append_array(_run(w, _cmd(p + Vector2(8, 8)), 3.0))
	check(_zones(w, "light_rain").is_empty(), "4초 뒤 그침")
	check(_hits(evs, tgt).size() >= 10, "따라간 빛기둥 아래 적이 거듭 맞음 (%d)" % _hits(evs, tgt).size())
	var shaft := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e["sub"]) == "sun_shaft")
	check(shaft.size() == 1 and int(shaft[0]["hits"]) >= 1, "끝에 굵은 한 줄기가 그 적에게")


# ------------------------------------------------------------------ 멸망의 화살비

## 어두운 하늘 1초 → 물결이 앞에서 뒤로 한 번씩(뒤에 선 적까지) → 기둥 화살 다섯이 가장 센 적 다섯에게.
func test_eoksu_wave_and_pillars() -> void:
	var w := _world()
	_form(w, "eoksu")
	var p := w.player.pos
	var hps := [300000.0, 200000.0, 150000.0, 100000.0, 80000.0, 50000.0]
	var offs := [Vector2(10, 2), Vector2(6, -5), Vector2(-6, 3), Vector2(12, -8), Vector2(3, 9), Vector2(14, 7)]   # 서로 5m 넘게(기둥 둘레에 옆 적이 안 걸리게)
	var es: Array[Enemy] = []
	for k in hps.size():
		es.append(_dummy(w, p + (offs[k] as Vector2), float(hps[k])))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 1.4)
	check(_zones(w, "dark_sky").size() == 1, "하늘이 어두워짐")
	for e: Enemy in es:
		check(_hits(evs, e).is_empty(), "어두운 동안은 맞지 않음")
	evs.append_array(_run(w, _cmd(p + Vector2(10, 0)), 2.8))
	check(_of(evs, &"sky_wave").size() == 1, "물결 하나")
	var sp := _of(evs, &"sky_pillars")
	check(sp.size() == 1, "기둥 화살 소식")
	if sp.size() == 1:
		var ids: Array = sp[0]["ids"]
		check(ids.size() == 5 and int(ids[0]) == es[0].id and not ids.has(es[5].id), "가장 센 다섯 (%s)" % [ids])
	for k in 5:
		check(_hits(evs, es[k]).size() == 2, "센 적 %d = 물결 1 + 기둥 1 (%d)" % [k, _hits(evs, es[k]).size()])
	check(_hits(evs, es[5]).size() == 1, "가장 약한 적은 물결만 (%d)" % _hits(evs, es[5]).size())
	# 적 하나면 기둥 다섯 모두
	var w2 := _world()
	_form(w2, "eoksu")
	var boss := _dummy(w2, w2.player.pos + Vector2(9, 1), 900000.0)
	var ev2 := _run(w2, _cmd(w2.player.pos + Vector2(10, 0), &"skill_w"), 4.2)
	check(_hits(ev2, boss).size() == 6, "적 하나 = 물결 1 + 기둥 5 (%d)" % _hits(ev2, boss).size())


## 룬 변형 돌을 끼워도 화살비 꼴이 깨지지 않음(두름·날림·갈라짐은 비켜 감, 늘어남은 기둥 화살 +).
func test_eoksu_keeps_shape_with_stones() -> void:
	for kind: String in ["wrap", "fly", "split", "more"]:
		var w := _world()
		_form(w, "eoksu", "", [_stone(kind, 2.0)])
		var def: Dictionary = w.player.skills[&"skill_w"]
		var st: Array = def["strikes"]
		var storms := st.filter(func(s: Dictionary) -> bool: return str(s.get("shape", "")) == "storm")
		check(storms.size() == 1, "%s: 화살비 판정 하나 그대로 (%d)" % [kind, storms.size()])
		if kind == "more" and storms.size() == 1:
			check(int((storms[0] as Dictionary)["pillars"]["n"]) == 7, "늘어남 2 = 기둥 화살 일곱 (%d)" % int((storms[0] as Dictionary)["pillars"]["n"]))


# ------------------------------------------------------------------ 진화

func test_bow_adv_evolutions() -> void:
	# 샛별 b2 초신성: 터진 별이 다시 크게(7m)
	var w := _world()
	_form(w, "saetbyeol", "b2")
	var p := w.player.pos
	var hard := _dummy(w, p + Vector2(12.0, 0.0), 300000.0)
	var ring := _dummy(w, p + Vector2(12.0, 5.5))
	var evs := _run(w, _cmd(p + Vector2(30, 0), &"skill_w"), 2.6)
	var nova := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e["look"]) == "supernova")
	check(nova.size() == 1, "초신성")
	check(_hits(evs, ring).size() == 1 and _hits(evs, hard).size() == 3, "5.5m 옆은 두 번째 터짐에만 · 단단한 적 셋 (%d · %d)" % [_hits(evs, ring).size(), _hits(evs, hard).size()])
	# 시위 a2: 쏘지 않아도 1초마다 울림
	var w2 := _world()
	_form(w2, "oejul", "a2")
	var ev2 := _run(w2, _cmd(w2.player.pos + Vector2(20, 0), &"skill_w"), 5.0)
	var auto := _of(ev2, &"strings_pluck").filter(func(e: Dictionary) -> bool: return str(e["why"]) == "auto")
	check(auto.size() >= 3, "스스로 우는 줄 (%d)" % auto.size())
	# 시위 b2: 튕기는 대신 줄 끝에서 큰 화살 하나
	var w3 := _world()
	_form(w3, "oejul", "b2")
	var on := _dummy(w3, w3.player.pos + Vector2(12.0, 1.3))
	var ev3 := _run(w3, _cmd(w3.player.pos + Vector2(20, 0), &"skill_w"), 5.6)
	check(_of(ev3, &"strings_snap").is_empty(), "튕김 없음")
	var big := _of(ev3, &"proj_fire").filter(func(e: Dictionary) -> bool: return str(e["style"]) == "arrow_hawk")
	check(big.size() == 1 and _hits(ev3, on).size() == 1, "줄 끝에서 큰 화살 하나가 줄 위 적을 (%d · %d)" % [big.size(), _hits(ev3, on).size()])
	# 광휘 a2: 빛기둥 셋이 저마다 다른 적
	var w4 := _world()
	_form(w4, "yeoubi", "a2")
	var p4 := w4.player.pos
	var ts: Array[Enemy] = [_dummy(w4, p4 + Vector2(10, -6)), _dummy(w4, p4 + Vector2(10, 6)), _dummy(w4, p4 + Vector2(2, 9))]
	_run(w4, _cmd(p4 + Vector2(8, 0), &"skill_w"), 2.4)
	var zs := _zones(w4, "light_rain")
	check(zs.size() == 3, "빛기둥 셋 (%d)" % zs.size())
	var got := {}
	for z: Dictionary in zs:
		for e: Enemy in ts:
			if (z["pos"] as Vector2).distance_to(e.pos) < 1.0:
				got[e.id] = true
	check(got.size() == 3, "셋이 저마다 다른 적 위 (%d)" % got.size())
	# 광휘 b2: 끝에 하늘 문
	var w5 := _world()
	_form(w5, "yeoubi", "b2")
	var ev5 := _run(w5, _cmd(w5.player.pos + Vector2(8, 0), &"skill_w"), 4.8)
	check(_of(ev5, &"zone_add").filter(func(e: Dictionary) -> bool: return str(e["zkind"]) == "sky_gate").size() == 1, "하늘 문")
	# 억수 a: 물결 셋 · b2: 산만 한 화살
	var w6 := _world()
	_form(w6, "eoksu", "a")
	var weak := _dummy(w6, w6.player.pos + Vector2(6, 2))
	for off: Vector2 in [Vector2(12, -6), Vector2(12, 8), Vector2(0, -9), Vector2(-2, 8), Vector2(14, 1)]:   # 기둥 다섯은 이 적들에게(약한 적과 8m 넘게)
		_dummy(w6, w6.player.pos + off, 99999.0)
	var ev6 := _run(w6, _cmd(w6.player.pos + Vector2(10, 0), &"skill_w"), 5.0)
	check(_of(ev6, &"sky_wave").size() == 3 and _hits(ev6, weak).size() == 3, "물결 셋이 약한 적을 세 번 (%d)" % _hits(ev6, weak).size())
	var w7 := _world()
	_form(w7, "eoksu", "b2")
	var boss := _dummy(w7, w7.player.pos + Vector2(9, 1), 900000.0)
	var ev7 := _run(w7, _cmd(w7.player.pos + Vector2(10, 0), &"skill_w"), 4.6)
	var fall := _of(ev7, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e["sub"]) == "sky_fall")
	check(fall.size() == 1 and _hits(ev7, boss).size() == 7, "산만 한 화살 = 물결 1 + 기둥 5 + 1 (%d)" % _hits(ev7, boss).size())


# ------------------------------------------------------------------ 룬 변화

func test_bow_adv_runes() -> void:
	# 억수 칼날 「살의 숲」: 기둥 화살 자리마다 한 번 더
	var w := _world()
	_form(w, "eoksu", "", [_stone("blade", 0.2)])
	w.player.growth.mods["eoksu"] = [_stone("blade", 0.2)]
	w.player.rebuild_skills()
	var def: Dictionary = w.player.skills[&"skill_w"]
	check(str((def.get("fam_row", {}) as Dictionary).get("at", "")) == "pillars", "살의 숲 = 기둥 자리")
	var boss := _dummy(w, w.player.pos + Vector2(9, 1), 900000.0)
	var evs := _run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 4.6)
	var echo := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e["sub"]) == "fam_echo")
	check(echo.size() == 5, "기둥 다섯 자리에서 한 번씩 더 (%d)" % echo.size())
	check(_hits(evs, boss).size() >= 11, "물결 1 + 기둥 5 + 다시 벰 5 + 칼날 돌 (%d)" % _hits(evs, boss).size())
	# 광휘 칼날 「빗발 칼날」: 빛기둥 빗발에 맞은 적마다 한 번 칼금(주 장판 틱도 냄)
	var w2 := _world()
	_form(w2, "yeoubi", "", [_stone("blade", 0.2)])
	var a := _dummy(w2, w2.player.pos + Vector2(8, 1))
	var b := _dummy(w2, w2.player.pos + Vector2(8, -2))
	var ev2 := _run(w2, _cmd(w2.player.pos + Vector2(8, 0), &"skill_w"), 2.0)
	var ew := _of(ev2, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e["sub"]) == "edge_wave")
	check(ew.size() == 4, "적 둘 × 칼금 둘(적마다 한 번) (%d)" % ew.size())
	check(not _hits(ev2, a).is_empty() and not _hits(ev2, b).is_empty(), "빗발에 맞음")
