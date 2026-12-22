extends SceneTree
## 넓은 지도의 걷기 격자와 작은 지도 그림을 미리 구워 data/nav/<지도>.bin · <지도>_mini.bin으로 둔다. 지도 도구(tools/maps/build_maps.py)를 돌린 뒤 꼭 한 번.
##   godot --headless --path game -s res://tests/bake_nav.gd


func _initialize() -> void:
	var data := GameData.load_default()
	var done := 0
	var only := ""   # --map=ash_03: 하나만(여럿을 나란히 구울 때)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			only = arg.substr(6)
	for file in DirAccess.get_files_at("res://data/maps"):
		if only != "" and file.get_basename() != only:
			continue
		var m := data.map(file.get_basename())
		if m == null or m.bounds.get_area() < NavGrid.BAKED_AREA:
			continue
		var g := NavGrid.new()
		if FileAccess.file_exists(NavGrid.baked_path(m)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(NavGrid.baked_path(m)))
		g.build(m, data.num("world.nav_cell"), data.num("world.clearance"))
		g.save_baked(m)
		var m2 := data.read_map(m.id)   # 굽는 동안 길을 끊은 소품이 m에서 빠졌을 수 있다 → 게임처럼 새로 읽고 구운 격자를 쓴다
		var g2 := NavGrid.new()
		g2.build(m2, g.cell, g.clearance)
		Minimap.save_baked(m2, g2, Minimap.draw_base(m2, g2))
		done += 1
		print("%s %d×%d칸 · 굽기 %d ms · %d KB" % [m.id, g.w, g.h, g.build_ms, FileAccess.get_file_as_bytes(NavGrid.baked_path(m)).size() / 1024])
	print("구운 지도 %d장" % done)
	quit()
