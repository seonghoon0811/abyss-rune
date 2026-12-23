extends "res://tests/quest_shots.gd"
## 프롤로그 「꺼진 등 뒤의 다섯」 찍기(g1.3.366). 부르는 법은 quest_shots와 같다: -s res://tests/prologue_shots.gd -- --out=/tmp/pro [--only=dark,wake]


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
	(hud.get("_banner") as Control).visible = false   # 건너뛰며 찍느라 남은 구역 이름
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
	_give()
	RenderingServer.render_loop_enabled = false
	await _on("pass", "yura", "문 앞에서")
	await _shot("1_pass")
	await _go(Vector2(-508, -66))
	await _on("inn", "gran", "처졌어")
	await _shot("2_inn")
	for e in w.enemies:
		if e.pos.x < -440.0:
			e.hp = 0.0
			e.alive = false
			e.state = Enemy.State.DEAD
	await _on("inn", "holen", "물이라도")
	await _shot("3_holen")
	await _go(Vector2(-410, -34))
	await _on("dark", "gran", "왜 꺼지")
	await _shot("4_dark")
	await _until(func() -> bool: return str(w.tale.crew["yura"]["act"]) == "flee")
	await _wait(0.1)
	await _wait(0.7)
	await _shot("5_yura")
	await _on("dark", "gran", "쫓아가서")
	await _shot("5b_gran")
	await _go(Vector2(-346, 1))
	await _wait(0.6)
	await _shot("5c_road")
	await _go(Vector2(-304, 17))
	for e in w.enemies:
		if e.pos.x < -320.0:
			e.alive = false
			e.state = Enemy.State.DEAD
	await _on("cart", "pale", "다 도착")
	await _shot("6_cart")
	await _until(func() -> bool: return str((w.tale.crew.get("pale", {}) as Dictionary).get("act", "")) == "drag")
	await _wait(0.7)
	await _shot("7_vanish")
	await _on("cart", "gran", "쫓아가지")
	await _wait(1.5)
	await _shot("8_run")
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
	await _on("gate", "sera", "욕을")
	await _shot("10_black")
	await _on("wake", "sera", "깼구나")
	await _wait(1.0)
	await _shot("11_wake")
	await _on("wake", "gatekeeper", "그란?")
	await _shot("12_names")
	quit()
