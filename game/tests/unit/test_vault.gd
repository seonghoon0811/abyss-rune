extends TestCase
## 룬 금고 상자(g1.3.199): 탭 넷 · 60칸 · 차면 다음 탭 · 탭 사기 8까지 · 이름 · 정렬 · 찾기 · 옮기기 · 옛 보관함 파일 옮기기.


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _cfg() -> Dictionary:
	return default_data().balance["gear"]["vault"]


func _it(slot: String, grade: int, ilvl: int, name := "") -> Dictionary:
	return {"slot": slot, "grade": grade, "ilvl": ilvl, "name": name if name != "" else "%s-%d-%d" % [slot, grade, ilvl], "lines": []}


func test_tabs_fill_and_overflow() -> void:
	var v := Vault.new(_cfg())
	_eq(v.tabs.size(), 4, "탭 넷으로 시작")
	for i in 61:
		v.put(_it("helm", 2, i))
	_eq(v.items(0).size(), 60, "첫 탭 60칸")
	_eq(v.items(1).size(), 1, "넘친 것은 다음 탭")
	_eq(v.count(), 61, "모두 61")


func test_buy_tabs_until_max() -> void:
	var v := Vault.new(_cfg())
	_eq(int(v.next_tab_cost()["light"]), 300, "다섯째 탭 300")
	for i in 4:
		check(v.buy_tab(), "탭 사기 %d" % (i + 5))
	_eq(v.tabs.size(), 8, "8까지")
	check(v.next_tab_cost().is_empty() and not v.buy_tab(), "더 못 늘림")


func test_sort_find_rename_move() -> void:
	var v := Vault.new(_cfg())
	v.put(_it("ring", 2, 10))
	v.put(_it("weapon", 2, 5))
	v.put(_it("weapon", 3, 3, "잿불의 송곳니"))
	v.put(_it("weapon", 3, 9))
	v.sort_tab(0)
	var a := v.items(0)
	_eq(str(a[0]["slot"]), "weapon", "무기 먼저")
	_eq(int(a[0]["ilvl"]), 9, "같은 등급이면 레벨 높은 것")
	_eq(int(a[2]["grade"]), 2, "등급 높은 것 먼저")
	_eq(str(a[3]["slot"]), "ring", "반지 끝")
	_eq(v.find("송곳니"), [[0, 1]], "이름 찾기")
	_eq(v.find("반지").size(), 1, "부위 이름 찾기")
	check(v.rename(1, "  잿불 장비  ") and str(v.tabs[1]["name"]) == "잿불 장비", "탭 이름")
	check(v.move(0, 1, 1, 0), "옮기기")
	_eq(str(v.items(1)[0]["name"]), "잿불의 송곳니", "다른 탭으로")


func test_old_stash_file_migrates() -> void:
	var items: Array = []
	for i in 70:
		items.append(_it("boots", 2, i))
	var v := Vault.from_dict({"v": 1, "items": items}, _cfg())
	_eq(v.items(0).size(), 60, "옛 보관함 → 첫 탭")
	_eq(v.items(1).size(), 10, "넘친 것 → 둘째 탭")
	var v2 := Vault.from_dict(JSON.parse_string(JSON.stringify(v.to_dict())), _cfg())
	_eq(v2.count(), 70, "새 형식 다시 읽음")


func test_world_vault_flow() -> void:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	var g := w.player.growth
	g.bag_add(_it("helm", 2, 4))
	g.add_shards(1000)
	w.start_talk("vault", w.player.pos)   # 룬 금고 상자(12-23 두르간에서 뗌)
	_eq(w.vault_do("tab", 2), "", "셋째 탭 보기")
	check(w.stash_put(0), "맡김")
	_eq(w.vault.items(2).size(), 1, "지금 탭에 들어감")
	_eq(w.vault_do("buy_tab"), "", "탭 사기")
	_eq(g.shards, 700, "빛 조각 300")
	_eq(w.vault.tabs.size(), 5, "탭 다섯")
	check(w.stash_take(0), "꺼냄")
	_eq(g.bag.size(), 1, "짐으로")
