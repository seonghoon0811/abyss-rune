extends SceneTree
## 성장 측정 봇(5단계 성장 v2 8-3 「G1용 측정 시험: 분당 경험치·등급별 처치 시간·시간당 사망」).
## g1.3.22x: --class=직업 · --map=지도 · --start=시작 레벨(그 레벨에서 그 지도의 분당 경험치) · 주운 장비는 5초마다 나은 것으로 갈아입음.
## 화면 없이 잿빛 들판에서 사냥한다: 가장 가까운 적에게 가서 평타 · 배운 기술(쿨이 돌면) · 생명 40% 밑이면 물약 ·
## 단련 점은 열리는 대로 배우고 남으면 Q→W→E→R→F 차례로 랭크 · 3레벨이 되면 야영지로 가서 세라의 첫 룬을 받는다.
##   godot --headless --path game -s res://tests/growth_bot.gd -- --minutes=20 --seeds=3 [--open-all] [--set=growth.enemy_hp_lv=1.0]
## 결과: 레벨에 닿은 시각 · 분당 경험치 · 순위별 처치 시간(첫 피해 → 쓰러짐) · 일반 적 한 마리에 든 평타 타수 ·
##       사망 수 · 자동 칸(그릇 룬) 피해 비율. 20판 미만 비율은 참고 수준(운영 규칙).

const Hand := preload("res://tests/human_hand.gd")
var _minutes := 20.0
var _seeds := 3
var _open_all := false
var _basic := false   ## --basic: 기술 없이 평타·물약만(처음 하는 사람 대역, g1.3.184)
var _class := ""      ## --class=berserker|hunter|mage (없으면 기본 직업)
var _no_flask := false   ## --no-flask: 물약도 안 마심(가장 서툰 사람)
var _seed0 := 2000    ## --seed0=N 첫 시드
var _map := "ash_01"
var _start := 1
var _sets: Array[String] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			_minutes = arg.substr(10).to_float()
		elif arg.begins_with("--seeds="):
			_seeds = arg.substr(8).to_int()
		elif arg == "--basic":
			_basic = true
		elif arg.begins_with("--class="):
			_class = arg.substr(8)
		elif arg == "--no-flask":
			_no_flask = true
		elif arg.begins_with("--seed0="):
			_seed0 = arg.substr(8).to_int()
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--start="):
			_start = arg.substr(8).to_int()
		elif arg == "--open-all":
			_open_all = true
		elif arg.begins_with("--set="):
			_sets.append(arg.substr(6))
	var base := GameData.load_default()
	var bal := base.balance.duplicate(true)
	for st in _sets:
		var kv := st.split("=")
		var path := kv[0].split(".")
		var node: Dictionary = bal
		for i in path.size() - 1:
			node = node[path[i]]
		node[path[path.size() - 1]] = kv[1].to_float()
	var data := GameData.from_dicts(bal, base.input)
	data.class_id = _class
	for m: String in bal["world"]["maps"]:
		data.map(m)
	Growth.open_all_default = _open_all
	var runs: Array = []
	for s in _seeds:
		runs.append(_run(data, _seed0 + s))
	print(JSON.stringify({"minutes": _minutes, "open_all": _open_all, "sets": _sets, "runs": runs, "sum": _sum(runs)}, "  "))
	quit()


func _run(data: GameData, seed_value: int) -> Dictionary:
	var w := World.new(data, seed_value, _map)
	if _class != "":
		w.set_class(_class)
	var pl := w.player
	var death_at: Array = []   # 쓰러진 [분, 레벨, 자리, 둘레 9m 적 수]
	if _start > 1:
		pl.set_level(_start, 0.0)
		pl.growth.flags["sera_gift"] = true
		pl.rebuild_skills()
		w.load_map(_map)   # 적 무리의 크기·순위는 들어설 때의 주인공 레벨을 따른다(g1.3.400: 이 줄이 없어 레벨 1의 작은 무리로 재고 있었음)
		pl.refresh_stats(true)
	var way := Vector2.INF   # 화면 안에서 다음에 누를 자리
	var way_t := 0.0
	var stuck_t := 0.0
	var stuck_id := -1
	var stuck_hp := 0.0
	var skip := {}
	var start_xp := _xp_total(pl)
	var foes0 := w.enemies.size()
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var ticks := int(_minutes * 60.0 / w.dt)
	var lv_at: Dictionary = {}
	var first_hit: Dictionary = {}     # 적 id → [첫 피해 시각, 순위, 레벨, 평타 수]
	var kill_t: Dictionary = {"normal": [], "elite": [], "named": [], "boss": []}
	var combo_hits: Array = []
	var deaths := 0
	var last_lv := _start
	var hurt := 0.0        # g1.3.184: 받은 피해(최대 생명 대비 합) · 가장 낮았던 생명 비율 · 물약 수(지적 12 「초반 몹이 너무 셈」)
	var low := 1.0
	var flasks := 0
	var drops := {}       # 등급 → 떨군 장비 수(g1.3.200 재료 수지)
	var stones := 0
	var salv := {}        # 떨군 장비를 모두 부쉈다면 받을 재료 합
	var scfg: Array = (Gear.craft_cfg(data.balance.get("gear", {})).get("salvage", []) as Array)
	var hp_lo := 1.0        # 가장 낮았던 생명 비율(쓰러짐 = 0)
	var hp_lost := 0.0      # 받은 피해 합(생명이 줄어든 만큼)
	var hp_prev := pl.hp
	var first_down := -1.0  # 처음 쓰러진 시각(초)
	var stuck_best := INF
	var per_min := []       # 분마다 처치 수 · 주인공이 움직인 거리(m) · 남은 적
	var kills0 := 0
	var walked := 0.0
	var at0 := pl.pos
	for i in ticks:
		walked += pl.pos.distance_to(at0)
		at0 = pl.pos
		if i > 0 and i % 3600 == 0:
			per_min.append([w.kills - kills0, roundi(walked), w.enemies.filter(func(x: Enemy) -> bool: return x.alive).size()])
			kills0 = w.kills
			walked = 0.0
		_spend(pl)
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.move_held = false
		cmd.target_id = -1
		var g := pl.growth
		if i % 300 == 0:
			g.auto_equip()
		if pl.act == Player.Act.DOWN:
			pass
		elif not g.open_all and g.level >= int(g.cfg.get("rune_gift_lv", 3)) and not g.flags.has("sera_gift") and _map == "ash_01":
			cmd.cursor = w.map.spawn   # 세라에게(야영지)
			cmd.move_held = true
			if pl.pos.distance_to(w.map.spawn) > 3.0 and not pl.has_target:
				cmd.move_pressed = true
		else:
			if pl.hp < pl.hp_max * 0.4 and pl.flask_charges > 0 and not _no_flask:
				cmd.presses[&"flask"] = true
				flasks += 1
			var e := _nearest(w, skip)
			# 다가가던 적을 놓지 않는다: 걷는 사이 「가장 가까운 적」이 둘을 오가면 벽 앞에서 왔다 갔다만 했다(g1.3.234)
			var was := w.enemy_by_id(stuck_id)
			if was != null and was.targetable() and not skip.has(stuck_id) and e != null and e.pos.distance_to(pl.pos) > 6.0:
				e = was
			if e != null:
				if e.id != stuck_id or e.hp < stuck_hp:
					stuck_id = e.id
					stuck_t = 0.0
					stuck_best = INF
				stuck_hp = e.hp
				# 큰 들판은 다음 무리까지 8초 넘게 걸린다: 가까워지는 동안은 막힌 것으로 세지 않는다
				var gap := pl.pos.distance_to(e.pos)
				if gap < stuck_best - 1.0:
					stuck_best = gap
					stuck_t = 0.0
				stuck_t += w.dt
				if stuck_t > 8.0:
					skip[e.id] = w.time + 40.0
				cmd.cursor = e.pos
				cmd.target_id = e.id
				cmd.attack_held = true
				if not pl.attack_target == e.id:
					cmd.attack_pressed = true
				if pl.pos.distance_to(e.pos) > 10.0:   # 화면 밖 적은 누를 수 없다: 가는 길을 화면 안(8m쯤)에서 딸깍딸깍 눌러 간다
					cmd.attack_held = false
					cmd.attack_pressed = false
					cmd.target_id = -1
					cmd.move_held = true
					cmd.move_pressed = true
					if w.time >= way_t or pl.pos.distance_to(way) < 2.0:
						way_t = w.time + 0.6
						way = e.pos
						var left := 8.0
						var at := pl.pos
						for q: Vector2 in w.nav.find_path(pl.pos, e.pos):
							var seg := at.distance_to(q)
							if seg >= left:
								way = at.lerp(q, left / seg)
								break
							left -= seg
							at = q
							way = q
					cmd.cursor = way
				if pl.pos.distance_to(e.pos) < 6.0 and not _basic:
					for k: StringName in Player.SKILL_KEYS:
						if pl._skill_ready(k):
							cmd.presses[k] = true
							break
		w.step(hand.act(w, cmd))
		if pl.alive:
			low = minf(low, pl.hp / maxf(pl.hp_max, 1.0))
		if pl.hp < hp_prev:
			hp_lost += hp_prev - pl.hp
		hp_prev = pl.hp
		hp_lo = minf(hp_lo, pl.hp / maxf(pl.hp_max, 1.0))
		for ev in w.events.drain():
			match ev["kind"]:
				&"hit":
					var id := int(ev["id"])
					var en := w.enemy_by_id(id)
					if not first_hit.has(id) and en != null:
						first_hit[id] = [w.time, _rank(en), en.level, 0]
					if first_hit.has(id) and str(ev.get("src", "combo")) == "combo":
						first_hit[id][3] += 1
				&"enemy_died":
					var id2 := int(ev["id"])
					if first_hit.has(id2):
						var fh: Array = first_hit[id2]
						(kill_t[fh[1]] as Array).append(w.time - float(fh[0]))
						if fh[1] == "normal":
							combo_hits.append(int(fh[3]))
						first_hit.erase(id2)
				&"player_down":
					deaths += 1
					if first_down < 0.0:
						first_down = w.time
					var near := {}
					for en2: Enemy in w.enemies:
						if en2.alive and en2.state != Enemy.State.DEAD and en2.pos.distance_to(pl.pos) < 9.0:
							var nk := en2.kind + ("·" + en2.rank if en2.rank != "normal" else "")
							near[nk] = int(near.get(nk, 0)) + 1
					death_at.append([snappedf(w.time / 60.0, 0.01), pl.level, [roundi(pl.pos.x), roundi(pl.pos.y)], near])
				&"player_hurt":
					hurt += float(ev["dmg"]) / maxf(pl.hp_max, 1.0)
				&"loot_drop":
					var gr := int(ev["grade"])
					drops[str(gr)] = int(drops.get(str(gr), 0)) + 1
					if gr - 1 < scfg.size():
						var sy: Dictionary = scfg[gr - 1]
						for m: String in sy:
							salv[m] = int(salv.get(m, 0)) + int(sy[m])
				&"stone_gained":
					stones += 1
				&"level_up":
					for l in range(last_lv + 1, int(ev["level"]) + 1):
						lv_at[str(l)] = snappedf(w.time / 60.0, 0.01)
					last_lv = int(ev["level"])
	for k: String in kill_t:
		var a: Array = kill_t[k]
		kill_t[k] = {"n": a.size(), "avg_s": snappedf(_avg(a), 0.01)}
	var xp_sum := _xp_total(pl) - start_xp
	var dmg_all := 0.0
	for k: String in w.dmg_by:
		dmg_all += float(w.dmg_by[k])
	return {"seed": seed_value, "level": pl.level, "lv_at_min": lv_at, "xp_per_min": snappedf(xp_sum / _minutes, 0.1),
		"kills": w.kills, "foes": foes0, "kill_time": kill_t, "normal_combo_hits": snappedf(_avg(combo_hits), 0.01), "deaths": deaths,
		"hp_low": snappedf(hp_lo, 0.01), "hp_lost_per_min": snappedf(hp_lost / _minutes, 0.1), "first_down_s": snappedf(first_down, 0.1),
		"auto_share": snappedf(float(w.dmg_by.get("auto", 0.0)) / maxf(dmg_all, 1.0), 0.001),
		"learned": pl.growth.learned, "vessel": pl.growth.vessel, "shards": pl.growth.shards,
		"hurt_per_min": snappedf(hurt / _minutes, 0.01), "low_hp": snappedf(low, 0.01), "flasks": flasks, "class": _class, "death_at": death_at, "per_min": per_min, "drops": drops, "stones": stones, "salvage_all": salv}


func _xp_total(pl: Player) -> float:
	var t := pl.xp
	for l in range(1, pl.level):
		t += pl.growth.xp_need(l)
	return t


func _rank(e: Enemy) -> String:
	if e.rank == "named" or e.rank == "boss":
		return e.rank
	if e.rank == "elite" or e.heavy():
		return "elite"
	return "normal"


func _nearest(w: World, skip: Dictionary) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in w.enemies:
		if not e.targetable() or w.time < float(skip.get(e.id, 0.0)):
			continue
		var d := e.pos.distance_squared_to(w.player.pos)
		if d < bd:
			bd = d
			best = e
	return best


## 단련 점: 열린 기술 배우기 → 남으면 랭크(Q 먼저).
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


func _avg(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var t := 0.0
	for v: Variant in a:
		t += float(v)
	return t / float(a.size())


func _sum(runs: Array) -> Dictionary:
	var lv := 0.0
	var xpm := 0.0
	var de := 0
	var hits := 0.0
	var share := 0.0
	var hp_low := 1.0
	var hurt_m := 0.0
	var lo := 0.0
	var lost := 0.0
	var lv2 := []
	var lv5 := []
	for r: Dictionary in runs:
		lo += float(r["hp_low"])
		lost += float(r["hp_lost_per_min"])
		lv += float(r["level"])
		xpm += float(r["xp_per_min"])
		de += int(r["deaths"])
		hits += float(r["normal_combo_hits"])
		share += float(r["auto_share"])
		hp_low = minf(hp_low, float(r["low_hp"]))
		hurt_m += float(r["hurt_per_min"])
		if (r["lv_at_min"] as Dictionary).has("2"):
			lv2.append(float(r["lv_at_min"]["2"]))
		if (r["lv_at_min"] as Dictionary).has("5"):
			lv5.append(float(r["lv_at_min"]["5"]))
	var n := float(maxi(runs.size(), 1))
	return {"level": snappedf(lv / n, 0.01), "xp_per_min": snappedf(xpm / n, 0.1), "deaths_per_hour": snappedf(float(de) / n / (_minutes / 60.0), 0.1),
		"normal_combo_hits": snappedf(hits / n, 0.01), "auto_share": snappedf(share / n, 0.001),
		"lv2_min": snappedf(_avg(lv2), 0.01), "lv5_min": snappedf(_avg(lv5), 0.01),
		"hurt_per_min": snappedf(hurt_m / n, 0.01), "low_hp": snappedf(hp_low, 0.01),
		"deaths": de, "hp_low_avg": snappedf(lo / n, 0.01), "hp_lost_per_min": snappedf(lost / n, 0.1)}
