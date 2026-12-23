extends SceneTree
## 무엇이 길을 막나(g1.3.495, 성훈 님 12-23 「이동도 불편하고」): 걷는 자리 곳곳에서 여덟 쪽으로 6m 앞을 눌러 본 셈치고,
## 곧장 못 가고 빙 돌거나(1.6배+2m 넘게) 옆으로 새면 맨 처음 막는 물건을 적어 물건마다 센다. 건물 벽은 막는 것이 맞고, 작은 물건이 위에 오르면 고칠 것.
##   godot --headless --path game -s res://tests/detour_audit.gd -- [--maps=ash_01,under_01] [--n=1500]
var _maps := ["ash_01"]
var _n := 1500


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--maps="):
			_maps = Array(v.split(","))
		elif a.begins_with("--n="):
			_n = int(v)
	World.spawn_default = false
	var d := GameData.load_default()
	for id: String in _maps:
		_audit(World.new(d, 7, id), id)
	quit(0)


func _audit(w: World, id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var nav := w.nav
	var near_mk: Array[Vector2] = []   # 사람이 실제로 다니는 곳 = 표식(사람·문·제단) 둘레와 그 사이 길
	for m: Dictionary in w.map.markers:
		near_mk.append(MapDef.marker_pos(m))
	var presses := 0
	var bad := 0
	var who := {}
	var tries := 0
	while presses < _n and tries < _n * 20:
		tries += 1
		var p := near_mk[rng.randi() % near_mk.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 25.0)
		if not nav.walkable(p):
			continue
		var at := p + Vector2.from_angle(rng.randf() * TAU) * 6.0
		presses += 1
		var goal := nav.resolve_target(at, p, w.player.snap)
		if goal != Vector2.INF and nav.line_clear(p, goal) and goal.distance_to(at) < 1.5:
			continue
		var length := 0.0
		if goal != Vector2.INF:
			var prev := p
			for q in nav.find_path(p, goal):
				length += prev.distance_to(q)
				prev = q
		if goal != Vector2.INF and goal.distance_to(at) < 1.5 and length <= p.distance_to(goal) * 1.6 + 2.0:
			continue
		bad += 1
		var hit := p
		while hit.distance_to(p) < 6.0 and nav.walkable(hit):
			hit += (at - p).normalized() * 0.25
		var name := "땅 끝·벽"
		var best := 3.0
		for pr: Dictionary in w.map.props:
			var pa := MapDef.marker_pos(pr)
			var dd := pa.distance_to(hit) - float(pr.get("r", 0.5))
			if dd < best:
				best = dd
				name = str(pr.get("m", "?"))
		if not who.has(name):
			who[name] = [0, hit]
		who[name][0] += 1
	print("%s: 누름 %d · 막히거나 멀리 돎 %d (%.0f%%)" % [id, presses, bad, 100.0 * bad / maxi(presses, 1)])
	var ks := who.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return who[a][0] > who[b][0])
	for k: String in ks.slice(0, 22):
		print("   %3d  %s  (%.0f, %.0f)" % [who[k][0], k, who[k][1].x, who[k][1].y])
