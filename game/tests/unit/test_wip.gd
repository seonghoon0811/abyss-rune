extends TestCase
## 연출 전 스위치(12-23): 정의에 wip true인 기술(전직 열둘 · 지팡이 새 몸 기술 여섯)은 balance growth.wip_on이 꺼진 판에서 빠지고,
## 직업의 wip_off(처음 칸 · 열리는 레벨)로 이전 판(317)처럼 시작한다. 성훈 님이 받는 판 = 꺼진 판.
## 다른 시험은 GameData.wip_force(run_tests.gd가 켬)로 다 켠 데이터를 본다 — 여기서만 잠시 끈다.


func _shipped() -> GameData:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	return d


func _wip_ids(d: GameData) -> Array:
	var out := []
	var classes: Dictionary = d.balance["classes"]
	for cid: String in classes:
		if cid.begins_with("_") or not classes[cid] is Dictionary:
			continue
		for pool: String in GameData.POOLS:
			var p: Dictionary = (classes[cid] as Dictionary).get(pool, {})
			for id: String in p:
				if p[id] is Dictionary and bool((p[id] as Dictionary).get("wip", false)):
					out.append(id)
	return out


## 받는 판은 스위치가 꺼져 있다(그래픽을 다시 시작해 연출을 붙일 때 켬).
func test_switch_off_in_balance() -> void:
	var d := _shipped()
	check(d.ok(), "꺼진 판도 데이터 검사 통과: " + d.describe_problems())
	eq(bool(d.balance["growth"].get("wip_on", true)), false, "growth.wip_on = false")


## 꺼진 판: 연출 전 기술이 하나도 없고, 켠 판에는 열여덟 그대로.
func test_wip_arts_dropped() -> void:
	var on := default_data()
	var ids := _wip_ids(on)
	check(ids.size() >= 18, "켠 판에 연출 전 기술 열여덟 이상(지금 %d)" % ids.size())
	var classes: Dictionary = on.balance["classes"]
	for cid: String in ["berserker", "hunter", "mage"]:   # 꺼진 것은 새 무기(검과 방패·양손도끼·쌍도끼·쌍석궁·대쇠뇌 — 모델·동작 전) 기술뿐
		for pool: String in GameData.POOLS:
			var pd: Dictionary = (classes[cid] as Dictionary).get(pool, {})
			for id: String in pd:
				var def: Variant = pd[id]
				if def is Dictionary and bool((def as Dictionary).get("wip", false)):
					check((def as Dictionary).has("weapon") or str((def as Dictionary).get("path", "")).get_slice(".", 0) in ["sns", "ga", "da", "hx", "hvx"],
						"%s %s: 꺼진 기술은 새 무기 것" % [cid, id])
	# g1.3.556: 길잡이 전직 셋은 제 동작(405)·이펙트(PR 54)가 붙어 켬.
	# g1.3.562: 파수꾼 전직 넷도 — 이펙트 스레드가 몸을 가리던 불 벽·용암 판을 고침(n8oeog 5e619874), Forward+ 게임 화면으로 확인.
	# 빗발꾼 둘째 기술 멸망의 화살비(eoksu)는 제 동작 h_rain(388) + 이펙트(같은 커밋)가 붙어 같이 켬 → 지금 꺼진 것은 새 무기 기술뿐
	for id: String in ["saetbyeol", "oejul", "yeoubi", "hwatotbul", "deulbul", "hankal", "gareuma", "eoksu"]:
		check(not ids.has(id), "%s는 켜짐(연출 붙음)" % id)
	var off := _shipped()
	eq(_wip_ids(off).size(), 0, "꺼진 판엔 연출 전 기술 없음")
	for cid: String in ["berserker", "hunter", "mage"]:
		var pool := off.skill_pool(cid)
		for id: String in ids:
			check(not pool.has(id), "%s 기술 묶음에 %s 없음" % [cid, id])


## 점등사는 기술 열둘에 제 동작과 이펙트가 다 붙어(g1.3.508) 받는 판에서도 모두 나오고, 처음 칸이 시트대로다.
func test_mage_all_on() -> void:
	var off := _shipped()
	eq(off.skill_pool("mage").size(), default_data().skill_pool("mage").size(), "점등사 기술 수 = 다 켠 판")
	eq(str(off.loadout("mage")["skill_q"]), "byeorak", "Q = 뇌전 각인")
	eq(int(off.skill_pool("mage")["doenseori"]["lv"]), 3, "서리 각인은 시트대로 레벨 3")


## 꺼진 판: 세 직업 모두 처음 칸이 모두 있는 기술이고, 레벨 1 주인공이 Q를 쓸 수 있다.
func test_shipped_loadouts_valid() -> void:
	var off := _shipped()
	for cid: String in ["berserker", "hunter", "mage"]:
		var lo := off.loadout(cid)
		var pool := off.skill_pool(cid)
		for k: String in lo:
			check(pool.has(str(lo[k])), "%s %s 칸 기술 %s가 있음" % [cid, k, lo[k]])
		off.class_id = cid
		var w := World.new(off, 3, "test_open")
		w.auto_on = false
		var pl := w.player
		check(pl.skills.has(&"skill_q"), "%s 레벨 1 Q 칸이 있음" % cid)
		pl.rune = pl.rune_max
		var c := PlayerCmd.new()
		c.cursor = pl.pos + Vector2(4, 0)
		c.presses[&"skill_q"] = true
		w.step(c)
		check(pl.act == Player.Act.SKILL, "%s 레벨 1에서 Q를 씀" % cid)


## 꺼진 판: 전직 갈래는 남아 있어도(성장 틀) 그 기술은 배울 수 없다 — 기술 묶음에 없으니 창에도 안 나옴.
func test_path_skills_absent() -> void:
	var off := _shipped()
	var paths: Dictionary = off.balance["growth"]["paths"]
	for pid: String in ["sns.seongbyeokjigi"]:   # 새 무기 갈래(모델·동작 전)
		var p: Dictionary = paths[pid]
		var cid := str(p["cls"])
		check(not off.skill_pool(cid).has(str(p["adv1"])), "%s 대표 기술 꺼짐" % pid)
	# 점등사 전직(g1.3.404) · 길잡이 별잡이·빗발꾼(g1.3.556) · 파수꾼 화톳지기·가름꾼(g1.3.562) 대표 기술은 연출이 붙어 켬
	for pid: String in ["staff.deungdaejigi", "staff.hoekjapi", "bow.byeoljapi", "bow.bitbalkkun", "gs.hwatotjigi", "gs.gareumkkun"]:
		var p: Dictionary = paths[pid]
		check(off.skill_pool(str(p["cls"])).has(str(p["adv1"])), "%s 대표 기술 켜짐" % pid)
