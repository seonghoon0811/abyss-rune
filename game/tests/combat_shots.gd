extends SceneTree
## 전투 화면 캡처: 실제 게임에서 감염자 무리 옆으로 옮겨 싸우게 하고 순간순간을 찍는다.
## 칼 궤적·타격 불꽃·피해 숫자·적 체력 막대·커서 외곽 빛·재로 굳어 부서짐·네임드 공격 예고를 눈으로 확인하는 용도.
## 프레임 간격을 고정해야 같은 순간이 찍힌다:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/combat_shots.gd -- --out=/tmp/combat
## 결과: c01_pack_wakes … c09_named_telegraph (이름 순서 = 시간 순서)

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/combat"
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	print("적 %d명" % _world.enemies.size())
	# 1) 일반 무리: 가장 가까운 무리 앞 9m에 서서 깨운다
	var pack := _nearest_pack(Vector2(40, -26), "normal")
	if pack.is_empty():
		print("무리가 없음")
		quit()
		return
	var c := _center(pack)
	var stand := _free_spot(c, 9.0)
	_place(stand, c)
	await _frames(20)
	_world.wake_pack(pack[0])
	await _frames(40)
	await _shot("c01_pack_wakes")
	# 2) 가장 가까운 적을 집어 베기 시작(누르고 있기 = 연속 3타)
	var target := _closest(pack)
	_cmd.target_id = target.id
	_cmd.cursor = target.pos
	_cmd.attack_pressed = true
	_cmd.attack_held = true
	await _frames(1)
	_cmd.attack_pressed = false
	await _wait_strike(0, 30)
	await _frames(3)
	await _shot("c02_slash1")
	await _wait_strike(1, 40)
	await _frames(3)
	await _shot("c03_slash2")
	await _wait_strike(2, 40)
	await _frames(4)
	await _shot("c04_slash3_ring")
	# 3) 계속 베어 쓰러뜨린다 → 굳는 순간·부서지는 중
	var died := false
	for i in 400:
		var t := _closest(pack)
		if t == null:
			break
		_cmd.target_id = t.id
		_cmd.cursor = t.pos
		_cmd.attack_held = true
		await _frames(1)
		if _any_dead_for(pack, 0.75):
			died = true
			break
	await _shot("c05_petrify")
	await _frames(40)
	await _shot("c06_crumble")
	_cmd.attack_held = false
	_cmd.target_id = -1
	# 4) 체력 막대·커서 외곽 빛(남은 적 위에 커서)
	var left := _closest(pack)
	if left != null:
		var view: WorldView = _main.get("view")
		view.hovered_id = left.id
		await _frames(20)
		await _shot("c07_hover_bars")
	# 5) 적에게 맞는 순간(그대로 서서 맞기). 무리를 다 쓰러뜨렸으면(밤짐승 떼는 3타에 다 쓰러짐, g1.3.27~)
	#    감염자 하나를 곁에 세워 깨운다 — 남은 적이 없으면 맞는 장면이 안 찍혔음
	if _closest(pack) == null:
		var foe := _world.add_enemy("husk", _free_spot(_world.player.pos + Vector2(1.5, -1.5), 2.0))
		foe.wake()
	for i in 240:
		await _frames(1)
		if _world.player.hurt_flash < 0.05:
			break
	await _frames(2)
	await _shot("c08_player_hurt")
	# 6) 네임드 공격 예고(붉은 부채꼴)
	var named := _nearest_pack(Vector2(80, -40), "named")
	if not named.is_empty():
		var nc := _center(named)
		var boss: Enemy = null
		for e: Enemy in named:
			if e.rank == "named":
				boss = e
		_place(_free_spot(boss.pos, 3.0), boss.pos)
		_world.wake_pack(boss)
		for i in 300:
			await _frames(1)
			if boss.state == Enemy.State.WINDUP and boss.state_t > boss.windup * 0.55:
				break
		await _shot("c09_named_telegraph")
		print("네임드 %s 무리 중심 %s" % [boss.name, nc])
	# 7) 큰 지도 · 멈춤 메뉴 · 쓰러짐
	var hud: Hud = _main.get("hud")
	hud.world_map.toggle()
	await _frames(10)
	await _shot("c10_world_map")
	hud.world_map.toggle()
	_main.call("_set_paused", true)
	hud.menu._show_keys = true
	hud.menu.queue_redraw()
	await _frames(6)
	await _shot("c11_menu")
	_main.call("_set_paused", false)
	_world.player.iframe_t = 0.0
	_world.player.take_hit(9999.0)
	await _frames(70)
	await _shot("c12_down")
	print("죽음 장면: ", died)
	quit()


func _nearest_pack(from: Vector2, rank: String) -> Array[Enemy]:
	var best: Array[Enemy] = []
	var best_d := INF
	var packs := {}
	for e: Enemy in _world.enemies:
		if not packs.has(e.pack):
			packs[e.pack] = [] as Array[Enemy]
		(packs[e.pack] as Array[Enemy]).append(e)
	for k: int in packs:
		var members: Array[Enemy] = packs[k]
		var has_rank := rank == "normal"
		for e in members:
			if rank != "normal" and e.rank == rank:
				has_rank = true
			if rank == "normal" and e.rank != "normal":
				has_rank = false
		if not has_rank:
			continue
		var d := _center(members).distance_to(from)
		if d < best_d:
			best_d = d
			best = members
	return best


func _center(members: Array[Enemy]) -> Vector2:
	var s := Vector2.ZERO
	for e in members:
		s += e.pos
	return s / maxf(members.size(), 1)


func _closest(members: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in members:
		if not e.targetable():
			continue
		var d := e.pos.distance_to(_world.player.pos)
		if d < bd:
			bd = d
			best = e
	return best


func _any_dead_for(members: Array[Enemy], t: float) -> bool:
	for e in members:
		if e.state == Enemy.State.DEAD and e.dead_t >= t:
			return true
	return false


## c에서 dist 떨어진 걸을 수 있는 자리(여러 방향을 본다).
func _free_spot(c: Vector2, dist: float) -> Vector2:
	for i in 16:
		var p := c + Vector2.from_angle(TAU * i / 16.0 + 0.6) * dist
		if _world.nav.walkable(p) and _world.nav.line_clear(p, c):
			return p
	return c + Vector2(dist, 0)


func _place(p: Vector2, look: Vector2) -> void:
	_world.player.place(p)
	_world.player.facing = (look - p).angle()
	_world.player.prev_facing = _world.player.facing


func _wait_strike(combo: int, max_frames: int) -> void:
	for i in max_frames:
		await _frames(1)
		if _world.player.act == Player.Act.ATTACK and _world.player.combo_i == combo \
				and _world.player.act_t >= float(_world.player.combo_hits[combo]["windup"]):
			return


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
