var def_parser = load('res://source/gdscript/parsers/def_parser.gd').new()
# Do not load .gdns on Godot 4 (no loader exists, would error). Lazy-init to avoid top-level if.
var sff_parser = null
var fnt_parser = null
var _native_loaded = false

func _ensure_native_loaded():
	if _native_loaded:
		return
	_native_loaded = true
	if Engine.get_version_info().major >= 4:
		return
	var _sff_class = load("res://source/native/sff_parser.gdns")
	sff_parser = _sff_class.new() if _sff_class else null
	var _fnt_class = load("res://source/native/fnt_parser.gdns")
	fnt_parser = _fnt_class.new() if _fnt_class else null

func load(path: String, color_bank: int):
	_ensure_native_loaded()
	if path.to_lower().ends_with(".def"):
		return load_fnt_v2(path, color_bank)
	if path.to_lower().ends_with(".fnt"):
		if not fnt_parser:
			printerr("Font loader: fnt_parser (GDNative) not available on Godot 4")
			return null
		return load_fnt_v1(path)

	printerr("Unsupported format: %s" % [path])
	return null

func load_fnt_v2(path: String, color_bank: int):
	_ensure_native_loaded()
	var folder = path.substr(0, path.rfind('/'))
	var definition = def_parser.read(path)
	if not definition.get('def'):
		return null
	var filename = definition['def']['file']
	var font = null
	var size = _parse_vector(definition['def'], 'size', Vector2(0, 0))
	var spacing = _parse_vector(definition['def'], 'spacing', Vector2(0, 0))
	var offset = _parse_vector(definition['def'], 'offset', Vector2(0, 0))
	var type: String = ''

	if filename.to_lower().ends_with('.sff'):
		if not sff_parser:
			printerr("Font loader: sff_parser (GDNative) not available on Godot 4")
			return null
		type = 'bitmap'
		font = load_sff_font('%s/%s' % [folder, filename], size, color_bank)
		if font:
			font.fixed_size = int(size.y)
	else:
		type = 'vector'
		font = load_vector_font('%s/%s' % [folder, filename])
		if font:
			font.fixed_size = int(size.y)
		# Godot 4: SpacingType is on TextServer; FontFile uses set_extra_spacing(cache_index, type, value)
		var cache_index := 0
		if font.get_cache_count() > 0:
			font.set_extra_spacing(cache_index, TextServer.SPACING_TOP, int(spacing.y / 2))
			font.set_extra_spacing(cache_index, TextServer.SPACING_BOTTOM, int(spacing.y / 2))
		# TODO: Support blend

	return {
		'type': type,
		'font': font,
		'size': size,
		'spacing': spacing,
		'offset': offset,
	}

func load_sff_font(path: String, size: Vector2, color_bank: int):
	var font = FontFile.new()
	var palettes = sff_parser.read_palettes(path)
	var palette = palettes[color_bank]
	var data: Dictionary = sff_parser.read_images(path, palette, PackedInt32Array([0]))
	var texture_id: int = 0
	for key in data.keys():
		var parts = key.split("-")
		if parts.size() < 2:
			continue
		var key_code: int = int(parts[1])
		var image = data[key]['image']
		var texture = ImageTexture.create_from_image(image)
		font.add_texture(texture)
		font.add_char(
			key_code,
			texture_id,
			Rect2(Vector2(0, 0), image.get_size())
		)
		texture_id += 1

	font.add_texture(_create_space_texture(size))

	font.add_char(
		" ".unicode_at(0),
		texture_id,
		Rect2(Vector2(0, 0), size)
	)

	return font

func load_vector_font(path: String):
	var font = FontFile.new()
	# Use ResourceLoader to load file data (do not call our own load() which takes path, color_bank)
	var bytes = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		printerr("Font loader: could not read file: %s" % [path])
		return null
	font.data = bytes
	return font

func load_fnt_v1(path: String):
	var data = fnt_parser.get_font_data(path)
	var image = data['image']
	var text = data['text']

	var cfg = def_parser.read_string(text, true)
	var offset = _parse_vector(cfg['def'], 'offset', Vector2(0, 0))
	var size = _parse_vector(cfg['def'], 'size', Vector2(0, 0))
	var spacing = _parse_vector(cfg['def'], 'spacing', Vector2(0, 0))
	var font_type = cfg['def']['type'] if cfg['def'].has('type') else 'Variable'
	font_type = font_type.to_lower()

	var font = FontFile.new()
	var texture = ImageTexture.create_from_image(image)
	font.add_texture(texture)
	font.fixed_size = int(size.y)

	var iterator = 0

	for line in cfg['map']['lines']:
		var pieces = line.split(" ")
		var character = _parse_character(pieces[0])
		var char_start_x = iterator * size.x
		var _char_width = size.x

		if font_type == 'variable':
			char_start_x = int(pieces[1])
			_char_width = int(pieces[2])

		font.add_char(
			character.unicode_at(0),
			0,
			Rect2(
				Vector2(char_start_x, 0),
				size
			),
			Vector2(0, 0)
		)

		iterator += 1

	font.add_texture(_create_space_texture(size))

	font.add_char(
		" ".unicode_at(0),
		1,
		Rect2(Vector2(0, 0), size)
	)

	return {
		'type': 'bitmap',
		'font': font,
		'size': size,
		'spacing': spacing,
		'offset': offset,
	}

func _parse_vector(data: Dictionary, key: String, default_value):
	if key not in data:
		return default_value
	var raw = data[key]
	if not raw:
		return default_value
	var pieces = raw.split(',')
	if pieces.size() != 2:
		printerr("Font invalid parameter: %s" % [raw])
		return default_value
	return Vector2(float(pieces[0]), float(pieces[1]))

func _parse_character(value: String) -> String:
	if not value.to_lower().begins_with("0x"):
		return value
	var ordinal = value.hex_to_int()
	return char(ordinal)

func _create_space_texture(size: Vector2):
	var w = maxi(1, int(size.x))
	var h = maxi(1, int(size.y))
	# FORMAT_RGBA8 = 4 bytes per pixel
	var data = PackedByteArray()
	data.resize(w * h * 4)
	var empty_image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	var empty_texture = ImageTexture.create_from_image(empty_image)
	return empty_texture
