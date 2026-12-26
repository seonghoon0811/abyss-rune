class_name NamedCase
extends TestCase
## 이름 있는 적 시험이 같이 쓰는 것. 이름이 예순여섯이라 저마다 싸우게 두는 시험은 파일을 셋으로 나눈다(한 파일 10분 제한).


func _world(id: String, mobs := false) -> World:
	World.spawn_default = mobs
	var w := World.new(default_data(), 5, id)
	World.spawn_default = false
	return w


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec * 60.0):
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _place(w: World, nid: String, at: Vector2) -> Enemy:
	var nd := w.data.section("named")
	var foe: Dictionary = nd["foes"][nid]
	var e := w.add_enemy(str(foe["kind"]), at)
	e.apply_named(nid, foe, nd["tiers"][str(foe["tier"])])
	w.give_moves(e)
	return e


## 싸우게 두면 저마다 기술을 섞어 쓰고, 중간 보스는 반 꺾이면 2단계 기술을 쓴다.
func use_moves(part: int, parts: int) -> void:
	var ids: Array = (default_data().section("named")["foes"] as Dictionary).keys()
	for nid: String in ids.filter(func(x: String) -> bool: return ids.find(x) % parts == part):
		var w := _world("test_open")
		var e := _place(w, nid, w.player.pos + Vector2(5, 0))
		e.wake()
		w.player.hp_max = 1e6   # 맨몸 레벨 1이라 중간 보스의 연타 한 번에 쓰러지면 싸움이 끊긴다(g1.3.638)
		w.player.hp = 1e6
		var used := {}
		for half in 2:
			for i in 60 * 45:
				w.player.hp = w.player.hp_max
				if i % 200 == 0:
					w.player.place(e.pos + Vector2.from_angle(float(i)) * (2.0 if i / 200 % 2 == 1 else 4.0 + float(i / 400 % 3) * 2.0))   # 붙어 싸우는 때와 떨어진 때를 번갈아
				w.step(PlayerCmd.new())
				w.events.drain()
				if e.state == Enemy.State.MOVE:
					used[str(e.move["id"])] = true
			if e.tier != "mid" and not opens_late(nid):
				break
			e.hp = e.hp_max * 0.45
		check(used.size() >= e.moves.size() - 1, "%s: 기술 %d 가운데 %d 씀 %s" % [nid, e.moves.size(), used.size(), used.keys()])
		World.release_made()   # 네임드마다 세계 하나 — 놓지 않으면 한 시험에 수십 개가 쌓여 메모리 한도를 넘음


## 체력이 절반이 되어야 처음 나오는 기술이 있는가(떠돌이의 넷째 기술이 그렇다, g1.3.801). 있으면 절반 뒤까지 봐야 다 쓰는지 안다.
func opens_late(nid: String) -> bool:
	var ph: Array = ((default_data().section("named")["foes"][nid] as Dictionary).get("seq", {}) as Dictionary).get("phases", [])
	return ph.size() > 1 and (ph[1] as Dictionary).has("open")
