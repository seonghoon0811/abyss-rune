extends SceneTree
## 두르간 잿불 화로 캡처(g1.3.195 — 강화 = 룬과 빛): 빛 붓기(낀 장비, 빛 색) · 룬 깨우기 단(+5, 줄 고름) · 룬 모으기(셋) · 부수기(한 번에 고르기).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     -s res://tests/craft_shots.gd -- --out=/tmp/craft

var _out := "/tmp/craft"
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


func _move(c: CraftWindow, p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	c._gui_input(mv)
	c.queue_redraw()


func _hit(c: CraftWindow, kind: String, id: String) -> Vector2:
	for h: Array in c._hits:
		if str(h[1]) == kind and str(h[2]) == id:
			return (h[0] as Rect2).get_center()
	return Vector2(-1, -1)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(20)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	world.player.set_level(22, 0.0)
	world.enemies.clear()
	var g := world.player.growth
	var cfg: Dictionary = world.data.balance["gear"]
	var cls: Dictionary = world.data.balance["classes"]
	var uid := 500
	# 낀 장비 여섯(셋은 번개 빛을 부어 둠 — 공명이 보이게) + 짐 열여섯
	var slots := ["weapon", "helm", "armor", "gloves", "boots", "amulet"]
	for s: String in slots:
		var it := Gear.roll_item(cfg, 22, "named", world.rng, world.player.class_id, cls, uid, 3 if s != "amulet" else 2, s, 3 if s != "amulet" else 2)
		uid += 1
		g.equip[Gear.EQUIP_KEYS[slots.find(s)]] = it
	for k in 16:
		var gr: int = [1, 1, 2, 2, 2, 3, 1, 2, 3, 4, 1, 2, 2, 1, 3, 2][k]
		g.bag_add(Gear.roll_item(cfg, 14 + k, "named" if gr > 1 else "normal", world.rng, world.player.class_id, cls, uid, gr, "", gr))
		uid += 1
	g.add_mats({"light": 2400, "cinder": 3, "dust": 140, "carve_shard": 9})
	g._recount_gear()
	world.player.refresh_stats()
	var di := world.inter.index_of("npc:durgan")
	var dat: Vector2 = world.inter.items[di]["pos"]
	var stand := world.nav.nearest_walkable(dat + Vector2(1.9, 0.2), 1.5)
	world.player.place(stand if stand != Vector2.INF else dat)
	world.player.face_to(dat)
	world.start_talk("durgan", dat)
	for k: String in ["helm", "gloves", "boots"]:
		for n in 3:
			world.craft_pour("equip:" + k, -1, "storm")
	await _wait(30)
	hud.talk.choose_label("forge")
	await _wait(4)
	var c := hud.craft
	# 1) 빛 붓기: 낀 갑옷(+7까지 잿불)을 고름
	g.equip["armor"]["lit"] = 0
	for n in 4:
		world.craft_pour("equip:armor", -1, "ember")
	c._click("equip", "armor", false)
	await _wait(3)
	_move(c, _hit(c, "do", "pour"))
	await _shot("화로-빛붓기")
	world.craft_pour("equip:armor", -1, "ember")
	c._flash = 1.0
	await _wait(1)
	# 2) 룬 깨우기 단(+5 → 다음이 깨우기): 무기를 +4까지 붓고 줄 고름
	for n in 4:
		world.craft_pour("equip:weapon", -1, "ember")
	c._click("equip", "weapon", false)
	c._click("line", "1", false)
	await _wait(3)
	await _shot("화로-룬깨우기-줄고름")
	c._do("pour")
	await _wait(2)
	await _shot("화로-룬깨어남")
	# 3) 룬 모으기: 룬 스민 셋
	c._click("tab", "fuse", false)
	var picked := 0
	for i in g.bag.size():
		if int(g.bag[i]["grade"]) == 2 and picked < 3:
			c._click("bag", str(i), false)
			picked += 1
	c._click("fslot", "ring", false)
	await _wait(3)
	await _shot("화로-룬모으기")
	# 4) 부수기: 룬 스민 이하 모두
	c._click("tab", "salvage", false)
	c._click("sall", "2", false)
	await _wait(3)
	_move(c, _hit(c, "bag", "9"))
	await _shot("화로-부수기")
	quit()
