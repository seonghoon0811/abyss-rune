class_name TargetFrame
extends Control
## 화면 위 가운데 대상 띠(디아블로4식): 커서 아래 적, 없으면 마지막으로 벤 적(2.5초)의 이름·등급·체력.
## 네임드·보스는 더 넓고 굵은 띠 + 금빛 이름. 줄어든 체력은 밝은 띠가 천천히 따라 내려온다(맞힌 양이 보이게).
## g1.3.45: 쇠 틀(창날 마개) 그림 + 명조 이름, 등급은 이름 아래 작은 고딕 태그.

const BONE := Color(0.9, 0.84, 0.72)
const TIER_TAG := {"minor": "떠도는 네임드", "named": "네임드", "mid": "중간 보스"}   # g1.3.210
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
	offset_top = 10
	offset_bottom = 84
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## 레벨 차(그쪽 − 나)의 색: 4 이하 높음 뼈빛 · 5~9 주황 · 10 이상 붉음 · 5 넘게 낮으면 잿빛. 지도·문턱 글자도 같이 쓴다.
static func gap_color(gap: int) -> Color:
	if gap >= 10:
		return Color(1.0, 0.36, 0.28)
	if gap >= 5:
		return Color(1.0, 0.64, 0.28)
	return Color(0.62, 0.6, 0.57) if gap <= -6 else Color(0.88, 0.82, 0.7)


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
	var w := size.x if big else size.x * 0.68
	var fh := 34.0 if big else 27.0          ## 틀 높이(그림 30px 기준 늘림)
	var k := fh / 30.0
	var x0 := (size.x - w) * 0.5
	var y := 30.0
	var hp := clampf(e.hp / maxf(e.hp_max, 1.0), 0.0, 1.0)
	# 체력 홈(틀 그림 build_ui_art.build_target_bar: 양옆 26px 안, 세로 9.5~20.5px)
	var hole := Rect2(x0 + 26.0 * k, y + 9.5 * k, w - 52.0 * k, 11.0 * k)
	draw_rect(hole.grow(1.0), Color(0.03, 0.025, 0.022, 0.92))
	draw_rect(Rect2(hole.position, Vector2(hole.size.x * _lag, hole.size.y)), Color(0.92, 0.8, 0.62, 0.5))
	var fill := Color(0.58, 0.1, 0.07) if big else Color(0.48, 0.09, 0.06)
	var bar := Rect2(hole.position, Vector2(hole.size.x * hp, hole.size.y))
	draw_rect(bar, fill)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x, bar.size.y * 0.4)), Color(1, 0.7, 0.6, 0.12))
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y * 0.75), Vector2(bar.size.x, bar.size.y * 0.25)), Color(0, 0, 0, 0.25))
	if bar.size.x > 2.0:
		draw_line(Vector2(bar.end.x, bar.position.y), Vector2(bar.end.x, bar.end.y), Color(1, 0.75, 0.55, 0.7), 1.5)
	# 단계가 바뀌는 자리(g1.3.231): 어두운 금 — 지금부터 무엇이 더 남았는지 보인다
	for ph: Dictionary in e.seq.get("phases", []):
		var at := float(ph["at"])
		if at < 1.0:
			var px := hole.position.x + hole.size.x * at
			draw_line(Vector2(px, hole.position.y), Vector2(px, hole.end.y), Color(0.02, 0.015, 0.012, 0.95), 3.0)
			draw_line(Vector2(px + 1.5, hole.position.y), Vector2(px + 1.5, hole.end.y), Color(0.95, 0.78, 0.5, 0.45 if hp > at else 0.15), 1.0)
	UiKit.draw_3slice(self, UiKit.TARGET, Rect2(x0, y, w, fh), 40.0)
	# 무력화 띠(g1.3.110, 로아 무력화 게이지): 큰 기술·연타가 쌓이면 금빛이 차고, 가득 차면 무력화(그동안 밝게 깜박)
	if e.stagger_max > 0.0:
		var sg := Rect2(hole.position.x + hole.size.x * 0.2, y + fh + 2.0, hole.size.x * 0.6, 4.0)
		draw_rect(sg.grow(1.0), Color(0.03, 0.025, 0.022, 0.85))
		var sk := 1.0 if e.state == Enemy.State.GROGGY else clampf(e.stagger / e.stagger_max, 0.0, 1.0)
		var sc := Color(1.0, 0.86, 0.5, 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.02)) if e.state == Enemy.State.GROGGY else Color(0.95, 0.72, 0.32)
		draw_rect(Rect2(sg.position, Vector2(sg.size.x * sk, sg.size.y)), sc)
	# 이름(명조) + 등급 태그
	var f := UiKit.serif()
	var fs := 21 if big else 17
	var tw := f.get_string_size(e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# 레벨(g1.3.240): 이름 오른쪽, 나와의 차이를 색으로
	var lt := "Lv %d" % e.level
	var lw := UiKit.body_b().get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var col := UiKit.GOLD if big else (Color(0.92, 0.72, 0.44) if e.rank == "elite" else BONE)
	var np := Vector2(size.x * 0.5 - (tw + 10.0 + lw) * 0.5, y - 3)
	var lp := np + Vector2(tw + 10.0, -1)
	draw_string_outline(UiKit.body_b(), lp, lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0, 0, 0, 0.9))
	draw_string(UiKit.body_b(), lp, lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, gap_color(e.level - world.player.level))
	draw_string_outline(f, np, e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.9))
	UiProbe.ds(self, f, np, e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var tag := str(TIER_TAG.get(e.tier, RANK_TAG.get(e.rank, "")))
	if tag != "":
		var ts := 12
		var gw := UiKit.body_b().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
		var gp := Vector2(size.x * 0.5 - gw * 0.5, y + fh + (19 if e.stagger_max > 0.0 else 13))
		draw_string_outline(UiKit.body_b(), gp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, 4, Color(0, 0, 0, 0.9))
		UiProbe.ds(self, UiKit.body_b(), gp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(col, 0.85))
