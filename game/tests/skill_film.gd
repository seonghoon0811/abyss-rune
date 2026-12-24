extends SceneTree
## 기술 이어 찍기(g1.3.381, 성훈 님 12-23 「굳은 자세 한 개로만 돌려」·「사람처럼 마우스 하나로 차례로 눌러 시험」).
## tests/human_mouse.gd로 진짜 마우스·키 이벤트를 넣는다(override_cmd 안 씀): 한 번에 한 곳을 딸깍, 키는 한 번에 하나, 줄 사이 0.15~0.6초.
## 그림에 손(커서)·누름 고리·누른 키가 함께 찍힌다. 결과 = <out>/NNNN.jpg + <out>.csv(손 기록) + <out>_feet.csv(발 기록).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 \
##     --resolution 1280x720 -s res://tests/skill_film.gd -- --class=berserker --out=/tmp/sf_ber [--crop=380] [--zoom=0.6] [--gfx=2] [--solo] [--turns|--runs|--react]
## --react(g1.3.390): 맞기 규칙을 켜고 걷는 중 정예의 큰 한 방(비틀거림) → 보스 찍기(넘어져 누웠다 일어남) → 보스 돌진(누운 채 대시로 구르며 일어남).
## 파수꾼: 무리 쪽을 한 번 눌러 걷다 Q 회오리(그 자리로 돌며 나아감) → 옆을 한 번 눌러 걸어 나옴 → 앞을 눌러 R 살별
## 길잡이: 무리 쪽을 한 번 눌러 E 역풍(쏘며 뒤로 뜀) → 옆을 한 번 눌러 걸음 → Q 돌개 → W 빛살
## --cast=skill_q:bandi,skill_w:deungdae(g1.3.393): 칸마다 기술을 끼우고, 무리 쪽을 한 번 눌러 걷다 그 키 → 옆을 한 번 눌러 걸음 → 다음 칸.
## --taps(g1.3.548): 바쁠 때 톡 누른 이동 보기. 적을 치는 도중 · 기술 도중 · 회피 도중 다른 곳을 한 번 톡 누르고, 1.6초 뒤 누른 데서 얼마나 먼지 적는다.
## --walkcast(g1.3.403, --cast와 함께): 쓰자마자 옆 → 뒤 → 비스듬히 앞을 눌러 쥔 채 걸으며 씀(걸으며 쓰는 기술 walk_k의 다리 보기).

## --weapon=ga: 그 무기를 쥐고 찍음(--cast의 기술은 쥔 무기 것이어야 끼워짐). --every=3: 석 장에 한 장만 그림(규칙·동작은 그대로 돎, 소프트웨어 그리기가 느릴 때).
## --combo: 적을 눌러 쥔 채 평타 두 바퀴 → 옆으로 달림 → 대시.

const MAIN_SCENE := "res://src/app/main.tscn"
const Mouse := preload("res://tests/human_mouse.gd")

var _out := "/tmp/skill_film"
var _gfx := -1
var _crop := 380
var _zoom := 0.6
var _main: Node
var _world: World
var _rig: Node
var _n := 0
var _feet: FileAccess
var _solo := false   ## 적 없이(맞는 불꽃·숫자에 몸이 가리지 않게 — 몸동작만 볼 때)
var _turns := false  ## 제자리 돌기 차례(옆·뒤 적을 눌러 치기, 서 있다 뒤쪽 누르기) — 몸이 굳은 채 도는지 볼 때
var _runs := false   ## 달리기 차례(멀리 눌러 달림 → 달리는 중 옆을 눌러 꺾음 → 서기 → 뒤로 달려 나감 → 또 꺾음 → 짧게) — 달리기·꺾기·멈춤·출발을 볼 때
var _react := false
var _taps := false   ## 바쁠 때 톡 누르기
var _weapon := ""
var _rest := 2.4
var _every := 1
var _combo := false
var _cast: Array = []   ## [[칸, 기술 id], …] — 새 기술 동작을 사람 손으로 차례로 찍기
var _walkcast := false   ## --cast와 함께(g1.3.403): 쓰자마자 옆 → 뒤 → 비스듬히 앞을 눌러 쥔 채 걸으며 씀(걸으며 쓰는 기술의 다리 보기, 재사용 대기는 풂)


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
		elif arg.begins_with("--weapon="):
			GameData.wip_force = true
			_weapon = arg.get_slice("=", 1)
		elif arg.begins_with("--every="):
			_every = maxi(int(arg.get_slice("=", 1)), 1)
		elif arg.begins_with("--rest="):   # 기술을 쓴 뒤 지켜보는 시간(초)
			_rest = float(arg.substr(7))
		elif arg == "--combo":
			_combo = true
		elif arg == "--solo":
			_solo = true
		elif arg == "--turns":
			_turns = true
		elif arg == "--runs":
			_runs = true
		elif arg == "--react":
			_react = true
		elif arg == "--taps":
			_taps = true
		elif arg == "--walkcast":
			_walkcast = true
		elif arg.begins_with("--cast="):
			GameData.wip_force = true   # 연출 전(wip) 기술도 끼워 찍는다 — 새 동작을 붙이는 중인 기술
			for pair: String in arg.substr(7).split(","):
				_cast.append(Array(pair.split(":")))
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
	_rig = _main.get("rig")
	if _rig != null:
		_rig.set("zoom", _zoom)
	if _gfx >= 0:
		var view: WorldView = _main.get("view")
		WorldView.prewarm = false   # 소프트웨어 그리기에서 미리 그리기만 5분
		view.graphics.level = _gfx
		view.apply_graphics()
		root.msaa_3d = Viewport.MSAA_4X   # 소프트웨어 그리기는 상 단계의 2배를 못 해 꺼 버린다 → 가장 가까운 4배
		await view.warmup(func(_f: float) -> void: pass)
	_world.auto_on = false
	_clear_foes()
	if _weapon != "":
		_world.set_weapon(_weapon)
	var pl := _world.player
	pl.set_level(30, 0.0)
	var ahead := Vector2(1.0, 0.35).normalized()
	var side := Vector2(-ahead.y, ahead.x)
	var stand := _open_spot(8.0, ahead)
	pl.place(stand)
	pl.hp_max = 99999.0
	pl.hp = 99999.0
	pl.rune = pl.rune_max
	pl.facing = ahead.angle()
	await _frames(20)
	var m := Mouse.new(_main, 7)
	m.gap = Vector2(0.15, 0.6)
	var steps: Array = [["wait", 0.5]]
	var foe: Enemy = null
	if _react:
		var hc: Dictionary = pl._hurt_cfg.duplicate(true)
		(hc["stagger"] as Dictionary)["on"] = true
		(hc["knock"] as Dictionary)["on"] = true
		pl._hurt_cfg = hc
		foe = _world.add_enemy("husk", stand + ahead * 9.0 + side * 3.0)
		foe.aggro = 0.0
		foe.hp_max = 1.0e7
		foe.hp = 1.0e7
		steps += [_mv(ahead * 6.0), ["wait", 1.2], _mv(side * 3.0 + ahead * 1.0), ["wait", 3.2],
			_mv(-ahead * 4.0), ["key", "dash"], ["wait", 2.4]]
	elif _taps:
		var mark := _world.add_enemy("husk", stand + ahead * 2.4)
		mark.aggro = 0.0
		mark.hp_max = 1.0e7
		mark.hp = 1.0e7
		for key: String in ["", "ult", "dash"]:
			steps += [["key", key] if key != "" else ["attack", mark.id, 0.0], _mv(side * 4.0 - ahead * 1.0), ["wait", 1.7], ["far"], _mv(-side * 4.0 + ahead * 1.0), ["wait", 0.9]]
		m.gap = Vector2(0.05, 0.12)
	elif _combo:
		_pack(stand + ahead * 3.0, ahead, side, 1)
		var mark: Enemy = _world.enemies.back()
		steps += [["attack", mark.id, 4.4], ["wait", 1.0], _mv(side * 5.0), ["wait", 0.6], ["key", "dash"], ["wait", 1.0]]
	elif not _cast.is_empty():
		_pack(stand + ahead * 6.0, ahead, side, 5)
		var k := 0
		for c: Array in _cast:   # 칸마다 쓰기 바로 앞에 끼움(같은 칸에 여러 기술을 차례로 — g1.3.398)
			var sway := side * (1.5 if k % 2 == 0 else -1.5)
			if _walkcast:   # 쓰고 곧 한 곳을 눌러 쥔 채 걸음: 옆 → 뒤 → 비스듬히 앞
				steps += [["equip", str(c[0]), str(c[1])], _mv(ahead * 1.0), ["wait", 0.45]]
				for d: Vector2 in [side * 5.0, -ahead * 5.0, ahead * 4.0 - side * 3.0]:
					steps += [["key", str(c[0])], ["drag", d.x, d.y, 1.4], ["wait", 0.5]]
			else:
				steps += [["equip", str(c[0]), str(c[1])], _mv(ahead * 1.5 + sway), ["wait", 0.45], ["aim", (ahead * 4.0 - sway).x, (ahead * 4.0 - sway).y], ["key", str(c[0])], ["wait", _rest]]
			k += 1
	elif _runs:
		steps += [_mv(ahead * 7.0), ["wait", 0.55], _mv(side * 4.5 + ahead * 2.0), ["wait", 1.6], ["wait", 0.5],
			_mv(-ahead * 6.0), ["wait", 0.5], _mv(-side * 4.0 - ahead * 1.0), ["wait", 1.6],
			_mv(ahead * 2.5), ["wait", 1.2]]
	elif _turns:
		# 사람이 흔히 하는 것: 옆 적을 눌러 침 → 뒤 적을 눌러 침 → 서 있다 뒤쪽을 한 번 눌러 걸음 → 옆을 한 번 눌러 걸음 → 앞 적
		var ids: Array[int] = []
		for v: Vector2 in [side * 2.2, -ahead * 2.2 - side * 0.6, ahead * 2.4]:
			var e := _world.add_enemy("husk", stand + v)
			e.hp_max = 1.0e7
			e.hp = 1.0e7
			e.aggro = 0.0
			ids.append(e.id)
		steps += [["attack", ids[0], 1.2], ["wait", 0.6], ["attack", ids[1], 1.2], ["wait", 0.6],
			_mv(ahead * 3.0), ["wait", 0.8], _mv(-side * 2.5), ["wait", 0.8], _mv(-ahead * 2.0), ["wait", 0.8],
			["attack", ids[2], 1.2], ["wait", 0.8]]
	elif pl.class_id == "berserker":
		_pack(stand + ahead * 5.0, ahead, side, 7)
		var far := stand + ahead * 11.0 + side * 3.5
		_pack(far, ahead, side, 4)
		steps += [_mv(ahead * 6.0), ["key", "skill_q"], ["wait", 2.6],
			_mv(side * 3.5 + ahead * 2.0), ["wait", 1.0],
			_mv(ahead * 2.0), ["key", "skill_r"], ["wait", 1.6]]
	elif pl.class_id == "hunter":
		_pack(stand + ahead * 6.0, ahead, side, 5)
		steps += [_mv(ahead * 1.5), ["key", "skill_e"], ["wait", 1.0],
			_mv(side * 2.0), ["wait", 0.8],
			_mv(ahead * 1.0), ["key", "skill_q"], ["wait", 1.6],
			["key", "skill_w"], ["wait", 1.6]]
	else:
		steps += [_mv(ahead * 3.0), ["key", "skill_q"], ["wait", 2.0]]
	m.queue(steps)
	var dt := 1.0 / 30.0
	var fr := 0
	while m.play(dt):
		pl.rune = pl.rune_max   # 룬빛 모자람으로 기술이 안 나가지 않게(찍기만)
		if _walkcast:
			for sk: StringName in pl.skill_cd.keys():   # 같은 기술을 쪽마다 다시 쓰게(찍기만) — clear()는 칸 키까지 지워 기술 칸(ActionBar)이 멈추고
				pl.skill_cd[sk] = 0.0                    # 그 장면 세계가 안 돌아 기술이 한 번도 안 나갔다(g1.3.403 찍기, 405에서 찾음)
		if foe != null:   # 맞기 규칙 보기: 정해진 때에 친 것으로(적 AI를 기다리지 않음)
			fr += 1
			var hit_at := pl.pos + Vector2.from_angle(pl.facing) * 2.0
			if fr == 30:   # 걷는 중 정예의 큰 한 방 → 비틀거림
				foe.rank = "elite"
				pl.last_hit = pl.hp_max * 0.2
				_world._hit_react(foe, "", hit_at)
			elif fr == 100:   # 보스 내려찍기 → 넘어짐
				foe.rank = "boss"
				_world._hit_react(foe, "slam", hit_at, "smash")
			elif fr == 205:   # 보스 돌진 → 넘어짐(10초 쉼은 보기 위해 풂) → 곧 대시로 구르며 일어남
				pl.knock_safe_t = 0.0
				_world._hit_react(foe, "rush", hit_at, "charge")
		await _shot()
	for i in 15:
		m.play(dt)
		await _shot()
	var f := FileAccess.open(_out + ".csv", FileAccess.WRITE)
	f.store_string("\n".join(m.log_rows))
	quit()


func _mv(v: Vector2) -> Array:
	return ["move", v.x, v.y]


func _pack(at: Vector2, ahead: Vector2, side: Vector2, n: int) -> void:
	if _solo:
		return
	for i in n:
		var p := at + ahead * (float(i % 3) - 1.0) * 1.3 + side * (float(i / 3) - 1.0) * 1.4 + side * 0.3 * float(i % 2)
		if _world.nav.walkable(p):
			var e := _world.add_enemy("husk", p)
			e.hp_max = 1.0e7
			e.hp = 1.0e7
			e.aggro = 0.0


func _clear_foes() -> void:
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0


func _shot() -> void:
	if _every > 1:
		RenderingServer.render_loop_enabled = _n % _every == 0
		if _n % _every != 0:
			await process_frame
			_log_feet()
			_n += 1
			return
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
	img.save_jpg(_out.path_join("%04d.jpg" % _n), 0.88)
	_log_feet()
	_n += 1


## 발 기록: 장마다 두 발 세상 자리(땅 높이 뺌)·동작·행동 — 디딘 발 미끄러짐을 잰다.
func _log_feet() -> void:
	var view: WorldView = _main.get("view")
	if view == null or view.player_view == null or view.player_view.model == null:
		return
	var md: CharacterModel = view.player_view.model
	var sk: Skeleton3D = md.skeleton
	if _feet == null:
		_feet = FileAccess.open(_out + "_feet.csv", FileAccess.WRITE)
		_feet.store_line("n,act,anim,apos,fl_x,fl_y,fl_z,fr_x,fr_y,fr_z,vx,vz,vyaw,facing")
	var g := 0.0   # 땅 높이는 분석에서 발 높이 최저로 잡음
	var row := [_n, int(_world.player.act), md.anim.current_animation, md.anim.current_animation_position if md.anim.current_animation != "" else -1.0]
	for b: String in ["foot_l", "foot_r"]:
		var i := sk.find_bone(b)
		var p := sk.global_transform * sk.get_bone_global_pose(i).origin
		row.append_array([p.x, p.y - g, p.z])
	row.append_array([view.player_view.position.x, view.player_view.position.z, view.player_view.rotation.y, _world.player.facing])
	_feet.store_line(",".join(row.map(func(v: Variant) -> String: return ("%.4f" % v) if v is float else str(v))))


## 둘레 clear m가 트이고 ahead 쪽 14m가 곧게 트인 자리.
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
				if ok and not _world.nav.walkable(p + ahead * float(k) + Vector2(-ahead.y, ahead.x) * 1.5) \
						or ok and not _world.nav.walkable(p + ahead * float(k) - Vector2(-ahead.y, ahead.x) * 1.5):
					ok = false
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame
