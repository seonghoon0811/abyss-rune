extends TestCase
## 꾸밈 막힘(soft)이 지도 전체에서 통째로 사라지지 않는지(g1.3.301): 들판의 묘소 문·내려앉은 집이 실제로 막고, 방은 끊기지 않는다.


func test_field_props_stay_solid() -> void:
	var floor_of := {"field_01": 0.98, "under_01": 0.98, "monastery_01": 0.98}
	for id: String in floor_of:
		var w := World.new(default_data(), 1, id)
		var fresh := MapDef.parse(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id)) as Dictionary)
		var soft := func(m: MapDef) -> int:
			return m.blocks.filter(func(b: MapShape) -> bool: return b.soft).size()
		var all: int = soft.call(fresh)
		var kept: int = soft.call(w.map)
		check(kept >= all * float(floor_of[id]), "%s 꾸밈 막힘 %d 가운데 %d 남음" % [id, all, kept])
