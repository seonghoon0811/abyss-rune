extends SceneTree
## 적 규칙 비교 봇(g1.3.216~218): 들판 한 구역(무너진 성벽)만 사냥하며 순번 → 다가오는 박자 → 준비 동작 → 빛 끊기 → 타오름을 하나씩 더한 경우를 잰다.
## 피하지 않는 봇이라 「가장 서툰 사람」에 가깝다. 구역 적과 같은 레벨에서 시작하고, 다 쓰러뜨리거나 시간이 다 되면 끝난다.
##   godot --headless --path game -s res://tests/foe_bot.gd -- --seeds=20 --minutes=6 [--cases=off,turns,break,all] [--class=berserker] [--scene=start] [--stand]

const Hand := preload("res://tests/human_hand.gd")
const CASES := ["off", "turns", "pace", "windup", "break", "all"]
var _seeds := 20
var _minutes := 6.0
var _cases: Array = CASES.duplicate()
var _cls := "berserker"
var _sets: Array[String] = []
var _scene := "wall"     ## wall = 무너진 성벽(구역 적과 같은 레벨) · start = 새 캐릭터(레벨 1)가 야영지를 나섬
var _stand := false      ## 처음 맞은 뒤 가만히 서 있는다(몇 초 버티나)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			_seeds = a.substr(8).to_int()
		elif a.begins_with("--minutes="):
			_minutes = a.substr(10).to_float()
		elif a.begins_with("--cases="):
			_cases.assign(a.substr(8).split(","))
		elif a.begins_with("--class="):
			_cls = a.substr(8)
		elif a.begins_with("--scene="):
			_scene = a.substr(8)
		elif a == "--stand":
			_stand = true
		elif a.begins_with("--set="):
			_sets.append(a.substr(6))
	Growth.open_all_default = false
	var base := GameData.load_default()
	print("경우  판 쓰러짐 남은적 처치 분 분당처치 가장아픈1초% 화면밖맞음 끊기 끊기피해% 타오름분 부른무리 이긴무리 칸µs(보통/큰무리) 함께산적")
	for c: String in _cases:
		var bal := base.balance.duplicate(true)
		if c == "off":
			bal["turns"]["zones"] = {}
		if c != "all" or _scene == "start":
			bal["kindle"]["zones"] = {}
		else:
			bal["kindle"]["zones"] = {"field_01": ["z3"]}
		if c == "turns":   # 순번과 화면 밖 막기만
			bal["turns"]["notice"] = 0.0
		for t: Dictionary in bal["turns"]["tiers"]:
			if c == "turns":
				t.merge({"gap": 0.0, "settle": 0.0, "aggro_max": 60.0, "run_k": 1.0, "run_max": 20.0}, true)
			if c in ["turns", "pace"]:
				t["windup_k"] = 1.0
		bal["turns"]["break_on"] = c in ["break", "all"]
		for st in _sets:
			var kv := st.split("=")
			var path := kv[0].split(".")
			var node: Dictionary = bal
			for i in path.size() - 1:
				node = node[path[i]]
			node[path[path.size() - 1]] = kv[1].to_float()
		var data := GameData.from_dicts(bal, base.input)
		for m: String in bal["world"]["maps"]:
			data.map(m)
		var runs: Array = []
		for s in _seeds:
			runs.append(_run(data, 3000 + s))
		_report(c, runs)
	quit()


func _run(data: GameData, seed_value: int) -> Dictionary:
	var w := World.new(data, seed_value, "field_01")
	w.set_class(_cls)
	var pl := w.player
	var pool: Array[Enemy] = []
	var lv := 0
	for e in w.enemies:
		if _scene == "start" or str(w._pack_zone.get(e.pack, "")) == "z3":
			pool.append(e)
			lv += e.level
	lv = 1 if _scene == "start" else roundi(float(lv) / maxf(pool.size(), 1.0))
	while pl.level < lv:
		w.gain_xp(pl.growth.xp_need(pl.level))
	_spend(pl)
	pl.hp = pl.hp_max
	var gate := w.nav.nearest_walkable(Vector2(81, -53), 6.0)
	if _scene == "start":
		gate = pl.pos
	pl.place(gate)
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var r := {"down": 0, "off": 0, "worst": 0.0, "first": -1.0, "us": 0.0, "hurt": -1.0, "live": -1.0, "us_n": 0, "us_h": 0.0, "us_hn": 0, "most": 0}
	var recent: Array = []
	var ticks := int(_minutes * 60.0 / w.dt)
	for i in ticks:
		_spend(pl)
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.target_id = -1
		cmd.move_held = false
		if pl.act != Player.Act.DOWN:
			if pl.hp < pl.hp_max * 0.4 and pl.flask_charges > 0:
				cmd.presses[&"flask"] = true
			var e := _pick(w, pool)
			if e == null and w.kindle.phase == Kindle.Phase.CALM:
				break
			if _stand and r["hurt"] >= 0.0:
				cmd.presses.clear()
				pl.stop()
				e = null
			if e != null:
				cmd.cursor = e.pos
				var seen := w.nav.line_clear(pl.pos, e.pos)   # 담 너머면 쏘지 않고 돌아간다
				cmd.move_held = not seen
				cmd.move_pressed = not seen and not pl.has_target
			if e != null and not cmd.move_held:
				cmd.target_id = e.id
				cmd.attack_held = true
				cmd.attack_pressed = pl.attack_target != e.id
				if pl.pos.distance_to(e.pos) < 6.0:
					for k: StringName in Player.SKILL_KEYS:
						if pl._skill_ready(k):
							cmd.presses[k] = true
							break
		var t0 := Time.get_ticks_usec()
		w.step(hand.act(w, cmd))
		var us := Time.get_ticks_usec() - t0
		var horde := w.kindle.phase == Kindle.Phase.HORDE
		r["us_h" if horde else "us"] += us
		r["us_hn" if horde else "us_n"] += 1
		if _stand and r["down"] > 0:
			break
		if horde and i % 30 == 0:
			var n := 0
			for e in w.enemies:
				if e.called and e.state != Enemy.State.DEAD:
					n += 1
			r["most"] = maxi(r["most"], n)
		for ev in w.events.drain():
			match ev["kind"]:
				&"player_hurt":
					recent.append([w.time, float(ev["dmg"])])
					if r["hurt"] < 0.0:
						r["hurt"] = w.time
					if not w.turns.on_screen(ev["from"], pl.pos):
						r["off"] += 1
				&"player_down":
					r["down"] += 1
					if r["live"] < 0.0:
						r["live"] = w.time - float(r["hurt"])
				&"horde_hush":
					if r["first"] < 0.0:
						r["first"] = w.time / 60.0
				&"player_revived":
					pl.place(gate)
		while not recent.is_empty() and w.time - float(recent[0][0]) > 1.0:
			recent.pop_front()
		var sum := 0.0
		for h: Array in recent:
			sum += float(h[1])
		r["worst"] = maxf(r["worst"], sum / pl.hp_max * 100.0)
	r["min"] = w.time / 60.0
	r["left"] = pool.filter(func(e: Enemy) -> bool: return e.alive and e.state != Enemy.State.DEAD).size()
	r["kills"] = w.kills
	r["breaks"] = w.turns.breaks
	r["called"] = w.kindle.hordes_called
	r["won"] = w.kindle.hordes_won
	var all := 0.0
	for k: String in w.dmg_by:
		all += float(w.dmg_by[k])
	r["bk"] = float(w.dmg_by.get("break", 0.0)) / maxf(all, 1.0) * 100.0
	r["lv"] = lv
	return r


func _pick(w: World, pool: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in w.enemies:
		if not e.targetable() or not (e.called or e in pool or e.pos.distance_to(w.player.pos) < 6.0):
			continue
		var d := e.pos.distance_squared_to(w.player.pos)
		if d < bd:
			bd = d
			best = e
	return best


func _spend(pl: Player) -> void:
	var g := pl.growth
	if g.open_all or g.train_pts() <= 0:
		return
	for k: StringName in Player.SKILL_KEYS:
		if pl.skills.has(k) and g.learn(k, pl.skills[k]):
			return
	for k: StringName in Player.SKILL_KEYS:
		if g.rank_up(k):
			return


func _m(runs: Array, k: String, skip_neg := false) -> float:
	var t := 0.0
	var n := 0
	for r: Dictionary in runs:
		if skip_neg and float(r[k]) < 0.0:
			continue
		t += float(r[k])
		n += 1
	return t / maxf(n, 1.0)


func _report(c: String, runs: Array) -> void:
	var worst: Array = runs.map(func(r: Dictionary) -> float: return r["worst"])
	worst.sort()
	print("%s  %d  %.2f  %.1f  %.1f  %.2f  %.1f  %.0f(가운데)/%.0f(끝)  %.2f  %.1f  %.1f  %.2f  %.2f  %.2f  %.0f/%.0f  %.1f  레벨%d  버틴초%.1f(쓰러진 판만)" % [c, runs.size(), _m(runs, "down"), _m(runs, "left"),
		_m(runs, "kills"), _m(runs, "min"), _m(runs, "kills") / maxf(_m(runs, "min"), 0.01), worst[worst.size() / 2], worst[-1], _m(runs, "off"),
		_m(runs, "breaks"), _m(runs, "bk"), _m(runs, "first", true), _m(runs, "called"), _m(runs, "won"),
		_m(runs, "us") / maxf(_m(runs, "us_n"), 1.0), _m(runs, "us_h") / maxf(_m(runs, "us_hn"), 1.0), _m(runs, "most"), runs[0]["lv"], _m(runs, "live", true)])
