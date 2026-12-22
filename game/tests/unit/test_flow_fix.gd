extends TestCase
## g1.3.220에서 고친 것이 되돌아오지 않게: 평타를 누른 채 쓴 기술·대시 · 무력화 소식.


func _step(w: World, cmd: PlayerCmd, sec: float) -> Array:
	var out: Array = []
	for i in int(sec / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		out.append_array(w.events.drain())
	return out


func _foe(w: World) -> Enemy:
	var e := w.add_enemy("brute", w.player.pos + Vector2(2.0, 0))
	e.hp_max = 1e6
	e.hp = 1e6
	e.dmg = 0.0
	return e


func test_skill_during_held_attack_is_not_cancelled() -> void:
	var w := World.new(default_data(), 3, "test_open")
	var e := _foe(w)
	var pl := w.player
	pl.rune = pl.rune_max
	var cmd := PlayerCmd.new()
	cmd.cursor = e.pos
	cmd.target_id = e.id
	cmd.attack_held = true
	_step(w, cmd, 0.35)
	check(pl.act == Player.Act.ATTACK, "평타 중")
	cmd.presses[&"skill_w"] = true
	_step(w, cmd, 0.25)
	check(pl.act == Player.Act.SKILL, "평타를 누르고 있어도 기술이 이어진다")
	var got := _step(w, cmd, 0.8).any(func(ev: Dictionary) -> bool: return ev["kind"] == &"hit" and str(ev.get("src", "")) == "skill")
	check(got, "그 기술이 끝까지 나가 맞힌다")


func test_dash_during_held_attack_is_not_cancelled() -> void:
	var w := World.new(default_data(), 3, "test_open")
	var e := _foe(w)
	var pl := w.player
	var cmd := PlayerCmd.new()
	cmd.cursor = e.pos
	cmd.target_id = e.id
	cmd.attack_held = true
	_step(w, cmd, 0.35)
	cmd.target_id = -1
	cmd.cursor = pl.pos + Vector2(-8, 0)
	cmd.presses[&"dash"] = true
	var from := pl.pos
	var far := 0.0
	for i in 30:
		w.step(cmd)
		cmd.clear_presses()
		far = maxf(far, pl.pos.distance_to(from))
	check(far > 2.0, "평타를 누르고 있어도 대시가 끝까지 간다 (%.1fm)" % far)


func test_groggy_event_is_sent() -> void:
	var w := World.new(default_data(), 3, "test_open")
	var e := _foe(w)
	e.apply_rank("boss", w.data.section("spawn"), "")
	w.give_moves(e)
	e.take_hit(e.hp_max * 0.3, Vector2.RIGHT, 0.0)
	var n := _step(w, PlayerCmd.new(), 0.5).filter(func(ev: Dictionary) -> bool: return ev["kind"] == &"boss_groggy").size()
	check(n == 1, "무력화 소식이 한 번 나간다 (%d)" % n)
