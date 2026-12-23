extends SceneTree
## 바쁠 때 누른 이동이 먹나(g1.3.544, 성훈 님 12-23 「이동도 불편하고」): 평타·기술·회피·맞아 묶인 동안 땅을 누르고,
## 그 누름대로 끝내 가는지와 누른 때부터 발을 떼기까지 걸린 시간을 잰다. 진짜 규칙(World.step)으로, 마우스는 하나.
##   godot --headless --path game -s res://tests/press_audit.gd -- [--classes=berserker,hunter,mage]
## 톡 = 0.08초 눌렀다 뗌 / 꾹 = 누른 채 둠 / 겹침 = 왼쪽(평타)을 쥔 채 오른쪽을 누름
var _classes := ["berserker", "hunter", "mage"]
var _data: GameData


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--classes="):
			_classes = Array(a.get_slice("=", 1).split(","))
	World.spawn_default = false
	_data = GameData.load_default()
	for c: String in _classes:
		_audit(c)
	quit(0)


func _audit(cid: String) -> void:
	var w := World.new(_data, 5, "ash_01")
	w.set_class(cid)
	w.auto_on = false
	var home := _open_spot(w)
	print("== ", w.player.name if "name" in w.player else cid)
	var kinds: Array = ["평타", "회피", "비틀"]
	for k: StringName in Player.SKILL_KEYS:
		if w.player.skills.has(k):
			kinds.append(String(k))
	for what: String in kinds:
		for how: String in (["톡", "꾹", "겹침"] if what == "평타" else ["톡", "꾹"]):
			_row(w, home, what, how)


## 둘레 9m가 트인 자리.
func _open_spot(w: World) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 4000:
		var p := w.map.spawn + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 60.0)
		var ok := w.nav.walkable(p)
		for a in 16:
			ok = ok and w.nav.line_clear(p, p + Vector2.from_angle(TAU * a / 16.0) * 9.0)
		if ok:
			return p
	return w.map.spawn


func _row(w: World, home: Vector2, what: String, how: String) -> void:
	var n := 0
	var lost := 0
	var sum := 0.0
	var worst := 0.0
	var pl := w.player
	for off in range(2, 60, 4):   # 동작을 시작하고 이만큼(칸) 뒤에 땅을 누름
		for i in 90:
			w.step(PlayerCmd.new())
		pl.place(home)
		pl.hp = pl.hp_max
		pl.rune = pl.rune_max
		pl.dash_cd_t = 0.0
		pl.stagger_safe_t = 0.0
		for k: StringName in pl.skill_cd:
			pl.skill_cd[k] = 0.0
		var c := PlayerCmd.new()
		c.cursor = home + Vector2(5, 0)
		match what:
			"평타":
				c.attack_pressed = true
			"회피":
				c.presses[&"dash"] = true
			"비틀":
				pl._hold("stagger", 0.45, home + Vector2(3, 0))
			_:
				c.presses[StringName(what)] = true
		for i in off:
			c.attack_held = what == "평타" and (how == "겹침" or i < 5)
			w.step(c)
			c.clear_presses()
		if pl.act == Player.Act.FREE and pl.held_kind == "":
			break   # 동작이 이미 끝남
		n += 1
		var goal := pl.pos + Vector2(-2, 5)
		c.cursor = goal
		c.move_pressed = true
		var t := 0.0
		var moved := -1.0
		while t < 3.5:
			c.move_held = how != "톡" or t < 0.08
			c.attack_held = how == "겹침" and t < 0.5   # 왼쪽 손가락이 0.5초 늦게 떨어짐
			var q := pl.pos
			w.step(c)
			c.clear_presses()
			t += w.dt
			if moved < 0.0 and pl.act == Player.Act.FREE and (pl.pos - q).dot(goal - q) > 0.02:
				moved = t
		if pl.pos.distance_to(goal) > 1.0:
			lost += 1
		elif moved < 0.0:
			moved = 0.0   # 도는 기술: 돌면서 이미 다 감
		else:
			sum += moved
			worst = maxf(worst, moved)
	if n > 0:
		print("%s %s: 누름 %d · 안 먹음 %d · 발 떼기까지 평균 %.2f초 · 가장 길게 %.2f초" % [what, how, n, lost, sum / maxf(n - lost, 1), worst])
