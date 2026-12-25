extends RefCounted
## 앞 이야기를 마쳐야 서는 보스를 바로 세운다(g1.3.705): 표식의 need(예: m16b_l3&!m16b_boss)에 적힌 깃발을 켠다. 재는 봇과 찍는 봇이 같이 쓴다.


static func ready(w: World) -> void:
	for mk: Dictionary in w.map.markers:
		if str(mk.get("reward", "")) == "boss":
			for need in str(mk.get("need", "")).split("&", false):
				if not need.begins_with("!"):
					w.set_flag(need)
