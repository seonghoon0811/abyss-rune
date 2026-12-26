extends TestCase
## 걸어서 피할 수 있는가(g1.3.248, 성훈 님 12-22 「결국 다 맞을 수 밖에 없는 패턴들 아냐?」).
## 대시를 안 쓰고 0.4초 늦게 알아채는 사람이 진짜 규칙 안에서 걸어 다닌다. 맞은 몫이 끝(cap)을 넘으면 그 무리의 공격이 억지다.

const BOT := preload("res://tests/dodge_bot.gd")


func _share(pack: String, cap: float, seeds: int = 2) -> void:
	var hits := 0
	var struck := 0
	for s in seeds * 2:
		if s == seeds and float(hits) <= maxf(float(struck) * cap, 1.0):
			break   # 넘었을 때만 같은 수만큼 더 재서 합친다: 다섯 판은 우연히 갈린다(결정 포식자 첫 다섯 판 4/37, 스무 판 7/162 = 4.3%)
		var r: Dictionary = BOT.one(pack, 3, 100 + s, 20.0, 0.4, 6.2)
		hits += int(r["hits"])
		struck += int(r["struck"])
		World.release_made()   # 판마다 놓는다(보스 시험 하나가 서른 판이라 넓어진 지도에서 메모리 한도를 넘음)
	check(struck > 5, "%s: 공격이 나옴(%d)" % [pack, struck])
	check(float(hits) <= maxf(float(struck) * cap, 1.0), "%s: 걸어서 피해짐(%d번 가운데 %d번 맞음)" % [pack, struck, hits])


func test_shooters() -> void:
	_share("husk*5+husk_priest*2", 0.06)
	_share("raider*4+xbow*3", 0.06)


func test_levy_squad() -> void:
	_share("levy_chief+levy_shield*4+levy_bow*3+levy_catch+levy_draw", 0.08, 3)


func test_beasts() -> void:
	_share("hound*6", 0.06)
	_share("beast*6", 0.06, 5)   # 두 판(32번)으로는 한 번 차이에 갈린다. 서른 판 재면 0.8%


func test_bosses() -> void:
	for b: String in ["gatekeeper@dungeon_01", "morc@dungeon_02", "colossus@dungeon_03", "rift_mother@rift_01", "crystal_predator@rift_02", "lampkeeper@monastery_01",
			"kinan_rope@seal_01", "gate_warden@seal_01", "swarm_mother@rift_04", "ember_eater@rift_03", "root_mother@spring_01", "cathedral_guardian@cathedral_04", "fort_lord@fort_01", "aque_eater@aqueduct_01", "shrine_priest@shrine_02", "lamp_eater@glim_02", "colossus_41@foundry_01", "ice_lord@cistern_01", "bargon@tomb_01"]:
		_share("boss:" + b, 0.10, 5)   # 두 판(15번)으로는 한 번 차이에 갈린다(결정 포식자 열 판: 고치기 전후 보스 공격에 26번·25번 맞음)
