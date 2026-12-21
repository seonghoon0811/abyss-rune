extends TestCase
## 생명·룬빛 서서히 회복(g1.3.101).


func _run(w: World, cmd: PlayerCmd, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		out.append_array(w.events.drain())
	return out


func test_player_regen() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player
	p.hp = p.hp_max * 0.5
	p.rune = 0.0
	p.since_fight = 0.0
	_run(w, PlayerCmd.new(), 2.0)
	var fight_hp := p.hp - p.hp_max * 0.5
	check(fight_hp > 0.0, "싸우는 중에도 생명이 조금씩 찬다(%.2f)" % fight_hp)
	check(p.rune > 0.0, "룬빛이 조금씩 찬다(%.2f)" % p.rune)
	var hp0 := p.hp
	_run(w, PlayerCmd.new(), 6.0)   # 싸움 밖(calm_time 5초) 들어감
	var hp1 := p.hp
	_run(w, PlayerCmd.new(), 2.0)
	check(p.is_calm(), "맞지도 때리지도 않으면 싸움 밖")
	check(p.hp - hp1 > fight_hp * 1.5, "싸움 밖에서는 더 빨리 찬다(%.2f vs %.2f)" % [p.hp - hp1, fight_hp])
	check(hp1 > hp0, "계속 찬다")
	p.regen_bonus = 10.0
	var hp2 := p.hp
	_run(w, PlayerCmd.new(), 1.0)
	check(p.hp - hp2 > 9.0, "장비 '생명 재생'(regen_bonus)이 더해진다")
	p.take_hit(1.0)
	check(not p.is_calm(), "맞으면 다시 싸움 중")
