extends "res://tests/quest_shots.gd"
## 프롤로그 「수레와 사람들」 찍기(g1.3.463). 부르는 법은 quest_shots와 같다: -s res://tests/prologue_shots.gd -- --out=/tmp/pro [--only=dark,wake]


func _go(at: Vector2) -> void:
	_put(at)
	await _wait(0.4)


func _on(beat: String, who: String, part: String) -> void:
	await _until(func() -> bool:
		return w.tale.beat == beat and w.tale.line and str((hud.speech.get("_line") as Dictionary).get("who", "")) == who \
			and part in str((hud.speech.get("_line") as Dictionary).get("text", "")))


func _until(ok: Callable) -> void:
	for i in 1500:
		if bool(ok.call()):
			break
		await _wait(0.1)


func _settle() -> void:
	(hud.get("_banner_queue") as Array).clear()   # 건너뛰며 찍느라 남은 구역 이름
	hud.set("_banner_t", 0.0)
	hud.set("_about_t", 0.0)
	for n: String in ["_banner", "_banner_rule", "_about"]:
		(hud.get(n) as Control).modulate.a = 0.0
	await process_frame   # 할 일·기술 칸이 한 번 새로 그려지게
	await process_frame
	_main.set_process(false)   # 찍는 동안 게임이 흘러 몸짓이 앞서가지 않게
	w.player.save_prev()
	for i in 14:
		view.render(1.0)
		view.crew_view.tick(0.1)
		hud.call("_tick_vitals", 0.1)
		await process_frame
	await super()


func _shot(name: String) -> void:
	await super(name)
	_main.set_process(true)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	w = _main.get("world")
	view = _main.get("view")
	hud = _main.get("hud")
	(_main.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var g := Growth.new(w.data.balance["growth"], w.data.class_id)   # 막 만든 캐릭터
	g.set_open_all(false)
	w.player.set_growth(g)
	Prologue.begin(w)
	w.player.place(w.quests.spot("hearth") + Vector2(-1.6, 1.4))   # 사람은 고르는 불가의 제자리에서 일어난다
	_give()
	RenderingServer.render_loop_enabled = false
	await _on("pass", "gran", "빛 조각 열")
	await _shot("1_deal")
	await _go(Vector2(-509, -65))
	await _on("inn", "pale", "하얘요")
	await _shot("2_camp")
	for e in w.enemies:
		if e.pos.x < -440.0:
			e.hp = 0.0
			e.alive = false
			e.state = Enemy.State.DEAD
	await _on("inn", "yura", "발자국")
	await _go(Vector2(-499, -64))
	await _shot("3_treads")
	if w.player.class_id == "hunter":   # --class=로 켰을 때: 직업마다 다른 말
		await _on("inn", "hero", "바퀴")
		await _shot("3b_classhun")
	elif w.player.class_id == "mage":
		await _on("inn", "hero", "기름")
		await _shot("3b_classmag")
	await _go(Vector2(-435, -43))
	if w.player.class_id == "berserker":
		await _on("dark", "hero", "왼발")
	else:
		await _on("dark", "gran", "줄 맞춰")
	await _shot("4_march")
	await _wait(5.0)
	await _shot("4b_row")
	await _until(func() -> bool: return w.flags.has("pro:dark"))
	for e in w.enemies:
		if e.pos.x < -320.0:
			e.alive = false
			e.state = Enemy.State.DEAD
	await _go(Vector2(-307, 14))
	await _on("cart", "levy", "거기 서")
	await _shot("5_guards")
	for e in w.tale.guards:
		e.hp = 0.0
		e.alive = false
		e.state = Enemy.State.DEAD
	await _go(Vector2(-303, 22))
	await _on("cart", "yura", "유리에")
	await _shot("6_tube")
	await _on("cart", "hamel", "아까")
	await _shot("7_freed")
	await _until(func() -> bool: return w.flags.has("pro:cart"))
	for e in w.enemies:
		e.alive = false
		e.state = Enemy.State.DEAD
	var to := Vector2(-262, 0)
	var cmd := PlayerCmd.new()
	cmd.move_held = true
	(_main.get("router") as InputRouter).override_cmd = cmd
	for i in 90:
		cmd.cursor = to
		cmd.move_pressed = i % 3 == 0
		await _wait(0.1)
		if w.player.pos.distance_to(to) < 2.0:
			break
	await _shot("8_haul")
	(_main.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	w.load_map("ash_01")
	w.player.place(Vector2(-47, -5))
	_give()
	await _wait(0.5)
	w.player.place(w.quests.spot("pro_gate"))
	await _on("gate", "gatekeeper", "사람이면")
	await _wait(2.2)
	for i in 6:   # 쓰러지는 몸짓이 이어지게
		await process_frame
	await _shot("9_gate")
	await _on("gate", "sera", "뽑아")
	await _shot("10_black")
	await _on("wake", "sera", "깼구나")
	await _wait(1.0)
	await _shot("11_wake")
	await _on("wake", "gran", "상자째")
	await _shot("12_pay")
	await _until(func() -> bool: return w.flags.has("pro_woke"))
	for one: Array in [["13_gran", Vector2(-9.8, -6.4)], ["14_holen", Vector2(-7.4, -6.2)], ["15_yura", Vector2(-19.0, -8.0)]]:
		await _go(one[1])
		await _wait(1.5)
		await _shot(one[0])
	quit()
