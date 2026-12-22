class_name Settings
extends RefCounted
## 사람이 고른 설정(g1.3.130~131, 7단계 UI·UX 기준서 10장). user://settings.cfg에 저장 — 그래픽 단계(Graphics)와 같은 파일, 다른 칸.
## 실제로 작동하는 것만 둔다(작동 안 하는 칸 금지). 화면 쪽은 이 값을 읽기만 한다.

const PATH := "user://settings.cfg"
const SECTION := "play"

## 화면
static var brightness := 1          ## 0 어둡게 · 1 기본 · 2 밝게(카메라 노출)
static var cursor_size := 1         ## 마우스 커서 0 작게 · 1 보통 · 2 크게 · 3 아주 크게(CursorArt.SIZES)
## 전투 보기
static var shake := 1.0             ## 화면 흔들림 배율 0~1
static var damage_numbers := 0      ## 0 켬 · 1 큰 숫자만(치명·내가 받은 피해) · 2 끔
static var orb_numbers := 0         ## 그릇 숫자: 0 숫자 · 1 백분율 · 2 끔
static var enemy_outline := false   ## 적 공격 테두리 강조(색약 보조) — 예고 흰 테를 두껍게
## 소리(g1.3.178): 0~1, 0.1씩. 버스별 음량 = SoundDirector가 읽어 바로 건다
static var vol_master := 0.8
static var vol_music := 0.7
static var vol_amb := 0.8
static var vol_sfx := 1.0
static var vol_voice := 1.0
const VOL_KEYS := ["vol_master", "vol_music", "vol_amb", "vol_sfx", "vol_voice"]
## 키: 동작 → "key:Q" 같은 표기 하나(input.json 기본을 덮음). 비어 있으면 기본
static var keys: Dictionary = {}

static var _loaded := false

const BRIGHTNESS_EXPOSURE := [0.82, 1.0, 1.2]
const LABELS := {
	"brightness": ["어둡게", "기본", "밝게"],
	"cursor_size": ["작게", "보통", "크게", "아주 크게"],
	"damage_numbers": ["켬", "큰 숫자만", "끔"],
	"orb_numbers": ["숫자", "백분율", "끔"],
	"enemy_outline": ["끔", "켬"],
}


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	brightness = clampi(int(cfg.get_value(SECTION, "brightness", brightness)), 0, 2)
	cursor_size = clampi(int(cfg.get_value(SECTION, "cursor_size", cursor_size)), 0, 3)
	shake = clampf(float(cfg.get_value(SECTION, "shake", shake)), 0.0, 1.0)
	damage_numbers = clampi(int(cfg.get_value(SECTION, "damage_numbers", damage_numbers)), 0, 2)
	orb_numbers = clampi(int(cfg.get_value(SECTION, "orb_numbers", orb_numbers)), 0, 2)
	enemy_outline = bool(cfg.get_value(SECTION, "enemy_outline", enemy_outline))
	for vk: String in VOL_KEYS:
		set_vol(vk, float(cfg.get_value("sound", vk, get_vol(vk))))
	var k: Variant = cfg.get_value("keys", "map", {})
	keys = (k as Dictionary).duplicate() if k is Dictionary else {}


static func save_all() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # 그래픽 단계 칸은 그대로 둔다
	cfg.set_value(SECTION, "brightness", brightness)
	cfg.set_value(SECTION, "cursor_size", cursor_size)
	cfg.set_value(SECTION, "shake", shake)
	cfg.set_value(SECTION, "damage_numbers", damage_numbers)
	cfg.set_value(SECTION, "orb_numbers", orb_numbers)
	cfg.set_value(SECTION, "enemy_outline", enemy_outline)
	for vk: String in VOL_KEYS:
		cfg.set_value("sound", vk, get_vol(vk))
	cfg.set_value("keys", "map", keys)
	cfg.save(PATH)


## 피해 숫자를 띄울까. crit·to_player = 「큰 숫자」.
static func show_number(crit: bool, to_player: bool) -> bool:
	match damage_numbers:
		0:
			return true
		1:
			return crit or to_player
	return false


## input.json의 actions에 사람이 바꾼 키를 덮은 사본(InputRouter.build_input_map에 그대로 넘긴다).
## 바꾼 동작은 첫 키만 바뀌고 둘째 키부터는 그대로(지금 input.json은 동작마다 키 하나).
static func merged_input(base: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	var actions: Dictionary = out.get("actions", {})
	for a: Variant in keys:
		if actions.has(a):
			var list: Array = (actions[a] as Array).duplicate()
			if list.is_empty():
				list.append(str(keys[a]))
			else:
				list[0] = str(keys[a])
			actions[a] = list
	out["actions"] = actions
	return out


static func get_vol(key: String) -> float:
	match key:
		"vol_master":
			return vol_master
		"vol_music":
			return vol_music
		"vol_amb":
			return vol_amb
		"vol_sfx":
			return vol_sfx
		"vol_voice":
			return vol_voice
	return 1.0


static func set_vol(key: String, v: float) -> void:
	v = snappedf(clampf(v, 0.0, 1.0), 0.1)
	match key:
		"vol_master":
			vol_master = v
		"vol_music":
			vol_music = v
		"vol_amb":
			vol_amb = v
		"vol_sfx":
			vol_sfx = v
		"vol_voice":
			vol_voice = v
