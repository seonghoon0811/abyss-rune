extends TestCase
## 장비 12칸(12-23 성훈 님 카드: 무기·보조·투구·견갑·상의·장갑·하의·장화·목걸이·허리띠·반지 둘): 끼기·떨굼·저장.


func _world() -> World:
	var w := World.new(default_data(), 3, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, slot: String, sd: int) -> Dictionary:
	var rng := Rng.new(77 + sd * 13)
	return Gear.roll_item(w.data.balance["gear"], 20, "named", rng, w.player.class_id, w.data.balance["classes"], 900 + sd, 2, slot, 2)


func test_twelve_keys() -> void:
	check(Gear.EQUIP_KEYS.size() == 12, "칸 열둘: %d" % Gear.EQUIP_KEYS.size())
	for k: String in ["offhand", "shoulder", "pants", "belt", "ring2"]:
		check(Gear.EQUIP_KEYS.has(k), "칸 %s 있음" % k)


func test_equip_new_slots_and_save() -> void:
	var w := _world()
	var g := w.player.growth
	var sd := 0
	for slot: String in ["helm", "shoulder", "armor", "gloves", "pants", "boots", "amulet", "belt", "ring", "ring"]:
		var it := _item(w, slot, sd)
		sd += 1
		check(str(it.get("slot", "")) == slot, "굴린 장비 부위 = %s (%s)" % [slot, str(it.get("slot", ""))])
		g.bag_add(it)
		var k := g.equip_from_bag(g.bag.size() - 1)
		check(k != "", "%s 끼기" % slot)
	check(g.equip.has("ring1") and g.equip.has("ring2"), "반지 둘이 두 칸에")
	for k: String in ["shoulder", "pants", "belt"]:
		check(g.equip.has(k), "새 칸 %s에 낌" % k)
	# 저장 → 불러오기
	var d := g.to_dict()
	var w2 := _world()
	w2.player.growth.load_dict(JSON.parse_string(JSON.stringify(d)))
	for k: String in g.equip:
		check(w2.player.growth.equip.has(k) and str((w2.player.growth.equip[k] as Dictionary).get("slot", "")) == str((g.equip[k] as Dictionary).get("slot", "")), "저장 뒤 %s 그대로" % k)


func test_offhand_locked_without_kit() -> void:
	var w := _world()
	var g := w.player.growth
	check(g.offhand_kind == "", "지금 무기(양손)는 보조 칸 잠김")
	var it := {"slot": "offhand", "kind": "shield", "cls": g.class_id, "grade": 2, "lines": []}
	check(not g.can_equip(it), "잠긴 보조 칸엔 못 낌")


func test_drops_cover_new_slots() -> void:
	var w := _world()
	var seen := {}
	var rng := Rng.new(5)
	for i in 600:
		var it := Gear.roll_item(w.data.balance["gear"], 20, "named", rng, w.player.class_id, w.data.balance["classes"], 2000 + i)
		seen[str(it.get("slot", ""))] = int(seen.get(str(it.get("slot", "")), 0)) + 1
	print("  떨굼 600개 부위별: %s" % str(seen))
	for s: String in ["shoulder", "pants", "belt", "helm", "ring", "weapon"]:
		check(int(seen.get(s, 0)) > 0, "%s 떨어짐" % s)
	check(int(seen.get("offhand", 0)) == 0, "보조 칸 없는 직업엔 보조 장비 안 떨어짐")


func test_new_slot_lines_scaled() -> void:
	# 새 칸 넷은 줄 값을 깎아(시트 04 O열 line_k) 칸이 늘어도 힘이 부풀지 않게
	var w := _world()
	for s: String in ["shoulder", "pants", "belt"]:
		var it := _item(w, s, 40)
		check(is_equal_approx(Gear.line_k(it), 0.5), "%s 줄 몫 0.5 (%.2f)" % [s, Gear.line_k(it)])
	check(is_equal_approx(Gear.line_k(_item(w, "helm", 41)), 1.0), "투구 줄 몫 1")


func test_offhand_opens_with_sword_and_shield() -> void:
	var w := _world()
	w.set_weapon("sns")
	var g := w.player.growth
	check(g.offhand_kind == "shield", "검과 방패 = 방패 보조 칸 (%s)" % g.offhand_kind)
	var it := {}
	for sd in 30:   # 보조 굴림은 이 직업이 쥘 수 있는 보조(방패·손도끼) 가운데 하나
		var rng := Rng.new(9 + sd)
		it = Gear.roll_item(w.data.balance["gear"], 20, "named", rng, w.player.class_id, w.data.balance["classes"], 3000 + sd, 2, "offhand", 2)
		if str(it.get("kind", "")) == "shield":
			break
	check(str(it.get("slot", "")) == "offhand" and str(it.get("kind", "")) == "shield", "보조 굴림 = 방패 (%s %s)" % [str(it.get("slot", "")), str(it.get("kind", ""))])
	g.bag_add(it)
	check(g.equip_from_bag(g.bag.size() - 1) == "offhand", "방패를 보조 칸에 낌")
	check(g.offhand_on(), "보조 칸 능력치가 셈에 들어감")
	w.set_weapon("gs")
	check(not w.player.growth.offhand_on(), "대검으로 바꾸면 낀 채로 잠김(능력치 안 셈)")
