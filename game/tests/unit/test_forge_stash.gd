extends TestCase
## 두르간 대장간·보관함(g1.3.186): 다시 새기기(한 장비 한 줄만)·한 단 깊게(장비당 횟수·Ⅴ 끝)·부수기 · 보관함 맡기기·꺼내기·
## 함께 쓰는 저장 · 각인된 장비 두 말 이름 · 창(TalkWindow) 흐름.

var _wins: Array[Control] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for tw in _wins:
			if is_instance_valid(tw):
				tw.free()


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, ilvl := 20, slot := "armor") -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(5 + grade)
	return Gear.roll_item(cfg, ilvl, "named", rng, w.player.class_id, w.data.balance["classes"], 900 + grade, grade, slot)


func test_rare_names_are_titles_not_rune_lists() -> void:
	var w := _world()
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(2)
	var seen := {}
	for i in 300:
		var it := Gear.roll_item(cfg, 25, "named", rng, "berserker", w.data.balance["classes"], i)
		var n := str(it["name"])
		check(not n.contains("스민 ") and not n.contains("새긴 "), "룬 이름을 이어 붙인 이름 아님: " + n)
		if int(it["grade"]) == 3:
			check(n.contains("의 ") and str(it["base_name"]) != "", "각인된 = 「첫말의 끝말」 + 바탕 이름: %s / %s" % [n, it["base_name"]])
			seen[n] = true
		elif int(it["grade"]) == 2:
			check(n == str(it["base_name"]), "룬 스민 = 바탕 이름: " + n)
	check(seen.size() > 20, "각인된 이름이 여럿(%d)" % seen.size())


func test_forge_only_at_durgan() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(500)
	g.bag_add(_item(w, 3))
	check(w.forge("bag:0", "reroll", 0) != "", "말 걸지 않으면 못 함")
	w.start_talk("sera", w.player.pos)
	check(w.forge("bag:0", "reroll", 0) != "", "세라는 대장간 아님")
	w.end_talk("t")
	w.start_talk("durgan", w.player.pos)
	check(w.forge("bag:0", "reroll", 0) == "", "두르간에게서는 됨")


func test_reroll_locks_one_line() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(1000)
	var it := _item(w, 3)
	g.bag_add(it)
	w.start_talk("durgan", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	var cost := Gear.reroll_cost(cfg, it, 1)
	check(cost == int(cfg["forge"]["reroll"][1]), "각인된 다시 새기기 값 %d" % cost)
	var before := g.shards
	check(w.forge("bag:0", "reroll", 1) == "", "둘째 줄 다시 새김")
	check(g.shards == before - cost, "조각이 나감")
	var cur: Dictionary = g.bag[0]
	check(int(cur["forged_line"]) == 1, "새길 줄 = 1로 굳음")
	check(w.forge("bag:0", "reroll", 0) != "", "다른 줄은 못 건드림")
	check(w.forge("bag:0", "reroll", 1) == "", "같은 줄은 또 됨")
	var runes := {}
	for l: Dictionary in cur["lines"]:
		check(not runes.has(l["rune"]), "같은 룬 두 줄 없음")
		runes[l["rune"]] = true


func test_upgrade_limits() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(5000)
	var it := _item(w, 3, 10)
	g.equip["armor"] = it
	g._recount_gear()
	w.start_talk("durgan", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	var li := 0
	for i in (it["lines"] as Array).size():
		if str(it["lines"][i]["stat"]) != "rank" and int(it["lines"][i]["tier"]) <= 2:
			li = i
	var t0 := int(it["lines"][li]["tier"])
	var v0 := float(it["lines"][li]["val"])
	var hp0 := w.player.hp_max
	check(w.forge("equip:armor", "upgrade", li) == "", "한 단 깊게")
	var l: Dictionary = g.equip["armor"]["lines"][li]
	check(int(l["tier"]) == t0 + 1 and float(l["val"]) >= v0, "단계 +1 · 값은 안 내려감(%s → %s)" % [v0, l["val"]])
	var n := 1
	while w.forge("equip:armor", "upgrade", (li + n) % (it["lines"] as Array).size()) == "" and n < 10:
		n += 1
	check(n == int(cfg["forge"]["upgrade_max"]), "장비당 %d번까지(%d)" % [cfg["forge"]["upgrade_max"], n])
	check(w.player.hp_max >= hp0 - 0.01, "낀 장비 고치면 능력치 다시 셈")


func test_salvage_and_short() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 2))
	w.start_talk("durgan", w.player.pos)
	check(w.forge("bag:0", "reroll", 0).contains("모자람"), "조각 없으면 모자람")
	var n := w.forge_salvage(0)
	check(n == int(w.data.balance["gear"]["salvage"][1]) and g.bag.is_empty() and g.shards == n, "부수기 → 조각 %d" % n)


func test_stash_put_take_and_saved() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 2))
	g.bag_add(_item(w, 3))
	check(not w.stash_put(0), "말 걸지 않으면 못 맡김")
	w.start_talk("durgan", w.player.pos)
	check(not w.stash_put(0), "두르간 앞에선 못 맡김(12-23 금고는 상자로 뗌)")
	w.start_talk("vault", w.player.pos)
	check(w.stash_put(0) and w.stash.size() == 1 and g.bag.size() == 1, "맡김")
	check(w.stash_take(0) and w.stash.is_empty() and g.bag.size() == 2, "꺼냄")
	w.stash_put(1)
	var old_dir := SaveStore.dir
	SaveStore.dir = "user://test_saves_stash"
	check(SaveStore.write_vault(w.vault), "금고 씀")
	var back := SaveStore.read_vault(w.data.balance["gear"]["vault"])
	check(back.items(0).size() == 1 and str(back.items(0)[0]["name"]) == str(w.stash[0]["name"]), "금고 다시 읽음(캐릭터 모두 같은 파일)")
	DirAccess.remove_absolute(SaveStore.stash_path())
	SaveStore.dir = old_dir


func test_forge_window_flow() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(300)
	g.equip["armor"] = _item(w, 3)
	g._recount_gear()
	var tw := TalkWindow.new()
	tw.setup(w)
	_wins.append(tw)
	w.start_talk("durgan", w.player.pos)
	for e in w.events.drain():
		if e["kind"] == &"npc_talk":
			tw.open(e)
	check(tw.row_labels().has("장비 손보기") and not tw.row_labels().has("보관함 열기"), "두르간 시설 = 장비 손보기만: %s" % str(tw.row_labels()))
	tw.choose_label("forge")
	check(tw.mode() == "forge", "장비 손보기 = 잿불 화로 창으로 넘어감")
	# 잿불 화로(g1.3.195): 낀 갑옷을 고르고 빛 붓기 → 빛 단계 1, 빛 조각 줆
	var cw := CraftWindow.new()
	cw.setup(w)
	_wins.append(cw)
	cw.open("durgan")
	cw._click("equip", "armor", false)
	var s0 := g.shards
	cw._do("pour")
	check(int(g.equip["armor"].get("lit", 0)) == 1 and g.shards < s0, "빛 붓기 +1: lit %s, 빛 조각 %d → %d" % [str(g.equip["armor"].get("lit", 0)), s0, g.shards])
	cw.close()
	tw.back_to_talk()
	w.end_talk("done")
	w.start_talk("vault", w.player.pos)   # 룬 금고 상자 = 열면 바로 보관함
	for e in w.events.drain():
		if e["kind"] == &"npc_talk":
			tw.open(e)
	check(tw.mode() == "stash", "보관함 모드")
