extends TestCase
## 장비 옵션 판 10(balance gear.opt10): 붙는 규칙(부위·무기·묶음·얻은 룬) · 상한 · 1초 회복 상한 · 끄면 옛 규칙.
## 시트 「04-1 장비 옵션」의 「검증」 탭 줄과 짝.

const N := 1000

var _data: GameData


func _d() -> GameData:
	if _data == null:
		_data = default_data()
	return _data


func _cfg() -> Dictionary:
	return _d().balance["gear"]


func _classes() -> Dictionary:
	return _d().balance["classes"]


func _world() -> World:
	var w := World.new(_d(), 7, "test_open")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


## 각인된 장비 n개(레벨 100). slot이 비면 부위도 무작위.
func _rolls(n: int, slot := "", cls := "berserker") -> Array:
	var rng := Rng.new(29)
	var out: Array = []
	for i in n:
		out.append(Gear.roll_item(_cfg(), 100, "normal", rng, cls, _classes(), i, 3, slot, 3))
	return out


func _line(id: String) -> Dictionary:
	return (_cfg()["lines"] as Dictionary)[id]


func test_opt10_roll_rules() -> void:
	_world()
	check(not Gear.opt10.is_empty(), "판 10이 켜져 있음")
	Gear.owned_runes = ["burst", "chain", "echo", "bladewind", "lamp", "runelight"]
	var same := 0
	var place := 0
	var weapon := 0
	var bundle := 0
	var runes := 0
	for cls: String in ["berserker", "hunter", "mage"]:
		for it: Dictionary in _rolls(N, "", cls):
			var ids := {}
			var packs := {}
			for l: Dictionary in it["lines"]:
				var id := str(l["rune"])
				var ld := _line(id)
				same += int(ids.has(id))
				ids[id] = true
				var at := "shield" if str(it["kind"]) == "shield" else str(it["slot"])
				place += int(not (ld["slots"] as Array).has(at))
				weapon += int(ld.has("kinds") and not (ld["kinds"] as Array).has(str(it["kind"])))
				var b := str(ld.get("bundle", ""))
				bundle += int(b != "" and packs.has(b))
				packs[b] = true
				runes += int(b == "rune")
	check(same == 0, "한 장비에 같은 옵션 둘 없음 (%d)" % same)
	check(place == 0, "그 부위에 안 붙는 옵션 없음 (%d)" % place)
	check(weapon == 0, "다른 무기의 전용 옵션 없음 (%d)" % weapon)
	check(bundle == 0, "같은 묶음의 옵션 둘 없음 (%d)" % bundle)
	check(runes > 100, "룬 옵션이 실제로 나옴 (%d)" % runes)


func test_opt10_only_owned_runes() -> void:
	_world()
	Gear.owned_runes = ["burst"]
	var mine := 0
	var other := 0
	for it: Dictionary in _rolls(N, "amulet"):
		for l: Dictionary in it["lines"]:
			var r := str(_line(str(l["rune"])).get("rune", ""))
			mine += int(r == "burst")
			other += int(r != "" and r != "burst")
	check(mine > 0 and other == 0, "얻은 폭발의 룬 옵션만 나옴 (폭발 %d · 다른 룬 %d)" % [mine, other])


func test_opt10_reroll_keeps_bundle() -> void:
	_world()
	Gear.owned_runes = ["burst", "chain", "echo", "bladewind", "lamp", "runelight"]
	var bad := 0
	var rng := Rng.new(5)
	for it: Dictionary in _rolls(400, "ring"):
		var i := rng.range_i(0, (it["lines"] as Array).size() - 1)
		if not Gear.reread_roll(_cfg(), it, i, rng, []):
			continue
		for o: Dictionary in it["reread_offers"]:
			var b := str(_line(str(o["rune"])).get("bundle", ""))
			for j in (it["lines"] as Array).size():
				if j != i and b != "" and str(_line(str(it["lines"][j]["rune"])).get("bundle", "")) == b:
					bad += 1
	check(bad == 0, "옵션을 바꿔도 같은 묶음이 겹치지 않음 (%d)" % bad)


func _wear(w: World, stats: Dictionary) -> void:
	for s: String in stats:
		w.player.growth._gear_sum[s] = stats[s]
	w.player.refresh_stats()


func test_opt10_caps() -> void:
	var w := _world()
	var p := w.player
	_wear(w, {"crit_mul": 5.0, "crit": 3.0, "aspd": 2.0, "speed": 2.0, "rune_burst": 9.0, "rune_lamp": 9.0, "armor": 1e6, "guard": 0.9})
	check(is_equal_approx(p.crit_mul, 2.5), "치명타 피해 250%%에서 멈춤 (%.2f)" % p.crit_mul)
	check(is_equal_approx(p.crit, 0.75), "치명타 확률 75%%에서 멈춤 (%.2f)" % p.crit)
	check(is_equal_approx(p.gear_aspd(), 0.5), "장비 공격 속도 50%%에서 멈춤 (%.2f)" % p.gear_aspd())
	check(is_equal_approx(p.growth.rune_dmg("burst"), 2.0), "폭발의 룬 피해 +100%에서 멈춤")
	check(is_equal_approx(p.growth.rune_dmg("lamp"), 3.5), "숨등의 룬 피해 +250%에서 멈춤")
	p.ward = 0.0
	p.hp_max = 1000.0
	p.hp = 1000.0
	p.iframe_t = 0.0
	p._still_t = 99.0
	p.take_hit(400.0, 100)
	check(is_equal_approx(1000.0 - p.hp, 100.0), "방어를 모두 상한까지 모아도 원래 피해의 25%% (%.1f)" % (1000.0 - p.hp))


func test_opt10_after_dash() -> void:
	var w := _world()
	var e := w.add_enemy("dummy", w.player.pos + Vector2(2, 0))
	_wear(w, {"after_dash_dmg": 0.2})
	w.player.riposte_t = 0.1
	var on := w.out_k(e, "combo", &"combo")
	w.player.riposte_t = 0.0
	var off := w.out_k(e, "combo", &"combo")
	check(is_equal_approx(on / off, 1.2), "회피 후 2초 안에만 피해 +20%% (%.3f)" % (on / off))


func test_opt10_kill_heal_cap() -> void:
	var w := _world()
	var p := w.player
	_wear(w, {"kill_hp": 50.0})
	p.hp_max = 1000.0
	p.hp = 100.0
	for i in 20:
		p.on_kill()
	check(is_equal_approx(p.hp, 180.0), "1초 처치 회복은 최대 생명력의 8%%까지 (%.0f)" % (p.hp - 100.0))


func test_opt10_off_is_old() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))["gear"]
	var plain: Dictionary = cfg.duplicate(true)
	plain.erase("opt10")
	cfg["opt10"]["on"] = false
	var texts: Array[String] = []
	for c: Dictionary in [plain, cfg]:
		Gear.overlay(c)
		var rng := Rng.new(41)
		var all: Array = []
		for i in N:
			all.append(Gear.roll_item(c, 1 + i % 100, "named", rng, "hunter", _classes(), i))
		texts.append(JSON.stringify(all))
	check(texts[0] == texts[1], "끄면 판 10이 없던 때와 같은 장비 %d개" % N)
	Gear.use_opt10(_cfg())


## 옛 규칙으로 얻은 장비(옛 저장)를 새 규칙에서 그대로 읽고, 보이고, 붓고, 다시 새길 수 있다. 저장된 값은 안 바뀐다.
func test_opt10_old_items() -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))["gear"]
	old.erase("opt10")
	Gear.overlay(old)
	var rng := Rng.new(53)
	var items: Array = []
	for i in N:
		items.append(Gear.roll_item(old, 1 + i % 100, "boss" if i % 3 == 0 else "named", rng, "berserker", _classes(), i))
	var saved := JSON.stringify(items)
	Gear.use_opt10(_cfg())
	var w := _world()
	var back: Array = JSON.parse_string(saved)
	var bad := 0
	for it: Dictionary in back:
		var st := Gear.stats_of(it)
		for k: String in st:
			if not is_finite(float(st[k])):
				bad += 1
		for l: Dictionary in it["lines"]:
			var t := Gear.line_text(_cfg(), l)
			if t == "" or t.contains("%s"):
				bad += 1
		if ItemCard.rows(w, it).is_empty() or not is_finite(Gear.score(_cfg(), it)):
			bad += 1
	check(bad == 0, "옛 장비 %d개를 새 규칙에서 읽기" % N)
	check(JSON.stringify(back) == JSON.stringify(JSON.parse_string(saved)), "읽고 보여 주는 동안 저장된 값이 안 바뀜")
	var pours := 0
	var rereads := 0
	for it: Dictionary in back:
		if not (it["lines"] as Array).is_empty() and not Gear.reread_cost(_cfg(), it, 0).is_empty():
			if Gear.reread_roll(_cfg(), it, 0, rng, []):
				rereads += 1
	for it: Dictionary in back:
		if Gear.pour(_cfg(), it, 0, rng, {}):
			pours += 1
	check(rereads > 100, "옛 장비 다시 새기기 %d개" % rereads)
	check(pours > 100, "옛 장비 빛 붓기 %d개" % pours)
