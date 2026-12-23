extends SceneTree
## 판정 그림 재료: 기술 하나를 쓰고, 둘레 격자에 세운 허수아비마다 받은 피해를 JSON 한 줄로 낸다(그림은 tools/skills/hit_map_draw.py).
## 연출(이펙트)이 없는 기술의 판정 모양을 위에서 본 그림으로 확인할 때 — 화면 캡처가 아니다.
##   godot --headless --path game -s res://tests/hit_map.gd -- --class=mage --only=byeorak,bandi [--evo=a] [--glyphs] [--weapon=sns] < /dev/null
## --weapon: 그 직업의 다른 무기(balance classes.<직업>.kits)를 쥐고 그 무기의 기술을 그린다(12-23 새 무기).
## 달(만월 강림)은 「오래 뜬 달」이 12초라 13.4초 잰다. 과녁은 생명 100만·자리 고정이라 오래 재도 집으로 돌아가 차오르지 않는다.
## --glyphs: 쓰기 전에 문자 둘을 미리 새김(문자를 딛고·걷고·읽는 기술용). 과녁은 움직이지 않음.
## --wounds=n: 쓰기 전에 과녁마다 쌍도끼 상처 n개(상처를 터뜨리는 기술용, 12-23).

var _cls := "mage"
var _only: PackedStringArray = []
var _evo := ""
var _glyphs := false
var _weapon := ""
var _wounds := 0
var _aim := 8.0   ## --aim=m: 커서를 앞 m에(기본 8 — 쌍익 투척처럼 커서 거리를 따르는 기술을 가까이서 볼 때)
const SECS := {"boreumdal": 13.4, "deungdae": 8.8, "ieumjul": 6.0, "byeorak": 3.0, "haetgwi": 2.8, "geuneul": 2.6,
	"bitjang": 5.4, "bitgil": 4.8, "dolpalmae": 3.6, "doldam": 4.5, "barammaki": 4.6, "moli": 4.0, "milmul": 3.4,
	"maetdol": 4.8, "goljjagi": 8.0, "baramgaebi": 4.4, "byeorang": 3.4, "supgil": 2.8, "ure": 4.6, "gorang": 4.9,   # 양손도끼 진화(328): 남는 장판·늦은 판정까지
	"mulre": 3.6, "ssonsal": 7.5, "jebi": 4.0, "talchum": 5.6, "sinbaram": 7.8,   # 쌍도끼(334): 다시 쓰기·남는 장판·끝 돌풍까지
	"gawi": 3.2, "bongsunga": 3.8, "noeul": 4.2, "ttakttaguri": 2.2, "nanjang": 1.6,
	"buchaetsal": 1.7, "jaengeoleum": 3.4, "bulttong": 2.5, "gongjungjebi": 1.4, "bamsongi": 4.0, "twibap": 2.6,   # 쌍석궁(348): 남는 장판·잔상·뇌관까지
	"jangdaebi": 2.6, "geomijul": 4.8, "juldaleum": 5.4, "baramkkot": 4.6, "olmu": 3.5, "beoljip": 5.8}   # 쌍도끼 진화(336): 남는 잔상·찢긴 길·긴 저녁·행렬까지


func _initialize() -> void:
	GameData.wip_force = true   # 연출 전 기술도 그린다
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"class": _cls = v
			"only": _only = v.split(",")
			"evo": _evo = v
			"glyphs": _glyphs = true
			"weapon": _weapon = v
			"wounds": _wounds = int(v)
			"aim": _aim = float(v)
	World.spawn_default = false
	var d0 := GameData.load_default()
	d0.class_id = _cls
	d0.weapon_id = _weapon
	var pool := d0.skill_pool(_cls)
	for id: String in pool:
		if (pool[id] as Dictionary).get("kind", "") != "art" or (not _only.is_empty() and not _only.has(id)):
			continue
		print(JSON.stringify(_map(id, str(pool[id].get("name", id)))))
	quit()


func _map(id: String, nm: String) -> Dictionary:
	var d := GameData.load_default()
	d.class_id = _cls
	var w := World.new(d, 7, "test_open")
	w.auto_on = false
	if _weapon != "":
		w.player.since_fight = 99.0
		w.set_weapon(_weapon)
	var pl := w.player
	pl.rune = pl.rune_max
	pl.crit = 0.0
	var o := pl.pos
	var foes: Array[Enemy] = []
	var at: Array = []
	for gx in range(-8, 17, 2):
		for gy in range(-10, 11, 2):
			var p := Vector2(gx, gy)
			if p.length() < 1.5:
				continue
			var e := w.add_enemy("dummy", o + p)
			e.aggro = 0.0
			e.hp_max = 1e6
			e.hp = 1e6
			if _wounds > 0:
				e.add_wound(_wounds, 10, 99.0)
			foes.append(e)
			at.append([p.x, p.y])
	if _glyphs:
		for g: Vector2 in [Vector2(5, 3), Vector2(9, -2)]:
			w.combat.add_zone({"kind": "glyph", "glyph": "frost", "r": 2.4, "time": 9.0}, o + g, "skill", &"skill_e")
	pl.equip_skill(&"skill_w", id)
	var g2 := pl.growth
	g2.set_open_all(false)
	var def: Dictionary = pl.skills[&"skill_w"]
	g2.level = maxi(45, int(def.get("lv", 1)))
	g2.path = str(def.get("path", ""))
	g2.learned[id] = 5 if _evo.length() == 2 else 3
	if _evo != "":
		g2.evo[id] = _evo.substr(0, 1)
	pl.rebuild_skills()
	var c := PlayerCmd.new()
	c.cursor = o + Vector2(_aim, 0)
	c.presses[&"skill_w"] = true
	var zones: Array = []
	var lines: Array = []
	var charge: bool = pl.skills[&"skill_w"].get("charge") is Dictionary
	var recast: bool = pl.skills[&"skill_w"].get("recast") is Dictionary
	var secs := float(SECS.get(id, 3.0))
	if _evo != "":   # 진화가 늘인 시간(더 떠 있기·긴 잔상·두 번째 신호)까지 — 6초 넘는 장판(덫 15초 등)은 빼고 셈(g1.3.353)
		var ed: Dictionary = pl.skills[&"skill_w"]
		secs = maxf(secs, float(ed.get("time", 0.0)) + 0.6)
		for s: Dictionary in ed.get("strikes", []):
			if str(s.get("shape", "")) == "zone" and float(s.get("time", 0.0)) < 6.0:
				secs = maxf(secs, float(s.get("t", 0.0)) + float(s.get("time", 0.0)) + 1.6)
	for i in int(secs / w.dt):
		if charge and w.time < 2.7:
			c.holds[&"skill_w"] = true   # 누르고 버팀(불락의 성벽)·끝까지 당김
		elif charge:
			c.holds.clear()
		if recast and pl.act == Player.Act.FREE and int(pl.recast_n.get(&"skill_w", 0)) > 0:
			c.presses[&"skill_w"] = true   # 다시 쓰기(천벽 b2 넘어뜨림 등)
		w.step(c)
		c.clear_presses()
		for k in foes.size():   # 과녁은 제자리(맞고 다가오지 않게)
			foes[k].pos = o + Vector2(at[k][0], at[k][1])
		for ev in w.events.drain():
			if ev["kind"] == &"zone_add":
				var zp: Vector2 = ev["pos"] - o
				var zd: Vector2 = ev.get("dir", Vector2.RIGHT)
				var pts: Array = []
				for q: Vector2 in ev.get("posts", []):
					pts.append([(q - o).x, (q - o).y])
				zones.append([zp.x, zp.y, float(ev["r"]), str(ev.get("zkind", "")), float(ev.get("length", 0.0)), zd.x, zd.y, pts])
			elif ev["kind"] == &"delayed_strike" or ev["kind"] == &"skill_strike":
				var a: Vector2 = (ev.get("a", ev.get("from", o)) as Vector2) - o
				var b: Vector2 = (ev.get("b", ev.get("to", o)) as Vector2) - o
				lines.append([a.x, a.y, b.x, b.y, float(ev.get("radius", 0.0)), str(ev.get("shape", ""))])
	var dmg: Array = []
	for e in foes:
		dmg.append(roundi(1e6 - e.hp))
	var end: Vector2 = pl.pos - o
	return {"id": id, "name": nm, "evo": _evo, "at": at, "dmg": dmg, "zones": zones, "end": [end.x, end.y], "glyphs": _glyphs, "aim": _aim}
