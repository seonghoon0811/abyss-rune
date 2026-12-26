extends TestCase
## 등불(src/sim/lantern.gd, balance lantern): 룬 얻기 · 빛 · 켜기 · 기술에 걸기 · 저장.


func _world(map := "test_open", cls := "berserker") -> World:
	var d := default_data()
	d.class_id = cls
	var w := World.new(d, 5, map)
	w.enemies.clear()
	w.player.growth.set_open_all(false)
	return w


func test_every_rune_is_complete() -> void:
	var d := default_data()
	var runes: Dictionary = d.balance["lantern"]["runes"]
	var letters: Dictionary = d.runes["letters"]
	check(runes.size() == 12, "룬 열둘")
	var places := {}
	for id: String in runes:
		var r: Dictionary = runes[id]
		check((r["steps"] as Array).size() == 3, "%s 세 단" % id)
		for nid: String in r["steps"]:
			check((d.balance["passive"]["nodes"] as Dictionary).has(nid) or (d.balance["lantern"]["nodes"] as Dictionary).has(nid), "%s 효과 %s 있음" % [id, nid])
		for m: String in r["hang"]:
			check((d.balance["mods"] as Dictionary).has(m) and (r["hang"][m] as Array).size() == 3, "%s 걸기 %s" % [id, m])
		var gt: Dictionary = (r["get"] as Dictionary).duplicate()
		var lt: Dictionary = letters[str(r["same_place"])]["get"]
		check(str(gt["how"]) == str(lt["how"]) and str(gt.get("map", "")) == str(lt.get("map", "")) and str(gt.get("id", "")) == str(lt.get("id", "")),
			"%s: 같은 자리의 룬 기술과 얻는 곳이 같음" % id)
		places["%s/%s/%s" % [gt["how"], gt.get("map", ""), gt.get("id", "")]] = true
	check(places.size() == 12, "자리마다 룬 하나씩 (%d)" % places.size())


func test_light_grows() -> void:
	var w := _world()
	var g := w.player.growth
	g.level = 1
	check(g.lantern.light() == 0, "처음엔 빛 없음")
	g.level = 4
	check(g.lantern.light() == 1, "레벨 4에 첫 빛")
	g.level = 14
	check(g.lantern.light() == 5, "레벨 14에 다섯 (%d)" % g.lantern.light())
	g.level = 100
	check(g.lantern.light() == 26, "레벨 100에 스물여섯 (%d)" % g.lantern.light())
	w.player.set_lamps(25)
	check(g.lantern.light() == 28, "등 열둘마다 하나 더")
	w.player.set_lamps(999)
	check(g.lantern.light() == 36, "등에서 오는 빛은 열까지")


func test_light_up_and_dim() -> void:
	var w := _world()
	var g := w.player.growth
	g.level = 8   # 빛 셋
	check(not g.lantern.light_up("burst"), "안 가진 룬은 못 켬")
	g.lantern.gain("burst")
	check(g.lantern.light_up("burst") and g.tree_on("str.burst1"), "첫 단(빛 1)을 켜면 효과가 켜짐")
	check(g.lantern.light_up("burst") and g.tree_on("str.burst2"), "둘째 단(빛 2)")
	check(g.lantern.left() == 0 and not g.lantern.light_up("burst"), "빛이 모자라면 못 켬: %s" % g.lantern.why_not("burst"))
	check(g.lantern.dim("burst") and g.lantern.left() == 2 and not g.tree_on("str.burst2") and g.tree_on("str.burst1"), "끄면 빛이 그대로 돌아옴")


func test_hang_on_skill() -> void:
	var w := _world()
	var pl := w.player
	var g := pl.growth
	g.level = 7
	g.lantern.gain("sweep")
	g.lantern.gain("burst")
	pl.rebuild_skills()
	var before := str(pl.skills[&"skill_q"])
	check(g.lantern.hang("sweep", "hoeri"), "룬을 기술에 걸기")
	pl.rebuild_skills()
	check(str(pl.skills[&"skill_q"]) != before, "건 기술의 모양이 바뀜")
	check(not g.lantern.hang("burst", "hoeri"), "레벨 7에는 한 기술에 하나")
	check(g.lantern.hang("sweep", "gareum") and g.lantern.hung_on("hoeri").is_empty(), "옮겨 걸면 앞 기술에서 빠짐")
	g.level = 36
	check(g.lantern.hang("burst", "gareum") and g.lantern.stones("gareum").size() == 3, "레벨 36부터 둘")
	check(g.lantern.hang("sweep", "") and g.lantern.hung_on("gareum") == ["burst"], "거두기")


func test_found_at_places() -> void:
	var w := _world("ash_01")
	var g := w.player.growth
	w.events.drain()
	w.letter_found("stele", {"id": "아무 비석"})
	check(g.lantern.owned.is_empty(), "다른 비석은 룬이 없음")
	w.letter_found("stele", {"id": "w_stele_king"})
	check(g.lantern.owned == ["sweep"] and g.glyphs == ["salbyeol"], "왕의 다리 비석 = 휩쓸기의 룬 + 룬 기술")
	w.letter_found("sera", {})
	w.letter_found("sera", {})
	check(g.lantern.owned == ["sweep", "burst"], "세라 = 폭발의 룬, 한 번만")
	var n := w.events.drain().filter(func(e: Dictionary) -> bool: return e["kind"] == &"lantern_rune").size()
	check(n == 2, "얻을 때마다 소식 하나")


func test_save_and_old_save() -> void:
	var w := _world()
	var g := w.player.growth
	g.level = 10
	g.lantern.gain("chain")
	g.lantern.gain("burst")
	g.lantern.light_up("chain")
	g.lantern.hang("chain", "hoeri")
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	var w2 := _world()
	w2.player.growth.load_dict(d)
	w2.player.set_growth(w2.player.growth)
	var l2 := w2.player.growth.lantern
	check(l2.owned == ["chain", "burst"] and l2.step_of("chain") == 1 and l2.hung_on("hoeri") == ["chain"], "저장하고 불러오면 그대로")
	check(w2.player.growth.tree_on("agi.arc1"), "불러온 뒤에도 켜져 있음")
	d.erase("lantern")
	d["glyphs"] = ["jat", "matbaram"]
	w2.player.growth.load_dict(d)
	check(l2.owned == ["burst", "gust"], "옛 저장: 이미 받은 자리의 룬을 줌 (%s)" % str(l2.owned))
	d["lantern"] = {"owned": ["burst"], "lit": {"burst": 3}, "hung": {}}
	d["level"] = 4
	w2.player.growth.load_dict(d)
	l2.fit()
	check(l2.spent() == 0, "받은 빛보다 많이 켠 저장은 끔")


func test_awaken_third_step() -> void:
	var w := _world("test_open", "berserker")
	var pl := w.player
	pl.growth.level = 60
	pl.growth.lantern.gain("awaken")
	for i in 3:
		pl.growth.lantern.light_up("awaken")
	check(pl.growth.tree_on("int.auto_all"), "깨움 셋째 단")
	w.auto_on = true
	w.step(PlayerCmd.new())
	pl.ult_n += 1
	w.step(PlayerCmd.new())
	check(w.auto_rush > 3.5, "맺음 기술 뒤 자동 룬이 몰아침")


## 스킬 장착 효과 글의 {값}이 모두 수치로 바뀌고, 단이 오르면 그 단의 값이 나온다.
func test_hang_line_shows_values() -> void:
	var g := _world().player.growth
	var lan := g.lantern
	for id: String in lan.ids():
		var line := lan.hang_line(id)
		check(not line.contains("{") and not line.contains("}"), "%s: %s" % [id, line])
		check(RegEx.create_from_string("[0-9]").search(line) != null, "%s 수치 있음" % id)
	check(lan.hang_line("burst").contains("25%, 투사체는 50%"), lan.hang_line("burst"))
	check(lan.hang_line("riposte").contains("60%, 투사체는 40%"), lan.hang_line("riposte"))
	lan.lit["echo"] = 3
	check(lan.hang_line("echo") == "투사체·베기 횟수 2 증가 (스킬 피해 30% 감소)", lan.hang_line("echo"))
