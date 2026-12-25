extends SceneTree
## 룬과 엮은 기술 이펙트 촬영: 게임을 한 번 켜 두고 목록의 「기술 + 룬 돌」을 차례로 써서 찍는다.
## 손은 tests/human_mouse.gd(진짜 마우스·키 이벤트) — 커서를 무리 위로 옮긴 뒤 W를 한 번 누른다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver vulkan \
##     --fixed-fps 30 --resolution 1280x720 -s res://tests/rune_film.gd -- --class=mage --list=/tmp/l.txt --out=/tmp/rf < /dev/null
## 목록 한 줄: 이름|기술 id|룬 돌(link:3,bolt:0.2·-·@sweep = 등불의 룬을 건 채)|적 수|적 생명|커서 거리(m)|찍는 초
## --only=0.3,0.5 : 누른 뒤 그 초의 장만 저장(모양을 빨리 볼 때). --zoom=0.8, --no-mark(손 표시 끔), --gfx=0~3
## --weapon=hx : 그 직업의 다른 무기를 쥐고 찍음. 기술 id 자리에 「평타」 = 왼쪽 단추를 누르고 있음.
## 아홉째 칸 = 쓴 뒤 할 일(세미콜론으로 이음): drag,x,y,초 · attack,초(무리의 한 마리를 쏨) · key,skill_w · wait,초 — 달리며 쓰는 기술(유령 보법·질주자)을 볼 때
## 결과: <out>/<이름>_NNN.jpg, 걸린 시간은 표준 출력

const MAIN_SCENE := "res://src/app/main.tscn"
const Mouse := preload("res://tests/human_mouse.gd")
const FPS := 30

var _out := "/tmp/rune_film"
var _list := ""
var _only: Array[int] = []
var _zoom := 0.8
var _gfx := 2
var _mark := true
var _weapon := ""   ## 새 무기(sns·ga·da·hx·hvx)
var _bare := false   ## 화면 글·막대 끔(이펙트만 볼 때)
var _main: Node
var _world: World
var _hand: RefCounted


func _init() -> void:
	GameData.wip_force = true
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("--out="):
			_out = v
		elif arg.begins_with("--list="):
			_list = v
		elif arg.begins_with("--only="):
			for t in v.split(","):
				_only.append(int(round(float(t) * FPS)))
		elif arg.begins_with("--zoom="):
			_zoom = float(v)
		elif arg.begins_with("--weapon="):
			_weapon = v
		elif arg.begins_with("--gfx="):
			_gfx = int(v)
		elif arg == "--bare":
			_bare = true
		elif arg == "--no-mark":
			_mark = false
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	_world.auto_on = false
	if _weapon != "":
		_world.set_weapon(_weapon)
		await process_frame
	(_main.get("rig") as CameraRig).zoom = _zoom
	var view: WorldView = _main.get("view")
	view.graphics.level = _gfx
	view.apply_graphics()
	print("준비 %.0f초" % (Time.get_ticks_msec() / 1000.0))
	_hand = Mouse.new(_main, 7)
	_hand.mark.visible = _mark
	if _bare:
		(_main.get("hud") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		(_main.get("hud") as CanvasLayer).visible = false
	if _weapon != "":
		_world.player.since_fight = 99.0
		_world.set_weapon(_weapon)
	var ahead := Vector2(0.75, -1.0).normalized()
	var stand := _open_spot(9.0, ahead)
	for line in FileAccess.get_file_as_string(_list).split("\n", false):
		if line.strip_edges() != "" and not line.begins_with("#"):
			await _film(stand, ahead, line.strip_edges().split("|"))
	quit()


func _film(stand: Vector2, ahead: Vector2, f: PackedStringArray) -> void:
	var sid := f[1]
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	_world.combat.zones.clear()
	_world.combat.projectiles.clear()
	var pl := _world.player
	var g := pl.growth
	for k in 240:   # 앞 장면이 기술 도중에 끝났으면 다 끝날 때까지(쓰는 중엔 칸을 못 바꿔 뒤 장면이 모두 앞 기술로 찍혔다)
		if pl.act != Player.Act.SKILL:
			break
		await process_frame
	g.set_open_all(false)
	pl.set_level(60, 0.0)
	pl.place(stand)
	pl.hp_max = 99999.0
	pl.hp = 99999.0
	pl.facing = ahead.angle()
	if pl.act == Player.Act.SKILL:   # 앞 기술이 아직 돌고 있으면 칸을 못 바꿔 앞 기술이 또 찍힌다
		pl._end_skill()
	pl.act = Player.Act.FREE
	pl.skill_cd.clear()
	if sid == "drop":
		await _drop(stand, ahead, f)
		return
	if sid.begins_with("tree_"):
		pl.rebuild_skills()
		await _lantern(stand, ahead, f)
		return
	var hits := sid == "평타"
	if not hits:
		g.learned[sid] = 5
	g.evo.erase(sid)
	if f.size() > 7 and f[7] != "":   # 여덟째 칸: 기술 변화(a·b·a2·b2)
		g.evo[sid] = f[7].substr(0, 1)
		g.learned[sid] = 3 if f[7].length() == 1 else 5
	var stones: Array = []
	g.lantern.hung.clear()
	if f[2].begins_with("@"):   # 등불에서 룬을 건 채로: @sweep
		g.lantern.gain(f[2].substr(1))
		g.lantern.hung[f[2].substr(1)] = sid
	elif not f[2].begins_with("-"):
		for s in f[2].split(","):
			var m := s.get_slice(":", 0)
			stones.append({"id": "film_" + m, "kind": "rune_mod", "mod": m, "val": float(s.get_slice(":", 1)), "lv": 30})
	g.mods[sid] = stones
	g.path = ""   # 앞 장면의 전직이 남아 다른 갈래 기술을 막지 않게
	if not hits:
		for k: StringName in pl.skills.keys():   # 다른 칸에 이미 든 기술이면 그 칸을 비운다(「못 끼움」)
			if k != &"skill_w" and str((pl.skills[k] as Dictionary).get("id", "")) == sid:
				pl.equip_skill(k, "")
		pl.equip_skill(&"skill_w", sid)
	pl.rebuild_skills()
	g.path = str((pl.skills.get(&"skill_w", {}) as Dictionary).get("path", ""))   # 전직 기술은 그 갈래여야 쓴다
	if not hits and str((pl.skills.get(&"skill_w", {}) as Dictionary).get("id", "")) != sid:
		push_error("기술을 못 끼움: " + sid)
	var reach := float(f[5])
	var side := Vector2(-ahead.y, ahead.x)
	var n := int(f[3])
	for k in n:   # 커서 둘레에 흩어진 무리(해바라기 차례)
		var r := 0.9 + 1.25 * sqrt(float(k))
		var p := stand + ahead * reach + Vector2.from_angle(float(k) * 2.4) * r
		if p.distance_to(stand) < 2.0 or not _world.nav.walkable(p):
			continue
		var e := _world.add_enemy("husk", p)
		e.hp_max = float(f[4])
		e.hp = e.hp_max
		e.aggro = 0.0
		if sid == "bongsunga":   # 상처가 있어야 나가는 기술
			e.add_wound(3 + k, 12, 30.0)
	_hand._spot = stand + ahead * reach + side * 0.1
	_hand.hand.point(_hand._spot)
	if f[2].contains("glyph"):   # -glyph: 땅에 새겨 둔 글자 셋이 있어야 다 보이는 기술
		for k in 3:
			_world.combat.add_zone({"kind": "glyph", "glyph": ["bolt", "ember", "frost"][k], "r": 2.4, "time": 14.0},
				stand + ahead * [3.0, 6.5, 4.5][k] + side * [-2.6, 1.2, 4.0][k], "skill", &"skill_e")
	var steps: Array = [["wait", 0.9], ["key", "skill_w"]]
	if hits:
		steps = [["wait", 0.9], ["attack", _world.enemies[_world.enemies.size() - 1].id, 99.0]]
	if f[2].contains("walk"):   # -walk: 쓴 뒤 걸어야 보이는 기술
		var w1 := ahead * 5.0 + side * 3.0
		var w2 := ahead * 1.0 - side * 6.0
		steps.append_array([["wait", 0.3], ["drag", w1.x, w1.y, 1.2], ["drag", w2.x, w2.y, 1.4]])
	if f[2].contains("again"):   # -again: 다시 눌러 끝내거나 이어 쓰는 기술
		for k in 2:
			var w3: Vector2 = ahead * [6.0, 3.0][k] + side * [3.0, -5.0][k]
			steps.append_array([["wait", 1.0], ["aim", w3.x, w3.y], ["key", "skill_w"]])
	if hits:
		steps = [["wait", 0.9], ["attack", _world.enemies[_world.enemies.size() - 1].id, 99.0]]
	if f.size() > 8:
		for st in f[8].split(";", false):
			var c := st.split(",")
			match c[0]:
				"drag": steps.append([c[0], float(c[1]), float(c[2]), float(c[3])])
				"attack": steps.append([c[0], _world.enemies[_world.enemies.size() - 1].id, float(c[1])])
				"key": steps.append([c[0], c[1]])
				_: steps.append([c[0], float(c[1])])
	_hand.queue(steps + [["wait", 99.0]])
	var dt := 1.0 / FPS
	var i := -1
	var idle := 0
	var took := Time.get_ticks_msec()
	var frames := int(float(f[6]) * FPS)
	while i < frames:
		pl.rune = pl.rune_max
		_hand.play(dt)
		root.disable_3d = not (_only.is_empty() or (i + 1) in _only)   # 안 쓰는 장은 3D를 그리지 않아 빨리 넘긴다(render_loop_enabled만 끄면 여전히 그려졌다)
		var t0 := Time.get_ticks_usec()
		await process_frame
		if OS.has_environment("FILM_T"):
			print("장 %d %s %.2f초" % [i + 1, RenderingServer.render_loop_enabled, (Time.get_ticks_usec() - t0) / 1e6])
		if i < 0 and pl.act != (Player.Act.ATTACK if hits else Player.Act.SKILL):
			idle += 1
			if idle > int(6.0 * FPS):
				push_error("기술이 안 나감: " + sid)
				break
			continue
		i += 1
		if _only.is_empty() or i in _only:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [f[0], i]), 0.9)
	print("%s: %d장 %.0f초" % [f[0], frames, float(Time.get_ticks_msec() - took) / 1000.0])
	_hand.queue([])


## 등불에서 켠 룬의 효과 하나를 규칙 없이 그 사건만 보내 찍는다(0.4초에). 칸 = 이름|tree_burst|-|적 수|생명|거리|초
func _lantern(stand: Vector2, ahead: Vector2, f: PackedStringArray) -> void:
	var spots: Array[Vector2] = []
	var ids: Array[int] = []
	for k in int(f[3]):
		var p := stand + ahead * float(f[5]) + Vector2.from_angle(float(k) * 2.4) * (0.9 + 1.25 * sqrt(float(k)))
		var e := _world.add_enemy("husk", p)
		e.hp_max = float(f[4])
		e.hp = e.hp_max
		e.aggro = 0.0
		spots.append(p)
		ids.append(e.id)
	var pl := _world.player
	var to := stand + ahead * 6.0
	var ev: Array[Dictionary] = []
	match f[1]:
		"tree_burst":
			for k in spots.size():
				ev.append({"kind": &"tree_burst", "at": 0.08 * k, "pos": spots[k], "r": 4.0, "tier": 3, "chain": k > 2, "hits": 2, "fx": k < 12})
		"tree_arc":
			for k in 3:
				ev.append({"kind": &"tree_arc", "at": 0.25 * k, "pts": [spots[k], spots[k + 1], spots[k + 2], spots[k + 3]], "src": "skill"})
		"tree_dodge_cut":
			ev.append({"kind": &"tree_dodge_cut", "at": 0.0, "from": stand, "to": to, "w": 3.0, "hits": 1})
		"tree_dodge_storm":
			ev.append({"kind": &"tree_dodge_storm", "at": 0.0, "from": stand, "to": to, "ids": ids})
		"tree_wave":   # 규칙째로(앞자리를 규칙이 셈한다): 변화 칸 = -three면 세 갈래
			_world.player.growth.lantern.gain("sweep")
			_world.player.growth.lantern.lit["sweep"] = 3 if f[2] == "-three" else 1
			_world.player.growth.tree_dirty()
			_world.tree.wave(ahead)
		"tree_gale":
			var nd: Dictionary = (pl.growth.tree_cfg.get("nodes", {}) as Dictionary).get("str.spree", {})
			_world.tree._gale(nd, spots[0])
		_:
			ev.append({"kind": StringName(f[1]), "at": 0.0, "pos": spots[0] if f[1] in ["tree_shock", "tree_linger", "tree_color"] else pl.pos, "key": &"skill_w",
				"r": {"tree_shock": 3.5, "tree_empty": 8.0, "tree_push": 4.0, "tree_fire": 5.0, "tree_linger": 3.0, "tree_color": 2.6}.get(f[1], 3.0),
				"t": 1.0, "time": 3.0, "elem": "ember", "hits": 1, "mul": 4.0, "window": 3.0, "cd": 60.0})
	if f[1].begins_with("tree_dodge"):
		pl.place(to)
	for i in int(float(f[6]) * FPS):
		while not ev.is_empty() and float(i) / FPS >= 0.4 + float(ev[0]["at"]):
			var e: Dictionary = ev.pop_front()
			(_main.get("view") as WorldView).on_events([e] as Array[Dictionary])
		_hand.play(1.0 / FPS)
		root.disable_3d = not (_only.is_empty() or i in _only)
		await process_frame
		if _only.is_empty() or i in _only:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [f[0], i]), 0.9)


## 떨어진 장비(각인된·고대 유물)가 튀어 내려앉는 장면. 칸 = 이름|drop|-|…|초
func _drop(stand: Vector2, ahead: Vector2, f: PackedStringArray) -> void:
	for k in 5:
		var at := stand + ahead * 3.2 + Vector2(-ahead.y, ahead.x) * (float(k) - 2.0) * 2.4
		_world.loot.give_gear(_world, ["weapon", "helm", "weapon", "armor", "ring"][k], [3, 3, 4, 4, 2][k])
		var d: Dictionary = _world.loot.drops[-1]
		d["pos"] = at
	var dt := 1.0 / FPS
	for i in int(float(f[6]) * FPS):
		_hand.play(dt)
		root.disable_3d = not (_only.is_empty() or i in _only)
		await process_frame
		if _only.is_empty() or i in _only:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [f[0], i]), 0.9)
	_world.loot.clear()


## 둘레 clear m가 트이고 ahead 쪽이 곧게 트인 자리.
func _open_spot(clear: float, ahead: Vector2) -> Vector2:
	var c := _world.player.pos
	for r in range(20, 200, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 16:
				if not _world.nav.walkable(p + ahead * 5.0 + Vector2.from_angle(TAU * k / 16.0) * clear) \
						or not _world.nav.walkable(p + ahead * 5.0 + Vector2.from_angle(TAU * k / 16.0) * clear * 0.5):
					ok = false
					break
			for k in 30:   # 앞으로 곧게 트임(작은 기둥 하나에도 날아가는 것이 끊긴다)
				ok = ok and _world.nav.walkable(p + ahead * 0.5 * k)
			if ok:
				return p
	return c
