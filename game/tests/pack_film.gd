extends SceneTree
## 적 무리 하나와 싸우는 장면 찍기·렉 재기(g1.3.400). 무리 키우기를 켠 판과 끈 판을 같은 자리에서 견준다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/pack_film.gd -- --map=rift_01 --lv=52 --secs=9 --out=/tmp/f [--grow=0] [--tree=str=40:aaaaa] [--gfx=0] [--who=raider,xbow] [--calm=1(처음부터 끝까지 맨손으로 서서 적만 본다)] [--walk=6(처음 6초는 치지 않고 옆으로 걸으며 적이 덤비는 것만 본다)] [--put=crown_shield,crown_bow(아직 지도에 없는 적: 모두 치우고 이 무리만 세운다)] [--skip=skill_q(안 쓸 칸)]
##   --cost=1(--seed=1로 같은 배치): 그림 대신 잰다 — 홀수 장은 그리지 않고 한 장의 CPU 시간을, 짝수 장은 그리기 호출·삼각형을 센다(작은 해상도로 돌릴 것).
## 주인공은 그 레벨의 장비를 입고(balance_arena와 같게) 쓰러지지 않는다. 적의 생명·공격은 게임 그대로.

const Arena := preload("res://tests/balance_arena.gd")

const Mouse := preload("res://tests/human_mouse.gd")
const Habit := preload("res://tests/human_habit.gd")

var _hand: Mouse      ## 진짜 마우스 하나(tests/TESTING.md)
var _habit: Habit
var _a := {"every": "1", "map": "rift_01", "lv": "52", "secs": "9", "out": "/tmp/pack_film", "grow": "1", "tree": "", "cost": "0", "gfx": "-1", "skip": "", "who": "", "calm": "0", "hp": "1", "lantern": "", "arts": "", "class": "", "put": "", "walk": "0", "weapon": "", "at": ""}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var i := s.find("=")
		if s.begins_with("--") and i > 0:
			_a[s.substr(2, i - 2)] = s.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(str(_a["out"]))
	_run.call_deferred()


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.disable_3d = true
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var cmd := PlayerCmd.new()
	var w: World = m.get("world")
	for lb: String in ["_fps", "_warn"]:   # 왼쪽 위 개발 글자
		((m.get("hud") as Hud).get(lb) as CanvasItem).modulate.a = 0.0
	Arena.tree_text = str(_a["tree"])
	Arena.lantern_text = str(_a["lantern"])   # burst:3,chain:2 — 등불에서 켠 룬과 단
	if str(_a["calm"]) == "0":
		Arena.dress(w, int(str(_a["lv"])))
	if str(_a["arts"]) != "":
		_arts(w, str(_a["arts"]).split(","))
	w.load_map(str(_a["map"]))
	var at := _biggest(w)   # 키운 판에서 고른 자리를 끈 판에서도 쓴다
	if str(_a["at"]) != "":   # --at=708,30: 담이나 잔해가 사이에 없는 자리에서 찍기
		var xy := str(_a["at"]).split(",")
		at = Vector2(float(xy[0]), float(xy[1]))
	if str(_a["grow"]) == "0":
		(w.data.section("spawn")["pack_grow"] as Dictionary)["from_lv"] = 999
		w.load_map(str(_a["map"]))
	if int(str(_a["gfx"])) >= 0:
		(m.get("view") as WorldView).graphics.set_level(int(str(_a["gfx"])))
	var pl := w.player
	pl.iframe_t = 99999.0
	pl.place(_stand(w, at))
	pl.face_to(at)
	if str(_a["put"]) != "":
		_put(w, at)
	for e in w.enemies:   # --hp=6: 한 방에 다 쓰러져 싸움이 안 보일 때(찍는 용도, 규칙은 그대로)
		e.hp_max *= float(str(_a["hp"]))
		e.hp = e.hp_max
	w.auto_on = false   # 찍기 전 40장 동안 자동 스킬이 먼저 베어 들개 둘이 시작부터 죽어 있었다
	for i in 40:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	if str(_a["weapon"]) != "":   # sns·ga·da: 새 무기. 지도가 다 선 뒤에 바꿔 쥐어야 화면의 주인공도 따라 바뀐다
		w.player.since_fight = 99.0
		w.set_weapon(str(_a["weapon"]))
		pl = w.player   # 무기를 바꾸면 주인공이 새로 지어진다
		pl.iframe_t = 99999.0
		await process_frame
		await process_frame
	if str(_a["arts"]) != "":
		_arts(w, str(_a["arts"]).split(","))
	root.disable_3d = false
	_hand = Mouse.new(m, 3)
	_habit = Habit.new(3, 1.7 if pl.class_id == "berserker" else 7.0)
	print("시작 적 ", w.enemies.size(), " 자리 ", at, " 둘레 14m ", _around(w, at))
	var cpu: Array[float] = []
	var draws := 0
	var tris := 0
	var most := 0
	var kills0 := w.kills
	var frames := roundi(float(str(_a["secs"])) * 30.0)
	for n in frames:
		w.auto_on = str(_a["calm"]) == "0" and n >= roundi(float(str(_a["walk"])) * 30.0)
		if str(_a["arts"]) != "":   # 룬빛이 모자라 기술이 안 나오면 볼 것이 없다(찍는 용도)
			w.player.rune = w.player.rune_max
		if str(_a["calm"]) == "0":
			if w.auto_on:
				_play(w, cmd, at)
			else:
				_stroll(w, cmd, n)
		if str(_a["cost"]) == "0":
			var take := n % int(str(_a["every"])) == 0
			root.disable_3d = not take   # 찍지 않는 장면은 3D를 그리지 않는다(소프트웨어 그리기)
			await process_frame
			if take:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("%05d.jpg" % n), 0.9)
			continue
		RenderingServer.render_loop_enabled = n % 2 == 0
		await process_frame
		if n % 2 == 1:
			var t0 := Time.get_ticks_usec()   # 신호에서 다음 신호까지 = 한 장(규칙·스크립트·동작·뼈, 그리기 빼고)
			await process_frame
			cpu.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		else:
			await RenderingServer.frame_post_draw
			draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		most = maxi(most, _around(w, pl.pos))
	RenderingServer.render_loop_enabled = true
	cpu.sort()
	if not cpu.is_empty():
		print("잼 %s 키움 %s · 곁의 적 최대 %d · 잡음 %d · CPU 가운데 %.1f · 95%% %.1f ms · 그리기 최대 %d · 삼각형 최대 %dk" % [_a["map"], _a["grow"],
			most, w.kills - kills0, cpu[cpu.size() / 2], cpu[int(cpu.size() * 0.95)], draws, tris / 1000])
	print("끝 잡음 ", w.kills - kills0)
	quit()


## 지도의 적을 모두 치우고 고른 종류만 그 자리에 세운다. 앞줄 셋, 그 뒤로 나머지.
func _put(w: World, at: Vector2) -> void:
	var none: Array[Enemy] = []
	w.enemies = none
	w.active = none.duplicate()
	w._enemy_pending.clear()
	w._packs.clear()
	w._pack_specs.clear()
	var to := (w.player.pos - at).normalized()
	at = w.player.pos - to * minf(8.5, w.player.pos.distance_to(at))   # 화면 끝에 서면 다가오는 것만 찍힌다
	var kinds := str(_a["put"]).split(",")
	var all: Array[Enemy] = []
	for i in kinds.size():
		var back := to.orthogonal() * (float(i % 3) - 1.0) * 1.8 - to * float(i / 3) * 2.6
		var e := w.add_enemy(kinds[i], w.nav.nearest_walkable(at + back, 4.0))
		w.level_enemy(e, 0)
		w.give_moves(e)
		w.turns.enlist(e)   # 게임에서 놓일 때와 같게: 빼먹어서 영상의 적만 한자리에 서 있었다(g1.3.867)
		e.facing = to.angle()
		e.aggro = 99.0
		e.wake()   # 이미 알아본 무리부터 찍는다(순번을 따르면 9m 안에 들어가야 알아봐, 8초 내내 서 있기만 했다)
		all.append(e)
		e.pack = -7   # 한 무리로 묶어 차례를 나눠 갖게
	w._packs[-7] = all


func _around(w: World, p: Vector2) -> int:
	return w.enemies.filter(func(e: Enemy) -> bool: return e.alive and e.pos.distance_to(p) < 14.0).size()


func _biggest(w: World) -> Vector2:
	var best := Vector2.ZERO
	var n := -1
	for pi: int in w._pack_specs:
		var p: Array = w._packs[pi]
		if str(_a["who"]) != "":   # 보고 싶은 종류가 가장 많은 무리
			p = p.filter(func(e: Enemy) -> bool: return e.kind in str(_a["who"]).split(","))
		if p.size() > n and not p.any(func(e: Enemy) -> bool: return e.rank == "boss" or e.rank == "named"):
			n = p.size()
			best = w._pack_specs[pi]["at"]
	return best


## --arts=hoeri:b2,hankal:a2: Q부터 차례로 끼울 기술과 변화(a·b = 랭크 3, a2·b2 = 랭크 5).
func _arts(w: World, list: PackedStringArray) -> void:
	var pl := w.player
	var g := pl.growth
	for i in mini(list.size(), 4):
		var sid := list[i].get_slice(":", 0)
		var v := list[i].get_slice(":", 1) if ":" in list[i] else ""
		g.learned[sid] = 3 if v.length() == 1 else 5
		if v != "":
			g.evo[sid] = v.left(1)
		var path := str((w.data.section("classes")[pl.class_id]["arts"][sid] as Dictionary).get("path", ""))
		if path != "":
			g.path = path
		pl.equip_skill([&"skill_q", &"skill_w", &"skill_e", &"skill_r"][i], sid)
	pl.rebuild_skills()


## 무리에서 9~11m 떨어진, 곧장 보이는 자리.
func _stand(w: World, at: Vector2) -> Vector2:
	for r: float in [11.0, 9.0, 7.0]:
		for k in 24:
			var q := at + Vector2.from_angle(TAU * k / 24.0 + 0.8) * r
			if w.nav.walkable(q) and w.nav.line_clear(q, at):
				return q
	return at


## 치지 않고 적 앞을 좌우로 오간다(2초마다 되돌아선다).
func _stroll(w: World, cmd: PlayerCmd, n: int) -> void:
	cmd.clear_presses()
	cmd.attack_held = false
	cmd.target_id = -1
	var near := w.enemies.filter(func(e: Enemy) -> bool: return e.targetable())
	if near.is_empty():
		return
	var mid := Vector2.ZERO
	for e: Enemy in near:
		mid += e.pos / float(near.size())
	var side := (w.player.pos - mid).normalized().orthogonal() * (1.0 if (n / 60) % 2 == 0 else -1.0)
	cmd.cursor = w.nav.nearest_walkable(w.player.pos + side * 3.0, 4.0)
	cmd.move_held = true
	_hand.drive(_habit.want(w, cmd, 1.0 / 30.0), 1.0 / 30.0)


## 가장 가까운 적을 치고, 준비된 기술을 쓰고 싶어 한다. 실제로 누르는 것은 사람 손(마우스 하나, 한 곳씩)이 한다.
func _play(w: World, cmd: PlayerCmd, at: Vector2) -> void:
	cmd.clear_presses()
	cmd.move_held = false
	cmd.target_id = -1
	var pl := w.player
	var e: Enemy = null
	for x in w.enemies:
		if x.targetable() and x.pos.distance_to(at) < 40.0 and (e == null or x.pos.distance_squared_to(pl.pos) < e.pos.distance_squared_to(pl.pos)):
			e = x
	cmd.attack_held = e != null
	if e != null:
		cmd.cursor = e.pos
		cmd.target_id = e.id
		if pl.pos.distance_to(e.pos) < 5.5:
			for k: StringName in Player.SKILL_KEYS:
				if pl._skill_ready(k) and not str(k) in str(_a["skip"]).split(","):
					cmd.presses[k] = true
					break
	_hand.drive(_habit.want(w, cmd, 1.0 / 30.0), 1.0 / 30.0)
