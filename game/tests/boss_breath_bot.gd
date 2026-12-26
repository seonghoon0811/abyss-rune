extends SceneTree
## 숨등 보스전 측정(g1.3.276, 밸런스 스레드 요청): 던전 아래층 보스와 같은 레벨로 맞붙어 가까운 적부터 평타만 친다.
## 피하기·대시 없음, 생명 40% 밑이면 숨등을 붓는다(가장 서툰 사람). 보스가 쓰러지거나 내가 쓰러지면 끝.
##   godot --headless --path game -s res://tests/boss_breath_bot.gd -- [--class=hunter] [--map=dungeon_01_f2] [--seeds=4] [--set=flask.heal=0.2]
## 결과: 싸운 초(보스 첫 피해 → 끝) · 채운 생명 합(최대 생명 배) · 그중 숨등 몫 · 부은 수 · 보스에게서 담긴 빛 · 쓰러짐.

const Hand := preload("res://tests/human_hand.gd")
func _initialize() -> void:
	var cls := "berserker"
	var map := "dungeon_01_f2"
	var seeds := 4
	var bal := GameData.load_default().balance.duplicate(true)
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"class": cls = v
			"map": map = v
			"seeds": seeds = v.to_int()
			"set":
				var st := v.split("=")
				var path := st[0].split(".")
				var node: Dictionary = bal
				for i in path.size() - 1:
					node = node[path[i]]
				node[path[path.size() - 1]] = st[1].to_float()
	for s in seeds:
		print("RUN ", cls, " ", JSON.stringify(_run(bal, cls, map, 5000 + s)))
	quit()


func _run(bal: Dictionary, cls: String, map: String, seed_value: int) -> Dictionary:
	World.spawn_default = true
	Growth.open_all_default = false
	var data := GameData.from_dicts(bal.duplicate(true), GameData.load_default().input)
	data.class_id = cls
	var w := World.new(data, seed_value, map)
	var pl := w.player
	var boss: Enemy = null
	for e in w.enemies:
		if e.rank == "boss":
			boss = e
	if boss == null:
		return {"error": "보스 없음", "map": map}
	var guard := 0
	while pl.level < boss.level and guard < 200:
		w.gain_xp(pl.growth.xp_need() + 1.0)
		guard += 1
	for e in w.events.drain():
		pass
	# 보스 방 앞(보스에서 7~10m, 걸을 수 있는 곳)으로 옮겨 바로 맞붙는다 — 오는 길의 싸움은 재지 않음
	var placed := false
	for r: float in [7.0, 8.5, 10.0, 12.0]:
		for k in 16:
			var p: Vector2 = boss.pos + Vector2.from_angle(TAU * k / 16.0) * r
			if not placed and w.nav.walkable(p):
				pl.pos = p
				placed = true
	pl.path.clear()
	pl.hp = pl.hp_max
	pl.light = pl.light_cap
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var t0 := -1.0
	var healed := 0.0
	var healed_pour := 0.0
	var pours := 0
	var boss_light := 0.0
	var down := false
	var boss_hp0 := boss.hp
	var low := 1.0
	for i in int(8.0 * 60.0 / w.dt):
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.attack_pressed = false
		cmd.move_held = false
		cmd.move_pressed = false
		cmd.target_id = -1
		var foe: Enemy = null
		for e in w.enemies:
			if e.targetable() and e.pos.distance_to(boss.pos) < 25.0 and (foe == null or e.pos.distance_squared_to(pl.pos) < foe.pos.distance_squared_to(pl.pos)):
				foe = e
		if foe == null and boss.targetable():
			foe = boss
		if foe != null and pl.act != Player.Act.DOWN:
			cmd.cursor = foe.pos
			cmd.target_id = foe.id
			cmd.attack_held = true
			cmd.attack_pressed = pl.attack_target != foe.id
		var pour_now := pl.hp < pl.hp_max * 0.4 and pl.light >= float(bal["flask"].get("sip", 25.0))
		if pour_now:
			cmd.presses[&"flask"] = true
		var hp0 := pl.hp
		var pn := pl.pour_n
		w.step(hand.act(w, cmd))
		if pl.pour_n > pn:
			pours += 1
		if t0 < 0.0 and boss.hp < boss_hp0:
			t0 = w.time
		if pl.hp > hp0 and pl.act != Player.Act.DOWN:
			healed += pl.hp - hp0
			if pl._heal_left > 0.0 or pl.pour_n > pn:
				healed_pour += pl.hp - hp0
		low = minf(low, pl.hp / pl.hp_max)
		for ev in w.events.drain():
			match ev["kind"]:
				&"player_down":
					down = true
				&"light_gain":
					if str(ev.get("rank", "")) == "boss":
						boss_light += float(ev.get("amount", 0.0))
		if OS.get_cmdline_user_args().has("--debug") and i % 300 == 0:
			print("t=%.0f st=%d safe_b=%s safe_p=%s home=%s leash=%.1f aggro=%.1f hp=%.0f" % [w.time, boss.state, w.in_safe(boss.pos), w.in_safe(pl.pos), boss.home, boss.leash, boss.aggro, boss.hp])
		if down or boss.state == Enemy.State.DEAD:
			break
	return {"seed": seed_value, "boss": boss.kind, "boss_lv": boss.level, "lv": pl.level,
		"sec": snappedf(w.time - maxf(t0, 0.0), 0.1), "won": boss.state == Enemy.State.DEAD, "down": down,
		"boss_left": snappedf(boss.hp / boss_hp0, 0.01), "healed_x": snappedf(healed / pl.hp_max, 0.01),
		"pour_x": snappedf(healed_pour / pl.hp_max, 0.01), "pours": pours, "boss_light": snappedf(boss_light, 1.0), "low": snappedf(low, 0.01), "light_cap": pl.light_cap}
