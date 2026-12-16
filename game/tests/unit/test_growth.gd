extends TestCase
## 임시 성장(g1.3.49, balance growth): 처치 경험치 · 순위 배율 · 레벨업(최대 체력·공격력·체력 가득·사건).


func _world() -> World:
	return World.new(default_data(), 1, "test_open")


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func test_xp_curve_and_level_up_stats() -> void:
	var w := _world()
	var pl := w.player
	var gr := w.data.section("growth")
	check(pl.level == 1 and pl.xp == 0.0, "레벨 1, 경험치 0에서 시작")
	check(is_equal_approx(pl.xp_next(), float(gr["xp_base"])), "1 → 2레벨 필요 경험치 = xp_base")
	var hp0 := pl.hp_max
	var dmg0 := pl.base_dmg
	pl.hp = 10.0
	var ups := pl.add_xp(pl.xp_next() + 5.0)
	check(ups == 1 and pl.level == 2, "필요량을 넘기면 한 레벨 오른다")
	check(is_equal_approx(pl.xp, 5.0), "넘친 경험치는 다음 레벨로 이어진다")
	check(is_equal_approx(pl.hp_max, hp0 + float(gr["hp_per_level"])), "최대 체력이 오른다")
	check(is_equal_approx(pl.base_dmg, dmg0 + float(gr["dmg_per_level"])), "공격력이 오른다")
	check(is_equal_approx(pl.hp, pl.hp_max), "레벨이 오르면 체력이 가득 찬다")
	check(pl.xp_next() > float(gr["xp_base"]), "다음 레벨은 더 많이 필요하다")
	ups = pl.add_xp(100000.0)
	check(ups > 1, "한 번에 큰 경험치면 여러 레벨이 오른다(%d)" % ups)


func test_kill_gives_xp_with_rank_mul() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(1.6, 0))
	e.aggro = 0.0
	e.hp = 1.0
	var evs := _run(w, _cmd(p + Vector2(1.6, 0), &"skill_w"), 1.0)
	var died := false
	for ev in evs:
		if ev["kind"] == &"enemy_died":
			died = true
	check(died, "감염자를 쓰러뜨린다")
	check(is_equal_approx(w.player.xp, float(e.exp_value)), "처치 경험치 = 종류 값(%.0f)" % w.player.xp)
	var n := w.add_enemy("husk", w.player.pos + Vector2(1.6, 0))
	n.apply_rank("named", w.data.section("spawn"), "시험 우두머리")
	n.aggro = 0.0
	n.hp = 1.0
	w.player.xp = 60.0
	w.player.skill_cd[&"skill_w"] = 0.0
	w.player.rune = 100.0
	evs = _run(w, _cmd(w.player.pos + Vector2(1.6, 0), &"skill_w"), 1.0)
	var lv := 0
	for ev in evs:
		if ev["kind"] == &"level_up":
			lv += 1
	var want := 60.0 + float(n.exp_value) * float(w.data.section("growth")["named_xp"]) - w.player.xp_next() / float(w.data.section("growth")["xp_grow"])
	check(w.player.level == 2, "네임드 처치(경험치 × 배율)로 2레벨이 된다")
	check(is_equal_approx(w.player.xp, want), "넘친 만큼 이어짐(%.1f, 기대 %.1f)" % [w.player.xp, want])
	check(lv == 1, "level_up 사건이 한 번 나온다")
