extends TestCase
## 야영지 시설(g1.3.176): 세라 「잿불 바치기」·「맹세」, 가면 쓴 행상인 「물건 보기」 — 규칙(World·Vendor·Growth)과 창(TalkWindow) 흐름.


func _world() -> World:
	var w := World.new(default_data(), 1, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _kinds(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)


var _wins: Array[TalkWindow] = []


func _window(w: World) -> TalkWindow:
	var tw := TalkWindow.new()
	tw.setup(w)
	_wins.append(tw)
	return tw


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for tw in _wins:
			if is_instance_valid(tw):
				tw.free()


func _talk(w: World, tw: TalkWindow, who: String) -> void:
	w.start_talk(who, w.player.pos)
	for e in w.events.drain():
		if e["kind"] == &"npc_talk":
			tw.open(e)


func test_services_only_while_talking_to_owner() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(100)
	check(w.offer_embers(10) == -1, "말 걸지 않고는 바칠 수 없다")
	check(g.shards == 100, "조각 그대로")
	w.start_talk("masked", w.player.pos)
	check(w.offer_embers(10) == -1, "행상인에게는 잿불을 바칠 수 없다")
	check(not w.set_oath("might", true), "행상인에게는 맹세를 걸 수 없다")
	w.end_talk("test")
	w.start_talk("sera", w.player.pos)
	check(w.buy("rune:x") != "", "세라에게서는 살 수 없다")
	check(w.offer_embers(10) == 0, "세라에게 10 바침(아직 단계 안 오름)")
	check(g.shards == 90 and g.offered == 10, "조각 90 · 바친 누계 10")


func test_offer_raises_camp_light_and_oath_slots() -> void:
	var w := _world()
	var tw := _window(w)
	var g := w.player.growth
	g.add_shards(70)
	_talk(w, tw, "sera")
	check(tw.row_labels().has("잿불 바치기") and tw.row_labels().has("맹세"), "세라 창에 시설 둘: %s" % str(tw.row_labels()))
	tw.choose_label("offer")
	var labels := tw.row_labels()
	check(labels.has("잿불 10 바치기") and labels.has("다음 빛 단계까지 60 바치기") and labels.has("가진 잿불 모두 바치기 (70)"),
		"바치기 줄 셋: %s" % str(labels))
	check(tw.body_text().contains("60"), "세라가 다음 단계까지 남은 양을 말함: " + tw.body_text())
	var slots0 := g.oath_slots()
	tw.choose_label("60")
	check(g.camp_light() == 1 and g.oath_slots() == slots0 + 1, "60 바치면 빛 1단계 · 맹세 칸 +1")
	var evs := w.events.drain()
	var off := _kinds(evs, &"embers_offered")
	check(off.size() == 1 and int(off[0]["up"]) == 1 and int(off[0]["stage"]) == 1, "소식 embers_offered(up 1)")
	check(tw.body_text().contains("넓어졌"), "세라가 원이 넓어졌다고 말함: " + tw.body_text())
	check(g.shards == 10, "남은 조각 10")
	# 모자라면 조각이 나가지 않음
	g.shards = 5
	tw._rebuild()
	tw.choose_label("10")
	check(g.shards == 5 and tw.body_text().contains("모자라"), "모자라면 안 나감: " + tw.body_text())


func test_offer_rows_vanish_at_last_stage() -> void:
	var w := _world()
	var tw := _window(w)
	var g := w.player.growth
	var last: int = (g.cfg["camp_light"] as Array).back()
	g.add_shards(last + 50)
	_talk(w, tw, "sera")
	tw.choose_label("offer")
	w.offer_embers(last)
	check(g.camp_light() == (g.cfg["camp_light"] as Array).size(), "마지막 빛 단계")
	tw._rebuild()
	check(tw.row_labels().size() == 1 and tw.row_labels()[0] == "돌아가기", "마지막 단계면 바치기 줄 없음(조각을 헛되이 태우지 않게): %s" % str(tw.row_labels()))
	check(g.shards == 50, "남은 조각 50 그대로")


func test_oaths_toggle_within_slots_and_apply() -> void:
	var w := _world()
	var tw := _window(w)
	var g := w.player.growth
	_talk(w, tw, "sera")
	tw.choose_label("oath")
	check(tw.row_labels().size() == (g.cfg["oaths"] as Dictionary).size() + 1, "맹세 12줄 + 돌아가기")
	var hp0 := w.player.hp_max
	tw.choose_label("life")
	check(g.oaths.has("life"), "생명의 맹세 켬")
	check(w.player.hp_max > hp0 * 1.07, "생명의 빛 +8%% 바로 반영: %.1f → %.1f" % [hp0, w.player.hp_max])
	tw.choose_label("might")
	check(g.oaths.size() == 2 and g.oath_slots() == 2, "칸 2 다 참")
	tw.choose_label("guard")
	check(not g.oaths.has("guard") and tw.body_text().contains("다 찼"), "칸이 차면 더 못 켬: " + tw.body_text())
	tw.choose_label("life")
	check(not g.oaths.has("life") and is_equal_approx(w.player.hp_max, hp0), "끄면 원래대로")
	tw.choose_label("guard")
	check(g.oaths.has("guard"), "뺀 자리에 다른 맹세(무료 교체)")


func test_vendor_sells_next_vessel_rune() -> void:
	var w := _world()
	var tw := _window(w)
	var g := w.player.growth
	g.set_open_all(false)   # 시험 기본은 모두 열기(새 캐릭터·불러오기는 main이 끔)
	g.add_shards(400)
	_talk(w, tw, "masked")
	tw.choose_label("shop")
	check(Vendor.stock(w).filter(func(s: Dictionary) -> bool: return str(s["kind"]) == "rune").is_empty(),
		"세라의 첫 룬 전엔 그릇 룬을 팔지 않음(장비·재료는 g1.3.198부터 팖)")
	tw.choose_label("돌아가기")
	g.level = 3
	g.flags["sera_gift"] = true
	var keys := Vendor.auto_keys(w)
	g.give_rune(Growth.rune_id(g.class_id, str(keys[0])))
	tw.choose_label("shop")
	var stock := Vendor.stock(w).filter(func(s: Dictionary) -> bool: return str(s["kind"]) == "rune")
	check(stock.size() == 1, "다음 차례 그릇 룬 하나만")
	var want := Growth.rune_id(g.class_id, str(keys[1]))
	check(str(stock[0]["id"]) == "rune:" + want, "다음 룬 = 차례의 두 번째: " + str(stock[0]["id"]))
	var price := int(stock[0]["price"])
	check(price == int(w.data.section("vendor")["rune_price"][1]), "값 = vendor.rune_price[가진 수 1] = %d" % price)
	tw.choose(0)   # 물건 고르기 → 설명 + 사기 줄
	check(tw.body_text().contains(str(price)) and tw.row_labels()[1].contains("사기"), "고르면 값을 말하고 「사기」 줄: %s" % str(tw.row_labels()))
	check(g.shards == 400, "고르기만 해선 안 나감")
	tw.choose(1)
	check(g.runes.has(want) and g.shards == 400 - price, "샀다: 룬 · 조각 %d" % g.shards)
	var evs := w.events.drain()
	var got := _kinds(evs, &"rune_gained")
	check(got.size() == 1 and str(got[0]["source"]) == "vendor", "소식 rune_gained(source vendor)")
	check(not bool(got[0]["in_vessel"]), "Lv3엔 그릇 1칸 → 담기지 않음(설명에 다음 칸 레벨)")
	check(str(Vendor.stock(w)[0]["id"]) == "rune:" + Growth.rune_id(g.class_id, str(keys[2])), "다음엔 세 번째 룬")
	# 모자랄 때
	g.shards = 10
	tw._rebuild()
	tw.choose(0)
	check(not tw.row_labels()[1].contains("사기") and tw.body_text().contains("모자라"), "모자라면 「사기」 줄 없음: " + tw.body_text())
	check(w.buy(str(Vendor.stock(w)[0]["id"])) != "" and g.shards == 10, "직접 불러도 못 삼")


func test_talk_memory_saved() -> void:
	var w := _world()
	w.start_talk("sera", w.player.pos)
	w.read_topic("torch")
	var st := w.save_state()
	var w2 := _world()
	w2.load_state(st)
	check(w2.talk_met.has("sera"), "만난 사람 저장")
	check(w2.talk_seen.size() == w.talk_seen.size(), "읽은 화제 저장(%d)" % w.talk_seen.size())


func test_lines_checked() -> void:
	var people := (default_data().npcs as Dictionary).duplicate(true)
	check(NpcTalk.check(people).is_empty(), "지금 데이터는 통과: %s" % str(NpcTalk.check(people)))
	(people["sera"]["lines"] as Dictionary).erase("oath_full")
	check(str(NpcTalk.check(people)).contains("oath_full"), "시설 말이 빠지면 데이터 검사에서 걸림")
