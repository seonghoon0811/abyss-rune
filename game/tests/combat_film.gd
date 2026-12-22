extends SceneTree
## 전투 손맛 촬영(g1.3.107~): 실제 게임에서 감염자를 세워 두고 동작 하나를 처음부터 끝까지 프레임마다 찍는다(동영상·낱장 비교용).
## 열쇠 자세 그림 한 장으로는 '휙휙 파리채'·'붕쯔붕쯔' 같은 움직임 문제를 볼 수 없다 → 이어진 프레임으로 본다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 \
##     --resolution 1280x720 -s res://tests/combat_film.gd -- --out=/tmp/film --act=combo [--seconds=2.4] [--crop=640]
## --embers=N 시작 불씨 · skill_e는 버티는 동안 두 번 맞는다. --equip=칸:기술 id(예: skill_w:paengi)로 끼워 찍기.
## act: combo(평타 3타) · dash(Space) · whirl(Q) · skill_w · skill_e · skill_r · ult · recall(귀환 모으기) · down(쓰러짐→일어남) · boss(보스와 싸움, --seconds 길게)
## 결과: <out>/<act>_0000.jpg … (crop = 주인공 둘레 정사각형 크기 px, 0 = 화면 전체)

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/film"
var _act := "combo"
var _seconds := 2.4
var _crop := 640
var _boss := "brute"
var _phase2 := false
var _pack := 0
var _proto := ""      ## --proto=garum 룬 문자 시험: 파수꾼 spare_skills의 그 글자를 R 칸에 끼우고 --act=skill_r로 찍음
var _embers := 0      ## --embers=N 시작 불씨(파수꾼 — 무거운 기술이 태우는 모습)
var _moves := ""   ## --moves=a,b 그 기술만 쓰게(보스 기술 이펙트 촬영, g1.3.178)
var _kit := ""   ## --kit=지도 id: 그 지도 보스의 기술 묶음(balance boss.kits_by_map, g1.3.129)
var _at := Vector2.INF   ## --at=x,y 촬영 자리(지도 좌표) — 없으면 둘레가 트인 곳을 찾음
var _dir := Vector2(1, 1)   ## --dir=x,z 바라보고 쓰는 쪽(지도 좌표, +z = 화면 아래) — 앞으로 길게 나가는 기술은 화면 위쪽으로 찍어야 다 보임
var _level := 0   ## --level=N(0 = 모두 열기 그대로)
var _equip: Array = []   ## --equip=skill_w:neoseol 그 칸에 기술을 끼우고 찍음(g1.3.181 — 기술 목록의 모든 기술을 찍을 수 있게)
var _evo := ""   ## --evo=a2 끼운 기술의 진화(a·b = 랭크 3, a2·b2 = 랭크 5) — g1.3.202 진화 72가지 찍기
var _runes: Array = []   ## --rune=frost,blade 끼운 기술에 룬 변형 돌(첫 속성 돌이 룬 변화 줄을 켬)
var _again: Array = []   ## --again=0.9,1.8 그 초에 같은 칸을 다시 누름(다시 내닫기·세 번의 돌격)
var _hp := 9000.0   ## --hp=N 세워 둔 적 생명(쓰러뜨려야 보이는 것: 룬빛 돌려받기·얼음 깨짐·옮겨붙는 불)
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--proto="):
			_proto = arg.substr(8)
		elif arg.begins_with("--embers="):
			_embers = arg.substr(9).to_int()
		elif arg.begins_with("--act="):
			_act = arg.substr(6)
		elif arg.begins_with("--seconds="):
			_seconds = arg.substr(10).to_float()
		elif arg.begins_with("--crop="):
			_crop = arg.substr(7).to_int()
		elif arg.begins_with("--boss="):
			_boss = arg.substr(7)
		elif arg.begins_with("--at="):
			var xy := arg.substr(5).split(",")
			_at = Vector2(float(xy[0]), float(xy[1]))
		elif arg.begins_with("--kit="):
			_kit = arg.substr(6)
		elif arg.begins_with("--dir="):
			var dz := arg.substr(6).split(",")
			_dir = Vector2(float(dz[0]), float(dz[1]))
		elif arg.begins_with("--equip="):
			_equip = arg.substr(8).split(":")
		elif arg.begins_with("--pack="):   # 무리(g1.3.189): 앞 3~10m 부채꼴에 감염자 N(여럿을 쓸어 버리는 기술 찍기)
			_pack = int(arg.get_slice("=", 1))
		elif arg.begins_with("--level="):   # g1.3.193: 사람이 켤 때처럼(모두 열기 끔) 이 레벨 · 첫 몸 기술만 배운 채로 찍기
			_level = int(arg.get_slice("=", 1))
		elif arg.begins_with("--evo="):
			_evo = arg.get_slice("=", 1)
		elif arg.begins_with("--rune="):
			_runes = Array(arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--again="):
			for t in arg.get_slice("=", 1).split(","):
				_again.append(int(float(t) * 30.0))
		elif arg.begins_with("--hp="):
			_hp = float(arg.get_slice("=", 1))
		elif arg.begins_with("--moves="):
			_moves = arg.substr(8)
		elif arg == "--phase2":
			_phase2 = true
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
	var rig: Variant = _main.get("rig")
	if rig != null and _act != "boss":
		rig.set("zoom", 0.72)   # 가까이(휠 최대 확대) — 몸 동작이 잘 보이게
	var stand := _at if _at != Vector2.INF else _open_spot(10.0)
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	print("촬영 자리 ", stand)
	_world.player.place(stand)
	_world.player.hp_max = 9999.0
	_world.player.hp = 9999.0
	_world.player.rune = 100.0
	_world.auto_on = false
	var ahead := _dir.normalized()
	_world.player.facing = ahead.angle()
	await _frames(40)
	if _act == "boss":
		await _boss_fight(ahead)
		quit()
		return
	var side := Vector2(ahead.y, -ahead.x)
	if _act == "hurt":
		await _hurt_film(ahead, side)
		quit()
		return
	# 앞 2.2~4m에 감염자 셋(맞는 반응·튐까지 보이게)
	for k in 3:
		var p := _world.player.pos + ahead * (2.2 + 0.9 * float(k)) + side * (float(k) - 1.0) * 1.4
		if _world.nav.walkable(p):
			var e := _world.add_enemy("husk", p)
			e.hp_max = _hp
			e.hp = _hp
			e.aggro = 0.0
	for k in _pack:
		var a := (float(k % 4) - 1.5) * 0.32
		var p := _world.player.pos + ahead.rotated(a) * (5.0 + 1.6 * float(k / 4)) + side * _rng_film(k) * 0.6
		if _world.nav.walkable(p):
			var e := _world.add_enemy("husk", p)
			e.hp_max = _hp
			e.hp = _hp
			e.aggro = 0.0
	await _frames(20)
	_world.player.add_ember(_embers)
	if _level > 0:
		var g := _world.player.growth
		g.set_open_all(false)
		_world.player.set_level(_level, 0.0)
		g.learned.clear()
		g.call("_grant_free_art")
		_world.player.rebuild_skills()
	if _proto != "":
		_world.player.skills[&"skill_r"] = (_world.data.section("spare_skills") as Dictionary)[_proto]
	if _equip.size() == 2 and not _world.player.equip_skill(StringName(_equip[0]), str(_equip[1])):
		push_error("끼우기 실패: %s" % str(_equip))
	if _equip.size() == 2 and (_evo != "" or not _runes.is_empty()):   # g1.3.202 진화·룬 변화 찍기
		var g := _world.player.growth
		var sid := str(_equip[1])
		if _evo != "":
			g.evo[sid] = _evo.substr(0, 1)
			if _evo.length() == 1:
				g.set_open_all(false)
				g.level = 40
				g.learned[sid] = 3
		var vals := {"ember": 0.15, "blade": 0.2, "frost": 0.2, "bolt": 0.22, "shadow": 0.08}
		var stones: Array = []
		for k: String in _runes:
			stones.append({"id": "film_" + k, "kind": "rune_mod", "mod": k, "val": float(vals.get(k, 0.2)), "lv": 40})
		g.mods[sid] = stones
		_world.player.rebuild_skills()
		var sd: Dictionary = _world.player.skills.get(StringName(_equip[0]), {})
		print("진화 ", sd.get("evo_name", ""), " · 룬 변화 ", (sd.get("fam_row", {}) as Dictionary).get("name", ""))
	_cmd.cursor = _world.player.pos + ahead * 3.0
	match _act:
		"combo":
			_cmd.attack_pressed = true
			_cmd.attack_held = true
			_cmd.stand_held = true
		"dash":
			_cmd.cursor = _world.player.pos + Vector2(ahead.y, -ahead.x) * 5.0
			_cmd.presses[&"dash"] = true
		"whirl":
			_cmd.presses[&"skill_q"] = true
		"recall":   # 귀환 모으기(무릎 꿇고 손을 문자로) — g1.3.152
			for e2 in _world.enemies:
				e2.aggro = 0.0
			_cmd.presses[&"recall"] = true
		"down":   # 쓰러짐 → 귀환 자리에서 일어남 — g1.3.152
			_world.player.take_hit(_world.player.hp + 999.0)
		"read":   # 점등사: 서리 문자·잿불 문자를 새기고 → 연쇄 점화로 한꺼번에 읽음(g1.3.154)
			_cmd.cursor = _world.player.pos + ahead.rotated(-0.7) * 5.0
			_cmd.presses[&"skill_q"] = true
		_:
			_cmd.presses[StringName(_act)] = true
	await _shot()
	await _frames(1)
	_cmd.attack_pressed = false
	_cmd.presses.clear()
	var total := int(_seconds * float(Engine.physics_ticks_per_second if Engine.max_fps == 0 else Engine.max_fps))
	total = int(_seconds * 30.0)
	for i in total:
		if _act == "combo" and _world.player.act == Player.Act.ATTACK and _world.player.combo_i == _world.player.combo_hits.size() - 1:
			_cmd.attack_held = false
		if _act == "skill_e" and (i == 7 or i == 14):
			_world.player.take_hit(12.0)   # 버티는 중 맞음(감염자는 가만히 서 있음 — 맞는 모습·불씨 가득 참을 보이게)
		if _act == "read" and i == 22:
			_cmd.cursor = _world.player.pos + ahead.rotated(0.8) * 6.0
			_cmd.presses[&"skill_w"] = true
		elif _act == "read" and i == 46:
			_cmd.presses[&"skill_r"] = true
		elif _act == "read":
			_cmd.presses.clear()
		if i in _again:
			_cmd.cursor = _world.player.pos + ahead * 6.0
			_cmd.presses[StringName(_act)] = true
		elif not _again.is_empty():
			_cmd.presses.clear()
		if _act == "whirl":
			# 커서를 천천히 돌려 끌고 다니는 모습까지
			var a := ahead.angle() + float(i) * 0.04
			_cmd.cursor = _world.player.pos + Vector2.from_angle(a) * 3.0
		await _shot()
	quit()


## 맞은 반응(g1.3.142): 뛰어드는 몹(lunger·beast)과 감염자가 서 있는 주인공을 친다 — 몸 꺾임·붉은 번쩍·뛰어들기가 순간이동 아닌지.
func _hurt_film(ahead: Vector2, side: Vector2) -> void:
	_world.player.hp_max = 150.0
	_world.player.hp = 150.0
	var kinds := ["lunger", "beast", "husk"]
	for k in 3:
		var p := _world.player.pos + ahead * 4.5 + side * (float(k) - 1.0) * 2.0
		if _world.nav.walkable(p):
			var e := _world.add_enemy(kinds[k], p)
			e.hp_max = _hp
			e.hp = _hp
			e.wake()
	await _frames(2)
	_cmd.cursor = _world.player.pos + ahead * 3.0
	for i in int(_seconds * 30.0):
		_world.player.hp = maxf(_world.player.hp, 60.0)
		await _shot()


## 보스 한 마리(그 종류 + 보스 등급)와 싸움: 주인공은 서서 가끔 피하고 벤다 — 보스 패턴이 어떻게 이어지는지 본다.
func _boss_fight(ahead: Vector2) -> void:
	var p := _world.player.pos + ahead * 6.0
	var e := _world.add_enemy(_boss, p)
	e.apply_rank("boss", _world.data.section("spawn"), "시험 보스")
	_world.give_moves(e)
	if _kit != "":
		var bb := _world.data.section("boss")
		var kit: Array = bb["kits_by_map"][_kit]
		if _moves != "":
			kit = Array(_moves.split(","))
		e.set_moves(bb["moves"], kit, bb["boss_cfg"])
		e.hp_max *= 6.0   # 촬영 동안 쓰러지지 않게(기술을 다 보려고)
		e.hp = e.hp_max
		e.stagger_max = e.hp_max * 9.0   # 무력화로 멈춰 있지 않게
	if _phase2:
		e.hp = e.hp_max * 0.49
	e.wake()
	await _frames(2)
	var total := int(_seconds * 30.0)
	for i in total:
		_cmd.cursor = e.pos
		_cmd.target_id = e.id
		_cmd.attack_held = (i / 45) % 3 != 2
		_cmd.attack_pressed = i % 20 == 0
		if i % 75 == 60:
			var away := (_world.player.pos - e.pos).normalized()
			_cmd.cursor = _world.player.pos + away.rotated(1.2) * 4.0
			_cmd.presses[&"dash"] = true
		await _shot()
		_cmd.presses.clear()
	_cmd.attack_held = false


## 둘레 clear m 안이 다 걸을 수 있는 곳(못 찾으면 시작 자리)
func _open_spot(clear: float) -> Vector2:
	var c := _world.player.pos
	for r in range(34, 140, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 10:
				if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 10.0) * clear):
					ok = false
					break
			if ok:
				return p
	return c


func _rng_film(k: int) -> float:
	return sin(float(k) * 12.9898) * 0.5


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if _crop > 0:
		var sp := Vector2(img.get_width(), img.get_height()) * 0.5 + Vector2(0, -20)   # 카메라가 주인공을 화면 가운데에 둔다
		var w := mini(_crop, mini(img.get_width(), img.get_height()))
		var x := clampi(int(sp.x) - w / 2, 0, img.get_width() - w)
		var y := clampi(int(sp.y) - w / 2, 0, img.get_height() - w)
		img = img.get_region(Rect2i(x, y, w, w))
	img.save_jpg(_out.path_join("%s_%04d.jpg" % [_act, _n]), 0.85)
	_n += 1
