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
		check(cm.has_move(name), "동작 묶음에 있음: " + name)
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
		check(cm.has_move(name), "몸짓이 있음: " + name)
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


## 뼈 자세를 지금 내고, 손에 붙은 자리도 따라오게 한다(시험에는 화면 갱신이 없다).
func _pose(cm: CharacterModel) -> void:
	cm.skeleton.force_update_all_bone_transforms()
	for c in cm.skeleton.get_children():
		if c is BoneAttachment3D:
			(c as BoneAttachment3D).on_skeleton_update()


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


## 겁이 가시면 웅크린 자세에서 일어나는 동작부터 처음부터 한다(g1.3.564: 하던 단계를 버리고도 「시작한 것」으로 남아 일어서는 동작이 빠지고 장마다 오류가 났다).
func test_fear_ends_with_a_fresh_step() -> void:
	var map := _yard()
	for i in 6:
		map._npc({"m": "npc", "body": ["npc_m", "npc_f", "npc_elder"][i % 3], "at": [float(i) * 5.0, 0.0], "face": 40.0 * i, "anim": ["idle", "kneel_fix", "sit_ground"][i / 2]})
	var seen := 0
	for i in map.npcs.size():
		var cm := map.npcs[i]
		cm.visible = true
		cm.anim.active = true
		var at := Vector2(cm.position.x, cm.position.z)
		var t := 0.0
		for k in 600:
			t += 1.0 / 30.0
			map.react.foes = PackedVector2Array([at + Vector2(3.0, 0.5)]) if k < 120 else PackedVector2Array()
			map.react.tick(i, at + Vector2(9, 9), t, 1.0 / 30.0)
			cm.anim.advance(1.0 / 30.0)
			var st: Dictionary = map.react._st.get(i, {})
			if bool(st.get("over", false)):
				var s: Array = st["steps"][0] if not (st["steps"] as Array).is_empty() else ["none"]
				if s[0] == "clip":
					seen += 1
					check(cm.current == s[1], "%d번: 겁이 가신 뒤 %s를 튼다(지금 %s)" % [i, s[1], cm.current])
				break
	check(seen == 2, "서 있던 두 사람은 겁이 가신 뒤 동작부터 한다. 앉은 넷은 앉은 채 풀린다(%d)" % seen)
	map.free()


## 상자를 들어 저쪽에 내려놓는다. 가는 길에 놀라면 상자를 안은 채 멈췄다가 잇는다. 상자는 갑자기 옮겨 다니지 않는다.
func test_carry_a_box() -> void:
	var map := _yard()
	map._npc({"m": "npc", "body": "npc_m", "at": [0.0, 0.0], "face": 180.0, "anim": "idle", "carry": [4.0, 1.0, 0.0]})
	var cm := map.npcs[0]
	cm.visible = true
	cm.anim.active = true
	var job: Dictionary = map.work._jobs[0]
	var box: Node3D = job["items"][0]
	map.work.place_box(0)
	var from := box.position
	var last := box.position
	var jump := 0.0
	var froze := false
	var done := false
	var dt := 1.0 / 30.0
	for k in 1500:
		map._npc_clock += dt
		if job["state"] == "walk" and not froze and cm.position.length() > 1.5:
			froze = true
			var stood := cm.position
			map.react.foes = PackedVector2Array([Vector2(cm.position.x, 3.0)])
			for n in 40:
				map._npc_clock += dt
				check(map.react.tick(0, Vector2(30, 30), map._npc_clock, dt), "겁먹은 동안 일을 멈춤")
				cm.anim.advance(dt)
			check(cm.position.distance_to(stood) < 0.01 and cm.current == "l_stand_load" and map.work.loaded(0), "짐을 안은 채 멈춤")
			map.react.foes = PackedVector2Array()
			map.react.release(0)
			map._npc_clock += 0.5
		map.work.tick(0, dt)
		cm.anim.advance(dt)
		_pose(cm)
		map.work.place_box(0)
		jump = maxf(jump, last.distance_to(box.position))
		last = box.position
		if job["state"] == "rest" and int(job["at"]) == 1:
			done = true
			break
	check(froze and done, "저쪽에 내려놓음")
	check(jump < 0.2, "상자가 한 장면에 뛰지 않음(%.2f)" % jump)
	check(cm.position.distance_to(Vector3(4, 0, 1)) < 0.06, "저쪽 자리에 섬")
	check(box.position.distance_to(from) > 4.0 and absf(box.position.y - from.y) < 0.01, "받침 위에 놓임")
	map.free()


## 짐 받침의 자루 셋을 하나씩 수레로: 짐은 뛰지 않고, 걷는 동안 어깨에 있고, 놀라면 멘 채 멈추고, 다 실은 뒤 안 보이는 동안 되돌아간다.
func test_load_the_cart() -> void:
	for what: String in ["sack", "hay", "box"]:
		var map := _yard()
		var n := 2 if what == "hay" else 3
		map._npc({"m": "npc", "body": "npc_m", "at": [0.0, 0.0], "face": -90.0, "anim": "idle", "carry": [3.4, 0.6, 90.0], "load": {"what": what, "n": n}})
		var cm := map.npcs[0]
		cm.visible = true
		cm.anim.active = true
		var job: Dictionary = map.work._jobs[0]
		var items: Array = job["items"]
		map.work.place_box(0)
		var last := []
		var from := []
		for it: Node3D in items:
			last.append(it.position)
			from.append(it.position)
		var jump := 0.0
		var low := 9.0
		var scared := false
		var dt := 1.0 / 30.0
		for k in 5400:
			map._npc_clock += dt
			map.work.tick(0, dt)
			cm.anim.advance(dt)
			_pose(cm)
			if not scared and job["state"] == "walk" and float(job["t"]) > 1.5:
				scared = true
				map.react.foes = PackedVector2Array([Vector2(cm.position.x + 2.0, cm.position.z)])
				for q in 40:
					map._npc_clock += dt
					check(map.react.tick(0, Vector2(30, 30), map._npc_clock, dt), "겁먹은 동안 멈춤")
					cm.anim.advance(dt)
				check(cm.current == map.work.stand_clip(0) and map.work.loaded(0), what + " 짐을 든 채 멈춤")
				map.react.foes = PackedVector2Array()
				map.react.release(0)
				map._npc_clock += 0.5
				map.work.tick(0, dt)
				_pose(cm)
				map.work.place_box(0)
				last[int(job["k"])] = items[int(job["k"])].position
				continue
			map.work.place_box(0)
			for q in n:
				jump = maxf(jump, (last[q] as Vector3).distance_to(items[q].position))
				last[q] = items[q].position
			if job["state"] == "walk":
				low = minf(low, items[int(job["k"])].position.y)
			if job["state"] == "done":
				break
		check(job["state"] == "done" and scared, what + " 다 실음")
		check(jump < 0.25, "%s 한 장면에 뛰지 않음(%.2f)" % [what, jump])
		check(low > (1.3 if what != "box" else 0.7), "%s 걷는 동안 높이 %.2f" % [what, low])
		for q in n:
			check(items[q].position.y > 0.75 and absf(items[q].position.z - 1.32) < 0.02, what + " 짐칸 위")
		check(cm.position.distance_to(Vector3(3.4, 0, 0.6)) < 1.0, "수레 앞에 섬")
		map._npc_clock += 30.0
		map.work.tick(0, dt)
		map.work.place_box(0)
		check(items[0].position.distance_to(from[0]) < 0.01, what + " 안 보이는 동안 처음 자리로")
		map.free()


## 우물: 두레박이 도르래 밑으로 올라와 손으로 넘어오고, 물통에 붓고, 빈 채로 돌아와 다시 내려간다. 뛰는 장면이 없다.
func test_draw_water() -> void:
	var map := _yard()
	map._npc({"m": "npc", "body": "npc_f", "at": [0.0, 0.0], "face": -90.0, "anim": "idle", "water": [0.0, -1.33, 2.7, 1.9, -90.0]})
	var cm := map.npcs[0]
	cm.visible = true
	cm.anim.active = true
	var job: Dictionary = map.wells._jobs[0]
	var pail: Node3D = job["pail"]
	var last := Vector3.INF
	var jump := 0.0
	var seen := {}
	var wet := 0
	var dt := 1.0 / 30.0
	for k in 3000:
		map._npc_clock += dt
		map.wells.tick(0, dt)
		cm.anim.advance(dt)
		_pose(cm)
		map.wells.place(0)
		seen[job["state"]] = true
		if last != Vector3.INF:
			jump = maxf(jump, last.distance_to(pail.position))
		last = pail.position
		if (job["drops"] as CPUParticles3D).emitting:
			wet += 1
			var lip := pail.global_transform * (job["drops"] as CPUParticles3D).position
			check(absf(lip.x - 2.7) < 0.7 and lip.z < 1.45 and lip.z > 0.7, "물통 위에서 부음 %s" % lip)
		if job["state"] == "rest" and seen.size() > 6:
			break
	check(seen.size() == 8 and job["state"] == "rest", "한 바퀴 %s" % [seen.keys()])
	check(jump < 0.2, "두레박이 한 장면에 뛰지 않음(%.2f)" % jump)
	check(wet > 20, "물이 나옴")
	check(cm.position.length() < 0.05, "제자리로")
	map.free()


## 연장 넷: 일하는 동안 자루가 두 손 곁을 지나고, 머리가 땅속으로 꺼지지 않는다.
func test_tools_fit_the_hands() -> void:
	for kind: String in WorkTool.KINDS:
		var map := _yard()
		map._npc({"m": "npc", "body": "npc_m", "at": [0.0, 0.0], "face": 0.0, "anim": "idle", "hold": kind})
		var cm := map.npcs[0]
		cm.anim.active = true
		check(cm.tool != null and map._npc_routine[0].size() >= 3, kind + " 일과")
		for clip: String in WorkTool.KINDS[kind]["work"]:
			cm.play(clip, 0.0)
			var worst := 0.0
			var low := 0.0
			for k in 60:
				cm.anim.advance(1.0 / 15.0)
				_pose(cm)
				cm.tool.tick(1.0 / 15.0)
				var t := cm.tool.global_transform
				check(t.is_finite(), clip)
				if WorkTool.KINDS[kind].has("one"):
					worst = maxf(worst, t.origin.distance_to(cm.tool._r.global_position))
					low = minf(low, (t * Vector3(0, -0.32, 0.3)).y)
					continue
				low = minf(low, t.origin.y)
				if k > 5:
					for hand: Node3D in [cm.tool._r, cm.tool._l]:
						var near := Geometry3D.get_closest_point_to_segment(hand.global_position, t.origin, t.origin + t.basis.y * float(WorkTool.KINDS[kind]["long"]))
						worst = maxf(worst, near.distance_to(hand.global_position))
			check(worst < 0.16, "%s %s 자루에서 손까지 %.2f" % [kind, clip, worst])
			check(low > -0.12, "%s %s 땅속으로 %.2f" % [kind, clip, low])
		map.free()


## 일하는 동안 손목이 사람 범위 안에서만 꺾이고(넘으면 팔에 마디가 하나 더 있는 것처럼 보인다), 팔만이 아니라 골반과 등도 움직인다.
func test_work_uses_the_whole_body() -> void:
	for clip: String in ["l_mine", "l_chop", "l_shovel", "l_sweep", "l_rake", "l_saw", "l_forge", "l_draw", "l_take_pail", "l_pour", "l_sack_set", "l_box_set"]:
		var cm := CharacterModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(cm)
		cm.setup(false, "npc_m", "")
		cm.anim.active = true
		cm.play(clip, 0.0)
		var sk := cm.skeleton
		var bent := 0.0
		var hips := AABB(sk.get_bone_pose_position(sk.find_bone("pelvis")), Vector3.ZERO)
		var chest := AABB()
		for k in 90:
			cm.anim.advance(1.0 / 30.0)
			if k < 3:
				continue
			for s: String in ["l", "r"]:
				var hand := sk.get_bone_global_pose(sk.find_bone("hand_" + s))
				var low := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + s)).origin
				bent = maxf(bent, rad_to_deg(hand.basis.y.angle_to(hand.origin - low)))
			var hip := sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
			var top := sk.get_bone_global_pose(sk.find_bone("spine_03")).origin
			hips = AABB(hip, Vector3.ZERO) if k == 3 else hips.expand(hip)
			chest = AABB(top, Vector3.ZERO) if k == 3 else chest.expand(top)
		check(bent < 60.0, "%s 손목 %.0f°" % [clip, bent])
		check(hips.size.length() > 0.04 and chest.size.length() > 0.07, "%s 골반 %.2f 가슴 %.2f" % [clip, hips.size.length(), chest.size.length()])
		cm.free()


## 할 자리를 옮겨 다니는 사람: 모든 자리에서 그 일을 하고, 뛰지 않고 걸어 옮기며, 놀라 달아났다 와도 이어서 돈다.
func test_rounds() -> void:
	var map := _yard()
	var stops := [["l_water", 0.0, 0.0, 180.0], ["l_plant", 3.0, 0.5, 90.0], ["l_scoop", 2.0, -2.0, 0.0]]
	map._npc({"m": "npc", "body": "npc_f", "at": [0.0, 0.0], "face": 180.0, "anim": "idle", "rounds": stops})
	var cm := map.npcs[0]
	cm.visible = true
	cm.anim.active = true
	var done := {}
	var dt := 1.0 / 30.0
	var last := cm.position
	var fast := 0.0
	var feared := false
	for k in 5400:
		map._npc_clock += dt
		if not feared and map.rounds.walking(0) and cm.position.length() > 1.0:
			feared = true
			map.react.foes = PackedVector2Array([Vector2(cm.position.x + 3.0, cm.position.z)])
			for n in 60:
				map._npc_clock += dt
				map.react.tick(0, Vector2(30, 30), map._npc_clock, dt)
				cm.anim.advance(dt)
			check(map.react.scared(0), "겁먹음")
			map.react.foes = PackedVector2Array()
			for n in 1500:
				map._npc_clock += dt
				cm.anim.advance(dt)
				if not map.react.tick(0, Vector2(30, 30), map._npc_clock, dt):
					break
			last = cm.position
		map.rounds.tick(0, dt)
		cm.anim.advance(dt)
		fast = maxf(fast, last.distance_to(cm.position) / dt)
		last = cm.position
		for i in stops.size():
			if cm.current == stops[i][0]:
				done[i] = true
				check(cm.position.distance_to(Vector3(stops[i][1], 0, stops[i][2])) < 0.06, "%s 제자리에서" % stops[i][0])
				check(absf(angle_difference(cm.rotation.y, -deg_to_rad(stops[i][3]))) < 0.1, "%s 볼 곳" % stops[i][0])
	check(done.size() == 3 and feared, "세 자리를 다 돎")
	check(fast < 1.3, "걷는 빠르기 %.2f" % fast)
	map.free()


## 지도에 놓인 일꾼: 자리 사이 곧은 길에 막는 물건이 없다.
func test_rounds_ways_are_clear() -> void:
	for id: String in ["field_01", "ash_01", "ash_02", "hanui_hold"]:
		var props: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id)) as Dictionary)["props"]
		var seen := 0
		for p: Dictionary in props:
			if not p.has("rounds"):
				continue
			seen += 1
			var stops: Array = p["rounds"]
			for i in stops.size():
				var next: Array = stops[(i + 1) % stops.size()]
				var a := Vector2(float(stops[i][1]), float(stops[i][2]))
				var b := Vector2(float(next[1]), float(next[2]))
				check(a.distance_to(b) < 8.0 and LifeMoves.posture(str(stops[i][0])) == "stand", id + " 자리")
				for q: Dictionary in props:
					if is_same(q, p) or float(q.get("r", 0.0)) <= 0.0:
						continue
					var c := Vector2(float(q["at"][0]), float(q["at"][1]))
					check(Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) > float(q["r"]) + 0.2, "%s %s가 길을 막음 %s" % [id, q["m"], c])
		check(seen > 0, id + " 옮겨 다니는 사람")
