extends TestCase
## 지팡이(점등사) 다시 짠 기술 열(g1.3.308 몸 기술 여섯 · g1.3.309 전직 넷, 시트 02 무기_기술 mage.*·staff.* · redesign/09_staff).
## 벼락(뇌전 각인)·반디(만등 유성)·얼음골(빙결 파동)·그믐(암흑 각인)·햇귀(태양의 창)·징검다리(문자 도약),
## 등대지기 태양탑·만월 강림, 획잡이 살아 있는 문장·천 글자의 폭풍.
## 판정·수치만 잰다. 동작·소리는 빌려 씀, 이펙트는 그래픽 작업 때(연출 전).


func _data() -> GameData:
	var d := default_data()
	d.class_id = "mage"
	return d


func _world() -> World:
	var w := World.new(_data(), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	w.player.crit = 0.0
	w.auto_on = false   # 자동 기술이 맞힌 수를 흐리지 않게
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
			e["_t"] = w.time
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
	var out: Array[Dictionary] = []
	for e in _of(evs, &"delayed_strike"):
		if str(e.get("sub", "")) == sub:
			out.append(e)
	return out


func _hits(evs: Array[Dictionary], e: Enemy) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in evs:
		if ev["kind"] == &"hit" and int(ev.get("id", -1)) == e.id:
			out.append(ev)
	return out


## W에 끼우고 진화(a·b 랭크 3, a2·b2 랭크 5) — 레벨·갈래는 그 기술이 열리게.
func _form(w: World, id: String, key := "") -> void:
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
	w.player.rebuild_skills()


func _zones(w: World, kind: String) -> Array:
	return w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == kind)


func _glyphs(w: World) -> Array:
	return w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["glyph"]) != "")


## 바닥 문자 하나를 바로 새김(다른 키 — 이 기술이 읽지 않게).
func _glyph(w: World, at: Vector2, kind := "frost") -> Dictionary:
	return w.combat.add_zone({"kind": "glyph", "glyph": kind, "r": 2.4, "time": 9.0}, at, "skill", &"skill_e")


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·끊기) · 한 적이 다 맞는 합(문자 터짐 4.0 포함) · 갈래 · 빌린 동작의 타격 = 첫 판정.
func test_staff_table() -> void:
	var pool := _data().skill_pool("mage")
	var paths: Dictionary = default_data().balance["growth"]["paths"]
	var sc: Dictionary = ActorView.CLASS_CLIPS["mage"]["skills"]
	for row: Array in [["byeorak", 1, 20, 6.0, 1.0, 0.71, "", 0, 7.6], ["bandi", 5, 18, 7.0, 0.95, 0.77, "", 0, 3.8],
			["sareoreum", 7, 22, 6.0, 1.15, 0.93, "", 0, 8.6], ["geuneul", 10, 26, 8.0, 1.3, 1.1, "", 0, 9.9],
			["haetgwi", 13, 30, 10.0, 1.45, 1.17, "", 0, 7.6], ["jinggeomdari", 16, 28, 9.0, 1.35, 1.17, "", 0, 6.0],
			["deungdae", 15, 30, 12.0, 1.4, 1.17, "staff.deungdaejigi", 1, 7.2], ["boreumdal", 45, 36, 16.0, 1.6, 1.34, "staff.deungdaejigi", 2, 9.0],
			["ieumjul", 15, 30, 12.0, 1.4, 1.17, "staff.hoekjapi", 1, 7.2], ["siltarae", 45, 36, 16.0, 1.6, 1.34, "staff.hoekjapi", 2, 9.0]]:
		var id := str(row[0])
		check(pool.has(id), "%s 점등사 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.0f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01 and absf(float(a.get("cancel", 0.0)) - float(row[5])) < 0.01,
			"%s: 시간 %.2f · 끊기 %.2f" % [id, row[4], row[5]])
		check(str(a.get("path", "")) == str(row[6]) and int(a.get("adv", 0)) == int(row[7]), "%s: 갈래" % id)
		if int(row[7]) > 0:
			check(str((paths[str(row[6])] as Dictionary)["adv%d" % int(row[7])]) == id, "%s: 갈래 표의 adv%d" % [id, row[7]])
		check(str(a.get("icon_new", "")) != "", "%s: 새 그림 이름(빌린 그림 위)" % id)
		check(sc.has(StringName(id)), "%s: 동작 칸(빌림)" % id)
		var evo: Dictionary = a.get("evo", {})
		check(evo.size() == 4 and (a.get("fam", {}) as Dictionary).size() == 5, "%s: 진화 넷 · 룬 변화 다섯" % id)
		if evo.has("a"):
			check(absf(float(evo["a"]["sum0"]) - float(row[8])) < 0.01, "%s: 한 적이 다 맞는 합 %.2f = 시트 %.1f" % [id, float(evo["a"]["sum0"]), row[8]])
	var tw: Dictionary = (pool["deungdae"]["strikes"] as Array)[1]
	check(absf(float(tw.get("ward_k", 0.0)) - 2.0) < 1e-4, "꺼지지 않는 등 ward_k 2 그대로(밸런스 스레드 12-22)")
	var lo: Dictionary = default_data().balance["classes"]["mage"]["loadout"]
	check(str(lo["skill_q"]) == "byeorak", "첫 기술(Q, 공짜로 배운 채 시작) = 뇌전 각인")
	var g := _world().player.growth
	check(g.free_art == "byeorak" and g.learned.has("byeorak"), "성장: 뇌전 각인을 배운 채 시작")


# ------------------------------------------------------------------ 벼락(뇌전 각인)

## 겨눈 자리에 벼락 + 벼락 문자. 새길 때 문자에서 번개가 6m 안 가장 가까운 여덟 적에게(한 적은 한 번).
## 문자 틱은 4m 안 가장 가까운 한 적만.
func test_byeorak_bolt_glyph_jolt() -> void:
	var w := _world()
	_form(w, "byeorak")
	var p := w.player.pos
	var aim := p + Vector2(8.0, 0.0)
	var center := _dummy(w, aim)
	var ring: Array[Enemy] = []
	for k in 9:
		ring.append(_dummy(w, aim + Vector2.RIGHT.rotated(TAU * k / 9.0) * (3.0 + 0.3 * k)))
	var far := _dummy(w, aim + Vector2(0.0, 7.5))
	var evs := _run(w, _cmd(aim, &"skill_w"), 0.6)
	var gl := _glyphs(w)
	check(gl.size() == 1 and str(gl[0]["glyph"]) == "bolt", "벼락 문자 하나")
	check(_hits(evs, center).size() >= 1, "가운데 적은 벼락에 맞음")
	var jo := _of(evs, &"glyph_jolt")
	check(jo.size() == 1, "번개 뜀 한 번")
	if jo.is_empty():
		return
	var ids: Array = jo[0]["ids"]
	check(ids.size() == 8, "가장 가까운 여덟 적 (%d)" % ids.size())
	check(not ids.has(far.id), "6m 밖 적은 안 맞음")
	var uniq := {}
	for id: Variant in ids:
		uniq[id] = true
	check(uniq.size() == ids.size(), "한 적은 한 번")
	# 문자 틱: 한 장면에 한 적만
	var ev2 := _run(w, _cmd(aim), 2.0)
	var per_frame := {}
	for e in _of(ev2, &"hit"):
		per_frame[e["_f"]] = int(per_frame.get(e["_f"], 0)) + 1
	var most := 0
	for f: Variant in per_frame:
		most = maxi(most, int(per_frame[f]))
	check(per_frame.size() >= 3 and most == 1, "문자 틱은 한 번에 한 적 (틱 %d · 한 번에 많아야 %d)" % [per_frame.size(), most])


# ------------------------------------------------------------------ 반디(만등 유성)

## 앞으로 미끄러지며 지나간 길에 등불 스물넷 → 0.4초 뒤 적에게 날아감. 한 적에게는 여덟까지, 받을 적이 없는 등불은 옆으로 흩어짐.
func test_bandi_lanterns_share() -> void:
	var w := _world()
	_form(w, "bandi")
	var p := w.player.pos
	var one := _dummy(w, p + Vector2(10.0, 0.0))
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.5)
	check(w.player.pos.x > p.x + 4.0, "앞으로 미끄러짐 (%.1fm)" % (w.player.pos.x - p.x))
	var up := _of(evs, &"lanterns_up")
	check(up.size() == 1 and (up[0]["pts"] as Array).size() == 24, "등불 스물넷")
	check(_hits(evs, one).size() == 8, "한 적에게는 여덟 (%d)" % _hits(evs, one).size())
	# 셋이면 나눠 감
	var w2 := _world()
	_form(w2, "bandi")
	var p2 := w2.player.pos
	var es: Array[Enemy] = [_dummy(w2, p2 + Vector2(10.0, 2.0)), _dummy(w2, p2 + Vector2(10.0, -2.0)), _dummy(w2, p2 + Vector2(12.0, 0.0))]
	var ev2 := _run(w2, _cmd(p2 + Vector2(10.0, 0.0), &"skill_w"), 2.5)
	var tot := 0
	var each := true
	for e in es:
		var n := _hits(ev2, e).size()
		tot += n
		each = each and n >= 5 and n <= 8
	check(each and tot >= 20 and tot <= 24, "셋이 나눠 받음(저마다 여덟까지) 합 %d" % tot)


# ------------------------------------------------------------------ 얼음골(빙결 파동)

## 앞 부채꼴 70°로 얼음 파도(얼림 1.2초) · 6.5m 앞 서리 문자 · 뒤·옆은 안 맞음.
func test_sareoreum_wave_freezes() -> void:
	var w := _world()
	_form(w, "sareoreum")
	var p := w.player.pos
	var front := _dummy(w, p + Vector2(6.0, 0.0))
	var back := _dummy(w, p + Vector2(-5.0, 0.0))
	var side := _dummy(w, p + Vector2(0.5, 7.0))
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 1.2)
	check(_hits(evs, front).size() >= 1, "앞 적 맞음")
	check(_hits(evs, back).is_empty() and _hits(evs, side).is_empty(), "뒤·옆은 안 맞음")
	var fz := _of(evs, &"freeze").filter(func(e: Dictionary) -> bool: return int(e["id"]) == front.id)
	check(fz.size() >= 1, "파도에 언다")
	var gl := _glyphs(w)
	check(gl.size() == 1 and str(gl[0]["glyph"]) == "frost" and (gl[0]["pos"] as Vector2).distance_to(p + Vector2(6.5, 0.0)) < 0.8,
		"6.5m 앞 서리 문자")


# ------------------------------------------------------------------ 그믐(암흑 각인)

## 겨눈 자리 어둠(틱 셋) → 1.5초 뒤 검은 기둥이 크게 → 그 자리에 그늘 문자.
func test_geuneul_pillar_and_shadow_glyph() -> void:
	var w := _world()
	_form(w, "geuneul")
	var p := w.player.pos
	var aim := p + Vector2(8.0, 0.0)
	var e := _dummy(w, aim)
	var evs := _run(w, _cmd(aim, &"skill_w"), 2.2)
	check(_subs(evs, "dark_pillar").size() == 1, "1.5초 뒤 검은 기둥")
	check(_hits(evs, e).size() >= 4, "틱 셋 + 기둥 (%d)" % _hits(evs, e).size())
	var gl := _glyphs(w)
	check(gl.size() == 1 and str(gl[0]["glyph"]) == "shadow", "그늘 문자가 남음")


# ------------------------------------------------------------------ 햇귀(태양의 창)

## 지팡이 앞 빛 줄기 1.5초: 여는 빛 + 0.25초 틱 여섯. 커서 쪽으로 초당 50° 돎. 지나간 문자는 같은 쪽으로 빛 줄기를 한 번 쏨(문자는 그대로).
func test_haetgwi_beam_ticks_turn_and_glyph() -> void:
	var w := _world()
	_form(w, "haetgwi")
	var p := w.player.pos
	var e := _dummy(w, p + Vector2(10.0, 0.0))
	var g := _glyph(w, p + Vector2(6.0, 0.0))
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.6)
	check(_hits(evs, e).size() == 8, "여는 빛 1 + 틱 6 + 문자가 쏜 줄기 1 (%d)" % _hits(evs, e).size())
	check(_of(evs, &"beam_on").size() == 1 and _of(evs, &"beam_off").size() == 1, "빛 줄기 켜짐·꺼짐")
	check(_subs(evs, "glyph_beam").size() == 1, "지나간 문자가 빛 줄기 한 번 (%d)" % _subs(evs, "glyph_beam").size())
	check(w.combat.zones.has(g), "문자는 터지지 않고 그대로")
	# 커서 쪽으로 돎
	var w2 := _world()
	_form(w2, "haetgwi")
	var p2 := w2.player.pos
	var ev2 := _run(w2, _cmd(p2 + Vector2(10.0, 0.0), &"skill_w"), 0.85)
	ev2.append_array(_run(w2, _cmd(p2 + Vector2(0.0, 10.0)), 1.6))
	var tk := _of(ev2, &"beam_tick")
	var a1 := absf(rad_to_deg((tk[-1]["dir"] as Vector2).angle())) if not tk.is_empty() else 0.0
	check(a1 > 50.0 and a1 < 90.0, "1.5초에 커서 쪽으로 %.0f°(초당 50°)" % a1)


# ------------------------------------------------------------------ 징검다리(문자 도약)

## 문자에서 문자로 넷 건너뜀(문자는 걷힘, 서리 문자는 얼려 묶음) → 끝에 지나온 자리를 덮는 큰 진. 문자가 없으면 커서 쪽 4m.
func test_jinggeomdari_hops_glyphs() -> void:
	var w := _world()
	_form(w, "jinggeomdari")
	var p := w.player.pos
	var g1 := _glyph(w, p + Vector2(5.0, 0.0), "frost")
	var g2 := _glyph(w, p + Vector2(9.0, 2.0), "ember")
	var near := _dummy(w, p + Vector2(9.0, 3.5))
	var evs := _run(w, _cmd(p + Vector2(12.0, 0.0), &"skill_w"), 1.6)
	var hops := _of(evs, &"glyph_hop")
	check(hops.size() == 4, "넷 건너뜀 (%d)" % hops.size())
	var spots := {}
	for h: Dictionary in hops.slice(0, 2):
		spots[str(h["glyph"])] = h["to"]
	check(spots.has("frost") and spots.has("ember"), "처음 둘은 문자 자리")
	if spots.has("frost"):
		check((spots["frost"] as Vector2).distance_to(g1["pos"]) < 0.6, "서리 문자 자리로")
	check(not w.combat.zones.has(g1) and not w.combat.zones.has(g2), "디딘 문자는 걷힘")
	check(hops.size() < 3 or bool(hops[2]["new"]), "문자가 다 떨어지면 커서 쪽으로 딛음")
	check(_of(evs, &"glyph_array").size() == 1, "끝에 큰 진")
	check(_hits(evs, near).size() >= 2, "곁 적 = 디딤 + 큰 진 (%d)" % _hits(evs, near).size())
	check(w.player.pos.distance_to(p) > 6.0, "몸이 옮겨감")


# ------------------------------------------------------------------ 태양탑(등대지기 1)

## 9m 빛 자리(꺼지지 않는 등) + 도는 빛 줄기(한 바퀴 4초, 한 바퀴에 한 번) + 내가 다른 기술을 쓰면 탑이 같은 쪽으로 쏨(여섯까지).
func test_deungdae_tower_sweep_and_echo() -> void:
	var w := _world()
	_form(w, "deungdae")
	check(w.player.equip_skill(&"skill_q", "byeorak"), "Q에 뇌전 각인")
	var p := w.player.pos
	var e := _dummy(w, p + Vector2(6.0, 0.0))
	var evs := _run(w, _cmd(p + Vector2(6.0, 0.0), &"skill_w"), 1.6)
	var tw := _zones(w, "sun_tower")
	check(tw.size() == 1 and absf(float(tw[0]["ward_k"]) - 2.0) < 1e-4, "태양탑 하나 · ward_k 2")
	evs.append_array(_run(w, _cmd(p + Vector2(0.0, 8.0), &"skill_q"), 0.8))
	evs.append_array(_run(w, _cmd(p + Vector2(0.0, 8.0)), 6.4))
	var sw := _of(evs, &"tower_sweep").filter(func(v: Dictionary) -> bool: return int(v["hits"]) > 0)
	check(sw.size() >= 2 and sw.size() <= 3, "8초에 도는 줄기가 두세 번 (%d)" % sw.size())
	check(_subs(evs, "tower_echo").size() == 1, "내 기술(뇌전 각인) 한 번 → 탑이 한 번 쏨")
	check(_zones(w, "sun_tower").is_empty(), "8초 뒤 꺼짐")
	check(_hits(evs, e).size() >= 2, "곁 적 맞음 (%d)" % _hits(evs, e).size())


# ------------------------------------------------------------------ 만월 강림(등대지기 2)

## 화면만 한 달(느려짐 · 바닥 그림 숨김). 그동안 문자가 터지면 그 자리에 달빛 기둥(넷까지). 8초 끝에 달이 내려앉아 크게.
func test_boreumdal_moon_pillars_and_fall() -> void:
	var w := _world()
	_form(w, "boreumdal")
	check(w.player.equip_skill(&"skill_q", "doenseori"), "Q에 서리 각인")
	var p := w.player.pos
	var at := p + Vector2(7.0, 0.0)
	var e := _dummy(w, at + Vector2(0.0, 1.0))
	_glyph(w, at, "ember")
	var evs := _run(w, _cmd(at, &"skill_w"), 1.8)
	check(_zones(w, "full_moon").size() == 1, "달이 뜸")
	check(ClassFx.ZONE_HIDE.has("full_moon"), "화면만 한 달은 바닥 그림을 숨김(연출 전)")
	evs.append_array(_run(w, _cmd(at, &"skill_q"), 1.0))
	w.combat._burst_glyph(w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["glyph"]) != "")[0])   # 하나를 읽으면 이어진 둘이 함께(class_device)
	evs.append_array(_run(w, _cmd(at), 0.4))
	check(_subs(evs, "moon_pillar").size() == 2, "문자가 터진 자리에 달빛 기둥 (%d)" % _subs(evs, "moon_pillar").size())
	evs.append_array(_run(w, _cmd(at), 6.6))
	check(_subs(evs, "moon_fall").size() == 1, "끝에 달이 내려앉음")
	check(_zones(w, "full_moon").is_empty(), "달이 짐")
	check(_hits(evs, e).size() >= 3, "곁 적 = 서리 각인·문자 터짐·기둥·내려앉음 (%d)" % _hits(evs, e).size())


# ------------------------------------------------------------------ 살아 있는 문장(획잡이 1)

## 둘레 16m 문자를 걷어 올려 문장(셋이 안 되면 셋)이 내 둘레를 돎 — 글자는 바깥(5m)·안(2m) 고리를 번갈아, 글자 사이 리본 폭 2m.
## 닿은 적은 0.5초에 한 번. 떠 있는 동안 새 문자는 문장에 붙음.
## 5초 끝에 마침표(6m).
func test_ieumjul_sentence() -> void:
	var w := _world()
	_form(w, "ieumjul")
	var p := w.player.pos
	var g1 := _glyph(w, p + Vector2(4.0, 0.0))
	var g2 := _glyph(w, p + Vector2(-6.0, 3.0), "ember")
	var e := _dummy(w, p + Vector2(5.0, 0.5))
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 0.8)
	var on := _of(evs, &"sentence_on")
	check(on.size() == 1 and int(on[0]["n"]) == 3, "문자 둘 → 글자 셋(적어도 셋)")
	check(not w.combat.zones.has(g1) and not w.combat.zones.has(g2), "문자는 걷혀 올라감")
	var z := _glyph(w, p + Vector2(0.0, 6.0))
	check(not w.combat.zones.has(z) and _of(w.events.drain(), &"sentence_grow").size() == 1, "새 문자는 문장에 붙음")
	evs.append_array(_run(w, _cmd(p + Vector2(5.0, 0.0)), 5.0))
	check(_of(evs, &"sentence_end").size() == 1, "5초 끝에 마침표")
	var hs := _hits(evs, e)
	var close := 0
	for k in range(1, hs.size()):
		if float(hs[k]["_t"]) - float(hs[k - 1]["_t"]) < 0.45 and k < hs.size() - 1:
			close += 1
	check(hs.size() >= 8 and close == 0, "리본이 몸 곁부터 바깥까지 쓸어 곁 적은 0.5초마다 한 번 (%d번 · 너무 붙은 것 %d)" % [hs.size(), close])


# ------------------------------------------------------------------ 천 글자의 폭풍(획잡이 2)

## 둘레 12m에 글자 스물넷 → 네 물결(불·얼음·번개·어둠)이 차례로 지나고, 마지막 물결이 지날 때 글자가 터짐(한 적에 셋까지).
func test_siltarae_letters_waves() -> void:
	var w := _world()
	_form(w, "siltarae")
	var p := w.player.pos
	var e := _dummy(w, p + Vector2(5.0, 0.0))
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 2.6)
	var wr := _of(evs, &"letters_write")
	check(wr.size() == 1 and (wr[0]["pts"] as Array).size() == 24, "글자 스물넷")
	var n := _hits(evs, e).size()
	check(n >= 5 and n <= 7, "물결 넷 + 글자(셋까지) (%d)" % n)
	# 글자가 몰린 자리에 서도 셋까지
	var w2 := _world()
	_form(w2, "siltarae")
	var e2 := _dummy(w2, w2.player.pos + Vector2(1.0, 0.0))
	var ev2 := _run(w2, _cmd(w2.player.pos + Vector2(5.0, 0.0), &"skill_w"), 2.6)
	var lb := _hits(ev2, e2).size()
	check(lb <= 7, "가운데 서도 물결 넷 + 글자 셋까지 (%d)" % lb)


## 글자는 적이 선 자리부터 쓰여, 어디에 서 있어도 글자 셋을 다 맞는다(g1.3.321 — 전에는 3m 앞에서 0개였다).
func test_siltarae_letters_find_enemies() -> void:
	for d: float in [2.0, 3.0, 5.0, 7.0, 10.0]:
		var w := _world()
		_form(w, "siltarae")
		var e := _dummy(w, w.player.pos + Vector2(d, 0.0))
		var evs := _run(w, _cmd(w.player.pos + Vector2(d, 0.0), &"skill_w"), 2.6)
		var n := _hits(evs, e).size()
		check(n == 7, "%.0fm 앞 적: 물결 넷 + 글자 셋 (%d)" % [d, n])
		var far := 0
		for q: Vector2 in _of(evs, &"letters_write")[0]["pts"]:
			far += 1 if q.distance_to(e.pos) > 4.0 else 0
		check(far >= 8, "나머지 글자는 둘레에 흩어짐 (%d)" % far)


# ------------------------------------------------------------------ 진화

func test_staff_evolutions() -> void:
	# 벼락 a: 번개가 열넷까지
	var w := _world()
	_form(w, "byeorak", "a")
	var aim := w.player.pos + Vector2(8.0, 0.0)
	for k in 16:
		_dummy(w, aim + Vector2.RIGHT.rotated(TAU * k / 16.0) * (2.0 + 0.3 * k))
	var evs := _run(w, _cmd(aim, &"skill_w"), 0.6)
	var jo := _of(evs, &"glyph_jolt")
	check(not jo.is_empty() and (jo[0]["ids"] as Array).size() == 14, "뻗는 각인: 열넷")
	# 벼락 a2: 4초 동안 0.5초마다
	w = _world()
	_form(w, "byeorak", "a2")
	aim = w.player.pos + Vector2(8.0, 0.0)
	_dummy(w, aim + Vector2(2.0, 0.0))
	evs = _run(w, _cmd(aim, &"skill_w"), 5.0)
	var nj := _of(evs, &"glyph_jolt").size()
	check(nj >= 8 and nj <= 10, "벼락의 정원: 새길 때 + 0.5초마다 4초 (%d)" % nj)
	# 반디 b: 셋이 있어도 한 적에게 모두
	w = _world()
	_form(w, "bandi", "b")
	var p := w.player.pos
	var es: Array[Enemy] = [_dummy(w, p + Vector2(10.0, 2.0)), _dummy(w, p + Vector2(10.0, -2.0)), _dummy(w, p + Vector2(12.0, 0.0))]
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 3.0)
	var most := 0
	for e in es:
		most = maxi(most, _hits(evs, e).size())
	check(most >= 24, "한 등: 한 적에게 모임 (%d)" % most)
	# 반디 b2: 하나로 모여 날아가 터짐
	w = _world()
	_form(w, "bandi", "b2")
	p = w.player.pos
	var e1 := _dummy(w, p + Vector2(12.0, 0.0))
	evs = _run(w, _cmd(p + Vector2(12.0, 0.0), &"skill_w"), 2.0)
	check(_of(evs, &"lanterns_up").size() == 1 and bool(_of(evs, &"lanterns_up")[0]["merge"]), "등불의 새벽: 하나로 모임")
	check(_hits(evs, e1).size() >= 1, "등불의 새벽: 맞음")
	# 햇귀 a: 줄기 셋이어도 한 틱에 한 번
	w = _world()
	_form(w, "haetgwi", "a")
	p = w.player.pos
	e1 = _dummy(w, p + Vector2(10.0, 0.0))
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.6)
	check(_hits(evs, e1).size() == 7, "쪼갠 태양: 한 틱에 한 번 (%d)" % _hits(evs, e1).size())
	# 징검다리 a·b
	for row: Array in [["a", 6], ["b", 1]]:
		w = _world()
		_form(w, "jinggeomdari", str(row[0]))
		evs = _run(w, _cmd(w.player.pos + Vector2(12.0, 0.0), &"skill_w"), 2.0)
		check(_of(evs, &"glyph_hop").size() == int(row[1]), "징검다리 %s: %d번 건너뜀 (%d)" % [row[0], row[1], _of(evs, &"glyph_hop").size()])
	# 태양탑 b2: 끝에 쓰러짐 · a2 빛 고리
	w = _world()
	_form(w, "deungdae", "b2")
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 9.2)
	check(_subs(evs, "tower_fall").size() == 1, "무너지는 탑")
	# 만월 a2: 1초마다 저절로 기둥 · b2 조각
	w = _world()
	_form(w, "boreumdal", "a2")
	_dummy(w, w.player.pos + Vector2(6.0, 0.0))
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 9.2)
	var mp := _subs(evs, "moon_pillar").size()
	check(mp >= 7 and mp <= 9, "달비: 1초마다 기둥 (%d)" % mp)
	w = _world()
	_form(w, "boreumdal", "b2")
	_dummy(w, w.player.pos + Vector2(6.0, 0.0))
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 9.2)
	var sh := _of(evs, &"proj_fire").filter(func(v: Dictionary) -> bool: return str(v["style"]) == "moon_shard")
	check(sh.size() == 8, "부서진 달: 조각 여덟 (%d)" % sh.size())
	# 문장 b2 · 온글 a2·b2
	w = _world()
	_form(w, "ieumjul", "b2")
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 6.5)
	check(_subs(evs, "great_letter").size() == 1, "한 글자: 큰 글자로 내려찍힘")
	w = _world()
	_form(w, "siltarae", "a2")
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 3.5)
	check(_subs(evs, "letter_burst").size() == 48, "두 번 읽는 글: 스물넷 × 두 번 (%d)" % _subs(evs, "letter_burst").size())
	w = _world()
	_form(w, "siltarae", "b2")
	evs = _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 2.8)
	check(_subs(evs, "sky_letter").size() == 1 and _subs(evs, "letter_burst").is_empty(), "하나의 글자: 글자 대신 하늘 글자 하나")
	# 얼음골 a2 얼어붙은 자리 · 그믐 b2 손
	w = _world()
	_form(w, "sareoreum", "a2")
	_run(w, _cmd(w.player.pos + Vector2(10.0, 0.0), &"skill_w"), 1.0)
	check(_zones(w, "frost_field").size() == 1, "얼음 바다: 얼어붙은 자리")
	w = _world()
	_form(w, "geuneul", "b2")
	aim = w.player.pos + Vector2(8.0, 0.0)
	_dummy(w, aim)
	evs = _run(w, _cmd(aim, &"skill_w"), 2.8)
	check(_subs(evs, "dark_hand").size() == 1, "빛을 삼킨 손")
