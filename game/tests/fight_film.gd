extends SceneTree
## 실제 싸움 찍기(성훈 님 12-23 「초안 말고 결과물을 가지고 오던지」): 맞서 싸우는 적 무리와 마우스 하나로 싸우며 기술을 차례로 쓴다.
## 적은 스스로 다가와 때리고, 쓰러지면 다음 무리가 온다. 기술은 --cast 차례대로 한 칸에 바꿔 끼워 쓴다(기술:변화, 변화는 a·b·a2·b2).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver vulkan --audio-driver Dummy --fixed-fps 30 \
##     --resolution 1280x720 -s res://tests/fight_film.gd -- --class=mage --cast=byeorak,bandi,ingeol:b --out=/tmp/ff [--weapon=ga] [--secs=16] [--every=1] [--zoom=0.7] < /dev/null
## --every=10이면 열 장에 한 장만 그려 흐름을 빨리 본다.

const MAIN_SCENE := "res://src/app/main.tscn"
const Mouse := preload("res://tests/human_mouse.gd")
const SLOT := &"skill_w"   # 이 칸에 차례로 바꿔 끼운다
const WAVES: Array = [
	["husk", "husk", "raider", "husk", "thrall", "raider", "husk", "thrall", "husk", "husk"],
	["husk", "brute", "raider", "husk", "raider", "thrall", "husk", "husk", "raider", "thrall", "husk"],
	["raider", "raider", "brute", "husk", "husk", "raider", "thrall", "husk", "raider", "husk"],
]

var _out := "/tmp/fight_film"
var _secs := 16.0
var _every := 1
var _zoom := 0.7
var _gfx := 2   # 2 = 상(윈도우판 기본), 3 = 가장 낮은 단계
var _hp_k := 14.0
var _weapon := ""   ## 새 무기(sns·ga·da)
var _cast: PackedStringArray = []
var _world: World
var _hand: Mouse
var _wave := 0


func _init() -> void:
	GameData.wip_force = true
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("--out="):
			_out = v
		elif arg.begins_with("--secs="):
			_secs = float(v)
		elif arg.begins_with("--every="):
			_every = int(v)
		elif arg.begins_with("--zoom="):
			_zoom = float(v)
		elif arg.begins_with("--gfx="):
			_gfx = int(v)
		elif arg.begins_with("--hp="):
			_hp_k = float(v)
		elif arg.begins_with("--weapon="):
			_weapon = v
		elif arg.begins_with("--cast="):
			_cast = v.split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main := (load(MAIN_SCENE) as PackedScene).instantiate()
	main.set("auto_graphics", false)
	main.set("skip_warm", true)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	_world = main.get("world")
	_world.auto_on = false
	(main.get("rig") as CameraRig).zoom = _zoom
	var view: WorldView = main.get("view")
	view.graphics.level = _gfx
	view.apply_graphics()
	_hand = Mouse.new(main, 11)
	_hand.mark.visible = false
	if _weapon != "":
		_world.player.since_fight = 99.0
		_world.set_weapon(_weapon)
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	var ahead := Vector2(0.75, -1.0).normalized()
	var stand := _open_spot(9.0, ahead)
	var pl := _world.player
	pl.growth.set_open_all(false)
	pl.set_level(60, 0.0)
	pl.place(stand)
	pl.facing = ahead.angle()
	(main.get("hud") as Node).process_mode = Node.PROCESS_MODE_DISABLED   # 시작 안내 글이 화면을 덮지 않게
	(main.get("hud") as CanvasLayer).visible = false
	_next_wave(ahead, 7.0)
	for i in 20:
		await process_frame
	var dt := 1.0 / 30.0
	var n := 0
	var turn := 0
	var said: Array = []
	for i in int(_secs / dt):
		pl.rune = pl.rune_max
		pl.hp = maxf(pl.hp, pl.hp_max * 0.6)
		if _alive().size() < 4:
			_next_wave((_center() - pl.pos).normalized() if not _alive().is_empty() else ahead, 9.0)
		if not _hand.play(dt):
			if turn < _cast.size() and pl.act != Player.Act.SKILL:
				var at := _center()
				_equip(turn)
				pl.skill_cd[SLOT] = 0.0
				_hand._spot = at
				_hand.hand.point(at)
				_hand.queue([["wait", 0.35], ["key", str(SLOT)], ["wait", 1.2]])
				said.append("%.1f초 %s" % [float(i) * dt, _cast[turn]])
				turn += 1
				if turn == _cast.size():
					turn = 0
			else:
				var near := _nearest()
				if near != null:
					_hand.queue([["attack", near.id, 0.7]])
		var draw := i % _every == 0
		root.disable_3d = not draw
		await process_frame
		if draw and DisplayServer.get_name() != "headless":   # 창 없이 돌리면 흐름(쓴 기술·쓰러진 수)만 본다
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(_out.path_join("%04d.jpg" % n), 0.93)
			n += 1
	print("장 %d · 무리 %d · 남은 적 %d · %s" % [n, _wave, _alive().size(), " / ".join(said)])
	quit()


func _equip(k: int) -> void:
	var sid := _cast[k].get_slice(":", 0)
	var evo := _cast[k].get_slice(":", 1) if ":" in _cast[k] else ""
	var pl := _world.player
	var g := pl.growth
	g.learned[sid] = 5
	g.evo.erase(sid)
	if evo != "":
		g.evo[sid] = evo.substr(0, 1)
		g.learned[sid] = 3 if evo.length() == 1 else 5
	g.path = ""
	pl.equip_skill(SLOT, sid)
	pl.rebuild_skills()
	g.path = str((pl.skills.get(SLOT, {}) as Dictionary).get("path", ""))   # 전직 기술은 그 갈래여야 쓴다
	if str((pl.skills.get(SLOT, {}) as Dictionary).get("id", "")) != sid:
		push_error("기술을 못 끼움: " + sid)


func _next_wave(dir: Vector2, far: float) -> void:
	var kinds: Array = WAVES[_wave % WAVES.size()]
	_wave += 1
	for k in kinds.size():
		var p := _world.player.pos + dir * far + Vector2.from_angle(float(k) * 2.4) * (0.8 + 1.2 * sqrt(float(k)))
		if not _world.nav.walkable(p):
			continue
		var e := _world.add_enemy(str(kinds[k]), p)
		e.hp_max *= _hp_k
		e.hp = e.hp_max
		e.aggro = maxf(e.aggro, 30.0)


func _alive() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Enemy in _world.active:
		if e.targetable() and e.pos.distance_to(_world.player.pos) < 16.0:
			out.append(e)
	return out


## 적이 가장 몰린 자리(사람이 겨누는 곳).
func _center() -> Vector2:
	var best := _world.player.pos + Vector2(3, -4)
	var top := 0
	var foes := _alive()
	for e in foes:
		var n := 0
		for o in foes:
			if o.pos.distance_to(e.pos) < 3.0:
				n += 1
		if n > top:
			top = n
			best = e.pos
	return best


func _nearest() -> Enemy:
	var out: Enemy = null
	var d := 99.0
	for e in _alive():
		var q := e.pos.distance_to(_world.player.pos)
		if q < d:
			d = q
			out = e
	return out


func _open_spot(clear: float, ahead: Vector2) -> Vector2:
	var c := _world.player.pos
	for r in range(20, 200, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 16:
				var q := Vector2.from_angle(TAU * k / 16.0) * clear
				ok = ok and _world.nav.walkable(p + ahead * 5.0 + q) and _world.nav.walkable(p + ahead * 5.0 + q * 0.5)
			for k in 30:
				ok = ok and _world.nav.walkable(p + ahead * 0.5 * k)
			if ok:
				return p
	return c
