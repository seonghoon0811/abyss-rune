extends SceneTree
## 규칙 계산 시간(g1.3.179): 화면 없이 World.step만 돌려 한 칸(1/60초)에 드는 시간을 잰다 — 가운데·99%·최대, 무리와 싸우며.
## 같은 시드·같은 명령이라 고치기 전후를 바로 견주고, 끝 상태 지문(hash)으로 규칙 결과가 같은지도 본다.
##   godot --headless --path game -s res://tests/sim_perf.gd -- --maps=field_01,under_01,dungeon_01 --ticks=1800


func _initialize() -> void:
	var maps := "field_01,under_01,dungeon_01"
	var ticks := 1800
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			maps = a.substr(7)
		elif a.begins_with("--ticks="):
			ticks = a.substr(8).to_int()
	var data := GameData.load_default()
	for m: String in maps.split(","):
		var world := World.new(data, 1001)
		if world.map.id != m:
			world.load_map(m)
		_run(world, ticks)
	quit(0)


func _run(world: World, ticks: int) -> void:
	var cmd := PlayerCmd.new()
	var keys: Array[StringName] = [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult"]
	var times: Array[float] = []
	var goal: Enemy = null
	var stay := 0
	var mobs := world.enemies.size()
	for i in ticks:
		var pl := world.player
		pl.hp = pl.hp_max
		pl.rune = pl.rune_max
		stay += 1
		if goal == null or not goal.targetable() or stay > 400:
			stay = 0
			goal = null
			var best := INF
			for e: Enemy in world.enemies:
				var d := e.pos.distance_to(pl.pos)
				if e.targetable() and d < best:
					best = d
					goal = e
			if goal != null and best > 25.0:
				var at := world.nav.nearest_walkable(goal.pos + Vector2(12, 0), 8.0)
				if at != Vector2.INF:
					pl.place(at)
		if goal != null:
			cmd.cursor = goal.pos
			cmd.target_id = goal.id
			cmd.attack_held = true
			cmd.attack_pressed = i % 24 == 0
			if goal.pos.distance_to(pl.pos) < 7.0 and i % 60 == 12:
				cmd.presses[keys[(i / 60) % keys.size()]] = true
				for c: StringName in pl.skill_cd:
					pl.skill_cd[c] = 0.0
		HitchLog.parts.clear()
		var t0 := Time.get_ticks_usec()
		world.step(cmd)
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		for k: StringName in HitchLog.parts:
			_parts[k] = int(_parts.get(k, 0)) + int(HitchLog.parts[k])
			_peak[k] = maxi(int(_peak.get(k, 0)), int(HitchLog.parts[k]))
		cmd.clear_presses()
		world.events.drain()
	var sum := 0.0
	for t in times:
		sum += t
	times.sort()
	var sig := 0
	for e: Enemy in world.enemies:
		sig = hash([sig, e.id, e.pos, e.hp, int(e.state)])
	sig = hash([sig, world.player.pos])
	print("%-11s 적 %d→%d · 평균 %.2f · 가운데 %.2f · 99%% %.2f · 최대 %.2f ms · 8ms 넘음 %d · 지문 %x" % [world.map.id, mobs, world.enemies.size(), sum / ticks,
		times[ticks / 2], times[int(ticks * 0.99)], times[-1], times.filter(func(t: float) -> bool: return t > 8.0).size(), sig])
	for k: StringName in _parts:
		print("    %-10s 평균 %.3f · 최대 %.2f ms" % [k, float(_parts[k]) / ticks / 1000.0, float(_peak[k]) / 1000.0])
	_parts.clear()
	_peak.clear()


var _parts: Dictionary = {}
var _peak: Dictionary = {}
