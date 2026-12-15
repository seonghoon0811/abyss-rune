class_name MapShape
extends RefCounted
## 지도 모양 하나. 걸을 수 있는 곳(area) 또는 막힌 곳(block)에 쓴다.
## 종류: 원(circle) · 사각형(rect) · 다각형(poly) · 폭 있는 길(path, 꺾이는 곳은 둥글게).
## 좌표는 미터, x = 동쪽, y = 남쪽.

enum Kind { CIRCLE, RECT, POLY, PATH }

var kind: Kind = Kind.CIRCLE
var id: String = ""
var look: String = ""
var height: float = 0.0
var bbox: Rect2

var center: Vector2       ## 원
var r: float = 0.0        ## 원 반지름
var rmin: Vector2         ## 사각형
var rmax: Vector2
var pts: PackedVector2Array  ## 다각형 꼭짓점 · 길 중심선
var half_w: float = 0.0   ## 길 폭의 절반
var edge: String = ""     ## 걷는 곳(areas)의 가장자리 꾸밈 방식: forest · ruin · cliff · rocks(화면 전용, 규칙과 무관)


static func parse(d: Dictionary, where: String, errors: PackedStringArray) -> MapShape:
	var s := MapShape.new()
	s.id = str(d.get("id", ""))
	s.look = str(d.get("look", ""))
	s.height = float(d.get("h", 0.0))
	s.edge = str(d.get("edge", ""))
	match str(d.get("shape", "")):
		"circle":
			s.kind = Kind.CIRCLE
			s.center = _vec(d.get("c"), where + ".c", errors)
			s.r = float(d.get("r", 0.0))
			if s.r <= 0.0:
				errors.append("%s: 원 반지름 r > 0" % where)
			s.bbox = Rect2(s.center - Vector2(s.r, s.r), Vector2(s.r, s.r) * 2.0)
		"rect":
			s.kind = Kind.RECT
			s.rmin = _vec(d.get("min"), where + ".min", errors)
			s.rmax = _vec(d.get("max"), where + ".max", errors)
			if s.rmax.x <= s.rmin.x or s.rmax.y <= s.rmin.y:
				errors.append("%s: 사각형 max > min" % where)
			s.bbox = Rect2(s.rmin, s.rmax - s.rmin)
		"poly", "path":
			s.kind = Kind.POLY if str(d["shape"]) == "poly" else Kind.PATH
			var raw: Variant = d.get("pts")
			if not raw is Array or (raw as Array).size() < (3 if s.kind == Kind.POLY else 2):
				errors.append("%s: 점 목록 pts가 모자람" % where)
				return s
			for i in (raw as Array).size():
				s.pts.append(_vec((raw as Array)[i], "%s.pts[%d]" % [where, i], errors))
			if s.kind == Kind.PATH:
				s.half_w = float(d.get("w", 0.0)) * 0.5
				if s.half_w <= 0.0:
					errors.append("%s: 길 폭 w > 0" % where)
			s.bbox = _bbox_of(s.pts).grow(s.half_w)
		_:
			errors.append("%s: 모르는 모양 '%s'" % [where, d.get("shape", "")])
	return s


static func make_circle(c: Vector2, radius: float, look_name: String, h: float) -> MapShape:
	var s := MapShape.new()
	s.kind = Kind.CIRCLE
	s.center = c
	s.r = radius
	s.look = look_name
	s.height = h
	s.bbox = Rect2(c - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	return s


static func make_rect(mn: Vector2, mx: Vector2, look_name: String, h: float) -> MapShape:
	var s := MapShape.new()
	s.kind = Kind.RECT
	s.rmin = mn
	s.rmax = mx
	s.look = look_name
	s.height = h
	s.bbox = Rect2(mn, mx - mn)
	return s


func contains(p: Vector2) -> bool:
	if not bbox.has_point(p):
		return false
	match kind:
		Kind.CIRCLE:
			return p.distance_squared_to(center) <= r * r
		Kind.RECT:
			return true  # bbox가 곧 사각형
		Kind.POLY:
			return Geometry2D.is_point_in_polygon(p, pts)
		Kind.PATH:
			var hw2 := half_w * half_w
			for i in pts.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
				if q.distance_squared_to(p) <= hw2:
					return true
	return false


static func _vec(v: Variant, where: String, errors: PackedStringArray) -> Vector2:
	if v is Array and (v as Array).size() == 2:
		var a: Array = v
		return Vector2(float(a[0]), float(a[1]))
	errors.append("%s: [x, y]여야 함" % where)
	return Vector2.ZERO


static func _bbox_of(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box
