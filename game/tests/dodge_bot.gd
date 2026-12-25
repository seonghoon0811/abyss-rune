extends SceneTree
## 여러 적이 함께 칠 때 걸어서 피해지나(대시 없이). 무리마다 seeds판 × secs초.
##   godot --headless --path . -s res://tests/dodge_bot.gd -- --packs=husk*6,hound*5+beast_alpha [--lv=3] [--react=0.4] [--speed=6.2] [--secs=45] [--seeds=4] [--human=1]
## human=1: 마우스 하나로 한 곳씩 눌러 피한다(손 움직이는 시간이 따로 더해지니 --react=0.2로). 0 = 공격에 피할 자리와 틈이 있나만 보는 이론값.
## 이름표: 종류*수 를 +로 잇는다. named:<id> = 이름 있는 이, boss:<종류>@<지도> = 그 지도의 보스 기술 묶음.

const RUN := preload("res://tests/dodge_run.gd")


func _initialize() -> void:
	var opt := {"packs": "husk*6", "lv": "3", "react": "0.4", "speed": "6.2", "secs": "45", "seeds": "4", "human": "0"}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	for pack in str(opt["packs"]).split(","):
		var hits := 0
		var struck := 0
		var by := {}
		for s in int(opt["seeds"]):
			var r := one(pack, int(opt["lv"]), 100 + s, float(opt["secs"]), float(opt["react"]), float(opt["speed"]), str(opt["human"]) == "1")
			hits += int(r["hits"])
			struck += int(r["struck"])
			for k: String in r["by"]:
				by[k] = int(by.get(k, 0)) + int(r["by"][k])
		var mins := float(opt["secs"]) * float(opt["seeds"]) / 60.0
		print("DODGE %-34s 공격 %4d · 맞음 %3d (%4.1f%%, 분마다 %.1f) %s" % [pack, struck, hits, 100.0 * hits / maxf(struck, 1), hits / mins, by])
	quit()


static func one(pack: String, lv: int, seed_value: int, secs: float, react: float, speed: float, human := false) -> Dictionary:
	var w := World.new(GameData.load_default(), seed_value, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	w.player.growth.level = lv
	w.player.hp_max = 1e6
	var stand := Vector2(88, -72)
	w.player.place(stand)
	var foes: Array[Enemy] = []
	var n := 0
	for part in pack.split("+"):
		var kind := part.get_slice("*", 0)
		var count := maxi(part.get_slice("*", 1).to_int(), 1) if part.contains("*") else 1
		for i in count:
			var at := w.nav.nearest_walkable(stand + Vector2.from_angle(2.4 * float(n) + float(seed_value)) * (5.0 + 0.6 * float(n % 5)), 2.0)
			n += 1
			var e: Enemy
			if kind.begins_with("named:"):
				var nd := w.data.section("named")
				var foe: Dictionary = nd["foes"][kind.trim_prefix("named:")]
				e = w.add_enemy(str(foe["kind"]), at)
				e.apply_named(kind.trim_prefix("named:"), foe, nd["tiers"][str(foe["tier"])])
				w.give_moves(e)
			elif kind.begins_with("boss:"):
				var bb := w.data.section("boss")
				e = w.add_enemy(kind.trim_prefix("boss:").get_slice("@", 0), at)
				e.apply_rank("boss", w.data.section("spawn"), "시험")
				var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()   # World.give_moves와 같게: 차례와 몸가짐까지
				if bb["seqs"].has(e.kind):
					bc["seq"] = bb["seqs"][e.kind]
				if bb["manners"].has(e.kind):
					bc["manner"] = bb["manners"][e.kind]
				e.set_moves(bb["moves"], bb["kits"].get(e.kind, bb["kits_by_map"].get(kind.get_slice("@", 1), [])), bc)
			else:
				e = w.add_enemy(kind, at)
			e.level = lv
			w.turns.enlist(e)   # 레벨에 맞는 준비 시간·빠르기(게임에서 놓일 때와 같음)
			e.hp_max = 1e6
			e.hp = 1e6
			e.stagger_max = 1e9
			e.poise = true
			e.leash = 1e6
			e.aggro = 60.0
			if e.post != "" and not foes.is_empty():   # 징발군은 한 조로(줄 · 나팔 · 되살리기까지)
				w.join_pack(e, foes[0].pack)
			foes.append(e)
	for e in foes:
		w.rules.post_crew(e)   # 보스는 제 물건(봉인 · 창걸이 · 도관…)과 함께 선다. 없으면 규칙이 허공을 향해 돈다(g1.3.738)
		e.wake()
	return RUN.run(w, foes, secs, react, speed, 1.6, human)
