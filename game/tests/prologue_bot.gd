extends SceneTree
## 프롤로그 길을 레벨 1로 걸어 보는 봇: 보이는 적은 평타로만 잡고(기술·물약 없음), 없으면 길을 따라 동쪽으로.
##   godot --headless --path game -s res://tests/prologue_bot.gd -- [--class=hunter] [--seeds=6] [--rush]
## 결과: 불가에서 깨어나 첫 말이 끝날 때까지 걸린 시간 · 자리마다 닿은 시각 · 쓰러진 수 · 가장 적었던 생명. --rush = 싸우지 않고 달리기만.

const Hand := preload("res://tests/human_hand.gd")
var _listen := false   ## --listen = 말이 나오는 동안 싸움이 없으면 서서 듣는다(가장 느긋한 사람)
var _after := 0.0
var _script := false   ## --script = 나온 말을 시각과 함께

func _initialize() -> void:
	var cls := ["berserker", "hunter", "mage"]
	var seeds := 6
	var rush := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--class="):
			cls = [a.substr(8)]
		elif a.begins_with("--seeds="):
			seeds = a.substr(8).to_int()
		elif a == "--listen":
			_listen = true
		elif a == "--script":
			_script = true
		elif a.begins_with("--after="):   # 깨어난 뒤 이만큼(초) 더 해서 첫 들판에서 싸우는 데까지 잇는다
			_after = a.substr(8).to_float()
		elif a == "--rush":
			rush = true
	for c: String in cls:
		for s in seeds:
			_run(c, 100 + s, rush)
	quit()


func _run(c: String, sd: int, rush: bool) -> void:
	var data := GameData.load_default()
	data.class_id = c
	World.spawn_default = true
	var w := World.new(data, sd)
	var g := Growth.new(data.balance["growth"], c)
	g.set_open_all(false)
	w.player.set_growth(g)
	Prologue.begin(w)
	var goal := Vector2(-41, -6)
	var low := 1.0
	var downs := 0
	var kills := 0
	var fight := 0.0
	var hit_at := 0.0   # 마지막으로 싸운 때 → 싸움이 끊긴 가장 긴 동안
	var calm := 0.0
	var calm_from := 0.0
	var at_id := -1
	var at_hp := 0.0
	var at_t := 0.0
	var skip := {}
	var seen := {}
	var times: Array[String] = []
	var said: Array[String] = []
	var talk := 0.0
	var hand := Hand.new(sd)   # 사람 손: 마우스 하나, 한 번에 한 곳(tests/human_hand.gd)
	var woke := -1.0
	var kills0 := 0
	while w.time < 420.0 + _after:
		var cmd := PlayerCmd.new()
		var foe: Enemy = null
		var reach := 13.0
		for e in w.active:
			if e.targetable() and w.time >= float(skip.get(e.id, 0.0)) and e.pos.distance_to(w.player.pos) < reach:
				reach = e.pos.distance_to(w.player.pos)
				foe = e
		if foe != null and not rush:
			cmd.attack_held = true
			cmd.attack_pressed = w.player.attack_target != foe.id
			if foe.id != at_id or foe.hp < at_hp:
				at_t = 0.0
			at_id = foe.id
			at_hp = foe.hp
			at_t += w.dt
			fight += w.dt
			if w.time - hit_at > calm and hit_at > 0.0:
				calm = w.time - hit_at
				calm_from = hit_at
			hit_at = w.time
			if at_t > 6.0:
				skip[foe.id] = w.time + 20.0   # 벽 너머: 잠깐 두고 간다
			cmd.cursor = foe.pos
			cmd.target_id = foe.id
		elif not (_listen and w.tale.line):
			var to := goal if w.map.id == "ash_01" else Vector2(-66, -4)
			cmd.move_pressed = int(w.time / w.dt) % 20 == 0
			cmd.move_held = true
			cmd.cursor = to
			var path := w.nav.find_path(w.player.pos, to) if cmd.move_pressed or not seen.has("step") else PackedVector2Array()
			if not path.is_empty():
				var next := path[0]
				for p in path:
					next = p
					if p.distance_to(w.player.pos) > 2.0:
						break
				seen["step"] = next
			cmd.cursor = w.player.pos + (Vector2(seen["step"]) - w.player.pos).normalized() * 6.0
		var was := w.player.act == Player.Act.DOWN
		w.step(hand.act(w, cmd))
		for ev: Dictionary in w.events.drain():
			if ev["kind"] == &"quest_line" and str(ev["scene"]).begins_with("pro:"):
				talk += float(ev["time"])
				said.append("%.0f초 [%s] %s: %s" % [w.time, str(ev["scene"]).trim_prefix("pro:"), ev["who"], ev["text"]])
			if ev["kind"] == &"hit" and bool(ev.get("died", false)):
				kills += 1
		low = minf(low, w.player.hp / w.player.hp_max)
		if not was and w.player.act == Player.Act.DOWN:
			downs += 1
		for mk in w.map.markers_of("spot"):
			if str(mk["id"]).begins_with("pro_") and not seen.has(mk["id"]) and w.player.pos.distance_to(MapDef.marker_pos(mk)) < 9.0:
				seen[mk["id"]] = true
				times.append("%s %.0f초" % [str(mk["id"]).trim_prefix("pro_"), w.time])
		if w.flags.has("pro_woke"):
			if woke < 0.0:
				woke = w.time
				kills0 = kills
			if _after <= 0.0 or w.time > woke + _after:
				break
			if seen.has("out_step") and int(w.time / w.dt) % 60 != 0:
				continue
			seen["out_step"] = true   # 깨어난 뒤: 야영지를 걸어 나가 가장 가까운 적에게(처음 하는 사람의 다음 걸음)
			var best := INF
			for e in w.enemies:
				if e.targetable() and e.pos.distance_to(w.player.pos) < best:
					best = e.pos.distance_to(w.player.pos)
					goal = e.pos
	print("%s 시드 %d · %.0f초(싸움 %.0f초, 가장 길게 끊긴 싸움 %.0f초부터 %.0f초 동안) · 쓰러짐 %d · 가장 적은 생명 %.0f%% · 잡음 %d · 레벨 %d · %s · 말 %.0f초 %d줄" % [c, sd, w.time, fight, calm_from, calm, downs, low * 100.0, kills, w.player.level, ", ".join(times), talk, said.size()])
	if _after > 0.0:
		print("   깨어난 뒤 %.0f초: 잡음 %d · 자리 %s (%.0f, %.0f) · 레벨 %d · 살아 있음 %s" % [w.time - woke, kills - kills0, w.map.id, w.player.pos.x, w.player.pos.y, w.player.level, w.player.act != Player.Act.DOWN])
	if _script:
		print("\n".join(said))
	w.release_made()
