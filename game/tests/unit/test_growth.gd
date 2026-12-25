extends TestCase
## 성장(5단계 성장 v2, src/sim/growth.gd): 경험치 곡선 · 처치 경험치(순위·적 레벨) · 능력치 자동 성장 · 단련 점 · 칸 열림 ·
## 그릇 룬(담겨야 터짐) · 적 레벨(지도 범위·체력·피해·레벨 차) · 빛 조각·잿불·맹세 · 저장(to_dict ↔ load_dict).


## 사람이 켜는 게임처럼 칸이 닫힌 성장(시험 기본은 '모두 열기').
func _grow(cid := "berserker") -> Growth:
	var g := Growth.new(default_data().balance["growth"], cid)
	g.set_open_all(false)
	return g


func _world(map_id := "test_open") -> World:
	var w := World.new(default_data(), 1, map_id)
	w.player.growth.set_open_all(false)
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


func _kinds(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in evs:
		if e["kind"] == kind:
			out.append(e)
	return out


## g1.3.192: 구글 시트 레벨_점검·레벨표 「제안 경험치」 그대로 — 1레벨 233 · 2레벨 595 · 3레벨 1,085 · 16레벨 19,407, 최고 100.
func test_xp_curve_matches_design() -> void:
	var g := _grow()
	var k := float(g.cfg["xp_k"])
	var p := float(g.cfg["xp_pow"])
	for row: Array in [[1, 233.0], [2, 575.0], [3, 1027.0], [10, 7266.0], [16, 16895.0]]:
		check(absf(g.xp_need(int(row[0])) - float(row[1])) <= 2.0, "%d레벨 필요 경험치 %.0f ≈ 시트 %.0f" % [row[0], g.xp_need(int(row[0])), row[1]])
	check(g.xp_need(25) == roundf(k * pow(25.0, p)) and g.xp_need(60) == roundf(k * pow(60.0, p)), "25~70레벨은 줄임·늘림 없이 공식 그대로")
	check(absf(g.xp_need(99) / (k * pow(99.0, p)) - 3.75) < 0.01, "99레벨은 공식의 3.75배(대심연 끝)")
	# 시트 가정: 1레벨 분당 경험치 571.63 × 적 경험치 배율(1 + 0.12×(L−1)) — 레벨 10까지 약 25분 · 12까지 약 38분
	var mins := 0.0
	for l in range(1, 12):
		mins += g.xp_need(l) / (571.63 * (1.0 + 0.12 * float(l - 1)))
	check(mins > 35.0 and mins < 45.0, "F 칸(12레벨)까지 시트 가정으로 %.1f분(목표 45분 안)" % mins)
	check(g.max_level() == 100, "상한 100")
	var ups := g.add_xp(g.xp_need() + 7.0)
	check(ups == 1 and g.level == 2 and is_equal_approx(g.xp, 7.0), "넘친 경험치는 다음 레벨로")
	g.add_xp(1e12)
	check(g.level == 100 and g.xp == 0.0, "상한에서 멈추고 경험치 0")


func test_level_up_raises_stats_and_gives_training_point() -> void:
	var w := _world()
	var pl := w.player
	var hp0 := pl.hp_max
	var k0 := pl.dmg_mul()
	pl.hp = 10.0
	w.gain_xp(pl.xp_next())
	var ups := _kinds(w.events.drain(), &"level_up")
	check(pl.level == 2 and ups.size() == 1, "레벨 2와 level_up 사건 하나")
	check(pl.growth.train_pts() == 1 and int(ups[0]["pts"]) == 1, "단련 점 1")
	check(pl.hp_max > hp0 and is_equal_approx(pl.hp, pl.hp_max), "생명의 빛이 오르고 가득 찬다(%.1f → %.1f)" % [hp0, pl.hp_max])
	check(pl.dmg_mul() > k0, "주 능력치(근력)로 피해 배수가 오른다(%.3f → %.3f)" % [k0, pl.dmg_mul()])
	check((ups[0]["opened"] as Array).is_empty(), "2레벨엔 새 칸 없음(Q는 1레벨부터)")
	w.gain_xp(pl.xp_next())
	var ups3 := _kinds(w.events.drain(), &"level_up")
	check(ups3.size() == 1 and ups3[0]["opened"].has("skill_w"), "3레벨에 W 칸이 열렸다고 알린다(g1.3.191)")


## g1.3.191(시트 성장_해금 · 12-22 10:58 성훈 님 「저랩부터 썰어 버리는 손맛」): 첫 몸 기술은 1레벨부터 배운 채 Q에, W 칸은 3레벨.
func test_level1_starts_with_first_art_then_learn_with_points() -> void:
	var w := _world()
	var pl := w.player
	pl.growth.set_open_all(false)
	pl.rebuild_skills()
	eq(str(pl.skills[&"skill_q"]["id"]), "hoeri", "Q = 첫 몸 기술(잿불 폭풍)")
	check(pl.skill_usable(&"skill_q"), "1레벨부터 Q를 쓸 수 있다(배운 채 시작)")
	eq(pl.growth.train_pts(), 0, "첫 기술은 단련 점을 쓰지 않음")
	check(not pl.skill_usable(&"skill_w") and not pl.skill_usable(&"ult"), "W·F는 아직")
	_run(w, _cmd(pl.pos + Vector2(2, 0), &"skill_q"), 0.1)
	check(pl.act == Player.Act.SKILL and pl.skill_key == &"skill_q", "1레벨에 Q가 나간다")
	_run(w, PlayerCmd.new(), 3.0)
	w.gain_xp(pl.xp_next())
	eq(pl.growth.train_pts(), 1, "2레벨 = 단련 점 1")
	check(not pl.growth.learn(&"skill_w", pl.skills[&"skill_w"]), "W 칸은 아직 닫힘(3레벨)")
	check(pl.growth.blocked_reason(&"skill_w", pl.skills[&"skill_w"]).contains("3"), "닫힌 까닭 = 레벨 3")
	check(pl.growth.rank_up(&"skill_q", pl.skills[&"skill_q"]) and pl.growth.rank(&"skill_q", pl.skills[&"skill_q"]) == 2, "점 1로 첫 기술 랭크 2")
	w.gain_xp(pl.xp_next())
	check(pl.growth.learn(&"skill_w", pl.skills[&"skill_w"]), "3레벨: W 칸 열림 · 둘째 기술 배움")
	pl.rebuild_skills()
	check(pl.skill_usable(&"skill_w"), "W를 쓸 수 있다")
	var pool := w.data.skill_pool("berserker")
	check(pl.growth.item_blocked(pool["neoseol"]) == "" and pl.growth.item_blocked(pool["chidaleum"]) != "", "3레벨: 셋째 기술 열림, 넷째는 5레벨")


func test_rank_up_and_reset() -> void:
	var g := _grow()
	g.set_default_slots({"skill_q": "a1", "skill_w": "a2", "skill_e": "l1", "skill_r": "l2", "ult": "w1"})
	g.add_xp(1e12)   # 최고 레벨 = (최고 − 1)점
	var top := g.max_level() - 1
	var word := {"id": "w1", "kind": "word", "pair": ["l1", "l2"]}
	check(not g.learn(&"ult", word), "낱말(F)은 단련 점으로 배우지 않는다(두 글자로 켜짐)")
	check(g.item_blocked(word) != "", "두 글자를 배우기 전에는 낱말이 잠김")
	check(g.rank(&"skill_q") == 1 and not g.learn(&"skill_q", {}), "Q 기본 기술은 배운 채 시작(g1.3.191)")
	for k: StringName in [&"skill_w", &"skill_e", &"skill_r"]:
		check(g.learn(k, {}), "%s 배움" % k)
	check(g.learned.has("a2") and not g.learned.has("skill_w"), "배운 것은 칸 키가 아니라 기술 id로 남는다(g1.3.178)")
	check(g.item_blocked(word) == "" and g.rank(&"ult", word) == 1, "E·R 두 글자를 배우면 낱말이 켜진다(랭크 = 두 글자 중 낮은 쪽)")
	for i in 4:
		g.rank_up(&"skill_q")
	check(g.rank(&"skill_q") == 5 and not g.rank_up(&"skill_q"), "랭크 5에서 멈춤")
	check(is_equal_approx(g.rank_k(&"skill_q"), 1.8), "랭크 5 = 피해 +80%(12-23 장비 판 8: rank_k 0.2)")
	check(g.train_pts() == top - 3 - 4, "쓴 점 = 배움 3 + 랭크 4(첫 기술 랭크 1은 공짜)")
	g.reset_training()
	check(g.train_pts() == top and g.rank(&"skill_q") == 1 and g.rank(&"skill_w") == 0, "되돌리기는 점을 다 돌려주고 첫 기술은 남긴다")


func test_skill_slots_equip_and_old_save() -> void:
	var g := _grow()
	g.set_default_slots({"skill_q": "a1", "skill_w": "a2", "skill_e": "l1", "skill_r": "l2", "ult": "w1"})
	check(g.slot_skill(&"skill_q", {"id": "a3", "kind": "art"}) and g.skill_slots["skill_q"] == "a3", "Q에 다른 몸 기술을 끼움")
	check(not g.slot_skill(&"skill_q", {"id": "l3", "kind": "letter"}), "Q·W에는 룬 글자를 못 끼움")
	check(not g.slot_skill(&"ult", {"id": "w2", "kind": "word"}), "F(낱말)는 끼우지 않음 — E·R 짝이 정함")
	check(g.slot_skill(&"skill_w", {"id": "a3", "kind": "art"}) and g.skill_slots["skill_w"] == "a3" and g.skill_slots["skill_q"] == "a2",
		"다른 칸에 있던 기술을 끼우면 두 칸이 맞바뀜")
	var old := Growth.new()
	old.load_dict({"level": 10, "learned": {"skill_q": 3, "skill_e": 1}})
	old.set_default_slots({"skill_q": "a1", "skill_e": "l1"})
	check(old.learned.get("a1", 0) == 3 and old.learned.get("l1", 0) == 1 and not old.learned.has("skill_q"),
		"옛 저장(칸 키로 배운 것)은 그 칸의 기본 기술 id로 옮겨진다")


## g1.3.178: 칸에 끼운 기술이 바뀌면 Player.skills가 그 기술 정의로 바뀌고, F는 E·R 두 글자의 낱말이 된다.
func test_player_equip_rebuilds_skills_and_word() -> void:
	var w := _world()
	var pl := w.player
	check(str(pl.skills[&"skill_q"]["id"]) == "hoeri" and str(pl.skills[&"ult"]["id"]) == "sareum", "처음 칸 = 기본 loadout")
	check(pl.equip_skill(&"skill_w", "hoeri") and str(pl.skills[&"skill_w"]["id"]) == "hoeri" and str(pl.skills[&"skill_q"]["id"]) == "gareum",
		"Q의 몸 기술을 W에 끼우면 두 칸이 맞바뀜")
	check(not pl.equip_skill(&"skill_q", "jat"), "Q에는 룬 글자를 못 끼움")
	check(pl.equip_skill(&"skill_e", "salbyeol") and str(pl.skills[&"skill_r"]["id"]) == "jat", "E·R 글자도 맞바뀜")
	check(w.data.word_for("jat", "daenggim") == "sareum" and w.data.word_for("salbyeol", "chorong") == "haeneomi", "낱말 짝은 runes.json(순서 무관)")
	var g2 := Growth.new(w.data.balance["growth"], "berserker")
	g2.load_dict(pl.growth.to_dict())
	g2.set_default_slots(w.data.loadout("berserker"))
	check(g2.skill_slots["skill_w"] == "hoeri", "끼운 칸은 저장·불러오기에 남는다")


func test_glyph_gate_for_rune_letters() -> void:
	var g := _grow()
	g.add_xp(1e9)
	var def := {"id": "jat", "kind": "letter", "letter": "jat"}
	check(g.blocked_reason(&"skill_e", def) != "", "룬 글자는 그 글자를 찾아야 배운다(정해진 곳에서 확정 획득, 12-21 21:20)")
	g.glyphs.append("jat")
	check(g.learn(&"skill_e", def), "글자를 찾으면 배운다")


func test_vessel_gates_auto_runes() -> void:
	World.auto_default = true
	var w := _world()
	World.auto_default = false
	var g := w.player.growth
	check(g.vessel_slots() == 0, "1레벨 그릇 닫힘")
	check(not w.auto_ready("afterimage") and not w.auto_ready("blades"), "그릇에 없으면 자동 칸이 터지지 않는다")
	check(not w.blades_state()["active"], "칼날 룬도 꺼짐")
	for i in 3:
		w.gain_xp(w.player.xp_next())
	check(g.level == 4 and g.vessel_slots() == 1 and g.vessel == [""], "4레벨 그릇 1칸(빈 칸)")
	w.events.drain()
	w.player.teleport(w.map.spawn)
	_run(w, _cmd(w.player.pos), 0.1)
	if w.in_camp():
		var got := _kinds(w.events.drain(), &"rune_gained")
		check(not got.is_empty(), "야영지에서 세라의 첫 룬")
	else:
		w.give_class_rune("sera_gift")   # 시험 지도에 야영지가 없으면 같은 길을 바로 부른다
	var first := Growth.rune_id("berserker", "afterimage")
	check(g.runes.has(first) and g.vessel[0] == first, "첫 룬 = 직업 auto 칸 첫 번째(잔영 룬), 빈 칸에 바로 담김")
	check(w.auto_ready("afterimage") and not w.auto_ready("blades"), "담긴 룬만 터진다")
	w.give_class_rune("first_named")
	check(g.runes.size() == 2 and g.vessel.size() == 1, "두 번째 룬은 칸이 없어 가방(가진 룬)에만")
	check(g.set_vessel(0, g.runes[1]) and w.auto_ready("blades") and not w.auto_ready("afterimage"), "그릇 룬을 바꿔 담는다")


func test_enemy_level_scales_hp_dmg_xp_and_diff() -> void:
	var w := _world()
	var r := w.map_lv_range("dungeon_02")
	check(r == Vector2i(21, 25), "무너진 룬 광산 = world.json 21~25 (%s)" % r)
	var e := w.add_enemy("husk", w.player.pos + Vector2(5, 0))
	var hp1 := e.hp_max
	var dmg1 := e.dmg
	var gr: Dictionary = w.data.balance["growth"]
	e.set_level(11, pow(float(gr["enemy_hp_lv"]), 10.0), pow(float(gr["enemy_dmg_lv"]), 10.0))
	check(is_equal_approx(e.hp_max, hp1 * pow(1.0527, 10.0)), "체력 × 1.0527^(L−1)")
	check(is_equal_approx(e.dmg, dmg1 * pow(1.03, 10.0)), "피해 × 1.03^(L−1)")
	check(is_equal_approx(w.out_k(e, "combo", &""), 0.6), "10레벨 위 적: 주는 피해 −40%(상한)")
	check(is_equal_approx(w.in_k(e), 1.4), "받는 피해 +40%(상한)")
	var xp := w.player.growth.kill_xp(10.0, "", 11)
	check(is_equal_approx(xp, 10.0 * float(gr["kill_xp_k"]) * 2.2), "경험치 × 퀘스트 몫 채움(kill_xp_k) × (1 + 0.12 × 10)")
	var xe := w.player.growth.kill_xp(10.0, "elite", 11)
	check(is_equal_approx(xe, xp * float(gr["elite_xp"])), "정예는 보통 적의 elite_xp배(0043)")


func test_spawned_enemies_get_map_levels() -> void:
	World.spawn_default = true
	var w := _world("ash_01")
	World.spawn_default = false
	var lo := 99
	var hi := 0
	for e in w.enemies:
		lo = mini(lo, e.level)
		hi = maxi(hi, e.level)
	check(not w.enemies.is_empty(), "들판에 적이 선다")
	check(lo >= 1 and hi <= 20 + 1, "잿빛 들판 적 레벨 1~20(네임드 +1) 안 (%d~%d)" % [lo, hi])
	check(hi > lo, "시작점에서 멀수록 높다")


func test_shards_camp_light_oaths() -> void:
	var w := _world()
	var g := w.player.growth
	var e := w.add_enemy("husk", w.player.pos + Vector2(1.5, 0))
	e.hp = 0.5
	w.hit_enemy(e, 1.0, 0.0, Vector2.RIGHT, "combo", &"")
	check(g.shards == int(g.cfg["shard_kill"]), "처치하면 빛 조각")
	g.add_shards(1000)
	check(g.oath_slots() == 2, "맹세 칸 2에서 시작")
	check(g.offer_shards(60) == 1 and g.camp_light() == 1 and g.oath_slots() == 3, "잿불 60을 바치면 빛 단계 1 → 칸 3")
	check(g.offer_shards(99999) == -1, "가진 것보다 많이는 못 바침")
	var hp0 := w.player.hp_max
	check(g.set_oath("life", true) and g.set_oath("might", true) and g.set_oath("guard", true), "맹세 셋 켬")
	check(not g.set_oath("gale", true), "칸이 차면 더 못 켬")
	w.player.refresh_stats()
	check(is_equal_approx(w.player.hp_max, hp0 * 1.08), "생명의 맹세 +8%")
	check(g.set_oath("guard", false) and g.set_oath("gale", true), "바꿔 켜기는 무료")


func test_save_dict_roundtrip() -> void:
	var g := _grow("mage")
	g.add_xp(5000.0)
	g.learn(&"skill_q", {})
	g.give_rune(Growth.rune_id("mage", "wave"))
	g.add_shards(77)
	g.flags["sera_gift"] = true
	g.bag_add({"id": "x", "kind": "test"})
	var d := JSON.parse_string(JSON.stringify(g.to_dict())) as Dictionary   # 파일에 쓰고 읽는 것과 같게
	var h := _grow("mage")
	h.load_dict(d)
	check(h.level == g.level and is_equal_approx(h.xp, g.xp), "레벨·경험치")
	check(h.rank(&"skill_q") == 1 and h.train_pts() == g.train_pts(), "배운 기술·남은 점")
	check(h.vessel == g.vessel and h.runes == g.runes, "그릇·가진 룬")
	check(h.shards == 77 and h.flags.has("sera_gift") and h.bag.size() == 1, "빛 조각·한 번뿐인 일·가방")
	d["learned"] = {"skill_q": 5, "skill_w": 5, "skill_e": 5, "skill_r": 5, "ult": 5}
	h.load_dict(d)
	check(h.spent() <= h.level - 1, "점보다 많이 쓴 저장은 되돌린다")


func test_save_slot_roundtrip_world() -> void:
	SaveStore.dir = "user://test_saves"
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	check(SaveStore.list().all(func(m: Dictionary) -> bool: return m.is_empty()), "빈 슬롯 넷")
	var w := _world("ash_01")
	w.save_name = "시험 방랑자"
	w.set_class("hunter")
	w.player.growth.set_open_all(false)
	w.gain_xp(5000.0)
	w.player.growth.learn(&"skill_q", w.player.skills[&"skill_q"])
	var lamp := ""
	for mk in w.map.markers_of("lamp"):
		if str(mk.get("hold", "")) == "":
			lamp = str(mk["id"])
			w.lit_lamps[w.map.id + "/" + lamp] = true
			w.player.place(MapDef.marker_pos(mk) + Vector2(3, 0))
			break
	check(SaveStore.write(1, SaveStore.pack(w, "시험", 123, "들판")), "슬롯 2에 씀")
	var metas := SaveStore.list()
	check(metas[0].is_empty() and str(metas[1]["name"]) == "시험 방랑자" and int(metas[1]["level"]) == w.player.level, "목록에 이름·레벨")
	var w2 := World.new(default_data(), 7, "test_open")
	SaveStore.apply(w2, SaveStore.read(1))
	check(w2.player.class_id == "hunter" and w2.save_name == "시험 방랑자", "직업·이름")
	check(w2.player.level == w.player.level and w2.player.growth.rank(&"skill_q") == 1, "레벨·배운 기술")
	check(not w2.player.growth.open_all, "불러온 캐릭터는 칸이 닫힌 성장")
	check(w2.map.id == "ash_01", "들판 지도에서")
	if lamp != "":
		check(w2.is_lamp_lit(lamp), "밝힌 등불이 남음")
		check(w2.player.pos.distance_to(w.player.pos) < 8.0, "저장 지점(밝힌 등불) 곁에서 다시 시작 (%.1fm)" % w2.player.pos.distance_to(w.player.pos))
	SaveStore.erase(1)
	check(not SaveStore.exists(1), "지우기")
	SaveStore.dir = SaveStore.DIR


## g1.3.179 스킬 창: 모든 기술이 그림·이름·글자를 가졌고, 룬 글자 12·낱말 6이 다 그림을 가지며, 직업 고르기 화면이 기본 칸을 읽는다.
func test_skill_book_items_have_icons_and_names() -> void:
	var data := default_data()
	var letters: Dictionary = data.runes.get("letters", {})
	var words: Dictionary = data.runes.get("words", {})
	var nl := 0
	for lid: String in letters:
		if not lid.begins_with("_"):
			nl += 1
			check(UiKit.ICON_ORDER.has("r_" + lid), "룬 글자 그림 r_%s" % lid)
			check(str((letters[lid] as Dictionary).get("where", "")) != "", "룬 글자 %s 얻는 곳" % lid)
	eq(nl, 12, "룬 글자 수")
	var nw := 0
	for wid: String in words:
		if not wid.begins_with("_"):
			nw += 1
			check(UiKit.ICON_ORDER.has("w_" + wid), "낱말 그림 w_%s" % wid)
	eq(nw, 6, "낱말 수")
	for cid: String in data.class_ids():
		var pool := data.skill_pool(cid)
		for id: String in pool:
			var def: Dictionary = pool[id]
			check(ActionBar.def_icon(def) != "", "%s.%s 그림" % [cid, id])
			check(str(def.get("name", "")) != "" and str(def.get("rune", "")) != "", "%s.%s 이름·글자" % [cid, id])
			if str(def["kind"]) == "art":
				check(str(def.get("gloss", "")) != "", "%s.%s 글자 뜻" % [cid, id])
				check(int(def.get("lv", 0)) >= 1, "%s.%s 열리는 레벨" % [cid, id])
			if str(def["kind"]) == "letter":
				check(letters.has(str(def.get("letter", ""))), "%s.%s 글자가 runes.json에" % [cid, id])
			if str(def["kind"]) == "word":
				check((def.get("pair", []) as Array).size() == 2, "%s.%s 두 글자 짝" % [cid, id])
		# g1.3.191: 기본 Q = 1레벨 몸 기술(배운 채 시작), 몸 기술은 16레벨 안에 다 열림(시트 기술_기준)
		var q := str(data.loadout(cid).get("skill_q", ""))
		eq(int((pool[q] as Dictionary).get("lv", 0)), 1, "%s 기본 Q %s = 1레벨" % [cid, q])
		for id: String in pool:   # 전직 기술(g1.3.289 path)은 빼고 — 대표 기술 15 · 둘째 기술 45(시트 02 전직)
			var pd: Dictionary = pool[id]
			if str(pd["kind"]) == "art" and str(pd.get("path", "")) == "":
				check(int(pd["lv"]) <= 16, "%s.%s 16레벨 안에 열림" % [cid, id])
			elif str(pd["kind"]) == "art":
				eq(int(pd["lv"]), 15 if int(pd.get("adv", 1)) == 1 else 45, "%s.%s 전직 기술 레벨" % [cid, id])
		# 직업 고르기 화면(주인공 없이 balance에서 바로) — g1.3.178 뒤 빈 이름이 나오던 것
		var cs := ClassSelect.new()
		cs.data = data
		for k: String in ["skill_q", "skill_w", "skill_e", "skill_r", "ult"]:
			check(data.loadout_skills(cid).has(k), "%s 기본 칸 %s" % [cid, k])
			check(str(cs.skill_info(cid, k).get("name", "")) != "", "%s %s 직업 고르기 설명" % [cid, k])
			check(cs.call("_skill_rune", cid, k) != "", "%s %s 직업 고르기 글자" % [cid, k])
			check(UiKit.ICON_ORDER.has(str(cs.call("_icon", cid, k))), "%s %s 직업 고르기 그림" % [cid, k])
		cs.free()


## 스킬 창 단추가 부르는 길: 기술 id로 배우기 → 칸에 끼우기(맞바꿈) → 랭크 올리기.
func test_skill_book_learn_equip_by_id() -> void:
	var w := _world()
	var pl := w.player
	pl.set_level(10, 0.0)
	var pool := w.data.skill_pool("berserker")
	var g := pl.growth
	check(g.learn(&"gareum", pool["gareum"]), "id로 몸 기술 배우기")
	check(g.rank(&"hoeri") == 1 and not g.learn(&"hoeri", pool["hoeri"]), "첫 기술(잿불 폭풍)은 배운 채")
	check(pl.equip_skill(&"skill_q", "gareum"), "Q에 단죄")
	eq(str(pl.skills[&"skill_q"]["id"]), "gareum", "Q = 단죄")
	eq(str(pl.skills[&"skill_w"]["id"]), "hoeri", "W = 잿불 폭풍(맞바꿈)")
	check(g.rank_up(&"gareum", pool["gareum"]), "랭크 올리기")
	eq(g.rank(&"skill_q", pl.skills[&"skill_q"]), 2, "칸으로 읽어도 같은 랭크")
	check(not pl.equip_skill(&"skill_e", "gareum"), "몸 기술은 E에 못 끼움")


## g1.3.190 지적 9(찍기 단추가 작음 → 줄을 눌러 바로 찍기)를 새 스킬 창에: 목록 줄 두 번 누르기 = 배우기, 다시 = 랭크 올리기, 못 얻은 글자는 안 배워짐.
func test_skill_book_row_twice_learns_then_ranks() -> void:
	var w := _world()
	var pl := w.player
	var g := pl.growth
	g.set_open_all(false)
	pl.set_level(10, 0.0)
	var win := InfoWindow.new()
	win.setup(w, null)
	var pts := g.train_pts()
	check(pts >= 3, "단련 점 %d" % pts)
	win.call("_press", "row", "neoseol")
	eq(g.rank(&"neoseol"), 1, "줄 두 번 = 배우기")
	win.call("_press", "row", "neoseol")
	eq(g.rank(&"neoseol"), 2, "다시 두 번 = 랭크 올리기")
	eq(g.train_pts(), pts - 2, "점 두 개 씀")
	win.call("_press", "row", "jat")
	eq(g.rank(&"jat"), 0, "얻지 못한 글자는 줄을 눌러도 안 배워짐")
	eq(g.train_pts(), pts - 2, "점 그대로")
	win.free()


## 초반에 받는 피해(g1.3.221): 5레벨까지 가장 작고, 레벨이 오르면 늘어 16레벨에 제값.
func test_early_hurt_curve() -> void:
	var g := _world().player.growth
	var last := 0.0
	for lv in range(1, 21):
		g.level = lv
		var k := g.early_hurt_k()
		check(k >= last and k <= 1.0, "레벨 %d 받는 피해 배 %.2f — 줄지 않음" % [lv, k])
		last = k
		if lv <= int(g.cfg["early_hurt_from"]):
			check(is_equal_approx(k, float(g.cfg["early_hurt"])), "레벨 %d까지 같은 값" % lv)
	check(last == 1.0, "끝나면 제값")


## 자동 룬 공명(g1.3.369, 장비 판 8): 그릇 자동 룬 계열 + 기술 속성 돌 계열을 함께 셈 → 2·3·4·5개에 그 계열 피해 +8·24·40·55%.
func test_auto_rune_resonance() -> void:
	var w := _world()
	var g := w.player.growth
	var e := w.add_enemy("dummy", w.player.pos + Vector2(3, 0))
	g.vessel = ["berserker.wave", "", "", "", ""]
	w.reso_dirty()
	var base_wave := w.out_k(e, "auto", &"wave")
	near(w.reso_k("ember"), 0.0, 0.001, "잿불 하나 = 공명 없음")
	g.vessel = ["berserker.wave", "berserker.blades", "", "", ""]
	w.reso_dirty()
	near(w.reso_k("ember"), 0.08, 0.001, "잿불 둘 = +8%")
	near(w.out_k(e, "auto", &"wave") / base_wave, 1.08, 0.001, "잿불 자동 룬 피해 +8%")
	var after := w.out_k(e, "auto", &"afterimage")
	g.vessel = ["berserker.wave", "berserker.blades", "berserker.afterimage", "", ""]
	w.reso_dirty()
	near(w.out_k(e, "auto", &"afterimage") / after, 1.0, 0.001, "칼날 하나뿐인 잔향은 그대로")
	var sk0 := w.out_k(e, "skill", &"skill_q")
	w.player.skills[&"skill_q"]["elems"] = {"ember": 0.2}
	w.reso_dirty()
	eq(int(w.reso_counts().get("ember", 0)), 3, "속성 돌도 함께 셈(자동 룬 둘 + 돌 하나)")
	near(w.reso_k("ember"), 0.24, 0.001, "셋 = +24%")
	near(w.out_k(e, "skill", &"skill_q") / sk0, 1.24, 0.001, "잿불 돌을 낀 기술 피해도 +24%")
	g.vessel = ["berserker.wave", "berserker.blades", "berserker.burst", "", ""]
	for k: StringName in [&"skill_w", &"skill_e"]:
		w.player.skills[k]["elems"] = {"ember": 0.1}
	w.reso_dirty()
	near(w.reso_k("ember"), 0.55, 0.001, "여섯(다섯 넘음) = +55%")
	eq(w.reso_top(), "ember", "공명 색 = 가장 많이 모인 계열")
	World.release_made()
