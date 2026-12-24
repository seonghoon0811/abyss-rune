extends TestCase
## 초반 생존 기준(성훈 님 12-22 15:37 「시작하자마자 나가서 뒤지면 말이 되냐 쪼랩 구간에서 아무것도 안하고 뒤지거나 그러면 모를까」).
## 레벨 1 새 캐릭터가 야영지에서 나가 평타만 친다(피하기·대시·물약·기술 없음). 10분 동안 한 번도 죽으면 안 된다.
## 적 배치·속도·피해·생명 어느 것을 바꿔도 여기서 걸린다. 값을 재 보려면 tests/early_bot.gd.

const RUN := preload("res://tests/early_run.gd")
const MINUTES := 10.0


func _survive(cls: String) -> void:
	var r: Dictionary = RUN.run(GameData.load_default().balance, cls, 3000, MINUTES)
	eq(int(r["deaths"]), 0, "%s 레벨 1, 평타만 10분: 죽지 않는다(죽은 때·레벨·둘레 %s)" % [cls, r["died"]])
	check(int(r["kills"]) >= 60, "%s 10분에 적 60 넘게 쓰러뜨림(%d) — 서 있기만 해서 산 것이 아님" % [cls, r["kills"]])


func test_berserker_first_ten_minutes() -> void:
	_survive("berserker")


func test_hunter_first_ten_minutes() -> void:
	_survive("hunter")


func test_mage_first_ten_minutes() -> void:
	_survive("mage")


## 거꾸로 적 앞에 가만히 서 있으면 죽는다(지켜 주는 것이 무적이 되면 안 됨) — 3초 손을 놓으면 받는 피해가 제값이 된다.
func test_standing_still_kills() -> void:
	var was := Growth.open_all_default
	Growth.open_all_default = false   # 켜 두면 그릇 룬이 저절로 적을 잡아 준다
	var w := World.new(default_data(), 7, "test_open")
	Growth.open_all_default = was
	for i in 4:
		w.add_enemy("beast", w.player.pos + Vector2(3.0, float(i)))
	var cmd := PlayerCmd.new()
	var t := 0.0
	while t < 120.0 and w.player.act != Player.Act.DOWN:
		w.step(cmd)
		w.events.drain()
		t += w.dt
	check(t < 120.0, "밤짐승 넷 앞에 가만히 서 있으면 2분 안에 쓰러진다(%.0f초)" % t)
	check(t > 20.0, "그래도 20초는 버틴다(%.0f초)" % t)


## 몸이 살짝 겹친 적도 계속 때린다(g1.3.225: 틈이 음수가 되면 고를 공격이 없어 영영 멈춰 서 있던 것).
func test_touching_enemy_keeps_attacking() -> void:
	var w := World.new(default_data(), 7, "test_open")
	w.add_enemy("beast", w.player.pos + Vector2(3.0, 0.0))
	var cmd := PlayerCmd.new()
	var late := 0
	while w.time < 40.0:
		w.player.hp = w.player.hp_max
		w.step(cmd)
		for ev in w.events.drain():
			if ev["kind"] == &"player_hurt" and w.time > 20.0:
				late += 1
	check(late >= 4, "붙어 선 밤짐승이 20초 뒤에도 문다(%d번)" % late)
