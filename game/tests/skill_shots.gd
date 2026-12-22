extends SceneTree
## 스킬(Q·W·E·R·F, g1.3.53) + 자동 스킬 4종 화면 캡처: 들판에 감염자 무리를 세워 두고 스킬마다 정한 순간들을 찍는다.
## 동작(열쇠 자세)과 이펙트(칼 궤적·바닥 균열·룬 원·돌 조각·먼지·불빛)·스킬 칸을 눈으로 확인하는 용도.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/skill_shots.gd -- --out=/tmp/skills [--at=x,y] [--only=skill_e] [--auto] [--ahead=1,-1]
## 결과: s1_q_035(스킬 시작 0.35초) … / --auto: a1_afterimage, a2_blades, a3_wave, a4_burst

const MAIN_SCENE := "res://src/app/main.tscn"
## 스킬 → [파일 접두, 찍을 순간들(스킬 시작부터 초), 누르고 있을 시간(회오리)]
const ORDER := [
	[&"skill_q", "s1_q", [0.2, 0.5, 0.9, 1.4, 1.9, 2.3], 0.0],
	[&"skill_w", "s2_w", [0.3, 0.43, 0.45, 0.47, 0.5, 0.6, 0.8, 1.4], 0.0],
	[&"skill_e", "s3_e", [0.3, 0.5, 0.58, 0.66, 0.8, 1.2, 2.2, 4.0], 0.0],
	[&"skill_r", "s4_r", [0.3, 0.58, 0.66, 0.8, 1.1, 1.7, 2.6, 4.2], 0.0],
	[&"ult", "s5_f", [0.5, 0.83, 1.38, 1.6, 2.3], 0.0],
]

var _out := "/tmp/skills"
var _at := Vector2.INF
var _only := ""
var _auto := false
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _stand := Vector2.ZERO
var _ahead := Vector2(1, 1).normalized()   ## 기술을 쓰는 쪽(지도 방향). 기본 = 화면 아래쪽. 이펙트를 다 보려면 --ahead=1,-1(화면 오른쪽)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--at="):
			var v := arg.substr(5).split(",")
			_at = Vector2(float(v[0]), float(v[1]))
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg == "--auto":
			_auto = true
		elif arg.begins_with("--ahead="):
			var v := arg.substr(8).split(",")
			_ahead = Vector2(float(v[0]), float(v[1])).normalized()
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
	_stand = _at if _at != Vector2.INF else _open_spot()
	_world.player.place(_stand)
	_world.player.hp_max = 9999.0
	_world.player.hp = 9999.0
	await _frames(30)
	if _auto:
		await _auto_shots()
		quit()
		return
	_world.auto_on = false
	for spec: Array in ORDER:
		var key: StringName = spec[0]
		if _only != "" and not _only.split(",").has(str(key)):
			continue
		var ahead := _foes(6, 5000.0)
		_world.player.rune = 100.0
		for k: StringName in _world.player.skill_cd:
			_world.player.skill_cd[k] = 0.0
		await _frames(20)
		var hold := float(spec[3])
		_cmd.cursor = _world.player.pos + ahead * 5.0
		_cmd.presses[key] = true
		if hold > 0.0:
			_cmd.holds[key] = true
		await _frames(1)
		_cmd.presses.clear()
		var t0 := 0.0
		for at: float in spec[2]:
			while t0 < at:
				if hold > 0.0 and t0 >= hold:
					_cmd.holds.clear()
				await _frames(1)
				t0 += 1.0 / 60.0
			await _shot("%s_%03d" % [str(spec[1]), roundi(at * 100.0)])
		_cmd.holds.clear()
		await _frames(90)
	quit()


## 앞(화면 아래쪽) 3~6m에 감염자 n마리를 세운다(이전 적은 지움). 돌려줌 = 앞 방향.
func _foes(n: int, hp: float) -> Vector2:
	for e in _world.enemies:   # 앞 스킬의 적은 치운다(규칙이 다음 칸에 지움)
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	_world.player.place(_stand)
	var ahead := _ahead   # 기본 화면 아래쪽 = 지도 (+1,+1)
	var side := Vector2(ahead.y, -ahead.x)
	for k in n:
		var p := _world.player.pos + ahead * (3.0 + 1.3 * float(k % 3)) + side * (float(k / 3) * 2.4 - 1.2)
		if not _world.nav.walkable(p):
			continue
		var e := _world.add_enemy("husk", p)
		e.hp_max = hp
		e.hp = hp
		e.aggro = 0.0
	_world.player.facing = ahead.angle()
	return ahead


## 자동 스킬 4종: 잔영 베기(3타째), 룬 칼날(켜짐), 검기 파동(날아가는 중), 룬 파열(쓰러뜨린 자리).
func _auto_shots() -> void:
	_world.auto_on = true
	var ahead := _foes(3, 5000.0)
	_world.blades_t = 0.0
	_world.wave_t = 99.0
	await _frames(40)
	await _shot("a2_blades")
	# 평타 3타: 적을 겨눠 왼쪽 누르고 있기
	_world.blades_t = 4.5   # 칼날은 꺼진 동안(잔상만 보이게)
	_cmd.cursor = _world.player.pos + ahead * 3.0
	_cmd.attack_held = true
	_cmd.stand_held = true
	for i in 240:
		await _frames(1)
		if _world.player.act == Player.Act.ATTACK and _world.player.combo_i == _world.player.combo_hits.size() - 1 \
				and _world.player.act_t > 0.32:
			break
	await _frames(10)
	await _shot("a1_afterimage")
	_cmd.attack_held = false
	_cmd.stand_held = false
	await _frames(60)
	_world.wave_t = 0.0
	await _frames(6)
	await _shot("a3_wave")
	await _frames(8)
	await _shot("a3_wave_b")
	await _frames(60)
	# 룬 파열: 약한 적을 여럿 세우고 대지 가르기로 쓰러뜨림
	_world.blades_t = 4.5
	_world.wave_t = 99.0
	_world.auto_rng = Rng.new(2)
	ahead = _foes(6, 1.0)
	await _frames(10)
	_world.player.rune = 100.0
	_world.player.skill_cd[&"skill_e"] = 0.0
	_cmd.cursor = _world.player.pos + ahead * 5.0
	_cmd.presses[&"skill_e"] = true
	await _frames(1)
	_cmd.presses.clear()
	await _frames(int(0.52 * 60.0) + 12)
	await _shot("a4_burst")
	await _frames(30)


## 시작 야영지 문 밖 들판 쪽: 둘레 8m가 모두 걸을 수 있는 자리.
func _open_spot() -> Vector2:
	var c := _world.player.pos
	for r in range(10, 90, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 8:
				if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 8.0) * 8.0):
					ok = false
					break
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	root.disable_3d = true   # 찍지 않는 프레임은 3D를 그리지 않는다(그리기 자체를 끄면 메모리가 7GB까지 쌓였다)
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	root.disable_3d = false
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
