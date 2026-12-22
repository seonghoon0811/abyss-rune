extends TestCase
## 자동 스킬 4종(g1.3.54, balance auto): 잔영 베기(3타째 뒤 늦은 한 번 더) · 룬 칼날(켜짐/꺼짐, 둘레 적) ·
## 검기 파동(주기마다 가까운 적 쪽으로) · 룬 파열(처치 때 확률 폭발) · 자동 칸 피해 비율(Q3 목표 25~40%).


func _world() -> World:
	World.auto_default = true
	var w := World.new(default_data(), 1, "test_open")
	World.auto_default = false
	return w


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 0.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	if hp > 0.0:
		e.hp_max = hp
		e.hp = hp
	return e


func _auto_hits(evs: Array[Dictionary], key: StringName) -> int:
	var n := 0
	for e in evs:
		if e["kind"] == &"hit" and e.get("auto", &"") == key:
			n += 1
		if e["kind"] == &"delayed_strike" and e["key"] == key:
			n += int(e["hits"])
	return n


func test_afterimage_after_third_hit() -> void:
	var w := _world()
	w.blades_t = 4.5          # 칼날은 꺼진 구간에서 시작(잔영만 보려고)
	w.wave_t = 99.0
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(1.8, 0), 5000.0)
	var c := PlayerCmd.new()
	c.cursor = d.pos
	c.attack_held = true
	c.target_id = d.id
	var evs := _run(w, c, 1.85)   # g1.3.111 작가 동작 박자: 3타 판정 = 0.54 + 0.53 + 0.47초, 잔영 +0.15초
	var swings := 0
	var third := false
	for e in evs:
		if e["kind"] == &"swing":
			swings += 1
			third = third or int(e["combo"]) == 2
	check(third, "3타째까지 벴다(%d타)" % swings)
	check(_auto_hits(evs, &"afterimage") >= 1, "3타째 뒤 잔영이 한 번 더 벤다")


func test_blades_cycle_and_hit_nearby() -> void:
	var w := _world()
	w.wave_t = 99.0
	var p := w.player.pos
	var near := _dummy(w, p + Vector2(1.9, 0), 5000.0)
	var far := _dummy(w, p + Vector2(5.0, 0), 5000.0)
	var evs := _run(w, PlayerCmd.new(), 3.5)
	check(_auto_hits(evs, &"blades") >= 4, "둘레 1.9m 적을 칼날이 여러 번 벤다 (%d)" % _auto_hits(evs, &"blades"))
	check(far.hp == far.hp_max, "5m 밖은 안 닿는다")
	check(near.hp < near.hp_max, "가까운 적은 깎였다")
	_run(w, PlayerCmd.new(), 0.6)
	check(not bool(w.blades_state()["active"]), "4초 뒤 잠시 꺼진다")


func test_wave_flies_to_nearest() -> void:
	var w := _world()
	w.blades_t = 4.5
	w.wave_t = 0.1
	var p := w.player.pos
	var tgt := _dummy(w, p + Vector2(0, 6.0), 5000.0)
	tgt.state = Enemy.State.CHASE
	var evs := _run(w, PlayerCmd.new(), 1.0)
	var launched := 0
	for e in evs:
		if e["kind"] == &"auto_wave":
			launched += 1
			check((e["dir"] as Vector2).dot(Vector2(0, 1)) > 0.95, "가장 가까운 적 쪽으로 날린다")
	check(launched == 1, "주기마다 한 번 (%d)" % launched)
	check(tgt.hp < tgt.hp_max, "6m 앞 적을 맞힌다")


func test_burst_on_kill_sometimes() -> void:
	var w := _world()
	w.blades_t = 4.5
	w.wave_t = 99.0
	var bursts := 0
	for k in 20:
		var p := w.player.pos
		var weak := _dummy(w, p + Vector2(1.5, 0), 1.0)
		weak.respawn = -1.0   # 허수아비는 되살아난다 → 한 번만 쓰러지게
		var c := PlayerCmd.new()
		c.cursor = weak.pos
		c.attack_pressed = true
		c.target_id = weak.id
		var evs := _run(w, c, 0.6)
		for e in evs:
			if e["kind"] == &"delayed_strike" and e["key"] == &"burst":
				bursts += 1
		_run(w, PlayerCmd.new(), 0.6)
	check(bursts >= 3 and bursts <= 14, "처치 20번 중 약 40%%에서 룬 파열 (%d)" % bursts)


func test_auto_damage_share_in_target_band() -> void:
	# 쉬지 않고 평타로 무리 셋(튼튼한 허수아비)을 칠 때 자동 칸 피해 비율 — Q3 목표 25~40%
	var w := _world()
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for k in 3:
		ds.append(_dummy(w, p + Vector2(1.7, 0).rotated(-0.5 + 0.5 * float(k)), 1e6))
	var c := PlayerCmd.new()
	c.cursor = ds[1].pos
	c.attack_held = true
	c.attack_pressed = true   # 누르고 있으려면 먼저 누른다(g1.3.193: 누른 순간의 적에게만 다가감)
	c.target_id = ds[1].id
	_run(w, c, 20.0)
	var combo := float(w.dmg_by.get("combo", 0.0))
	var auto := float(w.dmg_by.get("auto", 0.0))
	var share := auto / maxf(combo + auto, 1.0)
	check(share >= 0.25 and share <= 0.4, "자동 칸 피해 비율 %.0f%% (목표 25~40%%)" % (share * 100.0))
