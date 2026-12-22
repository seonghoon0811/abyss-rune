extends SceneTree
## 장비 화면 캡처(g1.3.186): 들판에서 네임드·보스가 떨군 장비(빛 줄기 → 빛기둥 · 이름표 · 커서 올림) →
## 줍기 → 짐 창 장비 탭(풍선 = 룬 줄 · 낀 것과 비교) → 끼기 → 캐릭터 창(낀 장비 · 능력치).
## g1.3.186: 이름표 = 화면 2D 상자(쌓임) · 풍선 카드 + 지금 낀 것 카드 · 두르간 대장간·보관함까지.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     -s res://tests/gear_shots.gd -- --out=/tmp/gear

var _out := "/tmp/gear"
var _main: Node
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	var p := "%s/%02d-%s.png" % [_out, _n, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(20)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	var view: WorldView = _main.get("view")
	world.player.set_level(18, 0.0)
	world.enemies.clear()
	# 네임드·보스 하나씩 쓰러진 셈 치고 떨굼(아이템 레벨 18 — 고대 유물 문턱 15 위)
	var at := world.player.pos + Vector2(3.0, 1.0)
	var e := world.add_enemy("husk", at)
	e.rank = "boss"
	e.level = 18
	world.loot.on_kill(world, e)
	e.rank = "named"
	e.pos = at + Vector2(-4.0, 2.0)
	world.loot.on_kill(world, e)
	world.enemies.clear()
	await _wait(6)
	await _shot("떨어지는-빛줄기")
	await _wait(40)
	# 커서를 첫 장비 이름표 위로
	var _cam: Camera3D = view.camera
	var lv: LootView = view.loot_view
	if not lv._rects.is_empty():
		var id: int = lv._rects.keys()[0]
		var sp := (lv._rects[id] as Rect2).get_center()
		Input.warp_mouse(sp)
		view.hovered_loot = view.pick_loot(sp)
		lv.hovered = view.hovered_loot
		await _wait(2)
	await _shot("바닥-빛기둥-이름표")
	print("바닥 장비: ", world.loot.drops.map(func(x: Dictionary) -> String: return "%s(%d)" % [x["item"]["name"], x["item"]["grade"]]))
	world.loot.pick_all(world)
	# 낀 것이 있어야 비교가 보인다: 둘을 먼저 낀다
	var g := world.player.growth
	g.equip_from_bag(g.bag.size() - 1)
	world.player.refresh_stats()
	hud.window.open("bag")
	await _wait(3)
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(60.0, 175.0)
	hud.window._gui_input(mv)
	await _wait(2)
	# 첫 칸 위치 찾기: 버튼 목록 중 equip 0
	for b: Array in hud.window._buttons:
		if str(b[1]) == "equip" and int(b[2]) == 0:
			mv.position = (b[0] as Rect2).get_center()
	hud.window._gui_input(mv)
	await _shot("짐창-장비-비교풍선")
	g.auto_equip()
	world.player.refresh_stats()
	hud.window.open("char")
	await _wait(3)
	for b: Array in hud.window._buttons:
		if str(b[1]) == "unequip":
			mv.position = (b[0] as Rect2).get_center()
			break
	hud.window._gui_input(mv)
	await _shot("캐릭터창-낀-장비")
	print("낀 장비: ", g.equip.keys(), " 생명 ", world.player.hp_max, " 피해배수 ", world.player.dmg_mul())
	hud.window.close()
	# 두르간: 대장간 → 장비 고르기 → 줄 목록, 그다음 보관함(짐 창과 나란히)
	var di := world.inter.index_of("npc:durgan")
	var dat: Vector2 = world.inter.items[di]["pos"]
	var stand := world.nav.nearest_walkable(dat + Vector2(1.9, 0.2), 1.5)
	world.player.place(stand if stand != Vector2.INF else dat)
	world.player.face_to(dat)
	g.add_shards(400)
	for k in 3:
		var extra := Gear.roll_item(world.data.balance["gear"], 18, "named", world.rng, world.player.class_id, world.data.balance["classes"], 700 + k, 2 + k % 2)
		world.stash.append(extra)
	world.start_talk("durgan", dat)
	await _wait(30)
	hud.talk.choose_label("forge")
	await _wait(2)
	var tmv := InputEventMouseMotion.new()
	tmv.position = hud.talk._row_rect(0).get_center()
	hud.talk._gui_input(tmv)
	await _shot("대장간-장비-고르기")
	hud.talk.choose(0)
	hud.talk.choose(0)
	await _shot("대장간-다시-새김")
	hud.talk.choose_label("돌아가기")
	hud.talk.choose_label("돌아가기")
	hud.talk.choose_label("stash")
	await _wait(4)
	tmv.position = hud.talk._stash_rect(1).get_center()
	hud.talk._gui_input(tmv)
	await _shot("보관함-짐")
	quit()
