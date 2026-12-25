extends RefCounted
## 앞 이야기를 마쳐야 서는 보스를 바로 세운다(g1.3.705): 표식의 need(예: m16b_l3&!m16b_boss)에 적힌 깃발을 켠다. 재는 봇과 찍는 봇이 같이 쓴다.


## kind = 세울 보스의 종류(한 지도에 보스가 둘일 때: 봉인된 하강로의 수문장과 키난). 비우면 지도의 첫 보스.
static func ready(w: World, kind := "") -> void:
	for mk: Dictionary in w.map.markers:
		if str(mk.get("reward", "")) != "boss":
			continue
		var own: Array = mk.get("mobs", Spawner.BOSS_BY_MAP.get(World.base_map_id(w.map.id), []))
		if kind != "" and not own.any(func(m: Array) -> bool: return str(m[0]) == kind):
			continue
		for need in str(mk.get("need", "")).split("&", false):
			if not need.begins_with("!"):
				w.set_flag(need)
		return
