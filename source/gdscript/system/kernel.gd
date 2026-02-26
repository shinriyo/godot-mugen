var CoreLoader = load('res://source/gdscript/loaders/core_loader.gd').new()
var FontLoader = load('res://source/gdscript/loaders/font_loader.gd').new()
var ShaderFactory = load('res://source/gdscript/system/shader_factory.gd')

var core_configuration = null
var base_path = "res://data"
var font_cache: Dictionary = {}
var audio_player = null
var shader_factory = ShaderFactory.new()

func load():
	core_configuration = CoreLoader.load(base_path)

func get_motif():
	return core_configuration.motif_configuration

func get_fight_configuration():
	return core_configuration.fight_configuration

# Normalize value to a 2-element Array for [0]/[1] access (avoids "key '0' on Dictionary" when config is Dict).
func _ensure_int_pair(value):
	if value is Array:
		return value if value.size() >= 2 else []
	if value is PackedInt32Array or value is PackedFloat32Array:
		var a: Array = []
		for i in min(2, value.size()):
			a.append(value[i])
		return a if a.size() >= 2 else []
	if value is Dictionary:
		var v0 = value.get(0, value.get("0", null))
		var v1 = value.get(1, value.get("1", null))
		if v0 != null and v1 != null:
			return [v0, v1]
		return []
	return []

func get_motif_sound(sound_def: Array):
	sound_def = _ensure_int_pair(sound_def)
	if sound_def.size() < 2:
		return null
	var sounds = core_configuration.motif_configuration.sounds
	var key = "%s-%s" % [sound_def[0], sound_def[1]]
	if not sounds.has(key):
		push_warning("Motif sound not found: %s" % [key])
		return null
	return sounds[key]

func get_fight_sound(sound_def: Array):
	sound_def = _ensure_int_pair(sound_def)
	if sound_def.size() < 2:
		return null
	var sounds = core_configuration.fight_configuration.sounds
	var key = "%s-%s" % [sound_def[0], sound_def[1]]
	if not sounds.has(key):
		push_warning("Fight sound not found: %s" % [key])
		return null
	return sounds[key]

func get_common_sound(sound_def: Array):
	sound_def = _ensure_int_pair(sound_def)
	if sound_def.size() < 2:
		return null
	var sounds = core_configuration.fight_configuration.common_sounds
	var key = "%s-%s" % [sound_def[0], sound_def[1]]
	if not sounds.has(key):
		push_warning("Common sound not found: %s" % [key])
		return null
	return sounds[key]

func get_sprite_bundle() -> Object:
	return core_configuration.motif_configuration.sprite_bundle

func get_select_bundle() -> Object:
	return core_configuration.motif_configuration.select_bundle

func get_motif_font(font_def):
	return self.get_font(_font_def_to_array(font_def), "motif", get_motif().files)

func get_fight_font(font_def):
	return self.get_font(_font_def_to_array(font_def), "fight", get_fight_configuration().files)

func _font_def_to_array(font_def) -> Array:
	if font_def == null:
		return []
	if font_def is Array:
		return font_def
	if font_def is PackedInt32Array or font_def is PackedFloat32Array:
		var a: Array = []
		for i in font_def.size():
			a.append(font_def[i])
		return a
	return []

func get_font(font_def: Array, font_source: String, files) -> Dictionary:
	if font_def.is_empty():
		return {"font": null, "alignment": 0, "color": null}
	var cache_key = "%s-%s" % [font_source, "-".join(PackedStringArray(font_def))]

	if font_cache.has(cache_key):
		return font_cache[cache_key]

	var index = font_def[0]
	var color_bank = font_def[1] if font_def.size() >= 2 else 0
	var alignment = font_def[2] if font_def.size() >= 3 else 0
	var color_r: float = font_def[3] if font_def.size() >= 4 else 0
	var color_g: float = font_def[4] if font_def.size() >= 5 else 0
	var color_b: float = font_def[5] if font_def.size() >= 6 else 0
	var color = null
	if font_def.size() >= 6:
		color = Color(color_r / 255.0, color_g / 255.0, color_b / 255.0, 1)

	var ref = files.get_font_reference(index)
	if ref == null:
		return {"font": null, "alignment": alignment, "color": color}
	if ref is Dictionary:
		ref = [ref.get("path", ref.get(0)), ref.get("size", ref.get(1))]
	if ref.size() < 2:
		return {"font": null, "alignment": alignment, "color": color}
	var path: String = str(ref[0])
	var _size: int = int(ref[1])
	path = "%s/font/%s" % [base_path, path]
	var font = FontLoader.load(path, color_bank)
	# Ensure we always store a Dictionary so callers (e.g. UiLabel.set_font) never receive an Object.
	var entry: Dictionary = {
		"font": font if typeof(font) == TYPE_DICTIONARY else null,
		"alignment": alignment,
		"color": color
	}
	font_cache[cache_key] = entry
	return entry

func get_scale() -> Vector2:
	return constants.get_scale(get_motif().info.localcoord)
