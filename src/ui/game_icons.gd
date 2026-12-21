class_name GameIcons
extends RefCounted

## Crisp, stylized multi-color procedural game iconography (40x40 AA ImageTextures, cached).
## Replaces wordy HUD text boxes and unreliable OS emoji glyphs with unmistakable visual icons.

const ICON_SIZE: int = 40
static var _cache: Dictionary = {}


static func get_icon(icon_id: String) -> ImageTexture:
	if _cache.has(icon_id):
		return _cache[icon_id] as ImageTexture
	var img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_paint_icon(img, icon_id)
	var tex := ImageTexture.create_from_image(img)
	_cache[icon_id] = tex
	return tex


static func make_icon_rect(icon_id: String, px: int = 18) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = "Icon"
	tr.texture = get_icon(icon_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


# ── Anti-Aliased SDF Drawing Primitives (with fast tight bounding boxes) ────────

static func _blend(img: Image, x: int, y: int, col: Color, alpha_mult: float) -> void:
	if x < 0 or y < 0 or x >= ICON_SIZE or y >= ICON_SIZE or alpha_mult <= 0.002:
		return
	var sa := clampf(col.a * alpha_mult, 0.0, 1.0)
	if sa <= 0.002:
		return
	var dst := img.get_pixel(x, y)
	var out_a := sa + dst.a * (1.0 - sa)
	if out_a <= 0.001:
		return
	var inv := 1.0 / out_a
	var r := (col.r * sa + dst.r * dst.a * (1.0 - sa)) * inv
	var g := (col.g * sa + dst.g * dst.a * (1.0 - sa)) * inv
	var b := (col.b * sa + dst.b * dst.a * (1.0 - sa)) * inv
	img.set_pixel(x, y, Color(r, g, b, out_a))


static func _circle(img: Image, cx: float, cy: float, radius: float, col: Color, outline: float = 0.0, outline_col: Color = Color(0.05, 0.04, 0.04, 0.85)) -> void:
	var pad := radius + outline + 1.5
	var x0 := maxi(0, int(floor(cx - pad)))
	var y0 := maxi(0, int(floor(cy - pad)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(cx + pad)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(cy + pad)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			if outline > 0.0:
				var oa := clampf((radius + outline) - d + 0.5, 0.0, 1.0)
				if oa > 0.0:
					_blend(img, x, y, outline_col, oa)
			var fa := clampf(radius - d + 0.5, 0.0, 1.0)
			if fa > 0.0:
				_blend(img, x, y, col, fa)


static func _ring(img: Image, cx: float, cy: float, radius: float, thickness: float, col: Color) -> void:
	var half := thickness * 0.5
	var pad := radius + half + 1.5
	var x0 := maxi(0, int(floor(cx - pad)))
	var y0 := maxi(0, int(floor(cy - pad)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(cx + pad)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(cy + pad)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := absf(Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length() - radius)
			var a := clampf(half - d + 0.5, 0.0, 1.0)
			if a > 0.0:
				_blend(img, x, y, col, a)


static func _capsule(img: Image, a: Vector2, b: Vector2, radius: float, col: Color, outline: float = 0.0, outline_col: Color = Color(0.05, 0.04, 0.04, 0.85)) -> void:
	var pad := radius + outline + 1.5
	var x0 := maxi(0, int(floor(minf(a.x, b.x) - pad)))
	var y0 := maxi(0, int(floor(minf(a.y, b.y) - pad)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(maxf(a.x, b.x) + pad)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(maxf(a.y, b.y) + pad)))
	var ab := b - a
	var ab_len_sq := maxf(0.0001, ab.length_squared())
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var t := clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
			var d := (p - (a + ab * t)).length()
			if outline > 0.0:
				var oa := clampf((radius + outline) - d + 0.5, 0.0, 1.0)
				if oa > 0.0:
					_blend(img, x, y, outline_col, oa)
			var fa := clampf(radius - d + 0.5, 0.0, 1.0)
			if fa > 0.0:
				_blend(img, x, y, col, fa)


static func _rrect(img: Image, cx: float, cy: float, half_w: float, half_h: float, cr: float, col: Color, angle: float = 0.0, outline: float = 0.0, outline_col: Color = Color(0.05, 0.04, 0.04, 0.85)) -> void:
	var max_ext := sqrt(half_w * half_w + half_h * half_h) + outline + 2.0
	var x0 := maxi(0, int(floor(cx - max_ext)))
	var y0 := maxi(0, int(floor(cy - max_ext)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(cx + max_ext)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(cy + max_ext)))
	var ca := cos(-angle)
	var sa := sin(-angle)
	var bx := maxf(0.5, half_w - cr)
	var by := maxf(0.5, half_h - cr)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var rx := absf(dx * ca - dy * sa)
			var ry := absf(dx * sa + dy * ca)
			var qx := maxf(rx - bx, 0.0)
			var qy := maxf(ry - by, 0.0)
			var d := sqrt(qx * qx + qy * qy) + minf(maxf(rx - bx, ry - by), 0.0) - cr
			if outline > 0.0:
				var oa := clampf(outline - d + 0.5, 0.0, 1.0)
				if oa > 0.0:
					_blend(img, x, y, outline_col, oa)
			var fa := clampf(-d + 0.5, 0.0, 1.0)
			if fa > 0.0:
				_blend(img, x, y, col, fa)


static func _poly(img: Image, pts: Array, col: Color, outline: float = 0.0, outline_col: Color = Color(0.05, 0.04, 0.04, 0.85)) -> void:
	if pts.size() < 3:
		return
	var minx := 999.0
	var miny := 999.0
	var maxx := -999.0
	var maxy := -999.0
	for p in pts:
		var v: Vector2 = p
		minx = minf(minx, v.x)
		miny = minf(miny, v.y)
		maxx = maxf(maxx, v.x)
		maxy = maxf(maxy, v.y)
	var pad := outline + 1.5
	var x0 := maxi(0, int(floor(minx - pad)))
	var y0 := maxi(0, int(floor(miny - pad)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(maxx + pad)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(maxy + pad)))
	var n := pts.size()
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var inside := false
			var min_d := 999.0
			for i in range(n):
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[(i + 1) % n]
				if ((a.y > p.y) != (b.y > p.y)) and (p.x < (b.x - a.x) * (p.y - a.y) / ((b.y - a.y) + 0.00001) + a.x):
					inside = not inside
				var ab := b - a
				var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
				min_d = minf(min_d, (p - (a + ab * t)).length())
			var sd := -min_d if inside else min_d
			if outline > 0.0:
				var oa := clampf(outline - sd + 0.5, 0.0, 1.0)
				if oa > 0.0:
					_blend(img, x, y, outline_col, oa)
			var fa := clampf(-sd + 0.5, 0.0, 1.0)
			if fa > 0.0:
				_blend(img, x, y, col, fa)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, angle: float, col: Color, outline: float = 0.0, outline_col: Color = Color(0.05, 0.04, 0.04, 0.85)) -> void:
	var pad := maxf(rx, ry) + outline + 1.5
	var x0 := maxi(0, int(floor(cx - pad)))
	var y0 := maxi(0, int(floor(cy - pad)))
	var x1 := mini(ICON_SIZE - 1, int(ceil(cx + pad)))
	var y1 := mini(ICON_SIZE - 1, int(ceil(cy + pad)))
	var ca := cos(-angle)
	var sa := sin(-angle)
	var scale := minf(rx, ry)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var lx := (dx * ca - dy * sa) / maxf(0.1, rx)
			var ly := (dx * sa + dy * ca) / maxf(0.1, ry)
			var d := (sqrt(lx * lx + ly * ly) - 1.0) * scale
			if outline > 0.0:
				var oa := clampf(outline - d + 0.5, 0.0, 1.0)
				if oa > 0.0:
					_blend(img, x, y, outline_col, oa)
			var fa := clampf(-d + 0.5, 0.0, 1.0)
			if fa > 0.0:
				_blend(img, x, y, col, fa)


# ── Icon Art Definitions ───────────────────────────────────────────────────────

static func _paint_icon(img: Image, icon_id: String) -> void:
	match icon_id:
		"food":
			# Golden wheat sheaf with vibrant green leaf!
			_capsule(img, Vector2(10, 34), Vector2(28, 9), 1.8, Color(0.84, 0.64, 0.22), 1.2)
			_ellipse(img, 14, 28, 6.5, 3.0, -0.35, Color(0.30, 0.86, 0.44), 1.1)
			_ellipse(img, 24, 29, 6.2, 2.8, 0.40, Color(0.26, 0.78, 0.38), 1.1)
			var grains := [
				[27.0, 10.0, -0.55], [22.0, 13.0, -1.15], [28.0, 16.5, 0.10],
				[18.5, 18.0, -1.15], [24.5, 21.5, 0.15], [15.5, 23.0, -1.10],
			]
			for g in grains:
				_ellipse(img, float(g[0]), float(g[1]), 4.4, 2.4, float(g[2]), Color(1.0, 0.84, 0.30), 1.1)
				_ellipse(img, float(g[0]) - 0.5, float(g[1]) - 0.5, 2.2, 1.1, float(g[2]), Color(1.0, 0.96, 0.68))

		"materials":
			# Carved Stone Block + Timber Hammer/Beam!
			_poly(img, [Vector2(7, 17), Vector2(20, 10), Vector2(33, 17), Vector2(20, 24)], Color(0.92, 0.80, 0.52), 1.3)
			_poly(img, [Vector2(7, 17), Vector2(20, 24), Vector2(20, 35), Vector2(7, 28)], Color(0.68, 0.54, 0.32), 1.3)
			_poly(img, [Vector2(33, 17), Vector2(20, 24), Vector2(20, 35), Vector2(33, 28)], Color(0.52, 0.40, 0.24), 1.3)
			# Bright top stone facet glint
			_capsule(img, Vector2(13, 16.5), Vector2(20, 13), 1.0, Color(1.0, 0.94, 0.76))

		"warmth":
			# Glowing Campfire Flame (layered orange -> gold -> white core)!
			_capsule(img, Vector2(10, 33), Vector2(30, 33), 2.5, Color(0.54, 0.28, 0.12), 1.1)
			_poly(img, [
				Vector2(20, 5), Vector2(28, 15), Vector2(31, 24), Vector2(27, 32),
				Vector2(13, 32), Vector2(9, 24), Vector2(13, 15),
			], Color(1.0, 0.42, 0.14), 1.3)
			_poly(img, [
				Vector2(20, 12), Vector2(26, 21), Vector2(25, 30), Vector2(15, 30), Vector2(14, 21),
			], Color(1.0, 0.78, 0.22))
			_circle(img, 20, 26, 4.2, Color(1.0, 0.96, 0.72))

		"insight":
			# Radiant Cyan Lightbulb / Idea Spark!
			var rays := [
				[Vector2(20, 4), Vector2(20, 7.5)],
				[Vector2(8, 10), Vector2(10.8, 12.2)],
				[Vector2(32, 10), Vector2(29.2, 12.2)],
				[Vector2(6, 20), Vector2(9.2, 20)],
				[Vector2(34, 20), Vector2(30.8, 20)],
			]
			for r in rays:
				_capsule(img, r[0], r[1], 1.2, Color(0.52, 0.94, 1.0))
			_circle(img, 20, 18.5, 9.2, Color(0.28, 0.84, 1.0), 1.3)
			_circle(img, 18.2, 16.5, 5.2, Color(0.76, 0.98, 1.0))
			_rrect(img, 20, 29.5, 4.8, 3.2, 1.5, Color(0.86, 0.72, 0.36), 0.0, 1.1)
			_capsule(img, Vector2(17, 34), Vector2(23, 34), 1.6, Color(0.66, 0.54, 0.28), 0.9)

		"population":
			# Stylized Human Pair (front + companion figure)!
			# Companion figure (back right)
			_circle(img, 26.5, 13.5, 4.4, Color(0.46, 0.86, 0.62), 1.1)
			_ellipse(img, 26.5, 28.0, 7.2, 9.0, 0.0, Color(0.36, 0.76, 0.54), 1.1)
			# Front primary figure (left-center)
			_circle(img, 15.5, 12.0, 5.2, Color(0.94, 0.96, 0.88), 1.3)
			_ellipse(img, 15.5, 29.0, 8.6, 10.2, 0.0, Color(0.52, 0.96, 0.70), 1.3)
			# Clip bottom cleanly to flat base
			for y in range(34, ICON_SIZE):
				for x in range(0, ICON_SIZE):
					img.set_pixel(x, y, Color(0, 0, 0, 0))

		"ap":
			# Electric Cyan Lightning Bolt!
			_poly(img, [
				Vector2(23, 4), Vector2(10, 21), Vector2(19, 21),
				Vector2(15, 36), Vector2(30, 17), Vector2(21, 17),
			], Color(0.42, 0.94, 1.0), 1.4)
			_poly(img, [
				Vector2(22, 8), Vector2(14, 19.5), Vector2(20.5, 19.5),
				Vector2(17.5, 31), Vector2(26, 18.5), Vector2(20, 18.5),
			], Color(0.86, 0.99, 1.0))

		"ep":
			# Radiant Gilded 5-Point Star!
			var star_pts: Array = []
			for i in range(10):
				var ang := -PI * 0.5 + float(i) * PI / 5.0
				var rad := 15.0 if (i % 2 == 0) else 6.6
				star_pts.append(Vector2(20.0 + cos(ang) * rad, 20.5 + sin(ang) * rad))
			_poly(img, star_pts, Color(1.0, 0.80, 0.24), 1.4)
			_circle(img, 20, 20, 4.2, Color(1.0, 0.96, 0.72))

		"dna":
			# Vibrant Intertwining Double Helix!
			var steps := 14
			var prev_a := Vector2.ZERO
			var prev_b := Vector2.ZERO
			for i in range(steps + 1):
				var t := float(i) / float(steps)
				var y := 6.0 + t * 28.0
				var ph := t * PI * 2.0
				var xa := 20.0 + sin(ph) * 9.0
				var xb := 20.0 - sin(ph) * 9.0
				var pa := Vector2(xa, y)
				var pb := Vector2(xb, y)
				if i % 3 == 1 and absf(xa - xb) > 5.0:
					_capsule(img, pa, pb, 1.4, Color(1.0, 0.86, 0.44))
				if i > 0:
					_capsule(img, prev_a, pa, 2.3, Color(0.36, 0.88, 1.0), 0.9)
					_capsule(img, prev_b, pb, 2.3, Color(0.88, 0.48, 1.0), 0.9)
				prev_a = pa
				prev_b = pb

		"tech":
			# Branching Historical Tech Tree Nodes!
			_capsule(img, Vector2(20, 31), Vector2(11, 18), 1.7, Color(0.36, 0.82, 0.98), 0.8)
			_capsule(img, Vector2(20, 31), Vector2(29, 18), 1.7, Color(0.36, 0.82, 0.98), 0.8)
			_capsule(img, Vector2(11, 18), Vector2(20, 9), 1.7, Color(0.98, 0.82, 0.36), 0.8)
			_capsule(img, Vector2(29, 18), Vector2(20, 9), 1.7, Color(0.98, 0.82, 0.36), 0.8)
			_circle(img, 20, 31, 4.2, Color(0.42, 0.94, 0.66), 1.2)
			_circle(img, 11, 18, 4.2, Color(0.40, 0.88, 1.0), 1.2)
			_circle(img, 29, 18, 4.2, Color(0.40, 0.88, 1.0), 1.2)
			_circle(img, 20, 9, 4.8, Color(1.0, 0.84, 0.30), 1.2)

		"keystone":
			# Faceted Amber-Gold Keystone Diamond!
			_poly(img, [Vector2(20, 5), Vector2(33, 20), Vector2(20, 35), Vector2(7, 20)], Color(0.96, 0.72, 0.22), 1.4)
			_poly(img, [Vector2(20, 9), Vector2(28, 20), Vector2(20, 20), Vector2(12, 20)], Color(1.0, 0.92, 0.58))

		"genius":
			# Radiant Violet-Gold 4-Point Eureka Star!
			_poly(img, [
				Vector2(20, 4), Vector2(24, 16), Vector2(36, 20), Vector2(24, 24),
				Vector2(20, 36), Vector2(16, 24), Vector2(4, 20), Vector2(16, 16),
			], Color(0.86, 0.54, 1.0), 1.3)
			_circle(img, 20, 20, 4.8, Color(1.0, 0.94, 0.64))

		"draw_pile":
			# Golden Card Stack + Crisp Upward Draw Arrow!
			_rrect(img, 17, 23, 9.0, 11.5, 2.5, Color(0.62, 0.44, 0.16), -0.10, 1.2)
			_rrect(img, 20, 21, 9.0, 11.5, 2.5, Color(0.96, 0.78, 0.34), 0.0, 1.3)
			_rrect(img, 20, 21, 6.4, 8.6, 1.5, Color(0.20, 0.15, 0.09))
			# Bright gold up-arrow emerging from top of deck
			_capsule(img, Vector2(20, 24), Vector2(20, 10), 2.1, Color(1.0, 0.94, 0.62), 0.9)
			_poly(img, [Vector2(20, 6), Vector2(27, 14), Vector2(13, 14)], Color(1.0, 0.94, 0.62), 0.9)

		"discard_pile":
			# Cool Stone Card Stack + Downward Discard Arrow!
			_rrect(img, 23, 22, 9.0, 11.5, 2.5, Color(0.36, 0.34, 0.36), 0.12, 1.2)
			_rrect(img, 19, 21, 9.0, 11.5, 2.5, Color(0.68, 0.66, 0.70), -0.04, 1.3)
			_rrect(img, 19, 21, 6.4, 8.6, 1.5, Color(0.16, 0.15, 0.18))
			# Crisp downward arrow into discard pile
			_capsule(img, Vector2(19, 13), Vector2(19, 25), 2.1, Color(0.86, 0.88, 0.94), 0.9)
			_poly(img, [Vector2(19, 29), Vector2(26, 21), Vector2(12, 21)], Color(0.86, 0.88, 0.94), 0.9)

		"deck":
			# Three Fanned Civilization Cards!
			_rrect(img, 12, 22, 6.8, 10.5, 2.0, Color(0.68, 0.58, 0.42), -0.28, 1.1)
			_rrect(img, 28, 22, 6.8, 10.5, 2.0, Color(0.76, 0.64, 0.44), 0.28, 1.1)
			_rrect(img, 20, 20, 7.2, 11.0, 2.2, Color(0.96, 0.86, 0.60), 0.0, 1.3)
			_rrect(img, 20, 20, 4.6, 8.2, 1.2, Color(0.22, 0.18, 0.13))

		"burned":
			# Charred Card Engulfed in Crimson Flame!
			_rrect(img, 17, 23, 8.5, 11.0, 2.2, Color(0.28, 0.18, 0.18), -0.10, 1.2)
			_poly(img, [
				Vector2(24, 6), Vector2(32, 16), Vector2(33, 25), Vector2(28, 32),
				Vector2(18, 32), Vector2(15, 23), Vector2(19, 14),
			], Color(1.0, 0.32, 0.18), 1.2)
			_poly(img, [
				Vector2(24, 13), Vector2(29, 21), Vector2(27, 29), Vector2(20, 29), Vector2(19, 21),
			], Color(1.0, 0.78, 0.26))

		"hand":
			# Horizontal Fan of Cards (Hand Toggle)!
			_rrect(img, 11, 22, 6.2, 9.6, 2.0, Color(0.76, 0.68, 0.54), -0.22, 1.1)
			_rrect(img, 20, 19, 6.6, 10.0, 2.0, Color(0.96, 0.88, 0.68), 0.0, 1.2)
			_rrect(img, 29, 22, 6.2, 9.6, 2.0, Color(0.84, 0.76, 0.60), 0.22, 1.1)

		"threats":
			# Crimson-Amber Warning Triangle with Exclamation Mark!
			_poly(img, [Vector2(20, 5), Vector2(35, 33), Vector2(5, 33)], Color(0.98, 0.34, 0.24), 1.4)
			_poly(img, [Vector2(20, 9.5), Vector2(31, 30.5), Vector2(9, 30.5)], Color(1.0, 0.72, 0.26))
			_capsule(img, Vector2(20, 15.5), Vector2(20, 23.0), 1.8, Color(0.14, 0.06, 0.05))
			_circle(img, 20, 27.6, 2.0, Color(0.14, 0.06, 0.05))

		"actions":
			# Crossed Tribal Spears / Action Emblem!
			_capsule(img, Vector2(9, 31), Vector2(30, 10), 2.0, Color(0.86, 0.68, 0.38), 1.0)
			_capsule(img, Vector2(31, 31), Vector2(10, 10), 2.0, Color(0.86, 0.68, 0.38), 1.0)
			_poly(img, [Vector2(33, 7), Vector2(24, 10), Vector2(30, 16)], Color(0.44, 0.94, 1.0), 1.0)
			_poly(img, [Vector2(7, 7), Vector2(16, 10), Vector2(10, 16)], Color(0.44, 0.94, 1.0), 1.0)

		"log":
			# Warm Parchment Chronicle Scroll!
			_rrect(img, 20, 20, 10.5, 13.0, 2.5, Color(0.90, 0.80, 0.58), 0.0, 1.3)
			_capsule(img, Vector2(9, 9), Vector2(31, 9), 2.6, Color(0.76, 0.60, 0.34), 1.1)
			_capsule(img, Vector2(9, 31), Vector2(31, 31), 2.6, Color(0.76, 0.60, 0.34), 1.1)
			_capsule(img, Vector2(14, 16), Vector2(26, 16), 1.1, Color(0.32, 0.24, 0.14))
			_capsule(img, Vector2(14, 21), Vector2(26, 21), 1.1, Color(0.32, 0.24, 0.14))
			_capsule(img, Vector2(14, 26), Vector2(22, 26), 1.1, Color(0.32, 0.24, 0.14))

		"labels":
			# Emerald Map Pin / Label Tag!
			_poly(img, [Vector2(20, 36), Vector2(10.5, 20), Vector2(29.5, 20)], Color(0.34, 0.90, 0.58), 1.2)
			_circle(img, 20, 16, 9.6, Color(0.36, 0.92, 0.60), 1.3)
			_circle(img, 20, 16, 4.2, Color(0.08, 0.20, 0.14))

		"auto_staff":
			# Human Worker + Upward Assignment Arrow!
			_circle(img, 14.5, 13, 4.8, Color(0.92, 0.98, 0.92), 1.2)
			_ellipse(img, 14.5, 27.5, 7.6, 8.6, 0.0, Color(0.42, 0.94, 0.64), 1.2)
			for y in range(33, ICON_SIZE):
				for x in range(0, 24):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			_capsule(img, Vector2(29, 29), Vector2(29, 13), 2.2, Color(1.0, 0.90, 0.44), 1.0)
			_poly(img, [Vector2(29, 8), Vector2(36, 16), Vector2(22, 16)], Color(1.0, 0.90, 0.44), 1.0)

		"menu":
			# Crisp 3-Bar System Menu!
			_capsule(img, Vector2(8, 11), Vector2(32, 11), 2.4, Color(0.94, 0.88, 0.72), 0.9)
			_capsule(img, Vector2(8, 20), Vector2(32, 20), 2.4, Color(0.94, 0.88, 0.72), 0.9)
			_capsule(img, Vector2(8, 29), Vector2(32, 29), 2.4, Color(0.94, 0.88, 0.72), 0.9)

		"risks":
			# Amber-Crimson Risk Shield!
			_poly(img, [
				Vector2(20, 5), Vector2(32, 10), Vector2(31, 23), Vector2(20, 35),
				Vector2(9, 23), Vector2(8, 10),
			], Color(0.92, 0.56, 0.22), 1.4)
			_capsule(img, Vector2(20, 13), Vector2(20, 21), 1.8, Color(0.16, 0.08, 0.05))
			_circle(img, 20, 26, 2.0, Color(0.16, 0.08, 0.05))

		"clarity":
			# Stylized Horizon Eye!
			_poly(img, [
				Vector2(4, 20), Vector2(12, 11), Vector2(20, 9), Vector2(28, 11),
				Vector2(36, 20), Vector2(28, 29), Vector2(20, 31), Vector2(12, 29),
			], Color(0.84, 0.96, 1.0), 1.4)
			_circle(img, 20, 20, 6.8, Color(0.24, 0.78, 0.98), 1.0)
			_circle(img, 20, 20, 3.0, Color(0.06, 0.14, 0.22))
			_circle(img, 18.2, 18.2, 1.4, Color(1.0, 1.0, 1.0))

		"season_spring":
			_capsule(img, Vector2(20, 34), Vector2(20, 17), 1.8, Color(0.36, 0.86, 0.44), 1.0)
			_ellipse(img, 13, 17, 7.2, 3.8, -0.45, Color(0.44, 0.96, 0.56), 1.1)
			_ellipse(img, 27, 15, 7.2, 3.8, 0.45, Color(0.36, 0.90, 0.48), 1.1)

		"season_summer":
			for i in range(8):
				var a := float(i) * PI * 0.25
				_capsule(img, Vector2(20 + cos(a) * 10.5, 20 + sin(a) * 10.5), Vector2(20 + cos(a) * 15.5, 20 + sin(a) * 15.5), 1.6, Color(1.0, 0.84, 0.26), 0.7)
			_circle(img, 20, 20, 8.2, Color(1.0, 0.88, 0.32), 1.2)

		"season_autumn":
			_capsule(img, Vector2(20, 34), Vector2(20, 20), 1.7, Color(0.68, 0.34, 0.14), 1.0)
			_poly(img, [
				Vector2(20, 5), Vector2(26, 13), Vector2(34, 15), Vector2(28, 22),
				Vector2(30, 28), Vector2(20, 26), Vector2(10, 28), Vector2(12, 22),
				Vector2(6, 15), Vector2(14, 13),
			], Color(0.98, 0.52, 0.18), 1.2)

		"season_winter":
			for i in range(6):
				var a := float(i) * PI / 3.0
				_capsule(img, Vector2(20, 20), Vector2(20 + cos(a) * 14.5, 20 + sin(a) * 14.5), 1.5, Color(0.70, 0.94, 1.0), 0.7)
			_circle(img, 20, 20, 3.5, Color(0.92, 0.99, 1.0))

		"worker":
			# Stylized Able-Bodied Workforce Hammer/Pickaxe!
			_capsule(img, Vector2(10, 31), Vector2(27, 13), 2.5, Color(0.76, 0.54, 0.30), 1.1)
			_poly(img, [
				Vector2(18, 9), Vector2(25, 6), Vector2(34, 15),
				Vector2(30, 21), Vector2(23, 15), Vector2(15, 13),
			], Color(0.56, 0.92, 0.98), 1.3)
			_circle(img, 24.5, 13.5, 2.2, Color(0.96, 0.92, 0.68))

		"dependent":
			# Warm Rose Care-Heart Emblem for Dependents!
			_circle(img, 14.5, 16.0, 6.8, Color(0.98, 0.56, 0.64), 1.2)
			_circle(img, 25.5, 16.0, 6.8, Color(0.98, 0.56, 0.64), 1.2)
			_poly(img, [
				Vector2(8.4, 18.6), Vector2(20.0, 32.5), Vector2(31.6, 18.6),
			], Color(0.98, 0.56, 0.64), 1.2)
			_circle(img, 13.5, 14.5, 2.0, Color(1.0, 0.84, 0.88))

		_:
			_circle(img, 20, 20, 10.0, Color(0.92, 0.80, 0.46), 1.2)
