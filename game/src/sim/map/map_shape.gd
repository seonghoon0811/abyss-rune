class_name MapShape
extends RefCounted
## 지도 모양 하나. 걸을 수 있는 곳(area) 또는 막힌 곳(block)에 쓴다.
## 종류: 원(circle) · 사각형(rect) · 다각형(poly) · 폭 있는 길(path, 꺾이는 곳은 둥글게).
## 좌표는 미터, x = 동쪽, y = 남쪽.

enum Kind { CIRCLE, RECT, POLY, PATH }

var kind: Kind = Kind.CIRCLE
var id: String = ""
var look: String = ""
var soft := false   ## 꾸밈 소품의 막힘(지도가 막으라고 한 것이 아님) — 길을 통째로 끊으면 NavGrid가 걷어 낸다(g1.3.288)
var body := Rect2()   ## soft 막힘이 딸린 모델 하나의 전체 자리(집이면 집 한 채). 그 안의 빈 곳은 끊긴 방이 아니라 집 속이다(g1.3.301)
var height: float = 0.0
var bbox: Rect2

var center: Vector2       ## 원
var r: float = 0.0        ## 원 반지름
var r0: float = 0.0       ## 원 안쪽을 비우는 반지름(고리 회랑, g1.3.178). 0 = 꽉 찬 원
var rmin: Vector2         ## 사각형
var rmax: Vector2
var pts: PackedVector2Array  ## 다각형 꼭짓점 · 길 중심선
var half_w: float = 0.0   ## 길 폭의 절반
var edge: String = ""     ## 걷는 곳(areas)의 가장자리 꾸밈 방식: forest · ruin · cliff · rocks(화면 전용, 규칙과 무관)
var bld: String = ""      ## 이 바닥이 속한 건물 id(MapDef.buildings, g1.3.178) — 비면 하늘 아래. 화면이 벽·지붕을 세운다
var cover: String = ""    ## 땅 덮개(g1.3.98, 화면 전용): grass 마른 풀 · moss 이끼 · gravel 자갈 · "" 없음(다진 흙·돌)


static func parse(d: Dictionary, where: String, errors: PackedStringArray) -> MapShape:
	var s := MapShape.new()
	s.id = str(d.get("id", ""))
	s.look = str(d.get("look", ""))
	s.height = float(d.get("h", 0.0))
	s.edge = str(d.get("edge", ""))
	s.cover = str(d.get("cover", ""))
	s.bld = str(d.get("bld", ""))
	match str(d.get("shape", "")):
		"circle":
			s.kind = Kind.CIRCLE
			s.center = _vec(d.get("c"), where + ".c", errors)
			s.r = float(d.get("r", 0.0))
			s.r0 = float(d.get("r0", 0.0))
			if s.r <= 0.0 or s.r0 < 0.0 or s.r0 >= s.r:
				errors.append("%s: 원 반지름 r > 0, 0 <= r0 < r" % where)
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


static func make_poly(points: PackedVector2Array, look_name: String, h: float) -> MapShape:
	var s := MapShape.new()
	s.kind = Kind.POLY
	s.pts = points
	s.look = look_name
	s.height = h
	s.bbox = _bbox_of(points)
	return s


static func make_path(points: PackedVector2Array, w: float, look_name: String, h: float) -> MapShape:
	var s := MapShape.new()
	s.kind = Kind.PATH
	s.pts = points
	s.half_w = w * 0.5
	s.look = look_name
	s.height = h
	s.bbox = _bbox_of(points).grow(s.half_w)
	return s


func contains(p: Vector2) -> bool:
	if not bbox.has_point(p):
		return false
	match kind:
		Kind.CIRCLE:
			var d2 := p.distance_squared_to(center)
			return d2 <= r * r and (r0 <= 0.0 or d2 >= r0 * r0)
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


## 모양 가장자리까지 거리(m, 안 = +, 밖 = -). 건물 벽·지붕을 모양 그대로 매끈하게 세울 때 쓴다(HallView, g1.3.178).
func sdf(p: Vector2) -> float:
	match kind:
		Kind.CIRCLE:
			var d := p.distance_to(center)
			return r - d if r0 <= 0.0 else minf(r - d, d - r0)
		Kind.RECT:
			var c := (rmin + rmax) * 0.5
			var q := (p - c).abs() - (rmax - rmin) * 0.5
			return -(q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0))
		Kind.POLY:
			var best := INF
			for i in pts.size():
				var e := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])
				best = minf(best, e.distance_squared_to(p))
			return sqrt(best) * (1.0 if Geometry2D.is_point_in_polygon(p, pts) else -1.0)
	var near := INF
	for i in pts.size() - 1:
		near = minf(near, Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_squared_to(p))
	return half_w - sqrt(near)


## 격자 칸 채우기용: 모양 안에 드는 칸을 줄 단위 구간 [y, x0, x1, y, x0, x1, ...]으로 돌려준다(x1 포함).
## 칸 (x, y)의 견본점 = origin + (Vector2(x, y) + off) * cell (칸 가운데면 off = 0.5, 격자점이면 0).
## contains()를 칸마다 부르면 길(path)은 칸 수 × 마디 수만큼 계산해서 느리다(웹에서 지도 짓기 수 초) →
## 줄마다 모양과 가로줄이 만나는 구간을 바로 구한다. 길은 마디마다(양 끝 원 + 가운데 띠) 따로, 겹쳐도 된다.
const EPS := 1e-4   ## 칸 단위 허용 오차


func spans(origin: Vector2, cell: float, off: float, w: int, h: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if kind == Kind.PATH:
		for i in pts.size() - 1:
			_capsule_spans(pts[i], pts[i + 1], origin, cell, off, w, h, out)
		if pts.size() == 1:
			_capsule_spans(pts[0], pts[0], origin, cell, off, w, h, out)
		return out
	var y0 := maxi(ceili((bbox.position.y - origin.y) / cell - off - EPS), 0)
	var y1 := mini(floori((bbox.end.y - origin.y) / cell - off + EPS), h - 1)
	if kind == Kind.RECT:
		y1 = mini(ceili((bbox.end.y - origin.y) / cell - off) - 1, h - 1)   # 사각형은 끝 경계 제외(Rect2.has_point와 같게)
	for y in range(y0, y1 + 1):
		var py := origin.y + (float(y) + off) * cell
		match kind:
			Kind.CIRCLE:
				var dy := py - center.y
				if dy * dy <= r * r:
					var hx := sqrt(r * r - dy * dy)
					if r0 > 0.0 and dy * dy < r0 * r0:
						var hi := sqrt(r0 * r0 - dy * dy)   # 고리: 가운데 빈 곳 양옆 두 구간
						_span(out, y, center.x - hx, center.x - hi, origin.x, cell, off, w)
						_span(out, y, center.x + hi, center.x + hx, origin.x, cell, off, w)
					else:
						_span(out, y, center.x - hx, center.x + hx, origin.x, cell, off, w)
			Kind.RECT:
				_span(out, y, rmin.x, rmax.x - EPS * 2.0 * cell, origin.x, cell, off, w)
			Kind.POLY:
				var xs := PackedFloat32Array()
				var n := pts.size()
				for i in n:
					var a := pts[i]
					var b := pts[(i + 1) % n]
					if (a.y > py) != (b.y > py):
						xs.append(a.x + (py - a.y) * (b.x - a.x) / (b.y - a.y))
				xs.sort()
				for k in range(0, xs.size() - 1, 2):
					_span(out, y, xs[k], xs[k + 1], origin.x, cell, off, w)
	return out


## 마디 a-b를 폭 half_w로 감싼 캡슐(볼록): 줄마다 양 끝 원·가운데 띠(사각형)와 만나는 구간의 합 = 최소~최대.
func _capsule_spans(a: Vector2, b: Vector2, origin: Vector2, cell: float, off: float, w: int, h: int, out: PackedInt32Array) -> void:
	var hw := half_w
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(hw, hw)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(hw, hw)
	var y0 := maxi(ceili((lo.y - origin.y) / cell - off - EPS), 0)
	var y1 := mini(floori((hi.y - origin.y) / cell - off + EPS), h - 1)
	var d := b - a
	var nrm := Vector2(-d.y, d.x).normalized() * hw if d.length_squared() > 1e-12 else Vector2.ZERO
	var quad := PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm])
	for y in range(y0, y1 + 1):
		var py := origin.y + (float(y) + off) * cell
		var xa := INF
		var xb := -INF
		for c: Vector2 in [a, b]:
			var dy := py - c.y
			if dy * dy <= hw * hw:
				var hx := sqrt(hw * hw - dy * dy)
				xa = minf(xa, c.x - hx)
				xb = maxf(xb, c.x + hx)
		if nrm != Vector2.ZERO:
			for i in 4:
				var p := quad[i]
				var q := quad[(i + 1) % 4]
				if (p.y > py) != (q.y > py):
					var x := p.x + (py - p.y) * (q.x - p.x) / (q.y - p.y)
					xa = minf(xa, x)
					xb = maxf(xb, x)
		if xa <= xb:
			_span(out, y, xa, xb, origin.x, cell, off, w)


static func _span(out: PackedInt32Array, y: int, xa: float, xb: float, ox: float, cell: float, off: float, w: int) -> void:
	# 경계에 딱 걸친 칸은 안으로 친다(contains의 <=와 같게, 소수 계산 오차 흡수)
	var x0 := maxi(ceili((xa - ox) / cell - off - EPS), 0)
	var x1 := mini(floori((xb - ox) / cell - off + EPS), w - 1)
	if x0 <= x1:
		out.append(y)
		out.append(x0)
		out.append(x1)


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
