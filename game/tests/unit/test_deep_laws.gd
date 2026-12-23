extends TestCase
## 깊은 던전 넷의 하나뿐인 규칙(DeepLaws): 광산 두드리면 대답 · 공방 규정판 · 속삭이는 균열의 늦은 그림자 · 결정 균열의 소리.


func _world(id: String) -> World:
	World.spawn_default = false
	var w := World.new(default_data(), 3, id)
	w.auto_on = false
	return w


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec * 60.0):
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _count(evs: Array[Dictionary], k: StringName) -> int:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == k).size()


## 규칙이 선 자리 앞에 실제로 설 수 있다(벽·결정의 등 쪽).
func test_every_spot_can_be_struck() -> void:
	for id: String in ["dungeon_02", "dungeon_02_f2", "rift_02", "rift_02_f2"]:
		var w := _world(id)
		var spots: Array = w.laws.walls if w.laws.kind == "knock" else w.laws.stones
		check(not spots.is_empty(), "%s: 규칙이 선 자리가 있다" % id)
		for s: Dictionary in spots:
			var side: Vector2 = s["out"] if s.has("out") else -(s["dir"] as Vector2)
			var at := w.nav.nearest_walkable((s["p"] as Vector2) + side * 1.8, 1.6)
			check(at != Vector2.INF, "%s %s: 칠 자리가 있다" % [id, s["p"]])
			if at != Vector2.INF:
				check(not w.nav.find_path(w.map.spawn, at).is_empty(), "%s %s: 걸어서 닿는다" % [id, s["p"]])


func test_mine_wall_answers_once() -> void:
	var w := _world("dungeon_02")
	var wl: Dictionary = w.laws.walls[0]
	w.player.place(w.nav.nearest_walkable((wl["p"] as Vector2) + (wl["out"] as Vector2) * 8.0, 6.0))
	w.laws.struck(w, wl["p"], 1.0, &"combo")
	eq(int(wl["state"]), 1, "두드린 벽이 대답하기 시작한다")
	w.spawn_enabled = true
	var before := w.enemies.size()
	var evs := _run(w, 5.2)
	eq(_count(evs, &"law_burst"), 1, "5초 뒤 한 번 뚫린다")
	eq(w.enemies.size() - before, 4, "벽 속 광부 넷이 나온다")
	w.laws.struck(w, wl["p"], 1.0, &"combo")
	eq(int(wl["state"]), 2, "뚫린 벽은 다시 대답하지 않는다")


func test_vault_edict_turns_and_spares_a_reader() -> void:
	var w := _world("dungeon_03")
	var first := w.laws.edict
	var evs := _run(w, 31.0)
	check(w.laws.edict != first, "30초마다 규정이 바뀐다")
	eq(_count(evs, &"law_beam_warn"), 0, "싸움이 없으면 서 있어도 맞지 않는다")


func test_vault_beam_hits_the_spot_not_the_person() -> void:
	var w := _world("dungeon_03")
	w.laws._beam(w, w.player, w.player.pos)
	var hp := w.player.hp
	w.player.place(w.nav.nearest_walkable(w.player.pos + Vector2(5, -5), 4.0))
	_run(w, 1.2)
	eq(w.laws.beams_n, 1, "1초 뒤 떨어진다")
	eq(w.player.hp, hp, "비키면 안 맞는다")
	w.laws._cool.clear()
	w.laws._beam(w, w.player, w.player.pos)
	_run(w, 1.2)
	check(w.player.hp < hp, "그 자리에 있으면 맞는다")


func test_whisper_shadow_repeats_later() -> void:
	var w := _world("rift_01")
	var e := w.add_enemy("miner", w.player.pos + Vector2(1.6, 0))
	e.hp_max = 1e6
	e.hp = 1e6
	w.laws.echo(w, {"shape": "circle", "r": 3.0, "mul": 1.0}, w.player.pos, Vector2.RIGHT, e.pos, 3.0)
	var evs := _run(w, 3.8)
	eq(_count(evs, &"delayed_strike"), 0, "4초 전에는 없다")
	evs = _run(w, 0.4)
	eq(_count(evs, &"delayed_strike"), 1, "4초 뒤 그림자가 되풀이한다")
	evs = _run(w, 5.0)
	eq(_count(evs, &"delayed_strike"), 0, "그림자의 그림자는 없다")


func test_crystal_pours_what_it_heard() -> void:
	var w := _world("rift_02")
	var s: Dictionary = w.laws.stones[0]
	var p: Vector2 = s["p"]
	var dir: Vector2 = s["dir"]
	var e := w.add_enemy("miner", p + dir * 5.0)
	e.hp_max = 1e6
	e.hp = 1e6
	w.laws._hear(p, 1000.0, w.time, false)
	w.player.place(p + dir * 2.0)
	w.laws.struck(w, p, 1.0, &"combo")
	eq(int(s["n"]), 0, "자란 쪽에서 치면 쏟아지지 않는다")
	w.player.place(p - dir * 2.0)
	for i in 3:
		w.laws._hear(p, 1000.0, w.time, false)
		s["cool"] = 0.0
		w.laws.struck(w, p, 1.0, &"combo")
	eq(int(s["n"]), 3, "등에서 치면 세 번까지 쏟는다")
	check(e.hp < 1e6, "앞에 선 적이 맞는다")
	w.laws._hear(p, 1000.0, w.time, false)
	eq(w.laws.stored(s), 0.0, "깨진 결정은 더 담지 않는다")


## 자리를 비웠다 와도(다른 지도에 다녀와도) 뚫린 벽은 뚫린 채다.
func test_state_is_kept() -> void:
	var w := _world("dungeon_02")
	w.laws.walls[0]["state"] = 2
	var d := w.laws.save()
	w.laws.reset(w)
	eq(int(w.laws.walls[0]["state"]), 0, "처음")
	w.laws.restore(w, d)
	eq(int(w.laws.walls[0]["state"]), 2, "되돌린 뒤")
