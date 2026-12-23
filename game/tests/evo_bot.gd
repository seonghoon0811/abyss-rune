extends SceneTree
## 진화가 한 번 쓸 때 실제로 주는 피해를 원래 기술과 견줌(시트 02 기술_진화의 「피해 배」는 셈, 이것은 게임 안에서 잰 값).
## 과녁: 하나(거리 3·6m) · 여섯이 모인 무리(가운데 4.5m) · 흩어진 열넷(wide: 내 앞 2.5m를 가운데로 반지름 6.5m — 「넓게」 갈래의 값은 여기서만 보인다). 과녁은 안 움직이고 안 죽는다. 다시 쓰기는 다 쓰고 당기기는 끝까지 당긴다. 룬 돌·전직·장비 없음.
##   godot --headless --path game -s res://tests/evo_bot.gd -- --class=hunter [--weapon=sns] [--only=dolgae,...] [--seeds=3] [--secs=9] [--shoot]
## --weapon: 새 무기(검과 방패 등)의 기술을 잼(g1.3.326). --block: 막는 기술(반격의 섬광·불락의 성벽)이 쓸 때마다 두 번 막은 셈.
## --wounds=n: 과녁마다 상처 n을 미리 쌓아 둠(쌍도끼 상처 터뜨림 — 시트 합은 다섯 기준, g1.3.336).
## --shoot: 기술을 쓴 뒤 평타를 계속 친다(쏠 때마다 떨리는 줄 같은 기술용). 평타 피해는 0으로 두어 기술 피해만 센다.
## 결과 한 줄 = 기술 · 진화 · 시트 피해 배(mul) · 하나에게 잰 배(3m, 6m) · 무리에게 잰 배(-1 = 원래 기술이 안 닿음).

var _cls := "hunter"
var _only: PackedStringArray = []
var _seeds := 3
var _secs := 9.0
var _shoot := false
var _weapon := ""
var _block := false
var _wounds := 0   ## --wounds=n: 과녁마다 상처 n을 미리 쌓아 둠(쌍도끼 — 시트 합은 상처 다섯 기준)


func _initialize() -> void:
	World.track_made = true
	GameData.wip_force = true   # 연출 전 기술도 잰다
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"class": _cls = v
			"only": _only = v.split(",")
			"seeds": _seeds = v.to_int()
			"secs": _secs = v.to_float()
			"shoot": _shoot = true
			"weapon": _weapon = v
			"block": _block = true
			"wounds": _wounds = v.to_int()
	World.spawn_default = false
	var d0 := GameData.load_default()
	d0.class_id = _cls
	d0.weapon_id = _weapon
	var pool := d0.skill_pool(_cls)
	for id: String in pool:
		var a: Dictionary = pool[id]
		if not a.has("evo") or (not _only.is_empty() and not _only.has(id)):
			continue
		var bases := [_all(id, "", 3), _all(id, "", 5)]   # 랭크가 오른 몫은 빼고 견줌(진화 둘째 단은 랭크 5)
		for k: String in ["a", "b", "a2", "b2"]:
			var base: Array[float] = bases[k.length() - 1]
			var r := _all(id, k, 5 if k.length() == 2 else 3)
			var e: Dictionary = a["evo"][k]
			var x := {"id": id, "name": a["name"], "evo": k, "evo_name": e["name"], "mul": e["mul"], "hit_k": e["hit_k"], "cd": a.get("cd", 0)}
			for i in 4:
				x[["one3", "one6", "pack", "wide"][i]] = snappedf(r[i] / base[i], 0.01) if base[i] > 1.0 else -1.0
				x[["b3", "b6", "bp", "bw"][i]] = roundi(base[i])
			print(JSON.stringify(x))
	quit()


func _all(id: String, key: String, rank: int) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for s in _seeds:
		out[0] += _cast(id, key, rank, [Vector2(3, 0)], 3.0, s) / _seeds
		out[1] += _cast(id, key, rank, [Vector2(6, 0)], 6.0, s) / _seeds
		var six: Array[Vector2] = []
		for i in 6:
			six.append(Vector2(4.5, 0) + Vector2.from_angle(TAU * i / 6.0 + 0.4) * 1.5)
		out[2] += _cast(id, key, rank, six, 4.5, s) / _seeds
		var wide: Array[Vector2] = []
		for i in 14:
			wide.append(Vector2(2.5, 0) + Vector2.from_angle(2.39996 * i) * 6.5 * sqrt((i + 0.5) / 14.0))
		out[3] += _cast(id, key, rank, wide, 4.5, s) / _seeds
	return out


func _cast(id: String, key: String, rank: int, at: Array[Vector2], aim: float, seed_value: int) -> float:
	var d := GameData.load_default()
	d.class_id = _cls
	if _shoot:
		var combos: Array = [d.section("combo")]
		if _weapon != "":
			combos.append((d.kits(_cls)[_weapon] as Dictionary).get("combo", {}))   # 그 무기의 평타
		for cb: Dictionary in combos:
			for h: Dictionary in cb.get("hits", []):
				h["mul"] = 0.0
				if h.get("proj") is Dictionary and (h["proj"] as Dictionary).has("explode_mul"):
					h["proj"]["explode_mul"] = 0.0
	var w := World.new(d, 50 + seed_value, "test_open")
	if _weapon != "":
		w.set_weapon(_weapon)
	var pl := w.player
	pl.rune = pl.rune_max
	var foes: Array[Enemy] = []
	for p in at:
		var e := w.add_enemy("dummy", pl.pos + p)
		e.aggro = 0.0
		e.hp_max = 1e6
		e.hp = 1e6
		if _wounds > 0:
			e.wounds = _wounds
			e.wound_t = 6.0
		foes.append(e)
	var g := pl.growth
	pl.equip_skill(&"skill_w", id)
	g.set_open_all(false)
	var def: Dictionary = pl.skills[&"skill_w"]
	g.level = maxi(40, int(def.get("lv", 1)))
	g.path = str(def.get("path", ""))
	g.learned[id] = rank
	if key != "":
		g.evo[id] = key.substr(0, 1)
	g.mods[id] = []
	pl.rebuild_skills()
	var c := PlayerCmd.new()
	c.cursor = pl.pos + Vector2(aim, 0)
	c.presses[&"skill_w"] = true
	var charge: bool = pl.skills[&"skill_w"].get("charge") is Dictionary
	var recast: bool = pl.skills[&"skill_w"].get("recast") is Dictionary
	for i in int(_secs / w.dt):
		if charge and w.time < 3.0:
			c.holds[&"skill_w"] = true   # 끝까지 당김
		elif charge:
			c.holds.clear()
		if recast and pl.act == Player.Act.FREE and int(pl.recast_n.get(&"skill_w", 0)) > 0:
			c.cursor = foes[0].pos       # 다시 쓰기는 과녁 쪽으로 끝까지 다 씀
			c.presses[&"skill_w"] = true
		if _block and pl.act == Player.Act.SKILL and (pl.skills[&"skill_w"] as Dictionary).has("guard"):
			pl.guard_hits = maxi(pl.guard_hits, 2)   # 막는 동안 두 번 막음
		if _shoot and pl.act == Player.Act.FREE and i > 2:
			c.attack_held = true
			c.attack_pressed = i % 20 == 0
		w.step(c)
		c.clear_presses()
		w.events.drain()
	var sum := 0.0
	for e in foes:
		sum += 1e6 - e.hp
	World.release_made()   # 판마다 풀어 줌(줄이 늘어 수백 판을 쥐면 메모리 한도를 넘음, g1.3.328)
	return sum
