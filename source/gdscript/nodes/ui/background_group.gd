extends Node2D

var Background = load('res://source/gdscript/nodes/ui/background.gd')

# Mugen Variables
var key: String = ""
var spr: String = "" # Optional sprite file. Empty on motif backgrounds
var bgclearcolor: PackedInt32Array = PackedInt32Array([])
var debugbg: int = 0
# Custom Variables
var sprite_bundle: Object
var animations: Dictionary
var texture: ImageTexture
var custom_rect: Rect2

func setup(definition, sprite_bundle, animations):
	self.sprite_bundle = sprite_bundle
	self.animations = animations
	key = definition.get("key", "")
	spr = definition.get("spr", "")
	bgclearcolor = definition.get("bgclearcolor", PackedInt32Array([]))
	debugbg = definition.get("debugbg", 0)

	setup_texture()

	for item in definition.get("items", []):
		var background = Background.new()
		background.position = constants.get_screen_coordinate(item.get("start", Vector2.ZERO))
		background.sprite_bundle = sprite_bundle
		if item.get("actionno"):
			background.animation = animations[item["actionno"]]
		background.type = item.get("type", "normal")
		background.positionlink = item.get("positionlink", 0)
		background.velocity = item.get("velocity", Vector2.ZERO)
		background.sin_x = item.get("sin_x", [])
		background.sin_y = item.get("sin_y", [])
		background.spriteno = item.get("spriteno", [])
		background.layerno = item.get("layerno", 0)
		background.start = item.get("start", Vector2.ZERO)
		background.delta = item.get("delta", Vector2.ONE)
		background.trans = item.get("trans", "none")
		background.alpha = item.get("alpha", Vector2(1.0, 1.0))
		background.mask = item.get("mask", 0)
		background.tile = item.get("tile", Vector2.ZERO)
		background.tilespacing = item.get("tilespacing", Vector2.ZERO)
		background.window = item.get("window", PackedInt32Array([]))
		background.windowdelta = item.get("windowdelta", Vector2.ZERO)
		background.actionno = item.get("actionno", 0)
		background.width = item.get("width", [])
		background.top_xscale = item.get("top_xscale", 1.0)
		background.bottom_xscale = item.get("bottom_xscale", 1.0)
		background.yscalestart = item.get("yscalestart", 100.0)
		background.yscaledelta = item.get("yscaledelta", 1.0)
		background.setup()

		add_child(background)

func setup_texture():
	var image_data = PackedByteArray([255, 255, 255, 255])

	if bgclearcolor.size() > 2:
		image_data[0] = bgclearcolor[0]
		image_data[1] = bgclearcolor[1]
		image_data[2] = bgclearcolor[2]

	var empty_image = Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, image_data)
	texture = ImageTexture.create_from_image(empty_image)
	custom_rect = Rect2(0, 0, constants.WINDOW_SIZE.x, constants.WINDOW_SIZE.y)

func _draw():
	draw_texture_rect(texture, custom_rect, true)
