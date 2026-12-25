extends SceneTree
## 보스·네임드 싸움 길이 측정 봇(g1.3.230). 성훈 님 12-22 「너무 짧은 타임이면 그것마저도 싱거울 수 있어」 → 목표 시간을 숫자로 잰다.
## 사람처럼: 예고를 --react초 늦게 알아채고(여기에 마우스를 옮겨 누르는 시간이 더해진다) 걸어서(늦으면 대시로) 피한다 · 등 뒤로 돌아가 때린다 · 기술은 준비되면 쓴다 ·
## 생명이 반 아래면 물약 · 교대 룬이 켜지면 --relay=1일 때 가서 선다. 쓰러지면 세고 다시 채워 싸움을 잇는다(길이를 재는 것이 목적).
##   godot --headless --path game -s res://tests/boss_bot.gd -- --foe=gatebearer [--lv=0(적 레벨)] [--class=berserker] [--seeds=4]
##        [--react=0.2] [--hand=0(옛 봇 입력)] [--relay=1] [--dodge=1] [--map=dungeon_01_f2] [--log(기술 차례)] [--set=spawn.boss_hp=5]
##        [--gear=1(그 레벨에 권하는 차림, balance_arena와 같음)]  [--tree=str=9:aa(패시브 나무, --gear=1일 때)] [--die=1(쓰러지면 진 것으로 끝)] [--walk=1(대시 안 함)] [--lamps=0(켠 등불)]
##        [--slow=1(보스 생명 배 — 사람은 봇보다 느려 2로 봄)] [--sk=4(기술을 쓰는 거리, 길잡이는 10으로 재야 멀리서도 기술을 쓴다)] [--wall=0(가운데에서 이만큼 벗어나지 못함, 보스 방 벽)]
## 숨등(g1.3.277): ward = 등불막이 대신 받은 피해(최대 생명 배). 생명 반 아래이고 한 번 부을 빛이 있으면 붓는다. pour = 부은 수, heal = 채운 생명(최대 생명 배), low = 가장 낮던 생명.
## 결과: 초 · 단계마다 든 초 · 맞은 수 · 쓰러진 수 · 담에 박힌 수 · 교대한 수 · 무릎 꿇은 수.

const Hand := preload("res://tests/human_hand.gd")
const Habit := preload("res://tests/human_habit.gd")
const Arena := preload("res://tests/balance_arena.gd")
const Lair := preload("res://tests/open_lair.gd")
const LIMIT := 600.0

var _foe := "gatebearer"
var _map := ""
var _lv := 0
var _cls := "berserker"
var _seeds := 4
var _react := 0.2   # 알아채는 시간. 여기에 손이 움직이는 시간(약 0.2초)이 더해진다(tests/human_hand.gd)
var _relay := true
var _dodge := true
var _log := false
var _gear := false
var _low := false   # --gear=low: 가장 흔한 등급을 고르지 않고 끼움(대충 끼운 사람)
var _die := false
var _walk := false
var _lamps := 0
var _slow := 1.0
var _wall := 0.0
var _sk := 4.0
var _sets: PackedStringArray = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"foe": _foe = v
			"map": _map = v
			"lv": _lv = v.to_int()
			"class": _cls = v
			"seeds": _seeds = v.to_int()
			"react": _react = v.to_float()
			"relay": _relay = v != "0"
			"dodge": _dodge = v != "0"
			"log": _log = true
			"gear":
				_gear = v != "0"
				_low = v == "low"
			"die": _die = v != "0"
			"tree": Arena.tree_text = v
			"walk": _walk = v != "0"
			"slow": _slow = v.to_float()
			"wall": _wall = v.to_float()
			"sk": _sk = v.to_float()
			"lamps": _lamps = v.to_int()
			"set": _sets.append(v)
	var base := GameData.load_default()
	var bal := base.balance.duplicate(true)
	for st in _sets:
		Arena._set_path(bal, st)
	World.spawn_default = false
	Growth.open_all_default = false
	var runs: Array = []
	for s in _seeds:
		var r := _run(bal, base.input, 100 + s)
		runs.append(r)
		print(JSON.stringify(r))
	var sum := 0.0
	for r: Dictionary in runs:
		sum += float(r["sec"])
	print(JSON.stringify({"foe": _foe, "class": _cls, "avg_sec": snappedf(sum / maxf(runs.size(), 1.0), 0.1), "runs": runs.size()}))
	quit()


func _run(bal: Dictionary, input: Dictionary, seed_value: int) -> Dictionary:
	var data := GameData.from_dicts(bal.duplicate(true), input)
	data.class_id = _cls
	var nd: Dictionary = data.section("named")
	var named: bool = (nd["foes"] as Dictionary).has(_foe)
	var w := World.new(data, seed_value, "test_open" if named else ("bulwark_top" if _foe == "gatebearer" else "test_open"))
	var pl := w.player
	var g := pl.growth
	var e: Enemy
	var lv := _lv
	if named:
		var foe: Dictionary = nd["foes"][_foe]
		e = w.add_enemy(str(foe["kind"]), pl.pos + Vector2(8, 0))
		e.apply_named(_foe, foe, nd["tiers"][str(foe["tier"])])
	elif _map != "":   # 진짜 보스 방(지키는 문·막힌 것까지 그대로)
		World.spawn_default = true
		w = World.new(data, seed_value, _map)
		World.spawn_default = false
		if _map == "monastery_01":   # 오르엔은 불씨를 얻은 뒤에야 뜰에 선다
			w.set_flag("abbey_ember")
		Lair.ready(w, _foe)
		pl = w.player
		g = pl.growth
		for x in w.enemies:
			if x.rank == "boss":
				e = x
		var out_dir := (e.pos - e.manner.post).normalized() if e.manner != null and e.manner.post != Vector2.INF else Vector2.RIGHT
		pl.place(e.pos + out_dir * 7.0)
	else:
		e = w.add_enemy(_foe, Vector2.ZERO if _foe == "gatebearer" else pl.pos + Vector2(8, 0))
		e.apply_rank("boss", data.section("spawn"), "")
	if lv <= 0:
		lv = 8
	if _map != "":   # 지도가 이미 레벨을 매겼다(여기서 또 매기면 생명이 두 번 곱해진다 — g1.3.244까지 그랬다). 주인공은 그 지도의 레벨
		lv = _lv if _lv > 0 else w.map_lv_range(_map).y
	else:
		e.set_level(lv, pow(float(g.cfg["enemy_hp_lv"]), lv - 1), pow(float(g.cfg["enemy_dmg_lv"]), lv - 1) * Enemy.boss_early(lv, data.section("spawn")))
	if _map == "":
		w.give_moves(e)
	e.hp_max *= _slow
	e.hp = e.hp_max
	if named:   # 시험 평지의 출구를 밟으면 지도가 다시 열려 적과 떨어진다(600초 멈춤)
		w.map.markers.clear()
	var ring := (pl.pos + e.pos) * 0.5
	pl.set_level(lv, 0.0)
	g.flags["sera_gift"] = true
	for k: Variant in data.section("auto").keys():
		if not str(k).begins_with("_") and g.runes.size() < g.vessel_slots():
			g.give_rune(Growth.rune_id(pl.class_id, str(k)))
	if _gear:
		Arena.dress(w, lv, true, 3 if _low else 6, _low, seed_value)
	else:
		_spend(pl)
	pl.refresh_stats(true)
	pl.set_lamps(_lamps)
	pl.light = pl.light_cap
	var sip := float(bal["flask"]["sip"])
	e.wake()
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var habit := Habit.new(seed_value, 1.3 if _cls == "berserker" else 7.0)   # 치다가 옆으로 옮기는 버릇(--habit=0이면 끔)
	var out := {"seed": seed_value, "sec": LIMIT, "phases": [], "hurt": 0, "lost": 0.0, "down": 0, "wedge": 0, "relay": 0, "groggy": 0, "pour": 0, "heal": 0.0, "ward": 0.0, "low": 1.0, "won": false, "moves": {}}
	var t0 := -1.0
	var ph_t := 0.0
	var go := Vector2.INF
	var go_t := 0.0
	var lit := false
	var last_n := -1
	while w.time < LIMIT:
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.move_held = false
		cmd.target_id = -1
		var danger := 99.0
		if _dodge:
			for pd: Dictionary in w._enemy_pending:
				var o: Dictionary = pd["o"]
				if not o.has("seen"):
					o["seen"] = w.time
				if w.time - float(o["seen"]) >= _react and World.order_hits(o, pl.pos, pl.radius + 0.15):
					danger = minf(danger, float(pd["left"]))
		if danger < 99.0:
			go = _safe(w, pl, e)
			go_t = 0.25
		elif lit and _relay and pl.pos.distance_to(w.rules.relay) > 0.5 and not _hot(w, w.rules.relay):
			go = w.rules.relay
			go_t = 0.05
		if danger >= 99.0 and go_t <= 0.0 and w.map.dark and w.taint >= 0.5 and not w.in_light(pl.pos):
			var lit_at := _to_light(w, pl, e)   # 잠식 경고가 뜨면 사람처럼 가까운 빛으로 들어간다
			if lit_at != Vector2.INF:
				go = lit_at
				go_t = 0.6
		if pl.hp < pl.hp_max * 0.5 and pl.light >= sip:
			cmd.presses[&"flask"] = true
		go_t -= w.dt
		if go_t > 0.0 and go != Vector2.INF and pl.pos.distance_to(go) > 0.2:
			cmd.cursor = go
			cmd.move_held = true
			cmd.move_pressed = true
			if danger < 99.0 and not _walk and pl.pos.distance_to(go) > danger * 4.6:
				cmd.presses[&"dash"] = true
		elif lit and _relay and pl.pos.distance_to(w.rules.relay) <= 0.7:
			pass
		elif e.guard.is_empty() or e.daze_why != "" or not e.blocks((e.pos - pl.pos).normalized()):
			_hit(w, pl, e, cmd)
		else:
			# 앞이 막혔다: 등 뒤로 돌아간다
			var back := e.pos - Vector2.from_angle(e.facing) * (e.radius + 1.3)
			var d := pl.pos - e.pos
			var side := signf(angle_difference(d.angle(), (back - e.pos).angle()))
			var via := e.pos + d.normalized().rotated(side * 0.6) * (e.radius + 1.5)
			cmd.cursor = back if pl.pos.distance_to(back) < 1.6 else via
			cmd.move_held = true
			cmd.move_pressed = true
			if _hot(w, cmd.cursor):
				_hit(w, pl, e, cmd)
		var hp0 := pl.hp
		var wd0 := pl.ward
		var pn := pl.pour_n
		w.step(hand.act(w, habit.want(w, cmd)))
		if _wall > 0.0:
			pl.pos = ring + (pl.pos - ring).limit_length(_wall)
			e.pos = ring + (e.pos - ring).limit_length(_wall)
		if pl.ward < wd0:
			out["ward"] = float(out["ward"]) + (wd0 - pl.ward) / pl.hp_max
		out["pour"] = int(out["pour"]) + pl.pour_n - pn
		if pl.hp > hp0:
			out["heal"] = float(out["heal"]) + (pl.hp - hp0) / pl.hp_max
		out["low"] = minf(float(out["low"]), pl.hp / pl.hp_max)
		if pl.hp < hp0 - 0.01:
			out["hurt"] = int(out["hurt"]) + 1
			out["lost"] = float(out["lost"]) + (hp0 - pl.hp) / pl.hp_max
		if pl.act == Player.Act.DOWN:
			out["down"] = int(out["down"]) + 1
			if _die:
				out["sec"] = snappedf(w.time - maxf(t0, 0.0), 0.1)
				out["left"] = snappedf(e.hp / e.hp_max, 0.01)
				break
			pl.act = Player.Act.FREE
			pl.hp = pl.hp_max
			pl.refill_flask()
		if e.state == Enemy.State.MOVE and e.move_n != last_n:
			last_n = e.move_n
			var mid := str(e.move["id"])
			if _log:
				print("  %6.1f %d단계 %s" % [w.time, e.phase, mid])
			out["moves"][mid] = int((out["moves"] as Dictionary).get(mid, 0)) + 1
		if _log and int(w.time) % 4 == 0 and int(w.time) != int(w.time - w.dt):
			print("  %6.1f 생명 %.0f%% %s %s 사이 %.1f · 나 %s %s %s" % [w.time, 100.0 * e.hp / e.hp_max, Enemy.State.keys()[e.state],
				("%s%s 사람과 문 %.1f" % [e.manner.act, " 돌아섬" if e.manner.away else "", pl.pos.distance_to(e.manner.post)]) if e.manner != null else "",
				pl.pos.distance_to(e.pos), w.map.id, pl.pos, Player.Act.keys()[pl.act]])
		for ev in w.events.drain():
			match ev["kind"]:
				&"hit":
					if t0 < 0.0:
						t0 = w.time
						ph_t = t0
				&"player_hurt":   # 무엇에 맞았나(바닥에 남은 것 = ground)
					var by: Dictionary = out.get_or_add("by", {})
					var what := "%s %s" % [ev.get("how", ""), ev.get("move", "")]
					by[what] = int(by.get(what, 0)) + 1
				&"boss_phase":
					(out["phases"] as Array).append(snappedf(w.time - ph_t, 0.1))
					ph_t = w.time
				&"debt_line":   # 가르드의 빚 장부: 어떻게 바뀌었나마다 몇 번, 가장 많이 적힌 줄
					var debt: Dictionary = out.get_or_add("debt", {"top": 0})
					debt[ev["how"]] = int(debt.get(ev["how"], 0)) + 1
					debt["top"] = maxi(int(debt["top"]), int(ev["n"]))
				&"relay_lit":
					lit = true
				&"relay_bell":
					lit = false
					if bool(ev["took"]):
						out["relay"] = int(out["relay"]) + 1
				&"boss_groggy":
					if _log:
						print("  %6.1f 열림 %s %.1f초" % [w.time, ev.get("why", ""), float(ev["time"])])
					if str(ev.get("why", "")) == "wedge":
						out["wedge"] = int(out["wedge"]) + 1
					elif str(ev.get("why", "")) == "":
						out["groggy"] = int(out["groggy"]) + 1
		if e.state == Enemy.State.DEAD:
			(out["phases"] as Array).append(snappedf(w.time - ph_t, 0.1))
			out["won"] = true
			out["sec"] = snappedf(w.time - maxf(t0, 0.0), 0.1)
			break
	out["heal"] = snappedf(float(out["heal"]), 0.01)
	out["ward"] = snappedf(float(out["ward"]), 0.01)
	out["low"] = snappedf(float(out["low"]), 0.01)
	out["lost"] = snappedf(float(out["lost"]), 0.01)
	out["hp"] = roundi(e.hp_max)
	out["click"] = snappedf(hand.clicks / hand.secs, 0.1) if hand.on else 0.0   # 1초에 마우스 누름 · 키 누름
	out["key"] = snappedf(hand.keys / hand.secs, 0.1) if hand.on else 0.0
	return out


## 걸어서 갈 수 있는 가장 가까운 빛(없으면 INF).
func _to_light(w: World, pl: Player, e: Enemy) -> Vector2:
	for r: float in [2.0, 4.0, 6.0, 8.0, 11.0]:
		for k in 16:
			var q := pl.pos + Vector2.from_angle(TAU * k / 16.0) * r
			if w.in_light(q) and w.nav.walkable(q) and w.nav.line_clear(pl.pos, q) and not _hot(w, q) and q.distance_to(e.pos) > e.radius + 2.0:
				return q
	return Vector2.INF


func _hit(w: World, pl: Player, e: Enemy, cmd: PlayerCmd) -> void:
	cmd.cursor = e.pos
	cmd.target_id = e.id
	cmd.attack_held = true
	cmd.attack_pressed = pl.attack_target != e.id
	if pl.pos.distance_to(e.pos) < _sk + e.radius:
		for k: StringName in Player.SKILL_KEYS:
			if pl._skill_ready(k):
				cmd.presses[k] = true
				break


func _hot(w: World, p: Vector2) -> bool:
	for pd: Dictionary in w._enemy_pending:
		if World.order_hits(pd["o"], p, w.player.radius + 0.15):
			return true
	return false


## 예고 밖 가장 가까운 자리(같은 거리면 적 등 쪽).
func _safe(w: World, pl: Player, e: Enemy) -> Vector2:
	var best := Vector2.INF
	var bs := INF
	for ri in 14:
		var r := 0.6 + ri * 0.6
		for a in 20:
			var p := pl.pos + Vector2.from_angle(TAU * a / 20.0) * r
			if not w.nav.walkable(p) or _hot(w, p) or p.distance_to(e.pos) < e.radius + pl.radius + 0.2:
				continue
			var s := r + p.distance_to(e.pos) * 0.12
			if s < bs:
				bs = s
				best = p
		if best != Vector2.INF and r > bs:
			break
	return best


func _spend(pl: Player) -> void:
	var g := pl.growth
	for i in 60:
		if g.train_pts() <= 0:
			return
		var did := false
		for k: StringName in Player.SKILL_KEYS:
			if pl.skills.has(k) and g.learn(k, pl.skills[k]):
				did = true
				break
		if not did:
			for k: StringName in Player.SKILL_KEYS:
				if g.rank_up(k):
					did = true
					break
		if not did:
			return
