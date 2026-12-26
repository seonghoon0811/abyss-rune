extends SceneTree
## 유물을 낀 기술이 원래보다 얼마나 세지는지 게임 안에서 잼. 과녁 자리는 evo_bot과 같음(하나 3m·하나 6m·여섯 무리·흩어진 열넷).
##   godot --headless --path game -s res://tests/relic_bot.gd -- [--only=ash_wheel,...] [--seeds=3] [--secs=9]
## 결과 한 줄 = 유물 · 기술 · 네 자리에서 잰 배. 처치·회피처럼 기술 밖에서 터지는 유물은 재지 않는다(test_uniques가 봄).

var _only: PackedStringArray = []
var _seeds := 3
var _secs := 9.0


func _initialize() -> void:
	World.track_made = true
	World.spawn_default = false
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"only": _only = v.split(",")
			"seeds": _seeds = v.to_int()
			"secs": _secs = v.to_float()
	var us: Dictionary = GameData.load_default().balance["gear"]["uniques"]
	for cls: String in ["berserker", "hunter", "mage"]:
		var base := {}
		for u: Dictionary in us[cls]:
			if not _only.is_empty() and not _only.has(str(u["id"])):
				continue
			var sid := str(u.get("skill", ""))
			if sid == "" or (u.has("proc") and not str(u["proc"]["on"]) in ["skill_end", "skill_tick", "spread", "zone_end"]):
				continue
			if not base.has(sid):
				base[sid] = _all(cls, sid, "")
			var r := _all(cls, sid, str(u["id"]))
			var b: Array[float] = base[sid]
			var x := {"id": u["id"], "cls": cls, "skill": sid}
			for i in 4:
				x[["one3", "one6", "pack", "wide"][i]] = snappedf(r[i] / b[i], 0.01) if b[i] > 1.0 else -1.0
				x[["b3", "b6", "bp", "bw"][i]] = roundi(b[i])
				x[["r3", "r6", "rp", "rw"][i]] = roundi(r[i])
			print(JSON.stringify(x))
	quit()


func _all(cls: String, sid: String, uid: String) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var six: Array[Vector2] = []
	for i in 6:
		six.append(Vector2(4.5, 0) + Vector2.from_angle(TAU * i / 6.0 + 0.4) * 1.5)
	var wide: Array[Vector2] = []
	for i in 14:
		wide.append(Vector2(2.5, 0) + Vector2.from_angle(2.39996 * i) * 6.5 * sqrt((i + 0.5) / 14.0))
	for s in _seeds:
		out[0] += _cast(cls, sid, uid, [Vector2(3, 0)], 3.0, s) / _seeds
		out[1] += _cast(cls, sid, uid, [Vector2(6, 0)], 6.0, s) / _seeds
		out[2] += _cast(cls, sid, uid, six, 4.5, s) / _seeds
		out[3] += _cast(cls, sid, uid, wide, 4.5, s) / _seeds
	return out


func _cast(cls: String, sid: String, uid: String, at: Array[Vector2], aim: float, seed_value: int) -> float:
	var d := GameData.load_default()
	d.class_id = cls
	var w := World.new(d, 50 + seed_value, "test_open")
	var pl := w.player
	var g := pl.growth
	g.set_open_all(not (d.section("classes")[cls]["arts"] as Dictionary).has(sid))   # 룬 기술은 룬을 얻은 셈
	g.level = 60
	g.learned[sid] = 3
	g.mods[sid] = []
	for k: String in g.skill_slots:   # 룬 기술·맺음 기술은 제 칸이 따로 있어 칸에 바로 넣는다
		if str(g.skill_slots[k]) == sid:
			g.skill_slots[k] = ""
	g.skill_slots["skill_w"] = sid
	if uid != "":   # 줄(옵션)은 비우고 유물 효과만
		var cfg: Dictionary = d.balance["gear"]
		var it := Gear.make_unique(cfg, Gear.unique_def(cfg, uid), 60, w.rng, cls, d.balance["classes"], 900)
		it["lines"] = []
		it["base"] = {}
		g.equip[g.equip_key_for(it)] = it
		g._recount_gear()
	pl.rebuild_skills()
	pl.apply_gear()
	pl.rune = pl.rune_max
	var foes: Array[Enemy] = []
	for p in at:
		var e := w.add_enemy("dummy", pl.pos + p)
		e.aggro = 0.0
		e.hp_max = 1e6
		e.hp = 1e6
		foes.append(e)
	var c := PlayerCmd.new()
	c.cursor = pl.pos + Vector2(aim, 0)
	c.presses[&"skill_w"] = true
	var charge: bool = pl.skills[&"skill_w"].get("charge") is Dictionary
	for i in int(_secs / w.dt):
		if charge and w.time < 3.0:
			c.holds[&"skill_w"] = true
		elif charge:
			c.holds.clear()
		w.step(c)
		c.clear_presses()
		w.events.drain()
	var sum := 0.0
	for e in foes:
		sum += 1e6 - e.hp
	World.release_made()
	return sum
