extends SceneTree
## 「나오자마자 몹이 몰려와 바로 죽는다」(성훈 님 12-22 15:35, 가라앉은 마을 화면) 재기: 레벨 1 주인공이 빈터에서 짐승 여덟
## (우두머리 정예·네임드 하나씩, 들개 셋, 밤짐승 셋)과 만난다. 규칙을 하나씩 더하며 쓰러질 때까지의 초와 가장 아픈 1초를 잰다.
##   godot --headless --path game -s res://tests/ambush_bot.gd -- [--seeds=10]
## 행동: 서 있기 = 아무것도 안 함(버티는 초) · 평타만 = 가까운 적부터 평타, 피하기·물약 없음.

const Hand := preload("res://tests/human_hand.gd")
const CASES := ["지금까지", "+순번", "+다가오는 박자", "+준비 동작"]
const PACK := [["beast_alpha", "elite"], ["beast_alpha", "named"], ["hound", ""], ["hound", ""], ["hound", ""],
	["beast", ""], ["beast", ""], ["beast", ""]]
const LIMIT := 60.0
var _seeds := 10


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			_seeds = a.substr(8).to_int()
	Growth.open_all_default = false   # 새 캐릭터 그대로: 배운 기술·그릇 룬 없음
	var base := GameData.load_default()
	print("직업 행동 경우 | 첫 맞음(초) 첫 맞음부터 버틴 초 쓰러진 판 가장 아픈 1초(생명%) 쓰러뜨린 적")
	for cls: String in ["berserker", "hunter", "mage"]:
		for stand: bool in [true, false]:
			for c in CASES.size():
				var data := GameData.from_dicts(_balance(base, c), base.input)
				var sum := [0.0, 0.0, 0, 0.0, 0]
				for s in _seeds:
					var r := _run(data, cls, stand, c, 500 + s)
					for i in 5:
						sum[i] += r[i]
				var n := float(_seeds)
				print("%s %s %s | %.1f  %.1f  %d/%d  %.0f%%  %.1f" % [cls, "서 있기" if stand else "평타만", CASES[c], sum[0] / n, sum[1] / n,
					sum[2], _seeds, sum[3] / n, sum[4] / n])
	quit()


## 경우마다 앞 경우에 규칙 하나씩 더한다.
static func _balance(base: GameData, c: int) -> Dictionary:
	var bal := base.balance.duplicate(true)
	var tu: Dictionary = bal["turns"]
	tu["break_on"] = false
	if c <= 1:
		tu["notice"] = 0.0
	for t: Dictionary in tu["tiers"]:
		if c <= 1:
			t.merge({"gap": 0.0, "settle": 0.0, "aggro_max": 60.0, "run_k": 1.0, "run_max": 20.0}, true)
		if c <= 2:
			t["windup_k"] = 1.0
			t["named_tempo"] = 1.0
	return bal


func _run(data: GameData, cls: String, stand: bool, c: int, seed_value: int) -> Array:
	World.spawn_default = false
	var w := World.new(data, seed_value, "test_open")
	w.set_class(cls)
	var pl := w.player
	var foes: Array[Enemy] = []
	for i in PACK.size():
		var e := w.add_enemy(str(PACK[i][0]), pl.pos + Vector2.from_angle(-2.4 + 0.22 * i) * (8.0 + 0.6 * (i % 3)))
		e.apply_rank(str(PACK[i][1]), data.section("spawn"), "")
		w.give_moves(e)
		e.leash = 99.0
		if c > 0:
			w.turns.enlist(e)
		foes.append(e)
	for e in foes:
		e.wake()
	var cmd := PlayerCmd.new()
	var hand := Hand.new(seed_value)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var first := -1.0
	var worst := 0.0
	var recent: Array = []
	while w.time < LIMIT:
		cmd.clear_presses()
		cmd.attack_held = false
		cmd.target_id = -1
		cmd.cursor = pl.pos
		if not stand:
			var best: Enemy = null
			for e in foes:
				if e.targetable() and (best == null or e.pos.distance_squared_to(pl.pos) < best.pos.distance_squared_to(pl.pos)):
					best = e
			if best == null:
				break
			cmd.cursor = best.pos
			cmd.target_id = best.id
			cmd.attack_held = true
			cmd.attack_pressed = pl.attack_target != best.id
		w.step(hand.act(w, cmd))
		for ev in w.events.drain():
			if ev["kind"] == &"player_hurt":
				if first < 0.0:
					first = w.time
				recent.append([w.time, float(ev["dmg"])])
		while not recent.is_empty() and w.time - float(recent[0][0]) > 1.0:
			recent.pop_front()
		var sum := 0.0
		for h: Array in recent:
			sum += float(h[1])
		worst = maxf(worst, sum / pl.hp_max * 100.0)
		if pl.act == Player.Act.DOWN:
			break
	return [first, w.time - first, 1 if pl.act == Player.Act.DOWN else 0, worst, w.kills]
