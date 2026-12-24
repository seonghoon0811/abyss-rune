extends SceneTree
## 전투 균형 측정(시트 10 「목표_지표」를 게임 안 규칙으로 직접 잰다).
## 평지에 적을 세우고, 그 레벨에 권하는 차림(장비·빛 붓기·그릇 룬·기술 랭크)을 한 주인공이 싸운다.
## 봇: 가까운 적에게 다가가 평타, 준비된 기술은 바로 쓴다. 피하지 않으므로 맞는 수는 사람보다 많다
## (한 대의 아픔을 재려는 것 — 맞을 때마다 생명을 채워 싸움이 끊기지 않게 하고, 잃은 생명을 따로 더한다).
##   godot --headless --path game -s res://tests/balance_arena.gd -- --class=berserker [--levels=1,5,10] [--seeds=3]
##        [--gear=0(맨몸)] [--no-skill] [--set=spawn.boss_hp=20] [--only=pack,boss] [--dlv=5(적이 이만큼 높음)] [--out=파일]
##        [--tree=str=9:aa,int=4(패시브 나무: 길=점수:고른 쪽 a|b, 빈 칸은 a)] [--pack=13(무리를 망자 N마리로, 나를 둘러 6+0.12N m 안에 흩음)]
##   무리 결과: k1 = 첫 타 뒤 1초 안에 쓰러진 수, t90 = 90%가 쓰러지기까지 초, bursts = 패시브 터짐 수.
## 진화·전직·공명 세트처럼 아직 게임에 없거나 고르기에 따라 갈리는 힘은 넣지 않는다.

const Hand := preload("res://tests/human_hand.gd")
const FIGHTS := {
	"beast": [["beast", ""]], "husk": [["husk", ""]], "warden": [["warden", ""]],
	"pack": [["husk", ""], ["husk", ""], ["husk", ""], ["husk", ""], ["husk", ""], ["husk", ""]],
	"elite": [["brute", ""]], "named": [["beast_alpha", "named"]], "named2": [["brute", "named"]],
	"boss": [["gatekeeper", "boss"]], "act": [["lampkeeper", "boss"]]}
const LIMIT := 400.0
const ARENA_C := Vector2(6.0, 0.0)
const ARENA_R := 13.0
## 권하는 빛 붓기 단계(시트 03 힘_점검 「무기 빛 단계(권함)」)와 기술 등급(시트 「기술 등급」 배 → 랭크).
const LIT := [[1, 0], [5, 3], [10, 4], [15, 5], [30, 7], [40, 8], [50, 9], [60, 10], [80, 12], [90, 14], [100, 15]]
const RANK := [[1, 1], [5, 2], [15, 3], [30, 4], [40, 5]]

var _cls := "berserker"
var _levels: Array = [1, 5, 10, 15, 20, 30, 50, 70, 100]
var _seeds := 3
var _gear := true
var _skill := true
var _dlv := 0
var _only: PackedStringArray = []
var _sets: PackedStringArray = []
var _out := ""
var _pack := 0
static var lantern_text := ""   ## 등불(룬:단[:기술 칸],…) — 예 burst:2:skill_q,chain:1
static var tree_text := ""   ## 패시브 나무(Growth.tree_set_text 꼴) — boss_bot도 dress로 함께 씀


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"class": _cls = v
			"levels": _levels = Array(v.split(",")).map(func(x: String) -> int: return x.to_int())
			"seeds": _seeds = v.to_int()
			"gear": _gear = v != "0"
			"no-skill": _skill = false
			"dlv": _dlv = v.to_int()
			"only": _only = v.split(",")
			"set": _sets.append(v)
			"out": _out = v
			"tree": tree_text = v
			"lantern": lantern_text = v
			"pack": _pack = v.to_int()
	var base := GameData.load_default()
	var bal := base.balance.duplicate(true)
	for st in _sets:
		_set_path(bal, st)
	World.spawn_default = false
	Growth.open_all_default = false
	var rows: Array = []
	for lv: int in _levels:
		var row := {"class": _cls, "level": lv}
		for id: String in FIGHTS:
			if not _only.is_empty() and not _only.has(id):
				continue
			var runs: Array = []
			for s in _seeds:
				runs.append(_fight(bal, base.input, lv, id, 100 * lv + s))
			row[id] = _mean(runs)
		rows.append(row)
	var txt := JSON.stringify({"class": _cls, "gear": _gear, "skill": _skill, "dlv": _dlv, "sets": Array(_sets), "seeds": _seeds, "rows": rows})
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(txt)
		f.close()
	else:
		print(txt)
	quit()


static func _set_path(bal: Dictionary, st: String) -> void:
	var kv := st.split("=")
	var path := kv[0].split(".")
	for i in range(path.size() - 2, 0, -1):   # 큰 칸 id(agi.arc1)는 점까지 한 이름
		if path[i - 1] == "nodes":
			path[i] += "." + path[i + 1]
			path.remove_at(i + 1)
	var node: Variant = bal
	for i in path.size() - 1:
		node = node[path[i].to_int()] if node is Array else node[path[i]]
	node[path[path.size() - 1]] = kv[1].to_float()


static func _step_of(tab: Array, lv: int) -> int:
	var out := 0
	for r: Array in tab:
		if lv >= int(r[0]):
			out = int(r[1])
	return out


## 그 레벨에 권하는 차림.
func _dress(w: World, lv: int, luck := 0) -> void:
	dress(w, lv, _gear, 6, false, luck)


static func dress(w: World, lv: int, gear := true, picks := 6, low := false, luck := 0) -> void:   # luck = 판마다 다른 차림(0이면 옛 한 벌)
	var pl := w.player
	var g := pl.growth
	pl.set_level(lv, 0.0)
	for id: String in w.data.runes["letters"]:
		g.glyphs.append(id)
	var rk := _step_of(RANK, lv)
	for k: String in ["skill_q", "skill_w", "skill_e", "skill_r"]:
		if lv >= g.unlock_level(StringName(k)):
			g.learned[str(g.skill_slots[k])] = rk
	for k: Variant in w.data.section("auto").keys():
		if not str(k).begins_with("_") and g.runes.size() < g.vessel_slots():
			g.give_rune(Growth.rune_id(pl.class_id, str(k)))
	if gear:
		var cfg: Dictionary = w.data.balance["gear"]
		var cls: Dictionary = w.data.balance["classes"]
		var rng := Rng.new(lv * 31 + 5 + luck * 7919)
		var grade := 1 if lv < 5 else (2 if lv < 20 else 3)
		if low:   # 한 등급 아래(대충 끼운 사람). g1.3.319까지는 20레벨부터도 1등급을 입혀 두 등급 아래였다
			grade = maxi(grade - 1, 1)
		for i in Gear.EQUIP_KEYS.size():
			var key: String = Gear.EQUIP_KEYS[i]
			if lv < 3 and key != "weapon":
				continue
			var slot := Gear.slot_of_key(key)
			var best := {}
			for t in picks:   # 여섯 벌 주워 하나 고름(짐에서 나은 것을 끼는 만큼)
				var it := Gear.roll_item(cfg, lv, "normal", rng, pl.class_id, cls, i * 10 + t + 1, grade, slot, grade)
				if slot == "weapon" and str(it["cls"]) != pl.class_id:
					continue
				if best.is_empty() or Gear.score(cfg, it) > Gear.score(cfg, best):
					best = it
			if best.is_empty():
				continue
			for n in (0 if low else _step_of(LIT, lv)):
				var al := Gear.awaken_lines(best)
				Gear.pour(cfg, best, int(al[0]) if not al.is_empty() else -1, rng, {})
			g.equip[key] = best
		g._recount_gear()
	if tree_text != "":
		g.tree_set_text(tree_text)
	if lantern_text != "":   # 빛 값은 따지지 않고 그대로 켠다(그 레벨에 되는 만큼인지는 부르는 쪽이 고름)
		for part in lantern_text.split(","):
			var p := part.split(":")
			g.lantern.gain(p[0])
			g.lantern.lit[p[0]] = p[1].to_int()
			if p.size() > 2:
				g.lantern.hang(p[0], str(g.skill_slots.get(p[2], "")))
		g.tree_dirty()
		pl.rebuild_skills()
		pl.tree_changed()
	pl.rebuild_skills()
	pl.refresh_stats(true)


func _fight(bal: Dictionary, input: Dictionary, lv: int, id: String, seed_value: int) -> Dictionary:
	var data := GameData.from_dicts(bal.duplicate(true), input)
	data.class_id = _cls
	var w := World.new(data, seed_value, "test_open")
	_dress(w, lv, seed_value)
	var pl := w.player
	pl.rune = float(bal["player"].get("rune_start", 50.0))
	var foes: Array[Enemy] = []
	var fight: Array = FIGHTS[id]
	var spots: Array[Vector2] = []
	if id == "pack" and _pack > 0:   # 기획서·시트 스레드 셈(sim2.py)과 같은 자리: 나를 둘러 1.5 ~ 6+0.12N m에 흩음
		fight = []
		var rr := Rng.new(seed_value * 7 + 1)
		var big := 6.0 + 0.12 * float(_pack)
		while spots.size() < _pack:
			var q := Vector2(rr.range_f(-big, big), rr.range_f(-big, big))
			if q.length() > 1.5 and q.length() < big:
				spots.append(pl.pos + q)
				fight.append(["husk", ""])
	var n := fight.size()
	for i in n:
		var m: Array = fight[i]
		var e := w.add_enemy(str(m[0]), spots[i] if not spots.is_empty() else pl.pos + Vector2(6.0 + 0.9 * float(i % 3), (float(i) - float(n - 1) * 0.5) * 0.9))
		e.apply_rank(str(m[1]), data.section("spawn"), "")
		var g := pl.growth.cfg
		var el := lv + _dlv
		e.set_level(el, pow(float(g["mob_hp_lv"] if e.rank == "normal" else g["enemy_hp_lv"]), float(el - 1)), pow(float(g["enemy_dmg_lv"]), float(el - 1)) * (Enemy.boss_early(el, data.section("spawn")) if e.rank == "boss" else 1.0))
		if str(m[1]) != "":
			w.give_moves(e)
		foes.append(e)
	var t0 := -1.0
	var t_end := -1.0
	var hp_all := 0.0
	for e in foes:
		hp_all += e.hp_max
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var hurts: Array = []
	var casts := 0
	var skill_t := 0.0
	var groggy := 0
	var groggy_s := 0.0
	var deaths: Array[float] = []
	while w.time < LIMIT:
		cmd.clear_presses()
		cmd.attack_pressed = false
		cmd.attack_held = false
		cmd.target_id = -1
		var tgt: Enemy = null
		for e in foes:
			if e.targetable() and (tgt == null or e.pos.distance_squared_to(pl.pos) < tgt.pos.distance_squared_to(pl.pos)):
				tgt = e
		if tgt == null:
			break
		cmd.cursor = tgt.pos
		cmd.target_id = tgt.id
		cmd.attack_held = true
		cmd.attack_pressed = pl.attack_target != tgt.id
		if _skill and pl.pos.distance_to(tgt.pos) < 6.0 + tgt.radius:
			for i in Player.SKILL_KEYS.size():   # 재사용이 긴 기술부터(사람 손버릇). 앞에서부터 쓰면 회오리만 되풀이해 파수꾼이 실제보다 약하게 잡힌다
				var k: StringName = Player.SKILL_KEYS[Player.SKILL_KEYS.size() - 1 - i]
				if pl._skill_ready(k):
					cmd.presses[k] = true
					break
		var hp0 := pl.hp + pl.ward
		var was := pl.act
		w.step(hand.act(w, cmd))
		if pl.pos.distance_to(ARENA_C) > ARENA_R:   # 보스 방 벽 — 뒤로 뛰는 기술만 쓰다 보스가 돌아가 버리는 일을 막음
			pl.pos = ARENA_C + (pl.pos - ARENA_C).limit_length(ARENA_R)
		if pl.act == Player.Act.SKILL:
			skill_t += w.dt
			if was != Player.Act.SKILL:
				casts += 1
		var lost := hp0 - pl.hp - pl.ward
		if lost > pl.hp_max * 0.002:
			hurts.append(lost / pl.hp_max)
		pl.hp = pl.hp_max
		pl.ward = pl.ward_max
		if pl.act == Player.Act.DOWN:
			pl.act = Player.Act.FREE
		for ev in w.events.drain():
			if ev["kind"] == &"hit" and t0 < 0.0:
				t0 = w.time
			elif ev["kind"] == &"enemy_died":
				t_end = w.time
				deaths.append(w.time - t0)
			elif ev["kind"] == &"boss_groggy":
				groggy += 1
				groggy_s += float(ev["time"])
	var sec := maxf(t_end - t0, 0.05) if t_end > 0.0 and t0 >= 0.0 else LIMIT
	hurts.sort()
	deaths.sort()
	var k1 := deaths.filter(func(x: float) -> bool: return x <= 1.0).size()
	var n90 := maxi(int(float(n) * 0.9) - 1, 0)
	return {"k1": k1, "t90": deaths[n90] if deaths.size() > n90 else LIMIT, "bursts": w.tree.bursts, "sec": sec, "dps": hp_all / sec, "hp": hp_all, "hit": hurts[hurts.size() / 2] if not hurts.is_empty() else 0.0,
		"hit_max": hurts[hurts.size() - 1] if not hurts.is_empty() else 0.0, "hits": hurts.size(),
		"lost": hurts.reduce(func(a: float, b: float) -> float: return a + b, 0.0), "casts": casts,
		"skill_share": skill_t / sec, "groggy": groggy, "groggy_share": groggy_s / sec, "timeout": 1 if sec >= LIMIT else 0}


func _mean(runs: Array) -> Dictionary:
	var out := {}
	for k: String in runs[0]:
		var t := 0.0
		for r: Dictionary in runs:
			t += float(r[k])
		out[k] = snappedf(t / float(runs.size()), 0.0001)
	return out
