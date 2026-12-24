extends TestCase
## 연출 전 스위치(12-23): 정의에 wip true인 기술·무기는 balance growth.wip_on이 꺼진 판(성훈 님이 받는 판)에서 빠진다.
## 12-24: 새 무기 다섯까지 켜서 지금은 빠지는 것이 없다. 다른 시험은 GameData.wip_force(run_tests.gd가 켬)로 본다 — 여기서만 잠시 끈다.


func _shipped() -> GameData:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	return d


func _wip_ids(d: GameData) -> Array:
	var out := []
	var classes: Dictionary = d.balance["classes"]
	for cid: String in classes:
		if cid.begins_with("_") or not classes[cid] is Dictionary:
			continue
		for pool: String in GameData.POOLS:
			var p: Dictionary = (classes[cid] as Dictionary).get(pool, {})
			for id: String in p:
				if p[id] is Dictionary and bool((p[id] as Dictionary).get("wip", false)):
					out.append(id)
	return out


## 받는 판은 스위치가 꺼져 있다(그래픽을 다시 시작해 연출을 붙일 때 켬).
func test_switch_off_in_balance() -> void:
	var d := _shipped()
	check(d.ok(), "꺼진 판도 데이터 검사 통과: " + d.describe_problems())
	eq(bool(d.balance["growth"].get("wip_on", true)), false, "growth.wip_on = false")


## 12-24: 새 무기 다섯까지 모두 켜져, 받는 판에서 빠지는 기술·무기가 없다(켠 판과 받는 판이 같음).
func test_nothing_off() -> void:
	eq(_wip_ids(default_data()), [], "연출 전 기술 없음")
	var off := _shipped()
	for cid: String in ["berserker", "hunter", "mage"]:
		eq(off.skill_pool(cid).size(), default_data().skill_pool(cid).size(), "%s 기술 수 = 켠 판" % cid)
		eq(off.kits(cid).keys(), default_data().kits(cid).keys(), "%s 무기 = 켠 판" % cid)


## 스위치 자체: wip을 단 기술과 무기는 받는 판에서 빠진다(다음에 새 기술을 넣을 때 씀).
func test_wip_flag_drops() -> void:
	var d := _shipped()
	var b: Dictionary = d.balance["classes"]["berserker"]
	(b["arts"]["hwimori"] as Dictionary)["wip"] = true
	(b["kits"]["da"] as Dictionary)["wip"] = true
	var was := GameData.wip_force
	GameData.wip_force = false
	d._drop_wip()
	GameData.wip_force = was
	check(not (b["arts"] as Dictionary).has("hwimori"), "wip 기술이 빠짐")
	check(not (b["kits"] as Dictionary).has("da"), "wip 무기가 빠짐")
	check((b["arts"] as Dictionary).has("dolpalmae") and (b["kits"] as Dictionary).has("sns"), "나머지는 그대로")


## 점등사는 기술 열둘에 제 동작과 이펙트가 다 붙어(g1.3.508) 받는 판에서도 모두 나오고, 처음 칸이 시트대로다.
func test_mage_all_on() -> void:
	var off := _shipped()
	eq(off.skill_pool("mage").size(), default_data().skill_pool("mage").size(), "점등사 기술 수 = 다 켠 판")
	eq(str(off.loadout("mage")["skill_q"]), "byeorak", "Q = 뇌전 각인")
	eq(int(off.skill_pool("mage")["doenseori"]["lv"]), 3, "서리 각인은 시트대로 레벨 3")


## 꺼진 판: 세 직업 모두 처음 칸이 모두 있는 기술이고, 레벨 1 주인공이 Q를 쓸 수 있다.
func test_shipped_loadouts_valid() -> void:
	var off := _shipped()
	for cid: String in ["berserker", "hunter", "mage"]:
		var lo := off.loadout(cid)
		var pool := off.skill_pool(cid)
		for k: String in lo:
			check(pool.has(str(lo[k])), "%s %s 칸 기술 %s가 있음" % [cid, k, lo[k]])
		off.class_id = cid
		var w := World.new(off, 3, "test_open")
		w.auto_on = false
		var pl := w.player
		check(pl.skills.has(&"skill_q"), "%s 레벨 1 Q 칸이 있음" % cid)
		pl.rune = pl.rune_max
		var c := PlayerCmd.new()
		c.cursor = pl.pos + Vector2(4, 0)
		c.presses[&"skill_q"] = true
		w.step(c)
		check(pl.act == Player.Act.SKILL, "%s 레벨 1에서 Q를 씀" % cid)


## 받는 판: 게임에 있는 무기의 모든 전직 대표 기술이 켜져 있다.
func test_path_skills_on() -> void:
	var off := _shipped()
	var paths: Dictionary = off.balance["growth"]["paths"]
	for pid: String in paths:
		if not paths[pid] is Dictionary or not (paths[pid] as Dictionary).has("adv1"):
			continue
		if pid.get_slice(".", 0) in ["jav", "orb", "tome", "chain"]:   # 시트에만 있는 무기(게임에 아직 없음)
			continue
		var p: Dictionary = paths[pid]
		check((off.balance["classes"][str(p["cls"])]["arts"] as Dictionary).has(str(p["adv1"])), "%s 대표 기술 켜짐" % pid)
