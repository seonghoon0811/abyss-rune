extends SceneTree
## 한 지도의 적을 모두 잡는 데 걸리는 시간(12-24). 시트 06 구역_적구성의 셈(수도원 32분, 보루 39분)이 맞는지 실제로 싸워 재려고 만들었다.
## 가장 가까운 적부터 찾아가 잡고, 예고가 뜨면 물러나고, 생명이 반 아래면 숨등을 붓는다. 입력은 사람 손(human_hand)과 버릇(human_habit)을 거친다.
##   godot --headless --path game -s res://tests/clear_bot.gd -- --map=monastery_01 [--lv=0(지도 가운데 레벨)] [--class=berserker] [--seed=1] [--limit=60(분)] [--flag=이름]
## 결과: 모두 잡은 분 · 그 가운데 걷기만 한 분 · 잡은 수/서 있던 수 · 쓰러진 수 · 닿지 못해 넘어간 수 · 구역마다 든 분.

const Hand := preload("res://tests/human_hand.gd")
const Habit := preload("res://tests/human_habit.gd")
const Arena := preload("res://tests/balance_arena.gd")
const REACT := 0.2


func _initialize() -> void:
	var arg := {"map": "monastery_01", "lv": "0", "class": "berserker", "seed": "1", "limit": "60", "flag": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			arg[kv[0]] = kv[1]
	World.spawn_default = true
	Growth.open_all_default = false
	print("CLEAR ", JSON.stringify(_run(arg)))
	quit()


func _run(arg: Dictionary) -> Dictionary:
	var map_id := str(arg["map"])
	var cls := str(arg["class"])
	var sd := str(arg["seed"]).to_int()
	var data := GameData.load_default()
	data.class_id = cls
	var w := World.new(data, sd, map_id)
	if str(arg["flag"]) != "":
		w.set_flag(str(arg["flag"]))
	var pl := w.player
	var span := w.map_lv_range(map_id)
	var lv := str(arg["lv"]).to_int() if arg["lv"] != "0" else roundi((span.x + span.y) * 0.5)
	pl.set_level(lv, 0.0)
	Arena.dress(w, lv, true, 6, false, sd)
	pl.refresh_stats(true)
	pl.light = pl.light_cap
	var sip := float(data.balance["flask"]["sip"])
	var reach := 1.3 if cls == "berserker" else 7.0
	var hand := Hand.new(sd)
	var habit := Habit.new(sd, reach)
	var cmd := PlayerCmd.new()
	var total := _alive(w).size()
	var limit := str(arg["limit"]).to_float() * 60.0
	var zones := {}
	var skip := {}
	var foe := -1
	var pick_t := 0.0
	var near := INF
	var road := INF
	var stuck := 0.0
	var walk := 0.0
	var down := 0
	var path := PackedVector2Array()
	var go := Vector2.INF
	var go_t := 0.0
	var said := 0.0
	while w.time < limit:
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.move_held = false
		cmd.target_id = -1
		pick_t -= w.dt
		var e: Enemy = w.enemy_by_id(foe) if foe >= 0 else null
		if e == null or e.hp <= 0.0 or pick_t <= 0.0:
			var was := foe
			var near_by := _next(w, pl, skip)
			if near_by == null:
				break
			# 노리던 적이 있으면 눈앞(12m)에 다른 적이 보일 때만 바꾼다. 거리만 보고 고르면 담 너머 둘 사이를 오가며 제자리에 섰다
			if e == null or e.hp <= 0.0 or skip.has(foe) or (near_by.pos.distance_to(pl.pos) < 12.0 and w.nav.line_clear(pl.pos, near_by.pos)):
				e = near_by
			foe = e.id
			pick_t = 0.5
			if foe != was:
				near = INF
				road = INF
				stuck = 0.0
			path = w.nav.find_path(pl.pos, e.pos)
		var d := pl.pos.distance_to(e.pos)
		var left := w.nav.path_length(pl.pos, e.pos) if pick_t == 0.5 else INF   # 돌아가는 길도 가까워지는 것으로 친다
		if left < road - 0.5:
			road = left
			stuck = 0.0
		if d < near - 0.5 or d < reach + 4.0:
			near = minf(near, d)
			stuck = 0.0
		stuck += w.dt
		if stuck > 45.0:   # 45초 동안 가까워지지 못하면 못 가는 곳으로 적고 넘어간다
			skip[foe] = e.pos
			print("  못 감: 나 %s → 적 %s 길 %d마디 %s" % [pl.pos, e.pos, path.size(), path.slice(0, 3)])
			foe = -1
			continue
		var danger := 99.0
		for pd: Dictionary in w._enemy_pending:
			var o: Dictionary = pd["o"]
			if not o.has("seen"):
				o["seen"] = w.time
			if w.time - float(o["seen"]) >= REACT and World.order_hits(o, pl.pos, pl.radius + 0.15):
				danger = minf(danger, float(pd["left"]))
		if danger < 99.0:
			go = _safe(w, pl)
			go_t = 0.25
		go_t -= w.dt
		if pl.hp < pl.hp_max * 0.5 and pl.light >= sip:
			cmd.presses[&"flask"] = true
		if go_t > 0.0 and go != Vector2.INF and pl.pos.distance_to(go) > 0.2:
			_step_to(cmd, go)
			if danger < 99.0 and pl.pos.distance_to(go) > danger * 4.6:
				cmd.presses[&"dash"] = true
		elif d > reach + 7.0 or not w.nav.line_clear(pl.pos, e.pos):
			while path.size() > 1 and pl.pos.distance_to(path[0]) < 1.5:
				path.remove_at(0)
			_step_to(cmd, path[0] if not path.is_empty() else e.pos)
			walk += w.dt
		else:
			cmd.cursor = e.pos
			cmd.target_id = e.id
			cmd.attack_held = true
			cmd.attack_pressed = pl.attack_target != e.id
			if d < reach + e.radius + 3.0:
				for k: StringName in Player.SKILL_KEYS:
					if pl._skill_ready(k):
						cmd.presses[k] = true
						break
		w.step(hand.act(w, habit.want(w, cmd)))
		w.events.drain()
		var z := str(w.map.zone_at(pl.pos).get("name", "사이 길"))
		zones[z] = float(zones.get(z, 0.0)) + w.dt / 60.0
		if pl.act == Player.Act.DOWN:   # 쓰러지면 세고 다시 채워 잇는다(길이를 재는 것이 목적)
			down += 1
			pl.act = Player.Act.FREE
			pl.hp = pl.hp_max
			pl.refill_flask()
		if w.time - said > 180.0:
			said = w.time
			print("  %.0f분: 남은 적 %d · 쓰러짐 %d" % [w.time / 60.0, _alive(w).size(), down])
	for z: String in zones:
		zones[z] = snappedf(zones[z], 0.1)
	return {"map": map_id, "class": cls, "lv": lv, "min": snappedf(w.time / 60.0, 0.1), "walk_min": snappedf(walk / 60.0, 0.1), "kills": w.kills, "stood": total, "down": down, "left": _alive(w).size(), "unreached": skip.values(), "zones": zones}


func _step_to(cmd: PlayerCmd, to: Vector2) -> void:
	cmd.cursor = to
	cmd.move_held = true
	cmd.move_pressed = true


func _alive(w: World) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in w.enemies:
		if e.hp > 0.0:
			out.append(e)
	return out


func _next(w: World, pl: Player, skip: Dictionary) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in _alive(w):
		if skip.has(e.id):
			continue
		var d := pl.pos.distance_to(e.pos) * (1.0 if w.nav.line_clear(pl.pos, e.pos) else 1.6)
		if d < bd:
			bd = d
			best = e
	return best


## 예고 밖 가장 가까운 자리.
func _safe(w: World, pl: Player) -> Vector2:
	for ri in 14:
		for a in 20:
			var p := pl.pos + Vector2.from_angle(TAU * a / 20.0) * (0.6 + ri * 0.6)
			if not w.nav.walkable(p):
				continue
			var hot := false
			for pd: Dictionary in w._enemy_pending:
				hot = hot or World.order_hits(pd["o"], p, pl.radius + 0.15)
			if not hot:
				return p
	return Vector2.INF
