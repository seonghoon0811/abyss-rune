extends SceneTree
## 지도별 적 수·종류 세기(g1.3.129 밀도 전후 비교용, 커밋 안 함)
func _initialize() -> void:
	var data := GameData.load_default()
	for mid: String in ["field_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var w := World.new(data, 7, mid)
		var kinds := {}
		for e: Enemy in w.enemies:
			var k := e.kind + ("/" + e.rank if e.rank != "" else "")
			kinds[k] = int(kinds.get(k, 0)) + 1
		print(mid, " 적 ", w.enemies.size(), " 무리 ", w._packs.size(), " ", kinds)
	quit()
