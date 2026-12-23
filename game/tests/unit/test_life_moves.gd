extends TestCase
## 마을 사람·길동무의 살아가는 동작: 묶음이 들어 있는지, 고르는 표가 있는 동작만 부르는지, 속도에 맞는 걸음을 고르는지, 치마 뼈가 도는지.


func _man(body: String) -> CharacterModel:
	var host := (Engine.get_main_loop() as SceneTree).root
	var at := Node3D.new()
	host.add_child(at)
	return MapView.dress({"body": body, "at": [0.0, 0.0], "face": 0.0}, at)


func test_every_named_move_exists() -> void:
	var cm := _man("npc_m")
	for name: String in LifeTable.STRIDE.keys() + LifeTable.ONCE:
		check(cm.anim.has_animation(name), "동작 묶음에 있음: " + name)
		check(not CharacterModel.STRIDE.has(name), "주인공 걸음과 이름이 안 겹침: " + name)
	for who: String in LifeMoves.GAITS:
		for set_: Array in LifeMoves.GAITS[who]:
			for name: String in set_:
				check(LifeTable.STRIDE.has(name), "%s 걸음에 빠르기가 있음: %s" % [who, name])
	var pools: Array = LifeMoves.FIDGET + LifeMoves.TALK + LifeMoves.WEARY + LifeMoves.WORK + LifeMoves.SAT + LifeMoves.HOLDING
	for who: String in LifeMoves.STAND:
		pools += LifeMoves.STAND[who]
	for who: String in CrewView.WAY:
		pools.append(CrewView.WAY[who][2])
	for name: String in pools:
		check(cm.anim.has_animation(name), "몸짓이 있음: " + name)
	cm.free()


## 규칙이 길동무에게 주는 속도(1.6~6.6m/s)에서 재생 빠르기를 크게 늦추거나 당기지 않는다(늦추면 겅중거린다).
func test_gait_fits_the_speed() -> void:
	for who: String in ["man", "young", "woman", "big"]:
		for pick in (LifeMoves.GAITS[who] as Array).size():
			for v: float in [1.0, 1.6, 2.2, 3.0, 4.2, 5.0, 6.4]:
				var g := LifeMoves.gait(who, pick, v, "")
				check(float(g[1]) > 0.7 and float(g[1]) < 1.45, "%s %d번 %.1fm/s → %s ×%.2f" % [who, pick, v, g[0], g[1]])
				near(CharacterModel.stride(g[0]) * float(g[1]), v, 0.02, "발 빠르기 = 몸 빠르기")


func test_neighbours_differ() -> void:
	var seen := {}
	for i in 12:
		var r := LifeMoves.routine({"body": "npc_m", "at": [float(i) * 1.7, 3.0], "name": ""}, PackedStringArray(["idle", "look_around"]))
		seen[",".join(r)] = true
	check(seen.size() >= 9, "나란히 선 열두 사람이 거의 다 다른 버릇(%d가지)" % seen.size())


## 많이 돌 때는 발을 옮기고, 다 돌면 멈춘다.
func test_turning_steps() -> void:
	var cm := _man("npc_m")
	cm.play("idle", 0.0)
	check(LifeMoves.turn(cm, "man", 0, PI * 0.9, 1.0 / 30.0), "크게 돌 때는 발을 옮김")
	check(CharacterModel.stride(cm.current) > 0.0, "걸음 동작")
	var n := 0
	while LifeMoves.turn(cm, "man", 0, PI * 0.9, 1.0 / 30.0) and n < 200:
		n += 1
	check(n > 15 and n < 80, "반 바퀴에 0.5~2.7초(%d장면)" % n)
	cm.free()


func test_skirt_bones() -> void:
	for body: String in ["npc_f", "npc_coat_m", "npc_elder", "npc_merchant"]:
		var cm := _man(body)
		check(cm.drape != null, body + " 치마 뼈가 있음")
		cm.free()
