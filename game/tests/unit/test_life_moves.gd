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
	var pools: Array = LifeMoves.FIDGET + LifeMoves.TALK + LifeMoves.WEARY + LifeMoves.WORK + LifeMoves.SAT + LifeMoves.HOLDING + LifeMoves.KNEEL + LifeMoves.KNEEL_MORE \
		+ LifeMoves.GROUND + LifeMoves.GROUND_MORE + LifeMoves.CHAIR + LifeMoves.CHAIR_MORE + NpcReact.FROZEN + NpcReact.FLEE + NpcReact.UP.values() + NpcReact.DOWN.values() \
		+ NpcReact.FEAR_LOW.values()
	for who: String in LifeMoves.STAND:
		pools += LifeMoves.STAND[who]
	for who: String in LifeMoves.GREET:
		pools += LifeMoves.GREET[who]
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


## 앉은 사람에게는 같은 자세의 몸짓만 이어진다. 선 자세 일은 일어서는 동작을 거친다(NpcReact.stand_for).
func test_postures_match() -> void:
	for a: String in LifeMoves.KNEEL + LifeMoves.KNEEL_MORE:
		check(LifeMoves.posture(a) == "kneel", a + " = 한 무릎")
	for a: String in LifeMoves.GROUND + LifeMoves.GROUND_MORE:
		check(LifeMoves.posture(a) == "ground", a + " = 바닥에 앉음")
	for a: String in LifeMoves.CHAIR + LifeMoves.CHAIR_MORE:
		check(LifeMoves.posture(a) == "chair", a + " = 걸터앉음")
	for a: String in LifeMoves.WORK:
		check(LifeMoves.posture(a) == "stand", a + " = 섬")


func _yard() -> MapView:
	var map := MapView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(map)
	map.nav = NavGrid.new()
	map.nav.w = 160
	map.nav.h = 160
	map.nav.origin = Vector2(-40, -40)
	map.nav.walk.resize(160 * 160)
	map.nav.walk.fill(1)
	return map


## 이웃에게 걸어가 1m 앞에 마주 서서 말하고, 제자리로 돌아온다. 그동안 맞는 사람은 손님을 쳐다본다.
func test_visit_and_back() -> void:
	var map := _yard()
	map._npc({"m": "npc", "body": "npc_m", "at": [0.0, 0.0], "face": 0.0, "anim": "idle"})
	map._npc({"m": "npc", "body": "npc_f", "at": [5.0, 0.0], "face": 150.0, "anim": "idle"})
	for cm in map.npcs:
		cm.visible = true
		cm.anim.active = true
	map.react._visit_at = {0: 1.0, 1: 9999.0}
	var met := 99.0
	var looked := 0.0
	var t := 0.0
	var gone := false
	var back := false
	for k in 1500:
		t += 1.0 / 30.0
		for i in 2:
			map.react.tick(i, Vector2(30, 30), t, 1.0 / 30.0)
			map.npcs[i].anim.advance(1.0 / 30.0)
		met = minf(met, map.npcs[0].position.distance_to(map.npcs[1].position))
		looked = maxf(looked, absf(map.npcs[1].heed))
		gone = gone or map.react.busy(0)
		if gone and not map.react.busy(0):
			back = true
			break
	check(gone and back, "마실을 다녀옴")
	check(met > 0.9 and met < 1.3, "1m쯤 앞에 마주 섬(%.2f)" % met)
	check(looked > 0.2, "맞는 사람이 손님을 봄(%.2f)" % looked)
	check(map.npcs[0].position.length() < 0.08 and absf(map.npcs[0].rotation.y) < 0.06, "제자리로")
	check(map.react._host.is_empty(), "맞던 사람을 놓아줌")
	map.free()


## 적이 다가오면 겁먹고 물러섰다가, 사라지면 꼭 제자리·보던 쪽·하던 자세로 돌아온다.
func test_scared_and_back() -> void:
	var map := _yard()
	for i in 6:
		map._npc({"m": "npc", "body": ["npc_m", "npc_f", "npc_elder"][i % 3], "at": [float(i) * 5.0, 0.0], "face": 40.0 * i, "anim": ["idle", "kneel_fix", "sit_ground"][i / 2]})
	var from: Array = []
	for cm in map.npcs:
		cm.visible = true
		cm.anim.active = true
		from.append([cm.position, cm.rotation.y])
	var feared := 0
	for i in map.npcs.size():
		var at := Vector2(map.npcs[i].position.x, map.npcs[i].position.z)
		var t := 0.0
		map.react.foes = PackedVector2Array([at + Vector2(3.0, 0.5)])
		for k in 120:
			t += 1.0 / 30.0
			map.react.tick(i, at + Vector2(9, 9), t, 1.0 / 30.0)
			map.npcs[i].anim.advance(1.0 / 30.0)
		feared += int(map.react.scared(i))
		map.react.foes = PackedVector2Array()
		var busy := true
		for k in 1800:
			t += 1.0 / 30.0
			busy = map.react.tick(i, at + Vector2(9, 9), t, 1.0 / 30.0)
			map.npcs[i].anim.advance(1.0 / 30.0)
			if not busy:
				break
		check(not busy, "%d번 사람이 1분 안에 하던 일로 돌아옴" % i)
		check(map.npcs[i].position.distance_to(from[i][0]) < 0.08, "%d번 제자리(%.2fm)" % [i, map.npcs[i].position.distance_to(from[i][0])])
		check(absf(angle_difference(map.npcs[i].rotation.y, from[i][1])) < 0.06, "%d번 보던 쪽(%.2f)" % [i, angle_difference(map.npcs[i].rotation.y, from[i][1])])
		check(LifeMoves.posture(map.npcs[i].current) == LifeMoves.posture(map.base_of(i)), "%d번 하던 자세" % i)
	check(feared == 6, "여섯 사람이 모두 겁먹음(%d)" % feared)
	map.free()
