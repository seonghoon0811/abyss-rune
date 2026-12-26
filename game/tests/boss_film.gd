extends SceneTree
## 보스 싸움 한 판을 실제 보스 방에서 처음부터 끝까지 찍는다(g1.3.241): 규칙은 그대로 돌리고, 주인공은 각본대로 걷고 때린다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/boss_film.gd -- --map=dungeon_01_f2 --out=/tmp/gk --secs=90 [--from=0 --hp=0.02] [--only=gk_sweep,gk_chain]
##  hp = 1초에 깎는 보스 생명 비율(각본 싸움 길이를 줄인다). only = 그 기술만 차례로 걸어 봄. every = 몇 장면마다 한 장(1 = 모두).
##  rest = 기술 사이에 쉬는 초(0 = 되는 대로). 주인공의 불길이 작은 적을 통째로 덮을 때 6쯤 준다.

var _a := {"map": "dungeon_01_f2", "out": "/tmp/boss", "secs": "60", "hp": "0.012", "only": "", "every": "1", "quiet": "1", "phase": "1", "stand": "0", "from": "1", "named": "", "flags": "", "seed": "3", "rest": "0"}
const Mouse := preload("res://tests/human_mouse.gd")
const Lair := preload("res://tests/open_lair.gd")
const Habit := preload("res://tests/human_habit.gd")

var _cmd := PlayerCmd.new()       # 하고 싶은 것
var _habit: Habit                 # 치다가 옆으로 딸깍딸깍 자리를 옮기는 버릇
var _hand: Mouse                  # 사람 손: 진짜 마우스 하나로 한 곳씩(g1.3.398, 성훈 님 12-23)
var _n := 0
var _skill_t := -99.0             # 마지막으로 기술을 쓴 때
var _cost_t := 0
var _router: InputRouter
var w: World
var e: Enemy


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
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
	print("시작 ", Time.get_ticks_msec())
	_router = m.get("router")
	_router.override_cmd = _cmd
	w = m.get("world")
	for lb: String in ["_fps", "_warn"]:   # 왼쪽 위 개발 글자
		((m.get("hud") as Hud).get(lb) as CanvasItem).modulate.a = 0.0
	w.auto_on = false
	w.player.set_level(int(str(_a.get("lv", 8))), 0.0)   # --lv=그곳의 레벨: 낮으면 어둠이 등불을 눌러 적이 안 보인다
	for f: String in str(_a["flags"]).split(",", false):   # 부탁을 들은 뒤에만 서는 적: --flags=q_l02,l03_ask
		w.set_flag(f)
	w.load_map(str(_a["map"]))
	if str(_a["map"]) == "monastery_01":   # 오르엔은 불씨를 얻은 뒤에야 뜰에 선다
		w.set_flag("abbey_ember")
	Lair.ready(w, str(_a.get("foe", "")))
	for x in w.enemies:
		if (x.named_id == str(_a["named"])) if str(_a["named"]) != "" else x.rank == "boss":   # --named=이름 있는 적의 id
			e = x
	if _a.has("tour") or _a.has("alone"):   # --alone=1: 근처 무리에 가리지 않게 혼자 세운다. 기술만 보이게: 돌아볼 적 말고는 세우지 않는다(병사와 불길에 가려 동작이 안 보였다)
		var kept: Array[Enemy] = [e]
		w.enemies = kept
	if e == null:
		print("ERROR: 이 지도에 그 보스가 없다: ", _a["map"], " ", _a["named"])
		quit(1)
		return
	if _a.has("gfx"):
		(m.get("view") as WorldView).graphics.set_level(int(str(_a["gfx"])))
		(m.get("view") as WorldView).apply_graphics()
		root.msaa_3d = Viewport.MSAA_4X   # 소프트웨어 그리기는 상 단계의 2배를 못 해 꺼 버린다 → 가장 가까운 4배
	w.player.iframe_t = 99999.0
	var out := (e.pos - e.manner.post).normalized() if e.manner != null and e.manner.post != Vector2.INF else Vector2.RIGHT
	w.player.place(e.pos + out * 9.5)
	w.player.face_to(e.pos)
	for i in 50:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	root.disable_3d = false
	_hand = Mouse.new(m, int(str(_a["seed"])))
	_habit = Habit.new(int(str(_a["seed"])), 1.7 if w.player.class_id == "berserker" else 7.0)
	print("방에 섬 ", Time.get_ticks_msec())
	if _a.has("try"):   # --try=기술.json: 표에 넣기 전의 기술({id: 정의})을 이 적에게 쥐여 줘 본다(--only와 같이)
		var tries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(_a["try"])))
		for id: String in tries:
			var d: Dictionary = tries[id]
			d["id"] = id
			e.moves.append(d)
	if _a.has("tour"):   # --tour=적:기술+기술,적:기술: 여러 지도에 흩어진 이름 있는 적을 한자리에 차례로 불러 기술을 하나씩 걸어 본다(주인공은 평타만)
		var at := e.pos
		for stop: String in str(_a["tour"]).split(",", false):
			e = _call_up(stop.get_slice(":", 0), at, out)
			await _show_moves(stop.get_slice(":", 1).split("+", false) if ":" in stop else PackedStringArray(w.data.section("named")["foes"][e.named_id]["moves"]), out)
		quit()
		return
	var only: PackedStringArray = str(_a["only"]).split(",", false)
	if str(_a["only"]) == "all":   # 그 보스의 기술 전부
		only = PackedStringArray(e.moves.map(func(d: Dictionary) -> String: return str(d["id"])))
	if not only.is_empty():
		await _show_moves(only, out)
		quit()
		return
	var t := 0.0
	var side := 1.0
	var next_side := 3.0
	if float(_a["from"]) < 1.0:   # 뒤쪽 단계만 찍을 때: 그 단계 바로 앞의 생명에서 시작(예: --phase=2 --from=0.42)
		e.wake()
		e.phase = int(_a["phase"])
		e.hp = e.hp_max * float(_a["from"])
	while t < float(_a["secs"]):
		t += 1.0 / 30.0
		w.player.iframe_t = 99999.0   # 구르면 무적 시간이 새로 적혀 찍다가 쓰러졌다
		w.player.hp = w.player.hp_max
		if e.state != Enemy.State.DEAD and e.state != Enemy.State.IDLE and (e.manner == null or e.manner.rouse <= 0.0):
			e.take_hit(minf(e.hp_max * float(_a["hp"]) / 30.0, maxf(e.hp - 1.0, 0.0) if t < float(_a["secs"]) - 6.0 else 1e9), Vector2.RIGHT, 0.0)
		_play(t, side)
		next_side -= 1.0 / 30.0
		if next_side <= 0.0:
			side = -side
			next_side = 4.5
		await _frame()
	print("손: %d초에 마우스 %d번 · 키 %d번" % [roundi(_hand.hand.secs), _hand.hand.clicks, _hand.hand.keys])
	FileAccess.open(str(_a["out"]).path_join("hand.csv"), FileAccess.WRITE).store_string("\n".join(_hand.log_rows))
	quit()


## --tour: 앞사람을 물리고 이름 있는 적 하나를 at에 세운다.
func _call_up(id: String, at: Vector2, out: Vector2) -> Enemy:
	var nd := w.data.section("named")
	var foe: Dictionary = nd["foes"][id]
	var none: Array[Enemy] = []
	w.enemies = none
	w.active = none.duplicate()
	w._enemy_pending.clear()
	var x := w.add_enemy(str(foe["kind"]), at)
	x.apply_named(id, foe, nd["tiers"][str(foe["tier"])])
	w.give_moves(x)
	x.facing = out.angle()
	return x


## 기술을 차례로 걸어 본다. out = 적에게서 본 주인공 쪽.
func _show_moves(only: PackedStringArray, out: Vector2) -> void:
	e.wake()
	if e.manner != null:
		e.manner.rouse = 0.0
	e.phase = int(_a["phase"])
	for id in only:
		if id.begins_with("door_"):   # 오슬란의 문 넷: 그 문턱을 밟고 그가 와서 빗장을 지를 때까지(--only=door_0)
			await _step_on_door(int(id.trim_prefix("door_")))
			continue
		if id == "die":   # 마지막 몸짓과 부서짐까지(--tour=abbey_dor:die,bren:die)
			await _last(out)
			continue
		if id == "case":   # 문서 지키는 파수장: 문서함에 다가가 그가 와서 감쌀 때까지
			await _touch_case()
			continue
		w.rules.tally = BossRules.LOADS - 1 if e._move_def(id).has("nine") else 0   # 얼굴 없는 영주: 세는 수에 따라 기술이 바뀌지 않게
		if e._move_def(id).has("hub"):
			e.pos = w.rules.hub
		if e._move_def(id).has("drink"):   # 수로의 포식자: 켜진 도관 앞에 세워 둔다
			var i := w.rules.pipe_on.find(true)
			out = (w.rules.hub - w.rules.pipes[i]).normalized()
			e.pos = w.rules.pipes[i] + out * 3.4
			e.manner.post = w.rules.pipes[i]
			w.player.place(e.pos + out.orthogonal() * 4.0)
		if e._move_def(id).has("douse") and not e._move_def(id).has("all"):   # 교단 사제장: 켜진 등 앞에 세워 둔다
			if w.rules.cfg.has("bait"):   # 등불을 삼키는 자: 등 하나를 켜 둔다
				w.rules._set_lamp_of(0, true, "guard")
			var i := w.rules.altar_on.find(true)
			if i >= 0:
				out = (w.rules.hub - w.rules.altar[i]).normalized()
				e.pos = w.rules.altar[i] + out * 2.6
				e.manner.post = w.rules.altar[i]
		if id == "gw_back":   # 마지막 수문장: 빌린 창을 들고 그 걸이 앞에 세워 둔다
			w.rules.rack_full[2] = false
			w.rules.held = 2
			out = (w.rules.hub - w.rules.racks[2]).normalized()
			e.pos = w.rules.racks[2] + out * 3.4
			e.manner.post = w.rules.racks[2]
		if w.rules.cfg.has("carry") and id == "ca_hand":   # 깨어난 거상: 손바닥 밑에 부품을 둔다(집어 들고 들여다본다)
			out = (w.rules.hub - w.rules.parts[0]).normalized().orthogonal()
			e.pos = w.rules.parts[0] - out * 4.5
		if e._move_def(id).has("haul"):   # 쇳물 도랑으로 끌어들인다(다리가 굳는다)
			out = (w.rules.pools[0] - w.rules.hub).normalized()
			e.pos = w.rules.hub
		if not w.nav.walkable(e.pos + out * 9.0):   # 방 안쪽을 보게 돌린다(예전엔 바닥 밖 허공에 세웠다)
			out = (e.home - e.pos).normalized() if e.home.distance_to(e.pos) > 1.0 else -out
		w.player.place(w.nav.nearest_walkable(e.pos + out * 4.2, 6.0))
		e.facing = out.angle()
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def(id), w)
		print("%s = %d장부터" % [id, _n])
		var tm := 0.0
		while e.state == Enemy.State.MOVE or (e.state == Enemy.State.GROGGY and e.daze_why != ""):   # 기술이 부른 빈틈(부품을 들여다보기 등)까지 찍는다
			tm += 1.0 / 30.0
			if _a.has("walk"):   # --walk=1: 기술을 하나씩 걸되 주인공은 걸어서 피하고 틈에 때린다
				_play(1.0 + tm, 1.0)
			await _frame()
		for i in 6:
			await _frame()


## 곁에 선 채 한 대로 쓰러뜨리고, 몸이 다 부서질 때까지 지켜본다.
func _last(out: Vector2) -> void:
	print("die %s = %d장부터" % [e.named_id, _n])
	w.player.place(w.nav.nearest_walkable(e.pos + out * 3.2, 6.0))
	w.player.face_to(e.pos)
	e.facing = out.angle()
	for i in 20:
		await _frame()
	for i in 4:   # 단계가 남은 이는 한 대에 다음 단계로만 넘어간다
		if e.hp > e.hp_max * 0.2:
			e.take_hit(1e9, Vector2.RIGHT, 0.0)
			for k in 30:
				await _frame()
	e.hp = 1.0
	w.hit_enemy(e, 1.0, 0.0, (e.pos - w.player.pos).normalized(), "combo", &"")
	print("쓰러짐 %s" % (not e.alive))
	_cmd = PlayerCmd.new()
	while e.alive and e.dead_t < Enemy.LAST_TIME:
		await _frame()


func _touch_case() -> void:
	print("case = %d장부터" % _n)
	await _frame()
	w.foe_rules._again = 0.0
	var box := FoeRules.case_at(e, w.foe_rules.cfg)
	var hugged := false
	for k in 360:
		_cmd = PlayerCmd.new()
		var hug := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "deed_hug"
		if hug:
			hugged = true
			_want(2.0, 1.0)
		elif hugged:
			break
		else:
			_go(box + (box - e.pos).normalized() * 1.5)
		_hand.drive(_cmd, 1.0 / 30.0)
		await _frame()


func _step_on_door(i: int) -> void:
	print("door_%d = %d장부터" % [i, _n])
	await _frame()
	w.foe_rules._again = 0.0
	var at := FoeRules.door_at(e, w.foe_rules.cfg, i)
	for k in 360:
		_cmd = PlayerCmd.new()
		if w.foe_rules.doors[i]:
			_go(at)
		elif e.state == Enemy.State.GROGGY:
			_want(2.0, 1.0)
		else:
			break
		_hand.drive(_cmd, 1.0 / 30.0)
		await _frame()


## 주인공: 예고 안이면 가까운 바깥으로 걷고, 아니면 곁에서 때리거나 둘레를 돈다.
func _play(t: float, side: float) -> void:
	_cmd = PlayerCmd.new()
	_want(t, side)
	_hand.drive(_habit.want(w, _cmd, 1.0 / 30.0), 1.0 / 30.0)


func _want(t: float, side: float) -> void:
	if t < 1.0 or bool(int(str(_a["stand"]))):
		return
	var p := w.player.pos
	var to := e.pos - p
	var away := Vector2.ZERO
	for pd: Dictionary in w._enemy_pending:
		if not pd.has("seen"):
			pd["seen"] = t
		if t - float(pd["seen"]) >= 0.2 and World.order_hits(pd["o"], p, w.player.radius + 0.2):   # 예고를 0.2초 뒤에 알아챈다
			var best := INF
			for r: float in [1.0, 2.0, 3.0, 4.0, 5.0]:
				for k in 16:
					var q := p + Vector2.from_angle(TAU * k / 16.0) * r
					if not w.nav.walkable(q) or not w.nav.line_clear(p, q):
						continue
					var bad := false
					for o2: Dictionary in w._enemy_pending:
						bad = bad or World.order_hits(o2["o"], q, w.player.radius + 0.2)
					if not bad and r + q.distance_to(e.pos) * 0.05 < best:
						best = r + q.distance_to(e.pos) * 0.05
						away = q
			break
	if away != Vector2.ZERO:
		_go(away)
		if away.distance_to(p) > 2.0 and w.player.dash_stock() > 0:
			_cmd.presses[&"dash"] = true
	elif to.length() > e.radius + 1.7:
		_go(e.pos - to.normalized().rotated(0.5 * side) * (e.radius + 1.2))
	else:
		_cmd.cursor = e.pos
		_cmd.attack_held = true
		_cmd.target_id = e.id
		for k: StringName in Player.SKILL_KEYS:
			if not _a.has("tour") and t - _skill_t >= float(_a["rest"]) and w.player._skill_ready(k):
				_cmd.presses[k] = true
				_skill_t = t
				break


func _go(q: Vector2) -> void:
	_cmd.cursor = q
	_cmd.move_held = true


func _frame() -> void:
	w.player.iframe_t = 99999.0   # 구르거나 일어나면 무적 시간이 새로 적혀, 찍는 도중 쓰러져 화면이 어두워졌다
	w.player.hp = w.player.hp_max
	var take := _n % int(str(_a["every"])) == 0 and not _a.has("mute")   # --mute=1: 그림 없이 기술만 다 써 본다. 화면 처리가 도중에 끊기는 기술을 찾는다(g1.3.966)
	root.disable_3d = not take   # 찍지 않는 장면은 3D를 그리지 않는다(소프트웨어 그리기)
	await process_frame
	if take and _a.has("cost"):   # --cost=1: 그림을 남기지 않고 그리기 횟수와 그리는 시간을 잰다. --cost=bare = BodyFx를 숨기고
		_cost()
	elif take:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("%05d.jpg" % _n), 0.88)
	_n += 1
	if _n % 30 == 1:
		print("장 ", _n, " ", Time.get_ticks_msec(), " 상태 ", e.state, " ", e.move.get("id", "") if e.state == Enemy.State.MOVE else "")


## 장마다 그리기 호출 · 삼각형 · 앞 장에서 지난 시간(소프트웨어 그리기라 시간은 숨긴 판과의 비율만 본다).
func _cost() -> void:
	var fx := (w.get_meta("view") as WorldView).body_fx if w.has_meta("view") else null
	if fx == null:
		for n in root.find_children("*", "", true, false):
			if n is BodyFx:
				fx = n
				w.set_meta("view", fx.get_parent())
				break
	fx.visible = str(_a["cost"]) != "bare"
	var now := Time.get_ticks_usec()
	print("COST %d %d %d %d" % [_n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), now - _cost_t])
	_cost_t = now
