extends SceneTree
## 야영지 사람과 말 걸기 찍기(NPC 상호작용 기준서 v1): 사람마다 ① 커서를 올린 모습(몸 테두리·이름표) ② 말 건 창(인사말)
## ③ 화제 하나 고른 창. 해독가는 ④ 「읽은 기록 다시 보기」 목록·글도.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     -s res://tests/talk_shots.gd -- --out=/tmp/talk --who=sera,masked,reader [--freed] [--near=0.6]
## --freed = 목책·광산·발굴지를 되찾고 묘소·공방을 다녀온 판(풀려난 사람·새 화제·◆ 표시 보기).
## g1.3.176 시설: 세라 ⑤ 잿불 바치기 ⑥ 바친 뒤(빛 단계 1) ⑦ 맹세 · 0/8 야영지 빛 0단계와 4단계 · 행상인 ⑤ 물건 ⑥ 고름 ⑦ 산 뒤.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://talk_shots"
var _near := 0.6
var _who: PackedStringArray = []
var _freed := false
var _map := ""
var _flags: PackedStringArray = []
var _outing := 0
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--who="):
			_who = arg.substr(6).split(",", false)
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--flags="):
			_flags = arg.substr(8).split(",", false)
		elif arg.begins_with("--outing="):   # 상단·떠돌이가 몇 번째 나들이 자리에 있나(g1.3.194)
			_outing = int(arg.substr(9))
		elif arg == "--freed":
			_freed = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int, view: WorldView, hover: int) -> void:
	for f in n:
		view.hovered_use = hover
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	var path := _out.path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("캡처 ", path)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var world: World = _main.get("world")
	if _map != "" and world.map.id != _map:
		world.load_map(_map)
		var waited := 0
		while (world.map.id != _map or not bool(_main.get("playing")) or waited < 5) and waited < 900:
			await process_frame
			waited += 1
	for f in _flags:
		world.set_flag(f)
	for i in _outing:
		world.places.advance()
	world.spawn_enabled = false
	world.enemies.clear()
	_main.get("view").call("_clear_enemy_views")
	if _freed:
		for z: String in ["z8", "z9", "z10"]:
			world.freed[world.map.id + "/" + z] = true
		for m: String in ["dungeon_01", "dungeon_03", "rift_01"]:
			world.visited[m] = true
		# 묘소 기록 몇 장을 읽은 판(해독가 목록)
		var d1 := world.data.map("dungeon_01")
		var n := 0
		for mk in d1.markers_of("record"):
			world.records_read["dungeon_01/" + str(mk["id"])] = true
			n += 1
			if n >= 3:
				break
		var mv: MapView = (_main.get("view") as WorldView).map_view
		mv.apply_holds(world)
	var router: InputRouter = _main.get("router")
	router.override_cmd = PlayerCmd.new()
	var view: WorldView = _main.get("view")
	var hud: Hud = _main.get("hud")
	var rig: CameraRig = _main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	for who in _who:
		var i := world.inter.index_of("npc:" + who)
		if i < 0:
			print("없음 ", who)
			continue
		var at: Vector2 = world.inter.items[i]["pos"]
		# 주인공은 사람 앞(카메라 쪽 아래)에 — 둘 다 화면 가운데
		var stand := world.nav.nearest_walkable(at + Vector2(1.9, 0.2), 1.5)   # 옆에 — 사람과 주인공이 겹치지 않게
		if stand == Vector2.INF:
			stand = world.nav.nearest_walkable(at, 4.0)
		world.player.place(stand)
		world.player.face_to(at)
		await _frames(45, view, i)
		_shot("%s_1_hover" % who)
		world.start_talk(who, at)
		await _frames(50, view, -1)
		_shot("%s_2_greet" % who)
		var topics := NpcTalk.topics(world.data.person(who), world, who)
		if not topics.is_empty():
			hud.talk.choose_label(str(topics[0]["id"]))
			await _frames(20, view, -1)
			_shot("%s_3_topic" % who)
		if world.has_service("home"):
			hud.talk.choose_label("돌아가기")
			hud.talk.choose_label("home")
			await _frames(20, view, -1)
			_shot("%s_4_home" % who)
		if who == "reader":
			hud.talk.choose_label("records")
			await _frames(10, view, -1)
			var labels := hud.talk.row_labels()
			if labels.size() > 1:
				hud.talk.choose(0)
			await _frames(10, view, -1)
			_shot("%s_4_records" % who)
		if who == "sera":
			await _sera_services(world, hud, view)
		elif who == "masked":
			await _shop(world, hud, view)
		world.end_talk("bye")
		await _frames(20, view, -1)
	quit(0)


func _sera_services(world: World, hud: Hud, view: WorldView) -> void:
	var g := world.player.growth
	g.add_shards(140 - g.shards)
	hud.talk.choose_label("돌아가기")
	hud.talk.choose_label("offer")
	await _frames(10, view, -1)
	_shot("sera_5_offer")
	hud.talk.choose_label("60")
	await _frames(14, view, -1)   # 횃불이 확 이는 중
	_shot("sera_6_offered")
	hud.talk.choose_label("돌아가기")
	hud.talk.choose_label("oath")
	hud.talk.choose_label("life")
	hud.talk.choose_label("might")
	await _frames(10, view, -1)
	_shot("sera_7_oath")
	# 야영지 빛 단계 0 ↔ 4: 창을 닫고 같은 자리에서
	world.end_talk("bye")
	g.offered = 0
	view.call("_camp_light", false)
	await _frames(30, view, -1)
	_shot("sera_0_light0")
	g.offered = int((g.cfg["camp_light"] as Array).back())
	view.call("_camp_light", false)
	await _frames(30, view, -1)
	_shot("sera_8_light4")
	world.start_talk("sera", world.player.pos)


func _shop(world: World, hud: Hud, view: WorldView) -> void:
	var g := world.player.growth
	g.set_open_all(false)
	g.level = 5
	g.flags["sera_gift"] = true
	g.give_rune(g.next_rune(Vendor.auto_keys(world)))
	g.add_shards(230 - g.shards)
	hud.talk.choose_label("돌아가기")
	hud.talk.choose_label("shop")
	await _frames(10, view, -1)
	_shot("masked_5_shop")
	hud.talk.choose(0)
	await _frames(10, view, -1)
	_shot("masked_6_item")
	hud.talk.choose(1)
	await _frames(20, view, -1)
	_shot("masked_7_bought")
