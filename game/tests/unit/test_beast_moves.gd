extends TestCase
## 짐승은 짐승답게 싸운다(g1.3.232, 성훈 님 12-22 「땅을 쾅 찍는 패턴이나 부채꼴 모양의 이상한 공격을 해, 컨셉도 안 맞아」).

const NIDS := ["beast_howler", "beast_mane", "beast_hunger", "beast_barq", "beast_ear", "beast_reed", "beast_cliff", "beast_den", "beast_cinder", "beast_salt", "beast_stag"]

const OWN_WALKERS := ["beast_root", "crystal_predator", "beast_cub"]   ## 보스 몸가짐의 걸음을 쓰는 두 몸과 불려 나온 새끼


func _world() -> World:
	World.spawn_default = false
	return World.new(default_data(), 5, "test_open")


func _place(w: World, nid: String, at: Vector2) -> Enemy:
	var nd := w.data.section("named")
	var foe: Dictionary = nd["foes"][nid]
	var e := w.add_enemy(str(foe["kind"]), at)
	e.apply_named(nid, foe, nd["tiers"][str(foe["tier"])])
	w.give_moves(e)
	e.aggro = 99.0
	e.leash = 999.0
	return e


## 짐승 네임드의 기술: 부채꼴·땅 찍기·고리 없음, 바닥 그림 대신 몸으로 알림, 동작은 짐승 묶음에 있는 것만.
func test_beasts_use_body_attacks() -> void:
	var nd := default_data().section("named")
	var lib := CharacterModel._beast_library()
	for nid: String in NIDS:
		for mv: String in nd["foes"][nid]["moves"]:
			var m: Dictionary = nd["moves"][mv]
			for st: Dictionary in m["strikes"]:
				check(str(st["shape"]) in ["circle", "line"], mv + ": 부채꼴·고리가 없다")
				check(str(st.get("tell", "")) == "body" or st.has("toss"), mv + ": 몸으로 알리거나 던진 것이 떨어진다")
				check(str(st["shape"]) != "circle" or float(st["r"]) <= 1.6, mv + ": 닿는 자리는 몸 크기만")
			for a: Array in m["anim"]:
				check(lib.has_animation(str(a[1])), "%s: 동작 %s가 있다" % [mv, a[1]])
	var enemies := default_data().section("enemies")
	for k: String in ["beast", "rift_beast", "hound", "bridled", "chain_hound", "beast_alpha"]:
		check((enemies[k]["attacks"] as Array).size() >= 2, k + ": 공격 둘 이상")
		for a: Dictionary in enemies[k]["attacks"]:
			check(lib.has_animation(str(a["anim"][0])), k + ": 공격 동작이 있다")


## 이름 있는 적의 기술은 화면이 고르는 동작이 하나뿐이다(g1.3.855). 사람 아닌 몸이 먼저 보는 anim_claw에 돌려쓰던 옛 동작이 남아
## 새로 지은 짐승 동작 마흔 남짓이 게임에 한 번도 나오지 않았다. 표의 anim만 보던 시험은 그것을 몰랐다.
func test_named_foes_play_their_own_clips() -> void:
	var nd := default_data().section("named")
	for mv: String in nd["moves"]:
		check(not (nd["moves"][mv] as Dictionary).has("anim_claw"), mv + ": 가리는 옛 동작이 없다")
	var whose := {}
	for nid: String in NIDS:
		for mv: String in nd["foes"][nid]["moves"]:
			for a: Array in nd["moves"][mv]["anim"]:
				var clip := str(a[1])
				check(str(whose.get(clip, nid)) == nid, "%s: %s는 %s의 것" % [nid, clip, whose.get(clip, nid)])
				whose[clip] = nid


## 떼로 나오는 짐승은 종류마다 제 동작으로 문다(g1.3.849). 전에는 여섯 종류가 물기 하나와 덮치기 하나를 나눠 썼다.
func test_pack_beasts_do_not_share_clips() -> void:
	var enemies := default_data().section("enemies")
	var whose := {}
	for k: String in ["beast", "rift_beast", "hound", "bridled", "chain_hound", "beast_alpha"]:
		for a: Dictionary in enemies[k]["attacks"]:
			var clip := str(a["anim"][0])
			check(str(whose.get(clip, k)) == k, "%s: %s는 %s의 것" % [k, clip, whose.get(clip, k)])
			whose[clip] = k


## 서서 시작하는 동작은 반듯이 선다(g1.3.849). 전에는 몸이 14° 틀어지고 왼 앞발이 0.57 옆으로 나간 채 모든 공격을 했다.
func test_beasts_stand_square() -> void:
	var m := CharacterModel.new()
	m.setup(false, "night_beast")
	var sk := m.skeleton
	var n := 0
	for clip: String in ["b_snap", "b_swipe", "hd_nip", "br_butt", "al_crush", "nh_nip", "bo_hook"]:
		if not m.has_move(clip):
			continue
		n += 1
		var a := m.anim.get_animation(clip)
		for t in a.get_track_count():
			var b := sk.find_bone(str(a.track_get_path(t)).get_slice(":", 1))
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				sk.set_bone_pose_rotation(b, a.rotation_track_interpolate(t, 0.0))
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				sk.set_bone_pose_position(b, a.position_track_interpolate(t, 0.0))
		var body := sk.get_bone_global_pose(sk.find_bone("head")).origin - sk.get_bone_global_pose(sk.find_bone("hips")).origin
		check(absf(rad_to_deg(atan2(body.x, body.z))) < 4.0, "%s: 앞을 본다" % clip)
		for side: String in ["l", "r"]:
			check(absf(sk.get_bone_global_pose(sk.find_bone("front_leg_tip_" + side)).origin.x) < 0.3, "%s: 앞발(%s)이 몸 밑에 있다" % [clip, side])
	eq(n, 7, "동작을 모두 봤다")
	m.free()


## 들판에 서는 이름 있는 짐승은 제 기술을 쓴다(공용 세 번 베기·내려찍기·돌진이 아니라).
func test_field_beasts_get_own_moves() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "ash_01")
	w.player.growth.level = 12
	w._spawn_enemies()
	World.spawn_default = false
	var n := 0
	for e in w.enemies:
		if e.kind == "beast_alpha" and e.rank == "named":
			n += 1
			check(e.named_id.begins_with("beast_"), "%s: 제 이름표" % e.name)
			for m: Dictionary in e.moves:
				check(not str(m["id"]) in ["cleave3", "smash", "charge"], "%s: %s를 빌리지 않는다" % [e.name, m["id"]])
	check(n >= 1, "들판에 이름 있는 짐승이 있다(%d)" % n)


## 이름 있는 적은 세상에 한 자리씩만 선다(g1.3.481). 전에는 같은 엘다와 밤을 우는 것이 들판 여덟 곳에 되풀이됐다.
func test_posts_are_unique() -> void:
	var nd := default_data().section("named")
	var seen := {}
	for id: String in nd["posts"]:   # 구역 이름만 보면 되므로 세계를 짓지 않고 지도 자료만 읽는다
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id))
		var zones := {}
		for z: Dictionary in js.get("zones", []):
			zones[str(z["id"])] = true
		for zone: String in nd["posts"][id]:
			var nid := str(nd["posts"][id][zone])
			check(zones.has(zone), "%s에 구역 %s가 있다" % [id, zone])
			check((nd["foes"] as Dictionary).has(nid) and not seen.has(nid), "%s는 한 자리만" % nid)
			seen[nid] = true


## 오래 싸우면 가진 기술을 모두 쓰고, 가만히 선 주인공을 문다.
func test_fights() -> void:
	for nid: String in NIDS:
		World.release_made()
		var w := _world()
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		var e := _place(w, nid, w.player.pos + Vector2(8, 0))
		e.wake()
		var used := {}
		var hits := 0
		var hidden := false
		for i in 60 * 70:
			if i == 60 * 30:
				e.hp = e.hp_max * 0.4
			w.step(PlayerCmd.new())
			hidden = hidden or e.veil
			for ev in w.events.drain():
				if ev["kind"] == &"boss_move":
					used[str(ev["move"])] = true
				elif ev["kind"] == &"boss_strike" and bool(ev["landed"]):
					hits += 1
		eq(used.size(), e.moves.size(), "%s: 기술을 모두 쓴다 %s" % [nid, used.keys()])
		check(hits >= 6, "%s: 가만히 서 있으면 물린다(%d)" % [nid, hits])
		eq(hidden, nid == "beast_howler", nid + ": 어둠에 숨는 것은 밤을 우는 것뿐")


## 어둠에 숨어 있어도 때리면 맞는다(무적 없음). 뜯어 먹는 동안 맞으면 못 먹는다.
func test_no_untouchable_and_gorge() -> void:
	var w := _world()
	var e := _place(w, "beast_howler", w.player.pos + Vector2(4, 0))
	e.wake()
	e.call("_start_move", e.call("_move_def", "nh_dark"), w)
	for i in 90:
		w.step(PlayerCmd.new())
	check(e.veil and e.targetable(), "숨은 동안에도 겨눌 수 있다")
	var h := _place(w, "beast_hunger", w.player.pos + Vector2(-9, 0))
	for beaten: bool in [false, true]:
		h.hp = h.hp_max * 0.5
		h.wake()
		h.call("_start_move", h.call("_move_def", "fh_gorge"), w)
		for i in 60 * 5:
			if beaten and i % 40 == 0:
				h.hits_taken += 1
			h.set("_gap", 99.0)
			w.step(PlayerCmd.new())
		check((h.hp > h.hp_max * 0.52) != beaten, "뜯어 먹기: 맞으면 못 먹는다(%s, %.2f)" % [beaten, h.hp / h.hp_max])


## 네발짐승은 저마다 제 서기·걷기·속보·달리기를 가진다(g1.3.852). 전에는 스무 종류가 받은 여우 걸음 하나를 나눠 썼다.
func test_every_beast_walks_its_own_way() -> void:
	var lib: AnimationLibrary = load("res://assets/characters/beast/beast_moves.res")
	var book: Dictionary = (load("res://tools/anim/beast_gaits.gd") as GDScript).get_script_constant_map()["BEASTS"]
	eq(book.size(), BeastGait.REACH.size(), "보폭 표와 걸음 책의 짐승이 같다")
	for id: String in book:
		check(BeastGait.has(id), id + ": 화면이 읽는 보폭이 있다")
		for g: String in ["idle", "walk", "trot", "run"]:
			var nm := id + "_" + g
			check(lib.has_animation(nm) and lib.get_animation(nm).loop_mode == Animation.LOOP_LINEAR, nm + ": 끝없이 도는 동작이 구워져 있다")
	var seen := {}
	var all := default_data()
	for group: Dictionary in [all.section("enemies"), all.section("named")["foes"]]:
		for id: String in group:
			if not group[id] is Dictionary:
				continue
			var body := str((group[id] as Dictionary).get("body", ""))
			if not CharacterModel.BEAST_VARIANTS.has(body) or body in OWN_WALKERS:
				continue
			var own: Array = (group[id] as Dictionary).get("gaits", [])
			check(own.size() == 1 and BeastGait.has(str(own[0])) and not seen.has(own[0]), id + ": 다른 짐승과 나눠 쓰지 않는 걸음")
			if not own.is_empty():
				seen[own[0]] = true


## 맞고 쓰러지는 몸짓도 짐승마다 제 것(g1.3.853). 전에는 열아홉이 몸 터는 동작 하나로 맞고 같은 죽음을 0.6초에 끊어 굳었다.
func test_every_beast_falls_its_own_way() -> void:
	var lib: AnimationLibrary = load("res://assets/characters/beast/beast_moves.res")
	var foes: Dictionary = default_data().section("named")["foes"]
	for id: String in BeastGait.REACH:
		check(lib.has_animation(id + "_hit"), id + ": 제 맞는 몸짓")
		check(lib.has_animation(id + "_reel"), id + ": 제 휘청이는 몸짓")
		check(lib.has_animation(id + "_pant") and lib.get_animation(id + "_pant").loop_mode == Animation.LOOP_LINEAR, id + ": 되풀이되는 제 헐떡임")
		var last := "la_" + id if foes.has(id) else id + "_fall"
		check(lib.has_animation(last), id + ": 제 쓰러지는 몸짓")
		if not lib.has_animation(last):
			continue
		var a := lib.get_animation(last)
		var hips := a.find_track("Armature/Skeleton3D:hips", Animation.TYPE_POSITION_3D)
		var drop := a.position_track_interpolate(hips, 0.0).distance_to(a.position_track_interpolate(hips, a.length))
		check(drop > 0.2, "%s: 끝에는 몸이 땅에 닿게 내려앉는다(%.2f)" % [id, drop])
