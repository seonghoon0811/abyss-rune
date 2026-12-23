extends SceneTree
## 직업 특색 재기: 끊이지 않는 무리(살아 있는 수가 n 밑으로 내려가면 화면 밖에서 여섯씩 채움)와 secs초 싸운다.
## 사람 손 하나(human_hand)로 누른다. --know=1이면 장치를 알고 쓴다(불씨 넷 위에서 태움 · 표식 적을 먼저 쏨 · 문자를 벌려 새기고 읽음).
##   godot --headless --path game -s res://tests/class_bot.gd -- --class=hunter [--level=10] [--n=18] [--secs=40] [--seeds=4] [--know=1] [--foe=husk] [--set=경로=값]
## 결과: 초당 쓰러뜨린 수, 장치가 준 피해 몫, 한 번에(0.5초 안) 쓰러뜨린 가장 많은 수, 움직인 거리, 가장 가까운 적까지 거리(가운데 값).

const Arena := preload("res://tests/balance_arena.gd")
const Hand := preload("res://tests/human_hand.gd")


func _initialize() -> void:
	var o := {"class": "berserker", "level": "10", "n": "18", "secs": "40", "seeds": "4", "know": "1", "foe": "husk"}
	var bal := GameData.load_default().balance.duplicate(true)
	var input := GameData.load_default().input
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv[0] == "set":
			Arena._set_path(bal, kv[1])
		elif kv[0] == "lantern":
			Arena.lantern_text = kv[1]
		else:
			o[kv[0]] = kv[1]
	World.spawn_default = false
	Growth.open_all_default = false
	var sum := {}
	var seeds := str(o["seeds"]).to_int()
	for s in seeds:
		var r := _run(bal, input, o, 100 + s)
		for k: String in r:
			sum[k] = float(sum.get(k, 0.0)) + float(r[k]) / float(seeds)
	var txt := "%s 레벨 %s 앎 %s |" % [o["class"], o["level"], o["know"]]
	for k: String in sum:
		txt += " %s %.2f" % [k, sum[k]]
	print(txt)
	quit()


func _run(bal: Dictionary, input: Dictionary, o: Dictionary, seed_value: int) -> Dictionary:
	var cls := str(o["class"])
	var lv := str(o["level"]).to_int()
	var n := str(o["n"]).to_int()
	var secs := str(o["secs"]).to_float()
	var know := str(o["know"]) == "1"
	var data := GameData.from_dicts(bal.duplicate(true), input)
	data.class_id = cls
	var w := World.new(data, seed_value, "test_open")
	Arena.dress(w, lv, true, 6, false, seed_value)
	var pl := w.player
	var home := pl.pos
	var rng := Rng.new(seed_value * 13 + 7)
	var hand := Hand.new(seed_value)
	var cmd := PlayerCmd.new()
	var foes: Array[Enemy] = []
	var deaths: Array[float] = []
	var gaps: Array[float] = []
	var walked := 0.0
	var lost := 0.0
	var casts := {}
	var last := pl.pos
	var flee := Vector2.ZERO
	var flee_to := -9.0
	while w.time < secs:
		foes = foes.filter(func(e: Enemy) -> bool: return e.targetable())
		while foes.size() < n:   # 한쪽에서 여섯씩 떼로 옴
			var a := rng.range_f(0.0, TAU)
			var at := pl.pos + Vector2.from_angle(a) * (6.0 if foes.is_empty() and w.time < 0.1 else 10.0)
			for i in 6:
				var e := w.add_enemy(str(o["foe"]), at + Vector2(rng.range_f(-2.2, 2.2), rng.range_f(-2.2, 2.2)))
				var g := pl.growth.cfg
				e.apply_rank("", data.section("spawn"), "")
				e.set_level(lv, pow(float(g["mob_hp_lv"]), float(lv - 1)), pow(float(g["enemy_dmg_lv"]), float(lv - 1)))
				w.wake_pack(e)
				foes.append(e)
		cmd.clear_presses()
		cmd.attack_pressed = false
		cmd.attack_held = true
		var tgt: Enemy = null
		var dense: Enemy = null
		var dn := -1
		for e in foes:
			if tgt == null or e.pos.distance_squared_to(pl.pos) < tgt.pos.distance_squared_to(pl.pos):
				tgt = e
			var c := 0
			for f in foes:
				if f.pos.distance_squared_to(e.pos) < 9.0:
					c += 1
			if c > dn and e.pos.distance_to(pl.pos) < 13.0:
				dn = c
				dense = e
		if know and cls == "hunter" and w.combat.mark_id >= 0:
			var me := w.enemy_by_id(w.combat.mark_id)
			if me != null and me.targetable() and me.pos.distance_to(pl.pos) < 14.0:
				tgt = me
		cmd.cursor = tgt.pos
		cmd.target_id = tgt.id
		cmd.attack_pressed = pl.attack_target != tgt.id
		var near := foes.filter(func(e: Enemy) -> bool: return e.pos.distance_to(pl.pos) < 4.0).size()
		var glyphs := w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["glyph"]) != "").size()
		for i in Player.SKILL_KEYS.size():
			var k: StringName = Player.SKILL_KEYS[Player.SKILL_KEYS.size() - 1 - i]
			if not pl._skill_ready(k):
				continue
			var def: Dictionary = pl.skills[k]
			if cls == "berserker" and (near < 3 or (know and bool(def.get("burn", false)) and pl.embers < 4)):
				continue
			if cls == "mage" and know:
				var marks: bool = (def["strikes"] as Array).any(func(s: Dictionary) -> bool: return str(s.get("kind", "")) == "glyph")
				if not marks and glyphs < 3:
					continue
			if dense != null and cls != "berserker":
				cmd.cursor = dense.pos
				if know and cls == "mage" and glyphs in [1, 2]:   # 앞 문자에서 떨어진 떼에 새김
					var gz: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["glyph"]) != "")
					for e in foes:
						if gz.all(func(z: Dictionary) -> bool: return e.pos.distance_to(z["pos"]) > 4.0) and e.pos.distance_to(pl.pos) < 11.0 and e.pos.distance_to(gz[-1]["pos"]) < 9.0:
							cmd.cursor = e.pos
							break
			cmd.presses[k] = true
			break
		if cls != "berserker" and near >= 2 and w.time > flee_to + 0.9:   # 붙잡히면 트인 쪽으로 물러섬(먼 거리 직업의 사람 손)
			var away := Vector2.ZERO
			for e in foes:
				var d := pl.pos - e.pos
				if d.length() < 9.0:
					away += d.normalized() / maxf(d.length(), 0.6)
			flee = pl.pos + (away.normalized() if away.length() > 0.05 else Vector2.RIGHT) * 7.0
			flee_to = w.time + 0.7
			cmd.presses[&"dash"] = true
			cmd.cursor = flee
		if w.time < flee_to:
			cmd.attack_held = cls == "hunter" and know   # 길잡이는 달리면서도 공격을 누르고 있음
			cmd.attack_pressed = false
			cmd.move_held = true
			cmd.cursor = flee
		else:
			cmd.move_held = false
		var was := pl.act
		var hp0 := pl.hp + pl.ward
		w.step(hand.act(w, cmd))
		if pl.act == Player.Act.SKILL:
			if was != Player.Act.SKILL:
				casts[pl.skill_key] = int(casts.get(pl.skill_key, 0)) + 1
		lost += maxf(hp0 - pl.hp - pl.ward, 0.0) / pl.hp_max
		pl.hp = pl.hp_max
		pl.ward = pl.ward_max
		if pl.act == Player.Act.DOWN:
			pl.act = Player.Act.FREE
		walked += pl.pos.distance_to(last)
		last = pl.pos
		gaps.append(tgt.pos.distance_to(pl.pos))
		if pl.pos.distance_to(home) > 60.0:
			pl.pos = home
			last = home
		for ev in w.events.drain():
			if ev["kind"] == &"enemy_died":
				deaths.append(w.time)
	var best := 0
	for i in deaths.size():
		var c := 0
		for j in range(i, deaths.size()):
			if deaths[j] - deaths[i] > 0.5:
				break
			c += 1
		best = maxi(best, c)
	var tot := 0.0
	for k: String in w.dmg_by:
		tot += float(w.dmg_by[k])
	gaps.sort()
	var cast_n := 0
	for k: StringName in casts:
		cast_n += int(casts[k])
	return {"초당": float(deaths.size()) / secs, "장치몫": float(w.dmg_by.get("device", 0.0)) / maxf(tot, 1.0), "문자몫": float(w.dmg_by.get("glyph", 0.0)) / maxf(tot, 1.0),
		"한번에": best, "걸음": walked / secs, "거리": gaps[gaps.size() / 2], "기술": float(cast_n) / secs * 10.0, "맞음": lost, "평타몫": float(w.dmg_by.get("combo", 0.0)) / maxf(tot, 1.0)}
