extends SceneTree
## 몸동작 이어 찍기(g1.3.217, 성훈 님 12-22 「모션 진짜 거지 같다·대시 짜침·다리가 모인다」): 실제 게임에서
## 서기 → 달리기 → 멈춤 → 기본 공격 3타 → 대시 → 서기를 한 번에 찍는다. 기술이 아니라 늘 보는 몸동작을 고치기 전후로 나란히 본다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 \
##     --resolution 1280x720 -s res://tests/move_film.gd -- --class=hunter --out=/tmp/mv_hun [--gfx=0] [--crop=480] [--zoom=0.72]
## --gfx = 그래픽 단계(0 하 · 1 중 · 2 상). 성훈 님이 지적한 화면은 내장 그래픽(하) 단계로 보여 0도 찍는다.
## 결과: <out>/<차례>_<NNN>.jpg (idle·run·stop·atk·dash) — crop = 주인공 둘레 정사각형 px(0 = 화면 전체)

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/move_film"
var _gfx := -1
var _crop := 480
var _zoom := 0.72
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _rig: Node
var _n := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--gfx="):
			_gfx = int(arg.get_slice("=", 1))
		elif arg.begins_with("--crop="):
			_crop = int(arg.get_slice("=", 1))
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)   # 셰이더 미리 그리기 건너뜀(소프트웨어 그리기에서 몇 분)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	_rig = _main.get("rig")
	if _rig != null:
		_rig.set("zoom", _zoom)
	if _gfx >= 0:
		var view: WorldView = _main.get("view")
		view.graphics.level = _gfx   # 저장하지 않음(다른 촬영 도구의 기본 단계를 바꾸지 않게)
		view.apply_graphics()
		await view.warmup(func(_f: float, _t: String) -> void: pass)
	_world.auto_on = false
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	var ahead := Vector2(1.0, 0.35).normalized()   # 화면 오른쪽 아래로 달려 나감(쿼터뷰에서 다리가 옆으로 보이게)
	var stand := _open_spot(6.0, ahead)
	var pl := _world.player
	pl.place(stand)
	pl.hp_max = 9999.0
	pl.hp = 9999.0
	pl.facing = ahead.angle()
	await _frames(30)
	# 1) 서기
	_cmd.cursor = pl.pos + ahead * 3.0
	for i in 12:
		await _shot("idle")
	# 2) 달리기 → 3) 멈춤(정한 자리에 닿아 스스로 멈춤)
	var goal := pl.pos + ahead * 8.0
	_cmd.cursor = goal
	_cmd.move_pressed = true
	_cmd.move_held = true
	for i in 10:
		await _shot("run")
		_cmd.move_pressed = false
	_cmd.move_held = false
	var k := 0
	while k < 60:
		await _shot("run" if pl.pos.distance_to(goal) > 0.3 and pl.vel.length() > 0.5 else "stop")
		k += 1
		if pl.vel.length() < 0.05 and k > 30:
			break
	for i in 10:
		await _shot("stop")
	# 4) 기본 공격 3타 — 앞에 감염자 셋
	var side := Vector2(ahead.y, -ahead.x)
	for j in 3:
		var p := pl.pos + ahead * (2.4 + 0.9 * float(j)) + side * (float(j) - 1.0) * 1.2
		if _world.nav.walkable(p):
			var e := _world.add_enemy("husk", p)
			e.hp_max = 9000.0
			e.hp = 9000.0
			e.aggro = 0.0
	await _frames(4)
	_cmd.cursor = pl.pos + ahead * 3.0
	_cmd.attack_pressed = true
	_cmd.attack_held = true
	_cmd.stand_held = true
	for i in 54:
		await _shot("atk")
		_cmd.attack_pressed = false
		if pl.act == Player.Act.ATTACK and pl.combo_i == pl.combo_hits.size() - 1:
			_cmd.attack_held = false
	_cmd.attack_held = false
	_cmd.stand_held = false
	for i in 8:
		await _shot("atk")
	# 5) 대시(옆으로 — 몸이 낮추고 박차 미끄러지다 디뎌 멈추는 흐름이 쿼터뷰에서 읽히나)
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	_cmd.cursor = pl.pos + Vector2(-ahead.y, ahead.x) * 6.0 + ahead * 2.0
	_cmd.presses[&"dash"] = true
	for i in 30:
		await _shot("dash")
		_cmd.presses.clear()
	for i in 10:
		await _shot("idle2")
	quit()


func _shot(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if _crop > 0 and _rig != null:
		var cam: Camera3D = _rig.get("camera")
		var pp := _world.player.pos
		var c := cam.unproject_position(Vector3(pp.x, 0.9, pp.y)) * (float(img.get_width()) / root.get_visible_rect().size.x)
		var s := mini(_crop, mini(img.get_width(), img.get_height()))
		var x := clampi(int(c.x) - s / 2, 0, img.get_width() - s)
		var y := clampi(int(c.y) - s / 2, 0, img.get_height() - s)
		img = img.get_region(Rect2i(x, y, s, s))
	img.save_jpg(_out.path_join("%03d_%s.jpg" % [_n, tag]), 0.88)
	_log_feet(tag)
	_n += 1


## 발 기록(g1.3.275): 매 장면 두 발(foot·ball)의 게임 세상 자리·몸 방향·재생 동작을 <out>.csv에 —
## 디딘 발(땅 4cm 안)이 한 장면 사이 얼마나 미끄러지는지, 몸 방향 옆으로 두 발이 얼마나 벌어지는지를 tools로 잰다.
var _csv: FileAccess
func _log_feet(tag: String) -> void:
	var view: WorldView = _main.get("view")
	if view == null or view.player_view == null or view.player_view.model == null:
		return
	var m: CharacterModel = view.player_view.model
	var sk: Skeleton3D = m.skeleton
	if sk == null:
		return
	if _csv == null:
		_csv = FileAccess.open(_out + ".csv", FileAccess.WRITE)
		_csv.store_line("n,tag,px,pz,facing,anim,fl_x,fl_y,fl_z,bl_x,bl_y,bl_z,fr_x,fr_y,fr_z,br_x,br_y,br_z,pel_y,vx,vz")
	var row := [_n, tag, _world.player.pos.x, _world.player.pos.y, _world.player.facing, m.anim.current_animation if m.anim != null else ""]
	for b: String in ["foot_l", "ball_l", "foot_r", "ball_r"]:
		var i := sk.find_bone(b)
		var g := sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else Vector3.ZERO
		row.append_array([g.x, g.y, g.z])
	var ip := sk.find_bone("pelvis")
	row.append((sk.global_transform * sk.get_bone_global_pose(ip).origin).y if ip >= 0 else 0.0)
	row.append_array([view.player_view.position.x, view.player_view.position.z])   # 보이는 몸 자리(규칙 자리를 부드럽게 따라감)
	_csv.store_line(",".join(row.map(func(v: Variant) -> String: return ("%.4f" % v) if v is float else str(v))))
	_csv.flush()


## 둘레 clear m가 트이고, ahead 쪽으로 14m 곧게 걸을 수 있는 자리(달려 나가 멈추는 길이 막히지 않게).
func _open_spot(clear: float, ahead: Vector2) -> Vector2:
	var c := _world.player.pos
	for r in range(34, 160, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 12:
				if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 12.0) * clear):
					ok = false
					break
			for k in 15:
				if ok and not _world.nav.walkable(p + ahead * float(k) + Vector2(-ahead.y, ahead.x) * 1.2) \
						or ok and not _world.nav.walkable(p + ahead * float(k) - Vector2(-ahead.y, ahead.x) * 1.2):
					ok = false
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame
