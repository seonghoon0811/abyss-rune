extends SceneTree
## 던전 생성기 대량 점검(지도 기준서 3-5): 시드 N개를 지어 길·고리·곁방·지름길 사고를 세고 평균·범위를 낸다.
##   godot --headless --path game -s res://tests/dungeon_check.gd -- --seeds=1000 --png=/tmp/dungeons
## --png를 주면 앞 시드 6개의 위에서 본 그림을 남긴다.

func _initialize() -> void:
	var n := 1000
	var png := ""
	var map_id := "dungeon_01"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			n = arg.substr(8).to_int()
		elif arg.begins_with("--png="):
			png = arg.substr(6)
		elif arg.begins_with("--map="):   # g1.3.113: 지하·작은 심연마다 뼈대가 달라 곳마다 점검
			map_id = arg.substr(6)
	var data := GameData.load_default()
	if not data.ok():
		printerr(data.describe_problems())
		quit(1)
		return
	var t0 := Time.get_ticks_msec()
	var bad := 0
	var stats := {"rooms": [], "loops": [], "branches": [], "walk_s": [], "area": [], "attempt": []}
	var first_problems: PackedStringArray = []
	for s in n:
		var r := DungeonAudit.audit(data, map_id, s)
		if not bool(r["ok"]):
			bad += 1
			if first_problems.size() < 8:
				first_problems.append("시드 %d: %s" % [s, ", ".join(r["problems"])])
			continue
		for k: String in stats:
			(stats[k] as Array).append(float(r[k]))
		if png != "" and s < 6:
			DirAccess.make_dir_recursive_absolute(png)
			DungeonAudit.preview(r["map"], r["nav"]).save_png(png.path_join("%s_seed_%d.png" % [map_id, s]))
	var ms := Time.get_ticks_msec() - t0
	print("던전 %d개 · 실패 %d · %.1f초(한 장 %.1f ms)" % [n, bad, ms / 1000.0, float(ms) / n])
	for k: String in stats:
		var a: Array = stats[k]
		if a.is_empty():
			continue
		a.sort()
		var sum := 0.0
		for v: float in a:
			sum += v
		print("  %-8s 최소 %6.1f · 평균 %6.1f · 최대 %6.1f" % [k, a[0], sum / a.size(), a[a.size() - 1]])
	for p in first_problems:
		print("  " + p)
	quit(1 if bad > 0 else 0)
