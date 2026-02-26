extends Node2D

var Background = load('res://source/gdscript/nodes/ui/background.gd')

# Mugen Variables
var key: String = ""
var spr: String = "" # Optional sprite file. Empty on motif backgrounds
var bgclearcolor: Array = []
var debugbg: int = 0
# Custom Variables
var sprite_bundle: Object
var animations: Dictionary
var texture: ImageTexture
var custom_rect: Rect2

func setup(definition, sprite_bundle, animations):
	self.sprite_bundle = sprite_bundle
	self.animations = animations
	key = _def_val(definition, "key", "")
	spr = _def_val(definition, "spr", "")
	bgclearcolor = _ensure_int_array(_def_val(definition, "bgclearcolor", []))
	debugbg = _def_val(definition, "debugbg", 0)

	setup_texture()

	var items_list = _def_val(definition, "items", [])
	for item in items_list:
		var background = Background.new()
		background.position = constants.get_screen_coordinate(_def_val(item, "start", Vector2.ZERO))
		background.sprite_bundle = sprite_bundle
		var actionno = _def_val(item, "actionno", 0)
		if actionno and animations.has(actionno):
			background.animation = animations[actionno]
		background.type = _def_val(item, "type", "normal")
		background.positionlink = _def_val(item, "positionlink", 0)
		background.velocity = _def_val(item, "velocity", Vector2.ZERO)
		background.sin_x = _def_val(item, "sin_x", [])
		background.sin_y = _def_val(item, "sin_y", [])
		background.spriteno = _ensure_array(_def_val(item, "spriteno", []))
		background.layerno = _def_val(item, "layerno", 0)
		background.start = _def_val(item, "start", Vector2.ZERO)
		background.delta = _def_val(item, "delta", Vector2.ONE)
		background.trans = _def_val(item, "trans", "none")
		background.alpha = _def_val(item, "alpha", Vector2(1.0, 1.0))
		background.mask = _def_val(item, "mask", 0)
		background.tile = _def_val(item, "tile", Vector2.ZERO)
		background.tilespacing = _def_val(item, "tilespacing", Vector2.ZERO)
		background.window = _ensure_int_array(_def_val(item, "window", []))
		background.windowdelta = _def_val(item, "windowdelta", Vector2.ZERO)
		background.actionno = _def_val(item, "actionno", 0)
		background.width = _def_val(item, "width", [])
		background.top_xscale = _def_val(item, "top_xscale", 1.0)
		background.bottom_xscale = _def_val(item, "bottom_xscale", 1.0)
		background.yscalestart = _def_val(item, "yscalestart", 100.0)
		background.yscaledelta = _def_val(item, "yscaledelta", 1.0)
		background.setup()

		add_child(background)

# Support both Dictionary (.get(key, default)) and RefCounted/Object (.get(key) takes 1 arg)
func _def_val(obj, prop: String, default_val):
	if obj is Dictionary:
		return obj.get(prop, default_val)
	var v = obj.get(prop)
	return v if v != null else default_val

func _ensure_int_array(v) -> Array:
	if v is PackedInt32Array or v is PackedFloat32Array:
		var a: Array = []
		for i in v.size():
			a.append(v[i])
		return a
	if v is Array:
		return v
	return []

func _ensure_array(v):
	if v is Array:
		return v
	if v is PackedInt32Array or v is PackedFloat32Array:
		var a: Array = []
		for i in v.size():
			a.append(v[i])
		return a
	return []

func setup_texture():
	# Default light gray when no bgclearcolor (avoids pure white so fallback text is visible)
	var image_data = PackedByteArray([230, 230, 230, 255])
	if bgclearcolor.size() >= 3:
		image_data[0] = clamp(int(bgclearcolor[0]), 0, 255)
		image_data[1] = clamp(int(bgclearcolor[1]), 0, 255)
		image_data[2] = clamp(int(bgclearcolor[2]), 0, 255)

	var empty_image = Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, image_data)
	texture = ImageTexture.create_from_image(empty_image)
	custom_rect = Rect2(0, 0, constants.WINDOW_SIZE.x, constants.WINDOW_SIZE.y)

func _draw():
	draw_texture_rect(texture, custom_rect, true)
