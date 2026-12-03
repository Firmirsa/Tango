## Textures générées en code (pas d'images à dessiner) : halos de lumière,
## points doux pour les particules, feuilles...
## Elles sont mises en cache : on ne les crée qu'une fois.
class_name FxTextures
extends RefCounted

static var _cache := {}


## Disque radial blanc -> transparent. Sert de forme aux PointLight2D et aux halos.
## `falloff` > 1 = bord plus doux, coeur plus concentré.
static func radial(size: int = 256, falloff: float = 2.0) -> GradientTexture2D:
	var key := "radial_%d_%.2f" % [size, falloff]
	if _cache.has(key):
		return _cache[key]
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in 9:
		var t := float(i) / 8.0
		offsets.append(t)
		colors.append(Color(1, 1, 1, pow(1.0 - t, falloff)))
	g.offsets = offsets
	g.colors = colors
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	_cache[key] = tex
	return tex


## Petite feuille (ellipse pointue) pour les particules de feuilles mortes.
static func leaf(size: int = 16) -> ImageTexture:
	var key := "leaf_%d" % size
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5) - c) / c
			# forme en amande
			var w := 0.55 * (1.0 - p.x * p.x)
			var d := absf(p.y) - w
			var a := clampf(0.5 - d * size * 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Trait de pluie : fin, vertical, dégradé (plus visible en bas).
static func streak(w: int = 2, h: int = 22) -> ImageTexture:
	var key := "streak_%d_%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(1, 1, 1, pow(float(y) / h, 1.5)))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Matériau additif (la couleur s'ajoute : halos, lucioles, poussière éclairée).
static func additive_material() -> CanvasItemMaterial:
	if _cache.has("add_mat"):
		return _cache["add_mat"]
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_cache["add_mat"] = m
	return m


## Matériau qui ignore les lumières 2D (décors lointains déjà "peints").
static func unshaded_material() -> CanvasItemMaterial:
	if _cache.has("unshaded_mat"):
		return _cache["unshaded_mat"]
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_cache["unshaded_mat"] = m
	return m
