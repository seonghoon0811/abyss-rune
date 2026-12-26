extends NamedCase
## 네임드 등급·고유 기술(g1.3.210)과 몰려오는 재 떼(g1.3.211) — 성훈 님 12-22 「네임드 종류도 많고 공격 패턴도 더 많으면,
## 쉽게 잡히는 네임드부터 중간 보스급까지」「몹이 왕창 오는 것도 있고 돌아댕기면서 썰어 버리기도 하고」.


func test_data() -> void:
	var b := default_data().section("boss")
	var nd := default_data().section("named")
	var enemies := default_data().section("enemies")
	var owner := {}
	for nid: String in nd["foes"]:
		var f: Dictionary = nd["foes"][nid]
		check(enemies.has(f["kind"]) and (nd["tiers"] as Dictionary).has(f["tier"]), nid + ": 몸·등급이 있다")
		if not bool(f.get("beast", false)):   # 짐승은 물건도 말도 없다
			if f.has("relic"):   # 보루의 이름 있는 적은 아직 지닌 물건이 없다(그래픽 쉼)
				check(ResourceLoader.exists("res://assets/env/nm_%s.glb" % f["relic"]), nid + ": 지닌 물건 모델이 있다")
			check((f["lines"] as Dictionary).has_all(["spot", "half", "death"]), nid + ": 말 셋")
		var own := 0
		for mv: Variant in f["moves"]:
			var ours: bool = (nd["moves"] as Dictionary).has(mv)
			check(ours or (b["moves"] as Dictionary).has(mv), "%s: 기술 %s가 있다" % [nid, mv])
			if ours:
				check(not owner.has(mv), "%s: %s는 혼자만 쓰는 기술(%s)" % [nid, mv, owner.get(mv, "")])
				owner[mv] = nid
				own += 1
		check(own >= 2, "%s: 고유 기술 %d ≥ 2" % [nid, own])
	for id: String in nd["moves"]:
		var m: Dictionary = nd["moves"][id]
		check(owner.has(id), id + ": 쓰는 네임드가 있다")
		for st: Dictionary in m["strikes"]:
			check(float(st["t"]) >= 0.75 and float(st["t"]) >= float(st["lead"]) and float(st["t"]) <= float(m["time"]), "%s: 예고 0.75초가 기술 안에 들어간다(%.2f)" % [id, float(st["t"])])
			check(str(st["shape"]) != "cone" or float(st["angle"]) <= 120.0, id + ": 부채꼴 120도 이하")
		for l: Array in m.get("lunges", []):
			check(float(l[2]) <= 5.0, id + ": 내딛기 5m 이하")
		for ac: Dictionary in m.get("acts", []):
			check(str(ac["do"]) != "summon" or enemies.has(ac["kind"]), id + ": 부르는 몹이 있다")


## 등급이 셈으로도 갈린다: 떠도는 네임드 < 네임드 < 중간 보스 < 보스.
func test_tiers_rise() -> void:
	var nd := default_data().section("named")
	var sp := default_data().section("spawn")
	var t: Dictionary = nd["tiers"]
	var boss_hp := float(default_data().section("enemies")["lampkeeper"]["hp"]) * float(sp["act_boss_hp"])
	check(float(t["minor"]["hp"]) * 2.0 < float(t["named"]["hp"]) and float(t["named"]["hp"]) * 2.0 < float(t["mid"]["hp"]) and float(t["mid"]["hp"]) < boss_hp,
		"체력 %s < %s < %s < 보스 %d" % [t["minor"]["hp"], t["named"]["hp"], t["mid"]["hp"], int(boss_hp)])


func test_abbey_has_all_named() -> void:
	var seen := {}
	for id: String in ["monastery_01", "monastery_02", "monastery_03"]:
		var w := _world(id, true)
		for e in w.enemies:
			if e.rank == "named":
				check(e.named_id != "", "%s: %s는 제 이름표가 있다" % [id, e.name])
				check(not seen.has(e.named_id), "%s 한 번만" % e.named_id)
				seen[e.named_id] = e.tier
	var abbey := (default_data().section("named")["foes"] as Dictionary).keys().filter(func(k: String) -> bool: return k.begins_with("abbey_"))
	check(seen.size() == abbey.size(), "수도원 네임드 %d명" % seen.size())
	var n := {"minor": 0, "named": 0, "mid": 0}
	for k: String in seen:
		n[seen[k]] += 1
	check(n["minor"] == 5 and n["named"] == 5 and n["mid"] == 3, "등급 %s" % n)


# 저마다 기술을 섞어 쓰는지는 test_named_moves·_b·_c가 셋으로 나눠 본다(여기 있던 같은 시험 넷은 겹쳐서 뺌, g1.3.811).


func test_horde_waves_and_reward() -> void:
	var w := _world("monastery_01")
	w.spawn_enabled = true
	var mk: Dictionary = {}
	for m in w.map.markers_of("horde"):
		if str(m["id"]) == "h_garden":
			mk = m
	w.player.place(MapDef.marker_pos(mk))
	var most := 0
	var total := 0
	var swinging := 0
	var ev := {}
	for i in 60 * 60:
		w.player.hp = w.player.hp_max
		w.step(PlayerCmd.new())
		for e in w.events.drain():
			ev[e["kind"]] = int(ev.get(e["kind"], 0)) + 1
		var busy := 0
		for e in w.enemies:
			if e.swarm and e.state == Enemy.State.WINDUP:
				busy += 1
		swinging = maxi(swinging, busy)
		most = maxi(most, w.hordes.alive_n())
		if i % 12 == 0 and i > 240:   # 1초에 다섯쯤 베는 주인공
			for e: Enemy in w.enemies.duplicate():
				if e.state != Enemy.State.DEAD:
					w.hit_enemy(e, 99999.0, 0.0, Vector2.RIGHT, "test", &"")
					total += 1
					break
		if ev.has(&"horde_done"):
			break
	check(int(ev.get(&"horde_wave", 0)) == 3, "파도 셋(%d)" % int(ev.get(&"horde_wave", 0)))
	check(total >= 85, "모두 %d 베었다" % total)
	check(most >= 28 and most <= 40, "한꺼번에 %d마리(상한 40)" % most)
	check(swinging <= 4, "한꺼번에 때리는 수 %d ≤ 4" % swinging)
	check(ev.has(&"horde_done") and w.hordes.done.has("h_garden"), "다 베면 끝")
	_run(w, 2.0)
	check(w.hordes.on.is_empty(), "끝난 자리는 다시 일어나지 않는다")


func test_horde_gives_up_when_player_leaves() -> void:
	var w := _world("monastery_01")
	w.spawn_enabled = true
	var mk: Dictionary = w.map.markers_of("horde")[0]
	w.player.place(MapDef.marker_pos(mk))
	_run(w, 1.5)
	check(w.hordes.alive_n() >= 8, "몰려옴(%d)" % w.hordes.alive_n())
	w.player.place(w.map.spawn)
	_run(w, 0.2)
	check(w.hordes.on.is_empty() and w.enemies.is_empty(), "달아나면 도로 재가 된다(%d)" % w.enemies.size())


## 떼 자리마다 셋 넘게 일어날 땅이 있고, 첫 몹이 걸어서 닿는다.
func test_horde_spots_reachable() -> void:
	for id: String in ["monastery_01", "monastery_02", "monastery_03"]:
		for mk in _world(id).map.markers_of("horde"):
			var w := _world(id)
			w.spawn_enabled = true
			w.player.place(MapDef.marker_pos(mk))
			_run(w, 2.0)
			var ok := 0
			for e in w.enemies:
				if e.pos.distance_to(w.player.pos) < 6.0:
					ok += 1
			check(ok >= 6, "%s: 2초 안에 곁까지 온 수 %d" % [mk["id"], ok])


## 던지고 굴리는 기술은 실제로 날아가는 물건이 있다(g1.3.212): 모델이 있고, 맷돌·고리등은 길을 끝까지 따라갔다가 돌아온다.
func test_tosses_have_models_and_paths() -> void:
	var moves: Dictionary = default_data().section("named")["moves"]
	var n := 0
	for id: String in moves:
		for st: Dictionary in moves[id]["strikes"]:
			if not st.has("toss"):
				continue
			n += 1
			var ts: Dictionary = st["toss"]
			check(str(ts["how"]) in ["loop", "spray", "lash"] or TossFx.CLOD.has(str(ts["mesh"])) or str(ts["mesh"]) in [TossFx.FEATHER, TossFx.VIAL, TossFx.NET, TossFx.ARROW, TossFx.OIL, TossFx.SHAFT, TossFx.NOOSE, TossFx.GLASS, TossFx.PAGES] or ResourceLoader.exists("res://assets/env/%s.glb" % ts["mesh"]), id + ": 던지는 모델이 있다")
			check(str(ts["how"]) in ["arc", "drop", "rise", "roll", "slide", "net", "topple", "cart", "pluck", "leash", "grind", "spear", "loop", "spray", "lash"], id + ": 아는 움직임")
			if ts.has("path"):
				check((ts["path"] as Array).size() == (moves[id]["strikes"] as Array).size(), id + ": 판정마다 지나는 자리")
	check(n >= 40, "물건이 나오는 판정 %d" % n)
	var boss_moves: Dictionary = default_data().section("boss")["moves"]
	for id: String in boss_moves:   # 보스의 것도: 모르는 움직임이면 물건이 그려지지 않는다(키난의 등이 그랬다, g1.3.750)
		for st: Dictionary in (boss_moves[id] as Dictionary).get("strikes", []):
			if st.has("toss"):
				check(str((st["toss"] as Dictionary).get("how", "arc")) in ["arc", "drop", "rise", "roll", "slide", "net", "topple", "cart", "pluck", "leash", "spear"], id + ": 아는 움직임")
	for id: String in ["mill_roll", "ring_throw", "stone_toss", "boulder", "ladle_splash", "ash_pool", "feather_rain", "quarry_fall", "ember_rain"]:
		check(((moves[id]["strikes"] as Array)[0] as Dictionary).has("toss"), id + ": 날아가는 것이 보인다")


## 쏘고 던지고 뿌린다고 적힌 기술은 화면에 그것이 날아간다(g1.3.842: 화살 없이 바닥 표시만 나오던 것이 열여덟이었다).
func test_what_is_thrown_is_seen() -> void:
	var moves: Dictionary = default_data().section("named")["moves"]
	for id: String in moves:
		var said := str(moves[id]["name"])
		var strikes: Array = moves[id]["strikes"]
		if strikes.is_empty() or not ["쏘기", "던지", "던져", "날리기", "흩뿌", "끼얹기", "퍼붓기", "화살"].any(func(w: String) -> bool: return w in said):
			continue
		var seen := strikes.any(func(st: Dictionary) -> bool: return st.has("toss") or st.has("sky") or st.has("under") or st.has("shade") or st.has("ground") and st.get("shape") == "wall" or str(st.get("fx", "")) in ["splash", "rune_beam", "lamp_beam", "cold_beam", "chain"])
		check(seen, "%s 「%s」: 날아가는 것이 없다" % [id, said])


## 던진다고 적은 물건은 모두 실제로 날아간다: 빛깔을 숫자로 읽다가 멈춰 사슴의 뿔 결정이 한 번도 안 보였다(g1.3.963).
func test_every_thrown_thing_appears() -> void:
	var fx := TossFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fx)
	fx.set_process(false)
	fx.setup(EnvKit.new())
	var tried := {}
	var moves: Dictionary = default_data().section("named")["moves"]
	for id: String in moves:
		for st: Dictionary in moves[id]["strikes"]:
			var ts: Dictionary = st.get("toss", {})
			var key := "%s %s %s" % [ts.get("mesh", ""), ts.get("how", "arc"), ts.get("glow", "")]
			if not ts.has("mesh") or tried.has(key):
				continue
			tried[key] = true
			var o := st.duplicate(true)
			o.merge({"from": Vector2.ZERO, "center": Vector2(4.0, 0.0), "dir": Vector2.RIGHT, "delay": 1.0}, true)
			var before := fx.find_children("*", "MeshInstance3D", true, false).size()
			fx.launch(1, o)
			check(fx.find_children("*", "MeshInstance3D", true, false).size() > before, "%s: 던진 %s 안 보인다" % [id, key])
	check(tried.size() > 40, "던지는 것 %d가지" % tried.size())
	fx.free()


## 사슬·밧줄·흙덩이는 지도 어디서나 그려진다: 그린 자리가 보이는 상자 안에 있어야 카메라가 거르지 않는다.
## 원점 둘레 40m 상자로 두어서 넓은 들판에서는 한 번도 안 보였다(g1.3.868).
func test_thrown_cords_are_drawn_far_from_origin() -> void:
	var fx := TossFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fx)
	fx.set_process(false)
	var here := Vector2(706.0, -640.0)
	var tried := {}
	var moves: Dictionary = default_data().section("named")["moves"]
	for id: String in moves:
		for st: Dictionary in moves[id]["strikes"]:
			var ts: Dictionary = st.get("toss", {})
			var key := "%s %s %s" % [ts.get("how", ""), ts.get("tone", ""), ts.has("crumb")]
			if not (str(ts.get("how", "")) in ["lash", "spray"] or ts.has("cord") or ts.has("crumb")) or tried.has(key):
				continue
			tried[key] = true
			var o := st.duplicate(true)
			o.merge({"from": here, "center": here + Vector2(4.0, 0.0), "dir": Vector2.RIGHT, "delay": 1.0}, true)
			fx.launch(1, o)
			var drawn := 0
			for step in 8:
				fx._process(0.13)
				for mi: MultiMeshInstance3D in fx.find_children("*", "MultiMeshInstance3D", true, false):
					var mm := mi.multimesh
					for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
						var at := mm.get_instance_transform(i)
						if mi.is_visible_in_tree() and at.basis.x.length() > 0.01:
							drawn += 1
							if not mi.custom_aabb.has_point(at.origin):
								check(false, "%s %s: 보이는 상자 밖에 그린다" % [id, key])
								return
			check(drawn > 0, "%s %s: 그려진다" % [id, key])
			fx._process(20.0)
	check(tried.size() >= 6, "줄·흩뿌림을 두루 본다(%d)" % tried.size())
	fx.free()


## 이름 있는 사람 몸은 모두 기술 사이의 몸가짐이 있고, 동작은 실제로 있는 이름이다(g1.3.302).
func test_everyone_carries_themselves() -> void:
	var d := default_data()
	var hero_lib := CharacterModel._hero_library()
	var rigs := {}
	for id: String in d.section("named")["foes"]:
		var foe: Dictionary = d.section("named")["foes"][id]
		var body := str((d.section("enemies")[str(foe["kind"])] as Dictionary).get("body", ""))
		var own_rig := CharacterModel.RIG_BODIES.has(body)   # 동작이 제 몸 안에 있다(녹물 어미, g1.3.693)
		if bool(foe.get("beast", false)) and not own_rig:
			continue
		var lib: Object = hero_lib
		if own_rig:
			if not rigs.has(body):
				var g := CharacterModel.new()
				(Engine.get_main_loop() as SceneTree).root.add_child(g)
				g.setup(false, body)
				rigs[body] = g
			lib = (rigs[body] as CharacterModel).anim
		check(foe.has("manner"), "%s 몸가짐" % id)
		var m := BossManner.make(foe.get("manner", {}))
		for ph: Dictionary in m.cfg.get("phases", []):
			for w: String in ["_idle", "_walk", "_back", "_side_l", "_side_r"]:
				check(bool(lib.call(&"has_animation", str(ph["loco"]) + w)), "%s 걸음 %s%s" % [id, ph["loco"], w])
			for g: String in (ph["gest"] as Dictionary).values():
				check(bool(lib.call(&"has_animation", g)), "%s 버릇 %s" % [id, g])
		for c: String in ["run", "fall", "kneel"]:
			check(bool(lib.call(&"has_animation", m.clip(c))), "%s %s" % [id, m.clip(c)])
		for mv: String in foe.get("anims", {}):
			check(mv in foe["moves"], "%s가 쓰는 기술 %s" % [id, mv])
			for a: Array in foe["anims"][mv]:
				check(bool(lib.call(&"has_animation", str(a[1]))), "%s %s 동작 %s" % [id, mv, a[1]])
	for g: CharacterModel in rigs.values():
		g.free()


## 기술 사이에 서 있지 않는다: 몰아붙이지 않을 때도 자리를 옮긴다.
func test_named_keep_moving_between_attacks() -> void:
	for id: String in ["abbey_moog", "abbey_yurie", "bren"]:
		var d := default_data()
		var w := World.new(d, 5, "test_open")
		w.auto_on = false
		var foe: Dictionary = d.section("named")["foes"][id]
		var e := w.add_enemy(str(foe["kind"]), w.player.pos + Vector2(6, 0))
		e.apply_named(id, foe, d.section("named")["tiers"][str(foe["tier"])])
		w.give_moves(e)
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		e.wake()
		var walked := 0.0
		var free := 0.0
		for i in int(25.0 / w.dt):
			var p := e.pos
			w.step(PlayerCmd.new())
			w.events.drain()
			if e.state == Enemy.State.CHASE:
				free += w.dt
				walked += e.pos.distance_to(p)
		check(free > 3.0 and walked / maxf(free, 0.1) > 0.35, "%s 쉬는 %.1f초 동안 %.1fm 움직임" % [id, free, walked])


## 보스와 중간 보스 자리에는 보통 무리가 서지 않는다(g1.3.303·308): 끼어들면 몸짓과 예고가 묻힌다.
## 사람 꼴의 이름 있는 적은 기술 속에서도 자리를 옮긴다(g1.3.641): 서서 하는 기술은 한 사람에 둘까지, 절반을 넘지 않는다.
func test_named_step_inside_their_moves() -> void:
	var d := default_data()
	var moves: Dictionary = (d.section("boss")["moves"] as Dictionary).merged(d.section("named")["moves"], true)
	var foes: Dictionary = d.section("named")["foes"]
	for id: String in foes:
		if id.begins_with("beast_"):
			continue
		var own: Array = foes[id]["moves"]
		var still := own.filter(func(k: String) -> bool: return not (moves[k].has("path") or moves[k].has("lunges") or moves[k].has("leap") or moves[k].has("away")))
		check(still.size() <= 2 and still.size() * 2 < own.size(), "%s: 서서 하는 기술 %s / %d" % [id, still, own.size()])


func test_arenas_are_clear() -> void:
	var seen := 0
	for id: String in ["rift_01_f2", "rift_02_f2", "dungeon_03_f2", "monastery_01", "monastery_03", "bulwark_01", "bulwark_02"]:
		var w := _world(id, true)
		var specs: Array = w._pack_specs.values()
		for a in w._arenas(specs):
			seen += 1
			for pk: Dictionary in specs:
				var plain: bool = (pk["mobs"] as Array).all(func(m: Dictionary) -> bool: return not str(m.get("rank", "")) in ["boss", "named"])
				check(not plain or Vector2(a.x, a.y).distance_to(pk["at"]) >= a.z, "%s: 보스 자리 %.0fm 안에 보통 무리 없음" % [id, a.z])
	check(seen >= 4, "본 자리 %d" % seen)


## 이름 있는 사람은 저마다 몸집이 다르고(g1.3.487), 뼈 보정이 실제로 켜진다(뼈 이름이 어긋나면 조용히 꺼졌었다).
## 그 이름만 쓰는 몸이 있다(다른 이름도, 어떤 적 종류도 같은 몸을 쓰지 않는다)
func own_body(id: String, d: GameData) -> bool:
	var foes: Dictionary = d.section("named")["foes"]
	var body := str((foes[id] as Dictionary).get("body", ""))
	if body == "":
		return false
	for other: String in foes:
		if other != id and str((foes[other] as Dictionary).get("body", "")) == body:
			return false
	for kind: String in d.section("enemies"):
		var c: Variant = d.section("enemies")[kind]
		if c is Dictionary and str((c as Dictionary).get("body", "")) == body:
			return false
	return true


func test_everyone_has_own_build() -> void:
	var d := default_data()
	var foes: Dictionary = d.section("named")["foes"]
	var seen := {}
	for id: String in foes:
		var foe: Dictionary = foes[id]
		if bool(foe.get("beast", false)):
			continue
		if own_body(id, d):   # 몸을 따로 지은 이(베르한·시엔): 몸집은 그 몸에 이미 있다
			continue
		check(foe.has("build"), id + ": 몸집이 있다")
		var key := str(foe.get("build", {}))
		check(not seen.has(key), "%s: 몸집이 %s와 다르다" % [id, seen.get(key, "")])
		seen[key] = id
		var cfg: Dictionary = (d.section("enemies")[str(foe["kind"])] as Dictionary).duplicate(true)
		cfg.merge(foe, true)
		var m := CharacterModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(m)
		m.setup(false, str(cfg.get("body", "ghoul")))
		m.set_build(foe.get("build", {}))
		check(m.physique != null and m.lean != null and m.physique.get_index() > m.lean.get_index(), id + ": 몸집 보정이 켜진다")
		check(not (foe["build"] as Dictionary).has("hem") or m.drape != null, id + ": 자락을 고친 이의 몸에는 드리운 천이 있다")
		m.free()


## 맞고 있는 이름 있는 적은 자리에서 멀어졌다고 돌아서서 생명을 되찾지 않는다. 손을 놓으면 돌아간다(g1.3.636).
func test_named_do_not_reset_while_struck() -> void:
	var data := GameData.load_default()
	var nd: Dictionary = data.section("named")
	var foe: Dictionary = nd["foes"]["vt_seven"]
	var w := World.new(data, 3, "test_open")
	var e := w.add_enemy(str(foe["kind"]), w.player.pos + Vector2(6, 0))
	e.apply_named("vt_seven", foe, nd["tiers"][str(foe["tier"])])
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	e.home = e.pos + Vector2(30, 0)   # 제7호의 leash 10의 두 배(20m) 밖
	e.wake()
	e.hp = e.hp_max * 0.5
	var left := false
	for i in int(4.0 / w.dt):
		if i % 60 == 0:
			e.take_hit(1.0, Vector2.RIGHT, 0.0)
		w.step(PlayerCmd.new())
		left = left or e.state == Enemy.State.RETURN
	check(not left and e.hp <= e.hp_max * 0.5, "맞는 동안은 자리를 벗어나도 싸운다(생명 %.0f%%)" % (100.0 * e.hp / e.hp_max))
	for i in int(12.0 / w.dt):
		w.step(PlayerCmd.new())
		left = left or e.state == Enemy.State.RETURN
	check(left, "손을 놓으면 제자리로 돌아간다")


## 젖은 자리(slow)는 밟고 있는 동안만 발을 무겁게 하고, 웅크린 몸(brace)은 그동안 앞만 막는다(g1.3.642).
func test_named_slow_and_brace() -> void:
	var d := default_data()
	var w := World.new(d, 5, "test_open")
	w.player.mire(0.25, 0.5)
	check(is_equal_approx(w.player._drag_k(), 0.75), "젖은 자리에서 걸음 %.2f배" % w.player._drag_k())
	for i in int(0.8 / w.dt):
		w.step(PlayerCmd.new())
	check(is_equal_approx(w.player._drag_k(), 1.0), "벗어나면 풀린다")
	var foe: Dictionary = d.section("named")["foes"]["bw_scrap"]
	var e := w.add_enemy(str(foe["kind"]), w.player.pos + Vector2(3, 0))
	e.apply_named("bw_scrap", foe, d.section("named")["tiers"][str(foe["tier"])])
	w.give_moves(e)
	var front := Vector2.from_angle(e.facing + PI)   # 앞에서 친 것 = 보는 쪽에서 날아온 것
	check(not e.blocks(front), "평소에는 앞도 열려 있다")
	e._start_move(e._move_def("scrap_hunch"), w)
	e.state_t = 1.0 * e.tempo
	check(e.blocks(front) and not e.blocks(-front), "웅크린 동안 앞은 막고 뒤는 열려 있다")
	e.state_t = 2.05 * e.tempo
	check(not e.blocks(front), "벌어지기 직전에는 다시 열린다")


## 막 끝 보스에는 막 끝 표시가 있다(체력 배와 무거운 곡이 여기서 갈린다). 새 보스 넷에 빠져 있었다(패치 0047).
func test_act_end_bosses_marked() -> void:
	var en := default_data().section("enemies")
	for k: String in ["lampkeeper", "gatebearer", "morc", "cathedral_guardian", "lamp_eater", "bargon", "crystal_predator", "kinan_rope"]:
		check(bool((en[k] as Dictionary).get("act_boss", false)), "%s에 막 끝 표시" % k)


## 봉인된 하강로에 레벨이 적혀 있다. 없으면 구역 레벨이 1로 나온다(패치 0047).
func test_seal_has_level() -> void:
	var w := World.new(default_data(), 5, "test_open")
	check(w.map_lv_range("seal_01").x >= 60, "봉인된 하강로 레벨 %d" % w.map_lv_range("seal_01").x)


const OWN_FRAME: Array[String] = ["beast_crow", "rust_mother", "glow_puff", "cog_grease", "cog_half", "cis_frost"]   # 사람 뼈대가 아닌 몸: 제 몸 무리의 쓰러짐을 쓴다


## 이름 있는 사람은 저마다 제 마지막 몸짓이 있고, 몸이 치워지기 전에 다 보인다(g1.3.784).
func test_everyone_dies_their_own_way() -> void:
	var poses: Dictionary = (preload("res://tools/anim/last_clips.gd") as GDScript).get_script_constant_map()["POSES"]
	var foes: Dictionary = default_data().section("named")["foes"]
	var seen := {}
	var used := {}
	for id: String in foes:
		var body := str((foes[id] as Dictionary).get("body", (default_data().section("enemies")[(foes[id] as Dictionary)["kind"]] as Dictionary).get("body", "ghoul")))
		if body == "beast" or CharacterModel.BEAST_VARIANTS.has(body) or id in OWN_FRAME:
			continue
		check(poses.has("la_" + id), "%s: 마지막 몸짓이 있다" % id)
		if not poses.has("la_" + id):
			continue
		var keys: Array = (poses["la_" + id] as Dictionary)["keys"]
		var mark := str(keys)
		check(not seen.has(mark), "%s: %s와 같은 몸짓이 아니다" % [id, seen.get(mark, "")])
		seen[mark] = id
		var last := float((keys[-1] as Dictionary)["t"])
		# 멍해지는 몸짓도 남의 것이 아니다(g1.3.785)
		var clips: Dictionary = ((foes[id] as Dictionary)["manner"] as Dictionary)["clips"]
		for k: String in ["fall", "kneel"]:
			check(not used.has(clips[k]), "%s: %s 몸짓 %s은 %s의 것" % [id, k, clips[k], used.get(clips[k], "")])
			used[clips[k]] = id
		check(last + EnemyView.PETRIFY_TIME + EnemyView.CRUMBLE_TIME <= Enemy.LAST_TIME, "%s: 부서질 때까지 몸이 남는다" % id)
	check(seen.size() >= 60, "예순 넘게 본다(%d)" % seen.size())


## 때린 땅이 무엇으로 변하는지 적힌 이는 그 바닥과 튀는 것이 모두 있다(g1.3.786).
func test_grounds_are_drawn() -> void:
	var n := 0
	for id: String in (default_data().section("named")["foes"] as Dictionary):
		var g := str((default_data().section("named")["foes"][id] as Dictionary).get("ground", ""))
		if g == "":
			continue
		n += 1
		check(TelegraphFx.MATTER.has(g) and SplatFx.KINDS.has(g) and SplatFx.DUST.has(g), "%s: %s" % [id, g])
	check(n >= 35, "%d명" % n)
	var w := World.new(default_data(), 5, "test_open")
	var e := w.add_enemy("raider", Vector2(30, 30))
	e.apply_named("hold_queen", default_data().section("named")["foes"]["hold_queen"], default_data().section("named")["tiers"]["named"])
	check(e.ground == "comb", "여왕벌은 벌집")


## 보스가 찍은 땅은 그 보스의 것으로 변하고, 갈라진 셰이더 셋이 무늬 번호를 빠짐없이 나눠 맡는다(g1.3.793).
func test_boss_grounds_are_drawn() -> void:
	var kinds: Dictionary = default_data().section("enemies")
	var who := {}
	for k: String in (default_data().section("boss")["seqs"] as Dictionary):
		if k.begins_with("_") or not kinds.has(k) or k == "ice_lord":   # 얼음 군주는 기술마다 얼음(fx)이 적혀 있다
			continue
		var g := str((kinds[k] as Dictionary).get("ground", ""))
		check(TelegraphFx.MATTER.has(g) and SplatFx.KINDS.has(g) and SplatFx.DUST.has(g), "%s: %s" % [k, g])
		check(not who.has(g), "%s의 땅 %s은 %s의 것이 아니다" % [k, g, who.get(g, "")])
		who[g] = k
	check(who.size() >= 18, "%d명" % who.size())
	var w := World.new(default_data(), 5, "test_open")
	check(w.add_enemy("bargon", Vector2(30, 30)).ground == "tomb", "바르곤은 관뚜껑")
	var fx := TelegraphFx.new()
	fx._ready()
	for g: String in TelegraphFx.MATTER:
		fx.order(1, {"shape": "circle", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "r": 2.0, "fx": "slam", "ground": g}, 0.8)
		var m: ShaderMaterial = fx._slots[(fx._next + fx._slots.size() - 1) % fx._slots.size()]["mat"]
		var mode := int(TelegraphFx.MATTER[g][0])
		var sh := m.shader.code
		check(int(m.get_shader_parameter(&"mode")) == mode, "%s 무늬 %d" % [g, mode])
		check(sh.contains("mode == %d)" % mode) or mode in [TelegraphFx.Mode.CRYSTAL, TelegraphFx.Mode.PLANK, TelegraphFx.Mode.BOOT], "%s: 그 셰이더에 무늬 %d이 있다" % [g, mode])
	fx.free()


## 보스의 휘두르기·내달리기는 무엇으로 긋는지가 적혀 있다(g1.3.794): 발톱·날·사슬·밧줄·무거운 것.
func test_boss_swings_leave_their_mark() -> void:
	var boss: Dictionary = default_data().section("boss")
	var n := 0
	for k: String in (boss["seqs"] as Dictionary):
		if k.begins_with("_"):
			continue
		for id: String in (boss["moves"] as Dictionary):
			if not JSON.stringify(boss["seqs"][k]).contains('"%s"' % id):
				continue
			var mv: Dictionary = boss["moves"][id]
			for st: Dictionary in mv.get("strikes", []):
				if not TelegraphFx.matter_of(str(st.get("fx", "slam"))) in ["sweep", "gouge"] or str(st.get("tell", "")) == "body":
					continue
				n += 1
				check(TelegraphFx.MARKS.has(str(mv.get("mark", ""))), "%s의 %s: 자국 「%s」" % [k, id, mv.get("mark", "")])
	check(n >= 80, "%d번" % n)


## 걸음과 휘청임을 남과 나눠 쓰는 이름 있는 적이 없다(g1.3.787).
func test_nobody_borrows_a_walk() -> void:
	var foes: Dictionary = default_data().section("named")["foes"]
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	var who := {}
	var n := 0
	for id: String in foes:
		var m: Dictionary = (foes[id] as Dictionary).get("manner", {})
		if m.is_empty():
			continue
		n += 1
		var mine := {str((m["clips"] as Dictionary)["run"]): "달리기"}
		if m.has("reel"):
			mine[str((m["reel"] as Dictionary)["gest"])] = "휘청임"
		for p: Dictionary in m["phases"]:
			mine[str(p["loco"]) + "_walk"] = "걸음"
			for g: String in (p["gest"] as Dictionary).values():
				mine[g] = "버릇"
		for k: String in mine:
			if k.begins_with("go_") or k.begins_with("re_"):   # 제 몸이 따로 있는 이는 동작도 그 몸에 있다
				check(lib.has_animation(k), "%s: %s %s이 구워져 있다" % [id, mine[k], k])
			check(not who.has(k), "%s의 %s %s은 %s의 것이 아니다" % [id, mine[k], k, who.get(k, "")])
			who[k] = id
	check(n >= 65, "%d명" % n)
