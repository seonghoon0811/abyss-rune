extends SceneTree
## 기술 진화·룬 변화 촬영(g1.3.202): 게임을 한 번 켜 두고 목록의 진화·룬 돌을 차례로 끼워 W로 써서 낱장으로 찍는다.
## combat_film(한 번에 하나)으로 72가지를 찍으면 켜는 데만 한 시간이 넘어, 한 직업을 한 번에 찍는다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 10 \
##     --resolution 1280x720 -s res://tests/evo_film.gd -- --class=berserker --list=/tmp/evo_ber.txt --out=/tmp/evo_ber
## 목록 한 줄: 이름|기술 id|진화(a·b·a2·b2·-)|룬 돌(frost,blade·-)|무리 수|적 생명|다시 누를 초(0.9,1.8·-)|초|바라보는 쪽(x,z·-)
## --fixed-fps 10: 그린 한 장 = 0.1초(규칙은 그사이 세 번 돎) — 찍는 장 수를 셋으로 줄여 빨리 찍는다.
## 칸 하나 더(열째): 누를 칸(skill_q·skill_e·skill_r·ult, 비면 skill_w). 기술 id가 slash면 평타를 누르고 있는다(직업 소개 미리 보기, tools/ui/skill_clips.py).
## 결과: <out>/<이름>_<NN>.jpg

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/evo_film"
var _list := ""
var _fps := 10                     ## --fixed-fps와 같게(--fps=30: 칼 궤적·베기 호가 한 장에 다 지나가 버리지 않게 — 대표 기술 전후 비교)
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


func _init() -> void:
	GameData.wip_force = true   # 연출 전 기술도 찍는다
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--list="):
			_list = arg.get_slice("=", 1)
		elif arg.begins_with("--fps="):
			_fps = int(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", "--cold" in OS.get_cmdline_user_args())   # 셰이더 미리 그리기를 건너뜀
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	var rig: Variant = _main.get("rig")
	if rig != null:
		rig.set("zoom", 0.8)
	if "--bare" in OS.get_cmdline_user_args():   # 직업 소개 미리 보기: 화면 막대·글 없이 가까이(tools/ui/skill_clips.py가 잘라 묶음)
		rig.set("_zoom_min", 0.5)
		rig.set("zoom", 0.5)
		(_main.get("hud") as CanvasLayer).visible = false
	if "--nohud" in OS.get_cmdline_user_args():   # 전후 비교 그림: 같은 거리에서 막대·글만 끔
		(_main.get("hud") as CanvasLayer).visible = false
	var stand := _open_spot(12.0)
	_world.auto_on = false
	var lines := FileAccess.get_file_as_string(_list).split("\n", false)
	for line in lines:
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		var f := line.split("|")
		await _film_one(stand, f)
	quit()


func _film_one(stand: Vector2, f: PackedStringArray) -> void:
	var name := f[0]
	var sid := f[1]
	var evo := f[2] if f[2] != "-" else ""
	var runes: Array = Array(f[3].split(",")) if f[3] != "-" else []
	var pack := int(f[4])
	var hp := float(f[5])
	var again: Array = []
	var other := {}   # 다른 칸 누르기(「q1.2」 = 1.2초에 Q — 점등사 문자는 다른 칸 기술이 지나가야 터진다)
	if f[6] != "-":
		for t in f[6].split(","):
			if t.begins_with("q"):
				other[int(round(float(t.substr(1)) * float(_fps)))] = &"skill_q"
			else:
				again.append(int(round(float(t) * float(_fps))))
	var seconds := float(f[7])
	var slot := StringName(f[9]) if f.size() > 9 else &"skill_w"
	var ahead := Vector2(0.6, -1.0).normalized()
	if f.size() > 8 and f[8] != "-":
		ahead = Vector2(float(f[8].get_slice(",", 0)), float(f[8].get_slice(",", 1))).normalized()
	# 앞 판 치우기: 적·바닥·탄·기술 대기
	_cmd.presses.clear()
	for k in 40:
		if _world.player.act != Player.Act.SKILL:
			break
		await process_frame
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	_world.combat.zones.clear()
	_world.combat.projectiles.clear()
	var pl := _world.player
	pl.place(stand)
	pl.hp_max = 9999.0
	pl.hp = 9999.0
	pl.rune = 100.0
	pl.rune_regen = 30.0
	pl.skill_cd.clear()
	pl.recast_n.clear()
	pl.recast_t.clear()
	pl.facing = ahead.angle()
	var side := Vector2(ahead.y, -ahead.x)
	for k in 3:
		var p := pl.pos + ahead * (2.2 + 0.9 * float(k)) + side * (float(k) - 1.0) * 1.4
		_enemy(p, hp)
	for k in pack:
		var a := (float(k % 4) - 1.5) * 0.32
		var p := pl.pos + ahead.rotated(a) * (5.0 + 1.6 * float(k / 4)) + side * sin(float(k) * 12.9898) * 0.3
		_enemy(p, hp)
	var g := pl.growth
	g.set_open_all("--bare" in OS.get_cmdline_user_args())   # 룬 글자·낱말은 찾아야 열린다 — 소개 장면은 다 연 채로
	g.level = 60
	_cmd.attack_held = false
	if sid != "slash":
		pl.equip_skill(slot, sid)
	var path := str((pl.skills.get(slot, {}) as Dictionary).get("path", ""))
	if path != "":   # 전직 기술은 그 갈래여야 쓴다
		g.path = path
	g.evo.erase(sid)
	g.learned[sid] = 5
	if evo != "":
		g.evo[sid] = evo.substr(0, 1)
		g.learned[sid] = 3 if evo.length() == 1 else 5
	var vals := {"ember": 0.15, "blade": 0.2, "frost": 0.2, "bolt": 0.22, "shadow": 0.08}
	var stones: Array = []
	for k: String in runes:
		stones.append({"id": "film_" + k, "kind": "rune_mod", "mod": k, "val": float(vals.get(k, 0.2)), "lv": 40})
	g.mods[sid] = stones
	pl.rebuild_skills()
	var sd: Dictionary = pl.skills.get(slot, {})
	print("%s: 진화 %s · 룬 변화 %s" % [name, sd.get("evo_name", "-"), (sd.get("fam_row", {}) as Dictionary).get("name", "-")])
	await _frames(4 * _fps / 10)
	_cmd.cursor = pl.pos + ahead * 3.0
	if sid == "slash":
		_cmd.stand_held = true
		_cmd.attack_held = true
		_cmd.attack_pressed = true
	else:
		_cmd.stand_held = false
		_cmd.presses[slot] = true
	var n := int(seconds * float(_fps))
	var bare := "--bare" in OS.get_cmdline_user_args()
	var still: Camera3D = null
	if f.size() > 10 and f[10] == "fix":   # 뒤로 멀리 물러나는 기술(열한째 칸 fix): 카메라를 세워 둔다
		still = (_main.get("rig") as CameraRig).camera.duplicate() as Camera3D
		root.add_child(still)
		still.global_transform = (_main.get("rig") as CameraRig).camera.global_transform
		still.current = true
	for i in n:
		await process_frame
		if bare:   # 떨어진 물건 이름표가 장면을 가리지 않게
			_world.loot.drops.clear()
		if other.has(i):
			_cmd.cursor = pl.pos + ahead * 3.0
			_cmd.presses[other[i]] = true
		elif i in again:
			_cmd.cursor = pl.pos + ahead * 6.0
			_cmd.presses[slot] = true
		else:
			_cmd.clear_presses()
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_jpg(_out.path_join("%s_%03d.jpg" % [name, i] if _fps > 10 else "%s_%02d.jpg" % [name, i]), 0.85)
	if still != null:
		still.queue_free()
		(_main.get("rig") as CameraRig).camera.current = true


func _enemy(p: Vector2, hp: float) -> void:
	if not _world.nav.walkable(p):
		return
	var e := _world.add_enemy("husk", p)
	e.hp_max = hp
	e.hp = hp
	e.aggro = 0.0


func _open_spot(clear: float) -> Vector2:
	var c := _world.player.pos
	for r in range(34, 140, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 12:
				if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 12.0) * clear):
					ok = false
					break
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame
