class_name TargetFrame
extends Control
## 화면 위 가운데 대상 띠(디아블로4식): 커서 아래 적, 없으면 마지막으로 벤 적(2.5초)의 이름·등급·체력.
## 네임드·보스는 더 넓고 굵은 띠 + 금빛 이름. 줄어든 체력은 밝은 띠가 천천히 따라 내려온다(맞힌 양이 보이게).

const FONT: Font = preload("res://assets/fonts/NotoSansKR-Bold.ttf")
const BONE := Color(0.88, 0.82, 0.68)
const RANK_TAG := {"normal": "", "elite": "정예", "named": "네임드", "boss": "수문장"}

var world: World
var hover_id := -1
var _last_id := -1
var _last_t := 9.0
var _lag := 1.0
var _shown_id := -1
var _alpha := 0.0


func setup(w: World) -> void:
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -260
	offset_right = 260
	offset_top = 14
	offset_bottom = 70


## 지금 적 머리 막대가 떠 있나(싸우는 중) — 구역 이름 띠가 화면 위쪽 적 이름과 겹치지 않게 HUD가 묻는다(g1.3.22).
func engaged() -> bool:
	return _alpha > 0.05


func on_hit(id: int) -> void:
	_last_id = id
	_last_t = 0.0


func tick(delta: float) -> void:
	_last_t += delta
	var id := hover_id if hover_id >= 0 else (_last_id if _last_t < 2.5 else -1)
	var e := world.enemy_by_id(id) if id >= 0 else null
	if e != null and e.state == Enemy.State.DEAD and _last_t > 0.8 and id != hover_id:
		e = null
	if e != null:
		if e.id != _shown_id:
			_shown_id = e.id
			_lag = e.hp / maxf(e.hp_max, 1.0)
		_alpha = move_toward(_alpha, 1.0, delta * 8.0)
	else:
		_alpha = move_toward(_alpha, 0.0, delta * 4.0)
	var cur := world.enemy_by_id(_shown_id) if _shown_id >= 0 else null
	if cur != null:
		var k := clampf(cur.hp / maxf(cur.hp_max, 1.0), 0.0, 1.0)
		_lag = k if k > _lag else move_toward(_lag, k, delta * 0.6)
	modulate.a = _alpha
	queue_redraw()


func _draw() -> void:
	if _shown_id < 0:
		return
	var e := world.enemy_by_id(_shown_id)
	if e == null:
		return
	var big := e.rank == "named" or e.rank == "boss"
	var w := size.x if big else size.x * 0.7
	var bar_h := 14.0 if big else 9.0
	var x0 := (size.x - w) * 0.5
	var y := 30.0
	var k := clampf(e.hp / maxf(e.hp_max, 1.0), 0.0, 1.0)
	draw_rect(Rect2(x0 - 2, y - 2, w + 4, bar_h + 4), Color(0.02, 0.02, 0.02, 0.9))
	draw_rect(Rect2(x0, y, w * _lag, bar_h), Color(0.9, 0.78, 0.6, 0.55))
	var fill := Color(0.62, 0.12, 0.08) if big else Color(0.5, 0.1, 0.07)
	draw_rect(Rect2(x0, y, w * k, bar_h), fill)
	draw_rect(Rect2(x0, y, w * k, bar_h * 0.35), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(x0 - 2, y - 2, w + 4, bar_h + 4), Color(0.42, 0.37, 0.3), false, 1.0)
	if big:
		for sx: float in [x0 - 8.0, x0 + w + 8.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(sx, y - 3), Vector2(sx + 5, y + bar_h * 0.5), Vector2(sx, y + bar_h + 3), Vector2(sx - 5, y + bar_h * 0.5)]), Color(0.95, 0.74, 0.36))
	var tag := str(RANK_TAG.get(e.rank, ""))
	var name := e.name if tag == "" else "%s · %s" % [e.name, tag]
	var fs := 19 if big else 16
	var tw := FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col := Color(1.0, 0.8, 0.42) if big else (Color(0.9, 0.7, 0.42) if e.rank == "elite" else BONE)
	draw_string_outline(FONT, Vector2(size.x * 0.5 - tw * 0.5, y - 7), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
	draw_string(FONT, Vector2(size.x * 0.5 - tw * 0.5, y - 7), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
