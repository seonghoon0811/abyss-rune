extends RefCounted
## 초반 생존 봇 한 판(early_bot 측정과 test_early_survival 시험이 같이 씀).
## 가장 가까운 적에게 걸어가 평타만. 새 캐릭터 그대로(맨몸·레벨 1). stand면 첫 적과 닿은 뒤 손을 놓고 서 있는다.

const Hand := preload("res://tests/human_hand.gd")

static func run(bal: Dictionary, cls: String, seed_value: int, minutes: float, skill := false, stand := false, map_id := "ash_01") -> Dictionary:
	World.spawn_default = true
	Growth.open_all_default = false
	var data := GameData.from_dicts(bal.duplicate(true), GameData.load_default().input)
	data.class_id = cls
	var w := World.new(data, seed_value, map_id)
	var pl := w.player
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var deaths: Array = []
	var low := 1.0
	var worst := 0.0
	var near_max := 0
	var lv_at := {}
	var last_lv := 1
	var stuck_t := 0.0     # 한 적을 이만큼 못 때리면 벽 너머로 보고 잠깐 다른 적을 찾는다
	var stuck_id := -1
	var stuck_hp := 0.0
	var skip := {}
	for i in int(minutes * 60.0 / w.dt):
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.attack_pressed = false
		cmd.move_held = false
		cmd.move_pressed = false
		cmd.target_id = -1
		var foe: Enemy = null
		for e in w.enemies:
			if e.targetable() and w.time >= float(skip.get(e.id, 0.0)) and (foe == null or e.pos.distance_squared_to(pl.pos) < foe.pos.distance_squared_to(pl.pos)):
				foe = e
		if foe != null:
			if foe.id != stuck_id or foe.hp < stuck_hp:
				stuck_id = foe.id
				stuck_t = 0.0
			stuck_hp = foe.hp
			stuck_t += w.dt
			if stuck_t > 8.0:
				skip[foe.id] = w.time + 40.0
		if pl.act != Player.Act.DOWN and foe != null and not (stand and foe.pos.distance_to(pl.pos) < 6.0):
			cmd.cursor = foe.pos
			cmd.target_id = foe.id
			cmd.attack_held = true
			cmd.attack_pressed = pl.attack_target != foe.id
			if skill:
				var g := pl.growth
				for k: StringName in Player.SKILL_KEYS:
					if g.train_pts() > 0 and pl.skills.has(k):
						g.learn(k, pl.skills[k])
				if pl.pos.distance_to(foe.pos) < 6.0:
					for k: StringName in Player.SKILL_KEYS:
						if pl._skill_ready(k):
							cmd.presses[k] = true
							break
		var hp0 := pl.hp + pl.ward
		w.step(hand.act(w, cmd))
		if pl.act != Player.Act.DOWN:
			low = minf(low, pl.hp / pl.hp_max)
		worst = maxf(worst, (hp0 - pl.hp - pl.ward) / (pl.hp_max + pl.ward_max))
		if i % 20 == 0:
			var n := 0
			for e in w.enemies:
				if e.state != Enemy.State.DEAD and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN and e.pos.distance_to(pl.pos) < 14.0:
					n += 1
			near_max = maxi(near_max, n)
		for ev in w.events.drain():
			match ev["kind"]:
				&"player_down":
					var around := {}
					for e in w.enemies:
						if e.state != Enemy.State.DEAD and e.pos.distance_to(pl.pos) < 6.0:
							var key := "%s%s %d" % [e.kind, "*" if e.rank != "" else "", e.level]
							around[key] = int(around.get(key, 0)) + 1
					deaths.append([snappedf(w.time, 0.1), pl.level, around])
					low = 0.0
				&"level_up":
					last_lv = int(ev["level"])
					lv_at[str(last_lv)] = snappedf(w.time / 60.0, 0.01)
	return {"seed": seed_value, "deaths": deaths.size(), "low": snappedf(low, 0.01), "worst": snappedf(worst, 0.01), "near": near_max,
		"level": pl.level, "kills": w.kills, "died": deaths.slice(0, 3), "lv_at": lv_at}
