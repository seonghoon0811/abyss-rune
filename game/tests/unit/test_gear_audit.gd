extends TestCase
## 장비 기능 버그 점검(12-22, 장비 스레드에서 넘겨받음): 줍기·끼기·바꿔 끼기·빼기·짐 정리·옮기기·잠그기·여럿 부수기·
## 빛 붓기·룬 모으기·룬 옮기기·팔기·되사기·금고 넣고 빼기·저장 뒤 다시 켜기를 무작위 차례로 수백 번 하며 매번 잰다:
## ① 같은 장비(uid)가 둘이 되지 않음 ② 없어지면 안 되는 일(끼기·빼기·정리·옮기기·잠그기·금고·저장)에서 장비 수가 그대로
## ③ 짐은 칸 수를 넘지 않음 ④ 낀 칸과 부위가 맞고, 무기는 제 직업 것 ⑤ 저장 → 다시 켜기 뒤 짐·낀 것·금고가 같음.

var _fails := 0


func _world() -> World:
	var w := World.new(default_data(), 5, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _roll(w: World, sd: int, grade := 0, slot := "") -> Dictionary:
	var g := w.player.growth
	var gr := grade if grade > 0 else 1 + sd % 4
	var it := Gear.roll_item(w.data.balance["gear"], 10 + sd % 30, "named", w.rng, w.player.class_id, w.data.balance["classes"], g.next_uid, gr, slot, gr)
	g.next_uid += 1
	return it


## 모든 곳의 장비(짐 · 낀 것 · 금고 · 되사기 목록).
func _all(w: World) -> Array:
	var g := w.player.growth
	var out: Array = []
	out.append_array(g.bag)
	for k: String in g.equip:
		out.append(g.equip[k])
	var _s := w.stash
	for t in w.vault.tabs.size():
		out.append_array(w.vault.items(t))
	for b: Dictionary in g.shop.get("buyback", []):
		out.append(b["item"])
	out.append_array(g.shop.get("gear", []))   # 행상인 진열(산 것이 짐에 들어가며 진열에서 빠져야 함)
	return out


func _check_world(w: World, step: String) -> void:
	var g := w.player.growth
	var seen := {}
	for it: Dictionary in _all(w):
		var u := int(it.get("uid", -1))
		if seen.has(u):
			_fail("%s: 같은 장비 둘(uid %d %s)" % [step, u, str(it.get("name", ""))])
		seen[u] = true
	if g.bag.size() > g.bag_size():
		_fail("%s: 짐이 칸을 넘음 %d/%d" % [step, g.bag.size(), g.bag_size()])
	for k: String in g.equip:
		var it: Dictionary = g.equip[k]
		if Gear.slot_of_key(k) != str(it.get("slot", "")):
			_fail("%s: %s 칸에 %s" % [step, k, str(it.get("slot", ""))])
		if str(it.get("slot", "")) == "weapon" and str(it.get("cls", "")) != w.player.class_id:
			_fail("%s: 다른 직업 무기를 낌" % step)


func _fail(msg: String) -> void:
	_fails += 1
	if _fails <= 12:
		check(false, msg)


func test_random_gear_actions_keep_items_safe() -> void:
	var w := _world()
	var g := w.player.growth
	w.player.set_level(30, 0.0)
	g.add_mats({"light": 999999, "dust": 99999, "carve_shard": 9999, "cinder": 999})
	g.add_shards(999999)
	g.add_stone("ember:1", 3)
	g.add_stone("frost:1", 2)
	for k in 30:
		g.bag_add(_roll(w, k))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var ops := ["pick", "equip", "unequip", "sort", "move", "lock", "salvage", "pour", "fuse", "rune_move", "sell", "buy_back", "stash_put", "stash_take", "save",
		"buy", "vault", "reread", "stone"]
	var done := {}
	for step in 600:
		var op: String = ops[rng.randi() % ops.size()]
		var n0 := _all(w).size()
		var keep := true   # 이 일은 장비 수가 그대로여야 함
		var bs := g.bag.size()
		var bi := rng.randi() % maxi(bs, 1)
		match op:
			"pick":
				keep = false
				var it := _roll(w, step)
				w.loot.drops.append({"id": 9000 + step, "item": it, "pos": w.player.pos})
				w.loot._pick(w, 9000 + step)
				if g.bag.size() == bs:   # 가득 차서 못 주움 → 바닥에 남음(사라지면 안 됨)
					check(w.loot.index_of(9000 + step) >= 0 or _fails > 0, "짐이 가득하면 바닥에 남음")
					w.loot.drops.clear()
			"equip":
				if bs > 0 and g.equip_from_bag(bi) != "":
					done["equip_ok"] = int(done.get("equip_ok", 0)) + 1
			"unequip":
				var keys: Array = g.equip.keys()
				if not keys.is_empty():
					g.unequip(str(keys[rng.randi() % keys.size()]))
			"sort":
				g.bag_sort()
			"move":
				if bs > 1:
					g.bag_move(bi, rng.randi() % bs)
			"lock":
				if bs > 0:
					g.bag_toggle_lock(bi)
			"salvage":
				keep = false
				if bs > 2:
					var locked_n := 0
					for i: int in [0, 1, 2]:
						locked_n += 1 if bool(g.bag[i].get("locked", false)) else 0
					g.salvage_many([0, 1, 2])
					if g.bag.size() != bs - 3 + locked_n:
						_fail("여럿 부수기: 잠근 것만 남아야 함(%d → %d, 잠김 %d)" % [bs, g.bag.size(), locked_n])
			"pour":
				w.start_talk("durgan", w.player.pos)
				var keys: Array = g.equip.keys()
				if not keys.is_empty():
					var why := w.craft_pour("equip:" + str(keys[0]), 0, "ember")
					if why == "":
						done["pour_ok"] = int(done.get("pour_ok", 0)) + 1
			"fuse":
				keep = false
				w.start_talk("durgan", w.player.pos)
				var by_grade := {}
				for i in g.bag.size():
					var it: Dictionary = g.bag[i]
					if not bool(it.get("locked", false)) and int(it["grade"]) < 4:
						var gr := int(it["grade"])
						if not by_grade.has(gr):
							by_grade[gr] = []
						(by_grade[gr] as Array).append(i)
				for gr: int in by_grade:
					if (by_grade[gr] as Array).size() >= 3:
						var pick: Array = (by_grade[gr] as Array).slice(0, 3)
						var why := w.craft_fuse(pick)
						if why == "":
							done["fuse_ok"] = int(done.get("fuse_ok", 0)) + 1
						if why == "" and g.bag.size() != bs - 2:
							_fail("룬 모으기: 셋 → 하나여야 함(%d → %d)" % [bs, g.bag.size()])
						break
			"rune_move":
				keep = false
				w.start_talk("reader", w.player.pos)
				var keys: Array = g.equip.keys()
				if bs > 0 and not keys.is_empty():
					if w.craft_move(bi, 0, "equip:" + str(keys[0]), 0) == "":
						done["move_ok"] = int(done.get("move_ok", 0)) + 1
			"sell":
				keep = false   # 되사기 목록은 12개를 넘으면 옛것이 사라짐
				w.start_talk("masked", w.player.pos)
				if bs > 0:
					var locked := bool(g.bag[bi].get("locked", false))
					var p := w.sell(bi)
					if p >= 0:
						done["sell_ok"] = int(done.get("sell_ok", 0)) + 1
					if locked and p >= 0:
						_fail("잠근 장비가 팔림")
			"buy_back":
				w.start_talk("masked", w.player.pos)
				var bb: Array = g.shop.get("buyback", [])
				if not bb.is_empty():
					w.buy_back(0)
			"stash_put":
				w.start_talk("durgan", w.player.pos)
				if bs > 0:
					if w.stash_put(bi):
						done["put_ok"] = int(done.get("put_ok", 0)) + 1
			"stash_take":
				w.start_talk("durgan", w.player.pos)
				w.stash_take(0)
			"buy":
				keep = false   # 사면 진열 → 짐(수 그대로), 봉인된 것은 새로 생김
				w.start_talk("masked", w.player.pos)
				var st: Array = Vendor.stock(w)
				var gs: Array = st.filter(func(x: Dictionary) -> bool: return str(x["kind"]) in ["gear", "sealed"])
				if not gs.is_empty():
					var pick: Dictionary = gs[rng.randi() % gs.size()]
					var nb := g.bag.size()
					var why := w.buy(str(pick["id"]))
					if why == "" and g.bag.size() != nb + 1:
						_fail("사기: 짐에 하나 늘어야 함(%d → %d)" % [nb, g.bag.size()])
					if why == "":
						done["buy_ok"] = int(done.get("buy_ok", 0)) + 1
			"vault":
				w.start_talk("durgan", w.player.pos)
				var r := rng.randi() % 3
				if r == 0:
					w.vault_do("sort")
				elif r == 1 and w.vault.count() > 1:
					var t := w.vault.cur
					var n := w.vault.items(t).size()
					if n > 0:
						w.vault_do("move", t, rng.randi() % n, (t + 1) % w.vault.tabs.size(), 0)
				else:
					w.vault_do("buy_tab")
			"reread":
				w.start_talk("reader", w.player.pos)
				var keys: Array = g.equip.keys()
				if not keys.is_empty():
					var wh := "equip:" + str(keys[0])
					if w.craft_reread(wh, 0) == "":
						w.craft_reread_pick(wh, rng.randi() % 3)
						done["reread_ok"] = int(done.get("reread_ok", 0)) + 1
			"stone":
				w.start_talk("reader", w.player.pos)
				var keys: Array = g.equip.keys()
				if not keys.is_empty():
					var wh := "equip:" + str(keys[0])
					var it := w.gear_at(wh)
					w.craft_socket_open(wh)
					var socks: Array = it.get("sockets", [])
					var n_before := 0
					for v: int in g.stones.values():
						n_before += v
					for k in socks.size():
						n_before += 1 if str(socks[k]) != "" else 0
					if not socks.is_empty():
						if str(socks[0]) == "" and not g.stones.is_empty():
							if w.craft_stone_set(wh, 0, str(g.stones.keys()[0])) == "":
								done["stone_set"] = int(done.get("stone_set", 0)) + 1
						elif str(socks[0]) != "":
							if w.craft_stone_take(wh, 0) == "":
								done["stone_take"] = int(done.get("stone_take", 0)) + 1
					var n_after := 0
					for v: int in g.stones.values():
						n_after += v
					for k in socks.size():
						n_after += 1 if str(socks[k]) != "" else 0
					if n_after != n_before:
						_fail("룬석: 박고 빼도 수가 그대로여야 함(%d → %d)" % [n_before, n_after])
			"save":
				var d := g.to_dict()
				var vd := w.vault.to_dict()
				var before := JSON.stringify([d["bag"], d["equip"], vd])
				var g2 := Growth.new(g.cfg, g.class_id)
				g2.load_dict(JSON.parse_string(JSON.stringify(d)))
				var v2 := Vault.from_dict(JSON.parse_string(JSON.stringify(vd)), w.data.balance["gear"].get("vault", {}))
				var after := JSON.stringify([g2.to_dict()["bag"], g2.to_dict()["equip"], v2.to_dict()])
				if JSON.parse_string(before) != JSON.parse_string(after):
					_fail("저장 → 다시 켜기 뒤 짐·낀 것·금고가 달라짐")
		if w.talking != "":
			w.end_talk("done")
		done[op] = int(done.get(op, 0)) + 1
		var n1 := _all(w).size()
		if keep and n1 != n0:
			_fail("%s: 장비 수가 바뀜 %d → %d" % [op, n0, n1])
		_check_world(w, "%d번째 %s" % [step, op])
	print("  한 일: ", done, " · 짐 ", g.bag.size(), " · 낀 것 ", g.equip.size(), " · 금고 ", w.vault.count(), " · 되사기 ", (g.shop.get("buyback", []) as Array).size())
	check(_fails == 0, "무작위 600번 중 어긋남 %d번 (한 일: %s)" % [_fails, str(done)])


func test_full_bag_cases() -> void:
	var w := _world()
	var g := w.player.growth
	g.equip["helm"] = _roll(w, 1, 2, "helm")
	g.equip["boots"] = _roll(w, 2, 2, "boots")
	while g.bag.size() < g.bag_size():
		g.bag_add(_roll(w, g.bag.size(), 1, "boots"))
	check(not g.unequip("helm") and g.equip.has("helm"), "짐이 가득하면 빼지 않고 그대로 낌")
	var it := _roll(w, 500, 2, "gloves")
	w.loot.drops.append({"id": 5, "item": it, "pos": w.player.pos})
	w.events.drain()
	w.loot._pick(w, 5)
	var told := false
	for e in w.events.drain():
		told = told or e["kind"] == &"bag_full"
	check(told and w.loot.index_of(5) >= 0, "가득 차면 줍지 않고 바닥에 남김 + 알림")
	var n := g.bag.size()
	check(g.equip_from_bag(0) != "" and g.bag.size() == n, "가득 차도 바꿔 끼기는 됨(자리 맞바꿈)")
