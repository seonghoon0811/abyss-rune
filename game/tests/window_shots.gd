extends SceneTree
## 창 찍기(12-23 밤, 「모바일 같다」 뒤 창 다시 짜기용): 장비를 고루 낀 레벨 30 주인공으로
## 짐(장비·소지품) 창 + 풍선 · 캐릭터 정보 창 · 스킬 창을 게임 화면 위에서 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/window_shots.gd -- --out=/tmp/win [--only=bag,char,skills]

var _out := "/tmp/win"
var _only := ""
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var p := "%s/%s.png" % [_out, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _want(id: String) -> bool:
	return _only == "" or _only.split(",").has(id)


func _hover(w: Control, p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	w._gui_input(mv)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(10)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	world.player.set_level(30, 0.0)
	world.enemies.clear()
	var g := world.player.growth
	var cfg: Dictionary = world.data.balance["gear"]
	var cls: Dictionary = world.data.balance["classes"]
	# 낀 장비: 부위마다 하나씩(등급 고루)
	var grades := {"weapon": 4, "helm": 3, "shoulder": 2, "armor": 3, "gloves": 2, "pants": 3, "boots": 3, "amulet": 4, "belt": 2, "ring": 2}
	for s: String in Gear.SLOTS:
		if not grades.has(s):   # 보조 칸: 지금 무기는 양손이라 잠김 — 빈 채로 찍음
			continue
		for n in (2 if s == "ring" else 1):
			var it := Gear.roll_item(cfg, 30, "boss", world.rng, world.player.class_id, cls, g.next_uid, int(grades[s]), s, int(grades[s]))
			g.next_uid += 1
			g.bag_add(it)
			g.equip_from_bag(g.bag.size() - 1)
	# 짐: 서른 남짓(등급 섞음)
	for k in 30:
		var gr: int = [1, 2, 2, 2, 3, 3, 4][k % 7]
		var it := Gear.roll_item(cfg, 28 + k % 4, "boss", world.rng, world.player.class_id, cls, g.next_uid, gr, "", gr)
		g.next_uid += 1
		g.bag_add(it)
	world.player.refresh_stats()
	g.add_shards(1840)
	await _wait(4)
	if _want("bag"):
		hud.window.open("bag")
		await _wait(3)
		await _shot("bag")
		for b: Array in hud.window._buttons:
			if str(b[1]) == "gear_equip" and int(b[2]) == 3:
				_hover(hud.window, (b[0] as Rect2).get_center())
		await _shot("bag_tip")
		for b: Array in hud.window._buttons:
			if str(b[1]) == "unequip" and str(b[2]) == "weapon":
				_hover(hud.window, (b[0] as Rect2).get_center())
		await _shot("bag_tip_eq")
		hud.window.close()
	if _want("char"):
		hud.window.open("char")
		await _wait(3)
		_hover(hud.window, Vector2(-50, -50))
		await _shot("char")
		hud.window.close()
	if _want("skills"):
		hud.window.open("skills")
		await _wait(3)
		await _shot("skills")
		hud.window.book_top = "passive"
		hud.window.queue_redraw()
		await _wait(3)
		await _shot("skills_passive")
		hud.window.book_top = "active"
		hud.window.close()
	quit()
