extends SceneTree
## 적이 나를 알아채는가(성훈 님 12-22 15:58 「몬스터들도 나를 인식하고 오지 않아」): 들판 무리마다 둘레 여덟 쪽·세 거리(4·6·8m)에 서 보고
## 5초 안에 깨는지, 15초 안에 곁(3m)까지 오는지 센다. 안 깬 까닭을 가름: 담에 가림 / 길 없음 / 거리.
##   godot --headless --path game -s res://tests/notice_probe.gd -- [--maps=field_01] [--every=3]

var _maps := ["field_01"]
var _every := 3


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			_maps = Array(a.substr(7).split(","))
		elif a.begins_with("--every="):
			_every = a.substr(8).to_int()
	var data := GameData.load_default()
	for m: String in _maps:
		_probe(data, m)
	quit()


func _probe(data: GameData, map_id: String) -> void:
	var w := World.new(data, 11, map_id)
	w.auto_on = false
	var pl := w.player
	pl.hp_max = 1.0e7
	var cmd := PlayerCmd.new()
	var t := {"spots": 0, "woke": 0, "came": 0, "wall": 0, "wall_woke": 0, "wall_came": 0, "nopath": 0, "stuck": 0}
	var bad: PackedStringArray = []
	var firsts: Array[Enemy] = []
	var packs := {}
	for e in w.enemies:
		if not packs.has(e.pack):
			packs[e.pack] = true
			firsts.append(e)
	var all := w.enemies.duplicate()
	for i in range(0, firsts.size(), _every):
		var e := firsts[i]
		var keep: Array[Enemy] = []   # 이 무리만 남겨 재고, 끝나면 되돌린다
		for o: Enemy in all:
			if o.pack == e.pack:
				keep.append(o)
		w.enemies = keep
		for k in 8:
			var r: float = [4.0, 6.0, 8.0][k % 3]
			var at := e.home + Vector2.from_angle(TAU * k / 8.0) * r
			if not w.nav.walkable(at) or w.in_safe(at):
				continue
			for o in keep:
				o.teleport(o.home)
				o.hp = o.hp_max
				o.cd_t = 0.0
				o._enter(Enemy.State.IDLE)
			var clear := w.nav.line_clear(e.home, at)
			var path := w.nav.find_path(e.home, at)
			pl.place(at)
			pl.hp = 1.0e7
			t["spots"] += 1
			if not clear:
				t["wall"] += 1
				if path.is_empty():
					t["nopath"] += 1
			var woke := false
			var came := false
			for s in int(15.0 / w.dt):
				w.step(cmd)
				pl.pos = at
				w.events.drain()
				for o in keep:
					if o.state != Enemy.State.IDLE and o.state != Enemy.State.DEAD:
						woke = true
					if o.pos.distance_to(at) < 3.0 + (float(o.shot.get("range", 0.0)) if clear else 0.0):
						came = came or woke
				if w.map.id != map_id:
					print("지도가 바뀜 ", at)
					return
				if came or (s > 300 and not woke):
					break
			if woke:
				t["woke"] += 1
				t["wall_woke"] += 0 if clear else 1
			if came:
				t["came"] += 1
				t["wall_came"] += 0 if clear else 1
			elif not path.is_empty():
				t["stuck"] += 1
				if bad.size() < 12:
					bad.append("%s %.0f,%.0f → %.0f,%.0f %s깸%s 지금 %s 상태%d 거리%.1f 눈길%s 길%d" % [e.kind, e.home.x, e.home.y, at.x, at.y, "담 " if not clear else "", woke, e.pos.round(), e.state, e.pos.distance_to(at), w.nav.line_clear(e.pos, at), path.size()])
	print(map_id, " ", t)
	print("  못 온 곳: ", "\n    ".join(bad))
