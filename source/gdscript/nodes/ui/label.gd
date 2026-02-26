extends Node2D

const MUGEN_ALIGN_LEFT = -1
const MUGEN_ALIGN_CENTER = 0
const MUGEN_ALIGN_RIGHT = 1

var font_data = null
var text: String = ""
var cache: Array = []
var cache_dimension: Vector2 = Vector2(0, 0)

func set_font(font_data):
	# Accept only Dictionary to avoid "Object to Dictionary" runtime error; kernel returns dict with "font" (inner dict or null), "alignment", "color".
	if typeof(font_data) != TYPE_DICTIONARY:
		self.font_data = null
		update_cache()
		return
	self.font_data = font_data
	update_cache()

func set_text(text):
	self.text = text
	update_cache()

func get_text_width():
	return cache_dimension.x

func update_cache():
	cache = []

	if not font_data or not text:
		queue_redraw()
		return
	var font_inner = font_data.get("font")
	if not font_inner or typeof(font_inner) != TYPE_DICTIONARY or not font_inner.get("font"):
		queue_redraw()
		return

	var cursor: Vector2 = Vector2(0, 0)
	var font = font_inner["font"]
	var spacing: Vector2 = font_inner["spacing"]
	var font_size: Vector2 = font_inner["size"]
	var data = text.to_utf8_buffer()

	cache_dimension = Vector2(0, 0)

	for i in range(0, data.size()):
		var current_char = data[i]
		var next_char = data[i + 1] if data.size() > i + 1 else 0
		var char_size = font.get_char_size(current_char, next_char)

		cache.append({
			'x': cursor.x,
			'y': cursor.y,
			'current_char': current_char,
			'next_char': next_char
		})

		cursor.x += char_size.x + spacing.x

		cache_dimension.y = max(char_size.y, cache_dimension.y)
		cache_dimension.x = cursor.x

	var color = font_data["color"]

	if color:
		set_modulate(color)

	queue_redraw()

func _draw():
	if cache.size() == 0 or not font_data:
		return
	var font_inner = font_data.get("font")
	if not font_inner or typeof(font_inner) != TYPE_DICTIONARY or not font_inner.get("font"):
		return
	var font = font_inner["font"]
	var offset: Vector2 = font_inner["offset"]
	offset.y -= font_inner["size"].y

	if font_data.get("alignment") == MUGEN_ALIGN_CENTER:
		offset.x -= cache_dimension.x / 2
	elif font_data.get("alignment") == MUGEN_ALIGN_LEFT:
		offset.x -= cache_dimension.x

	var font_size: int = int(font_inner["size"].y)
	var modulate_color = font_data.get("color") if font_data.get("color") else Color.WHITE
	for item in cache:
		var position: Vector2 = Vector2(item["x"], item["y"])
		var char_code: int = int(item["current_char"])
		font.draw_char(get_canvas_item(), offset + position, char_code, font_size, modulate_color)
