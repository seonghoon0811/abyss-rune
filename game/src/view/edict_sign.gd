class_name EdictSign
extends Control
## 공방의 규정판(규칙 = DeepLaws edict): 지금 걸린 규정의 그림과 이름, 남은 때를 화면 위쪽에 건다. 싸움이 없으면 흐리게.

const NAMES := {"still": "멈춰 서지 말 것", "crowd": "모여 서지 말 것", "quiet": "룬을 쓰지 말 것", "groove": "홈을 밟지 말 것"}
const GOLD := Color(1.0, 0.86, 0.55)

var id := ""
var next := ""        ## 1초 뒤 걸릴 규정(깜박이며 먼저 보인다)
var k := 1.0          ## 남은 때 0~1
var _flash := 0.0
var _a := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 64)


func flash() -> void:
	_flash = 1.0


func tick(delta: float, laws: DeepLaws, every: float) -> void:
	visible = laws.kind == "edict"
	if not visible:
		return
	id = laws.edict
	next = laws.next_edict() if laws.left <= 1.0 else ""
	k = clampf(laws.left / every, 0.0, 1.0)
	_flash = maxf(_flash - delta * 1.2, 0.0)
	_a = move_toward(_a, 1.0 if laws.on_duty else 0.38, delta * 3.0)
	modulate.a = _a
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, 24.0)
	draw_circle(c, 23.0, Color(0.05, 0.05, 0.06, 0.82))
	draw_arc(c, 23.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, GOLD.lerp(Color.WHITE, _flash), 2.5, true)
	picture(self, next if next != "" else id, c, 13.0, Color(GOLD, 0.45 + 0.55 * absf(sin(k * 400.0))) if next != "" else GOLD.lerp(Color.WHITE, _flash))
	var f := UiKit.serif()
	var text := str(NAMES.get(id, ""))
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var at := Vector2(size.x * 0.5 - w * 0.5, 68.0)
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.9))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.96, 0.9, 0.76))


## 규정 그림 넷: 멈춘 발 · 모인 사람 · 빛나는 룬 · 홈. 모두 빗금으로 막는다.
static func picture(on: CanvasItem, what: String, c: Vector2, r: float, col: Color) -> void:
	match what:
		"still":
			on.draw_rect(Rect2(c + Vector2(-0.45, -0.6) * r, Vector2(0.3, 1.2) * r), col)
			on.draw_rect(Rect2(c + Vector2(0.15, -0.6) * r, Vector2(0.3, 1.2) * r), col)
		"crowd":
			for q: Vector2 in [Vector2(0, -0.45), Vector2(-0.5, 0.3), Vector2(0.5, 0.3), Vector2(0, 0.15)] as Array[Vector2]:
				on.draw_circle(c + q * r, r * 0.24, col)
		"quiet":
			on.draw_polyline(PackedVector2Array([c + Vector2(0, -0.8) * r, c + Vector2(0.5, 0) * r, c + Vector2(0, 0.8) * r, c + Vector2(-0.5, 0) * r, c + Vector2(0, -0.8) * r]), col, 2.0, true)
			on.draw_circle(c, r * 0.16, col)
		"groove":
			on.draw_polyline(PackedVector2Array([c + Vector2(-0.9, 0.35) * r, c + Vector2(-0.25, 0.35) * r, c + Vector2(0.05, -0.35) * r, c + Vector2(0.9, -0.35) * r]), col, 3.0, true)
	on.draw_line(c + Vector2(-0.95, 0.95) * r, c + Vector2(0.95, -0.95) * r, Color(0.92, 0.3, 0.18, col.a), 2.5, true)
