extends TestCase
## 꾸밈 막힘(soft)이 지도 전체에서 통째로 사라지지 않는지(g1.3.301): 들판의 묘소 문·내려앉은 집이 실제로 막고, 방은 끊기지 않는다.


func test_field_props_stay_solid() -> void:
	var floor_of := {"ash_01": 0.98, "under_01": 0.98, "monastery_01": 0.98}
	for id: String in floor_of:
		var w := World.new(default_data(), 1, id)
		var fresh := MapDef.parse(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id)) as Dictionary)
		var soft := func(m: MapDef) -> int:
			return m.blocks.filter(func(b: MapShape) -> bool: return b.soft).size()
		var all: int = soft.call(fresh)
		var kept: int = soft.call(w.map)
		check(kept >= all * float(floor_of[id]), "%s 꾸밈 막힘 %d 가운데 %d 남음" % [id, all, kept])


## 지도에 적힌 물건의 모델이 모두 있는지: 하나라도 없으면 그 뒤에 적힌 물건이 통째로 안 그려진다(g1.3.753: 잠긴 수로의 768개).
func test_every_prop_has_its_model() -> void:
	const BARE := ["npc", "animal", "blocker", "light_pool", "ab_none"]   # 모델 없이 다루는 것(MapView._build_props_all)
	for f in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
		var gone := {}
		for p: Dictionary in d["props"]:
			var m := str(p["m"])
			if m not in BARE and not ResourceLoader.exists("res://assets/env/%s.glb" % m):
				gone[m] = true
		check(gone.is_empty(), "%s 없는 모델 %s" % [f, gone.keys()])
