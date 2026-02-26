extends Node2D

# Use GDScript SFF parser on Godot 4 when GDNative unavailable
var _sff_class = load("res://source/native/sff_parser.gdns")
var sff_parser = _sff_class.new() if _sff_class else load("res://source/gdscript/parsers/sff_parser.gd").new()
var user_input = load('res://source/gdscript/system/user_input.gd').new()
var BackgroundGroup = load("res://source/gdscript/nodes/ui/background_group.gd")
var UiLabel = load("res://source/gdscript/nodes/ui/label.gd")
var SpriteBundle = load("res://source/gdscript/system/sprite_bundle.gd")
var AnimationSprite = load("res://source/gdscript/nodes/sprite/animation_sprite.gd")

signal done

var kernel = null
var store = null
var animations: Dictionary
var background_definition = null
var select_info = null
var title_font = null
var sprite_bundle = null
var select_bundle = null
var cell_slots: Array = []
var characters: Array = []
var stages: Array = []
var cursor_sprite = null
var cursor_position: Vector2 = Vector2(0, 0)
var cursor_move_snd: Array = []
var cursor_done_snd: Array = []
var current_team: int = 1
var current_input: int = 1
var current_request = null
var current_character = null
var current_stage_index: int = 0
var face_sprites: Dictionary = {}
var name_sprites: Dictionary = {}
var face_layer = null
var stage_label = null

func _init():
	kernel = constants.container["kernel"]
	store = constants.container["store"]
	select_info = kernel.get_motif().select_info
	animations = kernel.get_motif().animations
	title_font = kernel.get_motif_font(select_info.title_font)
	var bg_select = kernel.get_motif().backgrounds.get("select", {})
	background_definition = bg_select if typeof(bg_select) == TYPE_DICTIONARY else {}
	sprite_bundle = kernel.get_sprite_bundle()
	select_bundle = kernel.get_select_bundle()
	face_layer = Node2D.new()

	if not pick_select_request():
		printerr("Can't find selection data")
	load_characters()
	load_stages()
	create_background()
	add_child(face_layer)
	create_title()
	create_cells()
	create_character_cells()
	update_cursor_sprite()
	update_current_character()
	_add_fallback_label("CHARACTER SELECT — Enter/S/X: select (twice for 2P), then Enter/S/X: stage")

func pick_select_request() -> bool:
	if store.select_requests.size() == 0:
		return false

	current_request = store.select_requests.pop_front()
	current_team = current_request["team"]
	current_input = current_request["input"]

	return true

func handle_character_select():
	store.character_select_result.push_back({
		"character": current_character,
		"team": current_request["team"],
		"role": current_request["role"]
	})

	create_done_sprite()

	if pick_select_request():
		update_cursor_sprite()
		update_current_character()
		return

	# Stage Selection
	remove_cursor_sprite()
	create_stage_label()

func handle_stage_select():
	if stages.size() > 0:
		store.stage_select_result = stages[current_stage_index]
		var included = select_bundle.get_included_stages()
		if current_stage_index < included.size():
			store.stage_select_path = "%s/%s" % [kernel.base_path, included[current_stage_index]]
	else:
		store.stage_select_result = null
		store.stage_select_path = ""
	emit_signal("done")

func get_cursor_input():
	if current_input == 1:
		return user_input.p1
	else:
		return user_input.p2

func get_player_info(player: int):
	if player == 1:
		return select_info.p1
	else:
		return select_info.p2

func _add_fallback_label(text: String):
	var layer = CanvasLayer.new()
	layer.name = "FallbackLabelLayer"
	layer.layer = 10
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color.BLACK)
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(constants.WINDOW_SIZE.x * 0.5 - 200, 80)
	lbl.custom_minimum_size.x = 400
	layer.add_child(lbl)
	add_child(layer)

func create_background():
	var background_group = BackgroundGroup.new()
	background_group.setup(background_definition, sprite_bundle, animations)

	add_child(background_group)

func create_title():
	var label = UiLabel.new()
	label.set_text(store.fight_type_text)
	label.set_font(title_font)
	label.position = select_info.title_offset * kernel.get_scale()
	add_child(label)

func create_cells():
	var base_sprite = sprite_bundle.create_sprite(select_info.cell_bg_spr)
	for row in range(0, select_info.rows):
		for column in range(0, select_info.columns):
			# TODO: Check showemptyboxes and moveemptyboxes
			create_cell(row, column, base_sprite)
	base_sprite.queue_free()

func create_cell(row: int, column: int, base_sprite: Sprite2D):
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture = base_sprite.texture
	sprite.scale = kernel.get_scale()
	sprite.position = Vector2(
		column * select_info.cell_size.x + column * select_info.cell_spacing,
		row * select_info.cell_size.y + row * select_info.cell_spacing
	)
	sprite.offset = base_sprite.offset
	sprite.position += select_info.pos
	sprite.position *= kernel.get_scale()
	cell_slots.append(sprite.position)
	add_child(sprite)

func _get_character_display_name(definition) -> String:
	if definition == null:
		return "?"
	if definition.info:
		var n = definition.info.displayname if definition.info.displayname else definition.info.name
		if not n.is_empty():
			return n
	var base = definition.base_path if definition and definition.base_path else ""
	if base:
		return base.get_file()
	return "?"

# Motif may hydrate portrait_spr/face_spr as Dictionary; ensure we always get an array for [0]/[1] and get_image().
func _ensure_spr_array(v, default_group: int = 9000, default_index: int = 0) -> Array:
	if v == null:
		return [default_group, default_index]
	if v is PackedInt32Array or v is PackedFloat32Array:
		var a: Array = []
		for i in v.size():
			a.append(v[i])
		return a if a.size() >= 2 else [default_group, default_index]
	if v is Array and v.size() >= 2:
		return v
	return [default_group, default_index]

func load_characters():
	if not sff_parser:
		printerr("Select screen: sff_parser (GDNative) not available on Godot 4")
		return
	# Build character list ourselves from select.def or kfm — do not rely on select_bundle
	var definitions: Array = []
	var character_loader = load("res://source/gdscript/loaders/character_loader.gd").new()
	var select_parser = load("res://source/gdscript/parsers/select_parser.gd").new()
	var base = kernel.base_path
	var select_paths = ["%s/select.def" % base, "%s/data/select.def" % base, "res://data/select.def"]
	for select_path in select_paths:
		if FileAccess.file_exists(select_path):
			var select_data = select_parser.read(select_path)
			var chars = select_data.get("characters", []) if select_data else []
			for ch in chars:
				var name_str = str(ch.get("name", "")).strip_edges()
				if name_str.is_empty():
					continue
				var def_path = name_str if name_str.find("/") >= 0 else "%s/%s.def" % [name_str, name_str]
				definitions.append(character_loader.load_definition("%s/chars/%s" % [base, def_path]))
			if not definitions.is_empty():
				break
	if definitions.is_empty():
		var kfm_paths = ["%s/chars/kfm/kfm.def" % base, "%s/data/chars/kfm/kfm.def" % base, "res://data/chars/kfm/kfm.def"]
		for kfm_path in kfm_paths:
			if FileAccess.file_exists(kfm_path):
				definitions.append(character_loader.load_definition(kfm_path))
				break

	var portrait_spr_arr = _ensure_spr_array(select_info.portrait_spr, 9000, 0)
	var p1_face_arr = _ensure_spr_array(select_info.p1.face_spr, 9000, 1)
	var p2_face_arr = _ensure_spr_array(select_info.p2.face_spr, 9000, 1)
	var sprite_groups = [portrait_spr_arr[0], p1_face_arr[0], p2_face_arr[0]]

	for definition in definitions:
		var sprite_path = definition.get_sprite_path()
		var images = sff_parser.read_images(sprite_path, null, sprite_groups) if sprite_path else {}
		var char_sprite_bundle = SpriteBundle.new(images)
		var portrait = char_sprite_bundle.get_image(portrait_spr_arr)
		var p1_face = char_sprite_bundle.get_image(p1_face_arr)
		var p2_face = char_sprite_bundle.get_image(p2_face_arr)
		characters.push_back({
			"definition": definition,
			"portrait": portrait,
			"faces": {
				1: p1_face,
				2: p2_face
			},
		})

func load_stages():
	stages = select_bundle.get_stage_definitions()

func create_character_cells():
	var index = -1
	var cell_size = select_info.cell_size
	# Ensure at least one slot when we have characters but motif has 0 rows/columns
	if characters.size() > 0 and cell_slots.is_empty():
		var fallback_pos = select_info.pos * kernel.get_scale() if select_info else Vector2(100, 200) * kernel.get_scale()
		cell_slots.append(fallback_pos)

	for character in characters:
		index += 1
		if index > cell_slots.size() - 1:
			break
		var image = character["portrait"]
		var definition = character["definition"]
		var texture = sprite_bundle.create_texture(image)
		var sprite = Sprite2D.new()
		sprite.texture = texture
		sprite.centered = false
		if image:
			sprite.position += Vector2(image["x"], image["y"])
		var slot = cell_slots[index]
		sprite.position = slot
		sprite.scale = definition.get_scale() * select_info.portrait_scale
		add_child(sprite)
		# Always show name in cell so character is visible (portrait may be null or SFF not load)
		var name_str := _get_character_display_name(definition)
		var lbl = Label.new()
		lbl.text = name_str
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.position = slot + Vector2(0, (cell_size.y * kernel.get_scale().y) * 0.35)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = Vector2(cell_size.x * kernel.get_scale().x, (cell_size.y * kernel.get_scale().y) * 0.4)
		add_child(lbl)

func update_cursor_sprite():
	var player = get_player_info(current_input)
	cursor_move_snd = player.cursor_move_snd
	cursor_done_snd = player.cursor_done_snd
	cursor_position = player.cursor_startcell

	var cursor_animations = {}
	if animations.has(player.cursor_active_anim):
		cursor_animations[player.cursor_active_anim] = animations[player.cursor_active_anim]

	if cursor_sprite:
		cursor_sprite.queue_free()

	cursor_sprite = AnimationSprite.new(sprite_bundle, cursor_animations)
	cursor_sprite.change_anim(player.cursor_active_anim)
	cursor_sprite.scale = kernel.get_scale()

	update_cursor_position()
	add_child(cursor_sprite)

func remove_cursor_sprite():
	cursor_sprite.queue_free()
	cursor_sprite = null

func update_cursor_position():
	var cell_index = get_cell_index(cursor_position)
	cell_index = clampi(cell_index, 0, cell_slots.size() - 1) if cell_slots.size() > 0 else 0
	var slot = cell_slots[cell_index] if cell_index < cell_slots.size() else Vector2.ZERO
	cursor_sprite.position = slot

func get_cell_index(cell_position: Vector2):
	return select_info.columns * cell_position.y + cell_position.x

func handle_cursor_input():
	var cursor_input = get_cursor_input()
	var moved: bool = false

	if cursor_input.is_action_just_pressed("U"):
		cursor_position.y = max(0, cursor_position.y - 1)
		moved = true
	if cursor_input.is_action_just_pressed("D"):
		cursor_position.y = min(select_info.rows - 1, cursor_position.y + 1)
		moved = true
	if cursor_input.is_action_just_pressed("B"):
		cursor_position.x = max(0, cursor_position.x - 1)
		moved = true
	if cursor_input.is_action_just_pressed("F"):
		cursor_position.x = min(select_info.columns - 1, cursor_position.x + 1)
		moved = true

	if cursor_input.is_select_just_pressed():
		if characters.size() > 0 and is_valid_selection():
			play_sound(cursor_done_snd)
			handle_character_select()
			return
		elif characters.size() == 0:
			# No character data: advance through select requests and go to stage selection
			play_sound(cursor_done_snd)
			store.character_select_result.push_back({"character": null, "team": current_request["team"], "role": current_request["role"]})
			if pick_select_request():
				update_cursor_sprite()
				update_current_character()
				return
			remove_cursor_sprite()
			create_stage_label()
			return

	if moved:
		update_current_character()
		play_sound(cursor_move_snd)

	update_cursor_position()

func play_sound(sound_def):
	var audio_player = constants.container["audio_player"]
	var sound = kernel.get_motif_sound(sound_def)

	if sound:
		audio_player.play_sound(sound)

func handle_stage_input():
	var moved: bool = false

	if user_input.any.is_action_just_pressed("B"):
		current_stage_index = max(0, current_stage_index - 1)
		moved = true

	if user_input.any.is_action_just_pressed("F"):
		current_stage_index = min(stages.size() - 1, current_stage_index + 1) if stages.size() > 0 else 0
		moved = true

	if moved and stages.size() > 0:
		stage_label.set_text(stages[current_stage_index].info_displayname)
		play_sound(select_info.stage_move_snd)

	if user_input.any.is_select_just_pressed():
		play_sound(select_info.stage_done_snd)
		handle_stage_select()
		return

func _process(_delta: float):
	if cursor_sprite != null:
		handle_cursor_input()
	elif stage_label != null:
		handle_stage_input()

func update_current_character():
	var index = get_cell_index(cursor_position)
	if index >= characters.size():
		return
	current_character = characters[index]
	update_face()
	update_name()

func update_face():
	var player_info = get_player_info(current_team)

	if face_sprites.has(current_team):
		face_sprites[current_team].queue_free()

	# face_window is optional; motif may give Dictionary instead of array
	var face_window = Rect2(0, 0, 0, 0)
	var fw = player_info.face_window
	var fw_ok = (fw is Array or fw is PackedInt32Array or fw is PackedFloat32Array) and fw.size() >= 4
	if fw_ok:
		var a0 = fw[0] if fw.size() > 0 else 0
		var a1 = fw[1] if fw.size() > 1 else 0
		var a2 = fw[2] if fw.size() > 2 else 0
		var a3 = fw[3] if fw.size() > 3 else 0
		face_window = Rect2(a0, a1, a2 - a0, a3 - a1)
	var image = current_character["faces"][current_team]
	var definition = current_character["definition"]
	var texture = sprite_bundle.create_texture(image)
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position += player_info.face_offset
	sprite.scale = definition.get_scale() * player_info.face_scale
	sprite.flip_h = player_info.face_facing == -1
	if player_info.face_facing == -1 and texture:
		var img = texture.get_image()
		if img:
			var texture_size = img.get_size()
			sprite.position.x -= texture_size.x * sprite.scale.x
	face_sprites[current_team] = sprite
	face_layer.add_child(sprite)
	# TODO: Support face window

func update_name():
	var player_info = get_player_info(current_team)

	if name_sprites.has(current_team):
		name_sprites[current_team].queue_free()

	var definition = current_character["definition"]
	var name_font = kernel.get_motif_font(player_info.name_font)
	var display_name: String = _get_character_display_name(definition)
	var name_pos = player_info.name_offset * kernel.get_scale()
	var font_inner = name_font.get("font") if typeof(name_font) == TYPE_DICTIONARY else null
	var use_fallback = typeof(name_font) != TYPE_DICTIONARY or font_inner == null or (typeof(font_inner) == TYPE_DICTIONARY and font_inner.get("font") == null)
	if use_fallback:
		var label = Label.new()
		label.text = display_name
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 2)
		label.position = name_pos
		name_sprites[current_team] = label
		face_layer.add_child(label)
	else:
		var label = UiLabel.new()
		label.set_text(display_name)
		label.set_font(name_font)
		label.position = name_pos
		name_sprites[current_team] = label
		face_layer.add_child(label)

func is_valid_selection() -> bool:
	var cell_index = get_cell_index(cursor_position)
	return cell_index < characters.size()

func create_done_sprite():
	var player_info = get_player_info(current_team)
	var cell_index = get_cell_index(cursor_position)
	var sprite = sprite_bundle.create_sprite(player_info.cursor_done_spr)
	sprite.position = cell_slots[cell_index]
	sprite.scale = kernel.get_scale()
	add_child(sprite)

func create_stage_label():
	var stage_pos = select_info.stage_pos
	var stage_active_font = select_info.stage_active_font

	if stage_label:
		stage_label.queue_free()

	var name_font = kernel.get_motif_font(stage_active_font)
	stage_label = UiLabel.new()
	stage_label.set_text(stages[current_stage_index].info_displayname if stages.size() > 0 else "(No stages)")
	stage_label.set_font(name_font)
	stage_label.position = stage_pos * kernel.get_scale()

	add_child(stage_label)
	# TODO: Support stage font blink
