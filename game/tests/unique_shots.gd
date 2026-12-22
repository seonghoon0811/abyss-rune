extends SceneTree
## 고대 유물·떨어질 때 빛 캡처(g1.3.221~215): 어두운 들판에 룬 스민·각인된·고대 유물이 떨어지는 순간(봉인이 풀림) →
## 바닥에서 둘레를 밝히는 빛·이름표 → 줍는 순간 → 고대 유물 풍선(효과·내력·계열) → 모양을 바꾸는 고유 룬 셋(단죄 한 바퀴 ·
## 갈래바람 사방 열두 발 · 낙일 세 해).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     --fixed-fps 30 -s res://tests/unique_shots.gd -- --out=/tmp/uniq [--only=loot]

var _out := "/tmp/uniq"
var _main: Node
var _n := 0
var _only := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_n += 1
	var p := "%s/%02d-%s.png" % [_out, _n, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _item(world: World, uid: String, ilvl: int) -> Dictionary:
	var cfg: Dictionary = world.data.balance["gear"]
	var g := world.player.growth
	var it := Gear.make_unique(cfg, Gear.unique_def(cfg, uid), ilvl, world.rng, world.player.class_id, world.data.balance["classes"], g.next_uid)
	g.next_uid += 1
	return it


func _wear(world: World, uid: String) -> void:
	var it := _item(world, uid, 30)
	var g := world.player.growth
	g.equip[g.equip_key_for(it)] = it
	g._recount_gear()
	world.player.refresh_stats(false)
	world.player.apply_gear()


func _dark_spot(world: World) -> Vector2:
	var best := world.player.pos
	for r: float in [26.0, 34.0, 42.0, 50.0]:
		for k in 16:
			var p: Vector2 = world.player.pos + Vector2.from_angle(TAU * float(k) / 16.0) * r
			var q := world.nav.nearest_walkable(p, 3.0)
			if q != Vector2.INF and not world.in_light(q) and world.nav.walkable(q + Vector2(3, 0)) and world.nav.walkable(q + Vector2(-3, 2)):
				return q
	return best


func _cast(world: World, key: StringName, aim: Vector2, frames: int, shoot_at: Array, label: String) -> void:
	var p := world.player
	p.rune = p.rune_max
	p.skill_cd[key] = 0.0
	var cmd := PlayerCmd.new()
	cmd.cursor = aim
	p.face_to(aim)
	p._skill_buf_key = key
	p._skill_buf = 1.0
	p._try_skill(cmd)
	for f in frames:
		await process_frame
		if shoot_at.has(f):
			await _shot("%s-%d" % [label, f])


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
	world.player.set_level(30, 0.0)
	world.spawn_enabled = false
	world.enemies.clear()
	var spot := _dark_spot(world)
	world.player.place(spot)
	world.player.face_to(spot + Vector2(1, 1))
	await _wait(40)
	# 떨어지는 순간: 룬 스민 · 각인된 · 고대 유물(노리던 전리품)
	var cfg: Dictionary = world.data.balance["gear"]
	var cls := world.player.class_id
	var g := world.player.growth
	var a := Gear.roll_item(cfg, 30, "elite", world.rng, cls, world.data.balance["classes"], 801, 2, "boots", 2)
	var b := Gear.roll_item(cfg, 30, "elite", world.rng, cls, world.data.balance["classes"], 802, 3, "armor", 3)
	var at := spot + Vector2(3.0, 2.0)
	world.loot.drop_item(world, a, at + Vector2(-2.5, 0.5))
	world.loot.drop_item(world, b, at + Vector2(2.5, -0.5))
	world.loot.drop_item(world, _item(world, "full_verdict", 30), at, true)
	for f in 40:
		await process_frame
		if f == 14 or f == 17:
			await _shot("떨어지는-순간")
	await _wait(60)
	await _shot("바닥-빛-둘레를-밝힘")
	var lv: LootView = view.loot_view
	for id: int in lv._rects:
		if str(lv._nodes[id]["name"]).begins_with("✦"):
			var sp := (lv._rects[id] as Rect2).get_center()
			Input.warp_mouse(sp)
			view.hovered_loot = id
			lv.hovered = id
	await _wait(3)
	await _shot("고대-유물-이름표")
	# 줍는 순간
	world.player.place(at + Vector2(-0.6, 0.0))
	await _wait(4)
	var uid := -1
	for d: Dictionary in world.loot.drops:
		if (d["item"] as Dictionary).has("unique"):
			uid = int(d["id"])
	world.loot._pick(world, uid)
	for f in 14:
		await process_frame
		if f == 3 or f == 6:
			await _shot("줍는-순간")
	world.loot.pick_all(world)
	# 풍선: 짐 창에서 고대 유물 위
	hud.window.open("bag")
	await _wait(3)
	var mv := InputEventMouseMotion.new()
	for bt: Array in hud.window._buttons:
		if str(bt[1]) == "equip" and int(bt[2]) < g.bag.size() and (g.bag[int(bt[2])] as Dictionary).has("unique"):
			mv.position = (bt[0] as Rect2).get_center()
	hud.window._gui_input(mv)
	await _wait(3)
	await _shot("고대-유물-풍선")
	hud.window.close()
	await _wait(3)
	if _only == "loot":
		quit()
		return
	# 모양을 바꾸는 고유 룬: 둘레에 허수아비를 세우고 쏨
	world.loot.drops.clear()
	for k in 10:
		var e := world.add_enemy("dummy", spot + Vector2.from_angle(TAU * float(k) / 10.0) * 3.2)
		e.hp = 1e9
		e.hp_max = 1e9
	_wear(world, "full_verdict")
	await _wait(10)
	await _cast(world, &"skill_w", spot + Vector2(4, 0), 50, [15, 17, 30, 33], "단죄-한바퀴-잿불고리")
	world.enemies.clear()
	await _wait(30)
	for cid: String in ["hunter", "mage"]:
		world.set_class(cid)
		view.rebuild_player()
		world.player.set_level(30, 0.0)
		world.player.place(spot)
		for k in 12:
			var e := world.add_enemy("dummy", spot + Vector2.from_angle(TAU * float(k) / 12.0) * 6.0)
			e.hp = 1e9
			e.hp_max = 1e9
		await _wait(20)
		if cid == "hunter":
			_wear(world, "wind_ring")
			await _cast(world, &"skill_q", spot + Vector2(4, 0), 30, [9, 11, 13], "갈래바람-사방열두발")
		else:
			_wear(world, "three_suns")
			await _cast(world, &"ult", spot + Vector2(5, 1), 80, [36, 48, 60, 64], "낙일-세-해")
		world.enemies.clear()
		await _wait(30)
	quit()
