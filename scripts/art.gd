class_name Art
extends Object
## Self-designed cinematic art, generated at load. No external image assets.
##
## Art direction: Blade Runner 2049 / Limbo. A lone, distant figure dwarfed by a
## bleak world. The look lives in SILHOUETTE + FOG + LIGHT, not sprite detail:
## near-black shapes bitten out of a cold, gloomy haze, edged by a single cold
## moon rim-light. The only warmth in the whole frame is held back for the moment
## he shelters — so it lands.

# --- palette ---
const SIL := Color("090d13")      # near-black, faint cold blue
const RIM := Color("3b4a5e")      # cold moon rim-light
const RIM_HI := Color("6a7f96")   # brighter rim (closer to the moon)
const SKY_TOP := Color("222c3b")
const SKY_BOT := Color("090c12")
const HAZE := Color("38465b")     # horizon fog band
const MOON := Color("c2ccd8")
const WARM := Color("ffb45a")     # the one warm thing (shelter only)

static var _tex := {}

# ============================================================ image toolkit

static func _new(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, c)

static func _disc(img: Image, cx: int, cy: int, r: float, c: Color) -> void:
	var ri := int(ceil(r))
	for yy in range(cy - ri, cy + ri + 1):
		for xx in range(cx - ri, cx + ri + 1):
			if Vector2(xx - cx, yy - cy).length() <= r:
				_px(img, xx, yy, c)

static func _line(img: Image, a: Vector2, b: Vector2, r: float, c: Color) -> void:
	var steps := int(a.distance_to(b)) + 1
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / steps)
		_disc(img, int(p.x), int(p.y), r, c)

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(img, xx, yy, c)

## Cold rim-light on the edges that face the moon (upper-left).
static func _rim_light(img: Image, light: Color, dir: Vector2i) -> void:
	var src: Image = img.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a < 0.5:
				continue
			var nx := x + dir.x
			var ny := y + dir.y
			var empty := nx < 0 or nx >= w or ny < 0 or ny >= h or src.get_pixel(nx, ny).a < 0.5
			if empty:
				img.set_pixel(x, y, light)

static func _finish(key: String, img: Image) -> ImageTexture:
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex

# ============================================================ the man
# a lone figure in a long coat, collar up — read as shape, backlit by the moon.

const _MAN_IDLE := [
	"....ooo....",
	"...ooooo...",
	"...ooooo...",
	"...ooooo...",
	"..ooooooo..",
	"..ooooooo..",
	"..ooooooo..",
	"..ooooooo..",
	"..ooooooo..",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".ooooooooo.",
	".oooo.oooo.",
	".ooo...ooo.",
	".ooo...ooo.",
	"..oo...oo..",
	"..oo...oo..",
]

const _MAN_SIT := [
	"...ooo...",
	"..ooooo..",
	"..ooooo..",
	".ooooooo.",
	".ooooooo.",
	".ooooooo.",
	"oooooooooo",
	"oooooooooo",
	"oooooooooo",
	"oooooooooo",
	".oooooooo.",
]

static func man_idle() -> ImageTexture:
	return _sil("man_idle", _MAN_IDLE)

static func man_sit() -> ImageTexture:
	return _sil("man_sit", _MAN_SIT)

static func _sil(key: String, rows: Array) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var w := 0
	for r in rows:
		w = maxi(w, (r as String).length())
	var img := _new(w, rows.size())
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			if line[x] == "o":
				img.set_pixel(x, y, SIL)
	_rim_light(img, RIM, Vector2i(-1, -1))
	return _finish(key, img)

# ============================================================ the dog

const _DOG := [
	".........oo..",
	"...ooooooooo.",
	"..ooooooooooo",
	"..ooooooooooo",
	"..oo.oo.ooo..",
]

static func dog() -> ImageTexture:
	return _sil("dog", _DOG)

# ============================================================ the old tree
# procedurally grown: tall, gnarled, bare. A looming dark silhouette.

static func tree() -> ImageTexture:
	if _tex.has("tree"):
		return _tex["tree"]
	var w := 150
	var h := 230
	var img := _new(w, h)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20492   # chosen for a good gnarled shape
	_branch(img, Vector2(w * 0.5, h - 1), -PI / 2.0, 62.0, 8.0, 9, rng)
	_rim_light(img, RIM, Vector2i(-1, -1))
	return _finish("tree", img)

static func _branch(img: Image, base: Vector2, ang: float, ln: float, thick: float, depth: int, rng: RandomNumberGenerator) -> void:
	var tip := base + Vector2(cos(ang), sin(ang)) * ln
	_line(img, base, tip, maxf(0.6, thick * 0.5), SIL)
	if depth <= 0 or ln < 5.0:
		return
	var n := 2 if rng.randf() < 0.65 else 3
	for i in n:
		var spread := (float(i) / maxf(1.0, n - 1) - 0.5) * 1.1
		# bias upward, gnarled jitter, slight droop as branches age
		var a2 := ang + spread + rng.randf_range(-0.35, 0.35) + 0.06
		_branch(img, tip, a2, ln * rng.randf_range(0.62, 0.8), thick * 0.68, depth - 1, rng)

# ============================================================ the wrecked cabin
# a collapsed, abandoned shack — sagging roof, gaps, a dark doorway (the shelter).

static func cabin() -> ImageTexture:
	if _tex.has("cabin"):
		return _tex["cabin"]
	var w := 200
	var h := 130
	var img := _new(w, h)
	var base_y := h - 1
	var wall_top := 62

	# --- walls: leaning plank posts with gaps where boards have fallen ---
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := 12
	while x < w - 12:
		if rng.randf() < 0.82:                        # some posts are just gone
			var lean := int((x - w * 0.5) * 0.03)      # the whole shack leans
			var top := wall_top + rng.randi_range(0, 6)
			var pw := rng.randi_range(6, 10)
			_slanted_post(img, x, top, base_y, pw, lean)
		x += rng.randi_range(9, 15)

	# --- a dark doorway gap (the dry shelter) ---
	_rect(img, 84, wall_top + 16, 30, base_y - (wall_top + 16), Color(0, 0, 0, 0))

	# --- the broken, sagging roof: a line that collapses on the right ---
	var ridge_l := Vector2(4, wall_top - 2)
	var ridge_peak := Vector2(70, wall_top - 26)
	var ridge_break := Vector2(120, wall_top - 6)   # roof snapped here
	var ridge_r := Vector2(150, wall_top + 20)      # caved-in right side
	_thick_roof(img, ridge_l, ridge_peak, 5)
	_thick_roof(img, ridge_peak, ridge_break, 5)
	# right of the break the roof has collapsed inward — sparse, lower
	_thick_roof(img, ridge_break, ridge_r, 4)
	# a couple of dangling broken rafters over the gap
	_line(img, ridge_break, ridge_break + Vector2(10, 22), 1.2, SIL)
	_line(img, Vector2(138, wall_top + 4), Vector2(150, wall_top + 26), 1.0, SIL)

	_rim_light(img, RIM, Vector2i(-1, -1))
	return _finish("cabin", img)

static func _slanted_post(img: Image, x: int, top: int, bot: int, pw: int, lean: int) -> void:
	for y in range(top, bot + 1):
		var off := int(lean * float(bot - y) / maxf(1.0, bot - top))
		for k in pw:
			_px(img, x + off + k, y, SIL)

static func _thick_roof(img: Image, a: Vector2, b: Vector2, r: float) -> void:
	_line(img, a, b, r, SIL)

# ============================================================ board

static func board_tex() -> ImageTexture:
	if _tex.has("board"):
		return _tex["board"]
	var img := _new(30, 6)
	_rect(img, 0, 0, 30, 6, SIL)
	_rim_light(img, RIM, Vector2i(-1, -1))
	return _finish("board", img)

# ============================================================ sky, fog, moon

## Dark gloomy sky: cold gradient, a faint horizon haze band, dither, and a dim
## moon glow baked in.
static func sky_tex(w: int, h: int, horizon: int) -> ImageTexture:
	var key := "sky_%d_%d" % [w, h]
	if _tex.has(key):
		return _tex[key]
	var img := _new(w, h)
	var moon := Vector2(w * 0.24, h * 0.26)
	for y in h:
		var f := clampf(float(y) / horizon, 0.0, 1.0)
		var col := SKY_TOP.lerp(SKY_BOT, pow(f, 1.4))
		# haze thickening toward the horizon line
		var haze_amt: float = clampf(1.0 - absf(y - horizon) / 60.0, 0.0, 1.0) * 0.5
		col = col.lerp(HAZE, haze_amt * f)
		for x in w:
			var c := col
			# dim moon glow
			var md := Vector2(x, y).distance_to(moon) / (w * 0.5)
			var mg: float = clampf(1.0 - md, 0.0, 1.0)
			c = c.lerp(MOON, pow(mg, 3.0) * 0.5)
			var dith := (float((x + y) % 2) - 0.5) * 0.012
			img.set_pixel(x, y, Color(c.r + dith, c.g + dith, c.b + dith))
	# the moon disc itself
	_disc(img, int(moon.x), int(moon.y), 7.0, MOON)
	_disc(img, int(moon.x - 2), int(moon.y - 2), 3.0, Color(0.92, 0.95, 1.0))
	return _finish(key, img)

## A drifting horizontal fog band (value noise), tileable in x. Alpha only.
static func fog_tex(w: int, h: int, seed: int) -> ImageTexture:
	var key := "fog_%d_%d_%d" % [w, h, seed]
	if _tex.has(key):
		return _tex[key]
	var cols := 8
	var rowsn := 3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var grid := []
	for cx in range(cols + 1):
		var colv := []
		for cy in range(rowsn):
			colv.append(rng.randf())
		grid.append(colv)
	for cy in range(rowsn):
		grid[cols][cy] = grid[0][cy]   # wrap x
	var img := _new(w, h)
	for y in h:
		var fy := float(y) / h * (rowsn - 1)
		var ry := int(fy)
		var ty := fy - ry
		var ry2 := mini(ry + 1, rowsn - 1)
		var vfall := 1.0 - absf((float(y) / h) - 0.5) * 2.0   # densest mid-band
		for x in w:
			var fx := float(x) / w * cols
			var rx := int(fx)
			var tx := fx - rx
			var top := lerpf(grid[rx][ry], grid[rx + 1][ry], tx)
			var bot := lerpf(grid[rx][ry2], grid[rx + 1][ry2], tx)
			var v := lerpf(top, bot, ty)
			var a: float = smoothstep(0.45, 0.95, v) * clampf(vfall, 0.0, 1.0)
			img.set_pixel(x, y, Color(HAZE.r, HAZE.g, HAZE.b, a * 0.5))
	return _finish(key, img)

# ============================================================ ground

## Dark wet ground: a cold gradient, a faint sheen at the horizon, and a broken
## vertical smear of moonlight reflected on the mud.
static func ground_tex(w: int, h: int, horizon: int) -> ImageTexture:
	var key := "ground_%d_%d" % [w, h]
	if _tex.has(key):
		return _tex[key]
	var top := Color("131924")
	var bot := Color("06080b")
	var moon_x := int(w * 0.24)
	var img := _new(w, h)
	for y in range(horizon, h):
		var f := float(y - horizon) / maxf(1.0, h - horizon)
		var col := top.lerp(bot, pow(f, 0.7))
		for x in w:
			var c := col
			if y <= horizon + 1:
				c = c.lerp(HAZE, 0.5)                      # wet sheen at the shore
			# reflected moonlight, wobbling and fading down
			var wob := int(sin(y * 0.6) * 2.0)
			if absi(x - moon_x - wob) <= 1:
				var ra: float = clampf(1.0 - f * 1.6, 0.0, 1.0) * 0.5
				c = c.lerp(MOON, ra)
			img.set_pixel(x, y, c)
	return _finish(key, img)

# ============================================================ light & vignette

static func glow_tex() -> ImageTexture:
	if _tex.has("glow"):
		return _tex["glow"]
	var s := 140
	var img := _new(s, s)
	var c := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var d := Vector2(x, y).distance_to(c) / (s * 0.5)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 2.6)
			img.set_pixel(x, y, Color(WARM.r, WARM.g, WARM.b, a))
	return _finish("glow", img)

static func vignette_tex(w: int, h: int) -> ImageTexture:
	var key := "vig_%d_%d" % [w, h]
	if _tex.has(key):
		return _tex[key]
	var img := _new(w, h)
	var c := Vector2(w, h) * 0.5
	var maxd := c.length()
	for y in h:
		for x in w:
			var d := Vector2(x, y).distance_to(c) / maxd
			var a: float = clampf((d - 0.42) / 0.58, 0.0, 1.0)
			a = a * a * 0.85
			img.set_pixel(x, y, Color(0.01, 0.02, 0.04, a))
	return _finish(key, img)
