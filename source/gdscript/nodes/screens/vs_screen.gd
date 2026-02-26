extends Node2D

var BackgroundGroup = load("res://source/gdscript/nodes/ui/background_group.gd")
var UiLabel = load("res://source/gdscript/nodes/ui/label.gd")

signal done

var kernel: Object
var store: Object
var animations: Dictionary
var background_definition: Dictionary
var vs_screen: Object
var sprite_bundle: Object
var user_input = load("res://source/gdscript/system/user_input.gd").new()

func _ready():
	var timeout_secs = max(1.0, vs_screen.time / float(constants.TARGET_FPS))
	get_tree().create_timer(timeout_secs).connect("timeout", Callable(self, "handle_timeout"))

func _process(_delta: float):
	if user_input.any.is_select_just_pressed():
		handle_timeout()

func _init():
	kernel = constants.container["kernel"]
	store = constants.container["store"]
	vs_screen = kernel.get_motif().vs_screen
	animations = kernel.get_motif().animations
	var bg = kernel.get_motif().backgrounds.get("versus", {})
	background_definition = bg if typeof(bg) == TYPE_DICTIONARY else {}
	sprite_bundle = kernel.get_sprite_bundle()

	setup_background()
	setup_faces()
	_add_fallback_label("VS — S/X: skip")

func _add_fallback_label(text: String):
	var layer = CanvasLayer.new()
	layer.name = "FallbackLabelLayer"
	layer.layer = 10
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color.BLACK)
	lbl.add_theme_font_size_override("font_size", 48)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(constants.WINDOW_SIZE.x * 0.5 - 80, constants.WINDOW_SIZE.y * 0.5 - 24)
	lbl.custom_minimum_size.x = 160
	layer.add_child(lbl)
	add_child(layer)

func setup_background():
	var background_group = BackgroundGroup.new()
	background_group.setup(background_definition, sprite_bundle, animations)

	add_child(background_group)

func setup_faces():
	var p1_face = false
	var p2_face = false
	var p1_name = false
	var p2_name = false

	for selection in store.character_select_result:
		if selection["character"] == null:
			continue
		if selection["team"] == 1 and not p1_face:
			setup_face(selection, vs_screen.p1, 1)
			p1_face = true
		if selection["team"] == 2 and not p2_face:
			setup_face(selection, vs_screen.p2, 2)
			p2_face = true
		if selection["team"] == 1 and not p1_name:
			setup_name(selection, vs_screen.p1)
			# TODO: Support team name
		if selection["team"] == 2 and not p2_name:
			setup_name(selection, vs_screen.p2)

func setup_face(selection, versus_player, team):
	var character = selection["character"]
	if character == null or not (character is Dictionary) or not character.has("faces"):
		return
	var faces = character["faces"]
	if not (faces is Dictionary) or not faces.has(team):
		return
	var image = faces[team]
	var definition = character.get("definition") if character is Dictionary else null
	if definition == null:
		return
	var texture = sprite_bundle.create_texture(image)
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position += versus_player.offset
	sprite.scale = definition.get_scale() * versus_player.scale
	sprite.flip_h = versus_player.facing == -1
	if versus_player.facing == -1 and texture:
		var img = texture.get_image()
		if img:
			var texture_size = img.get_size()
			sprite.position.x -= texture_size.x * sprite.scale.x
	add_child(sprite)

func setup_name(selection, versus_player):
	var name_font = kernel.get_motif_font(versus_player.name_font)
	var character = selection["character"]
	var definition = character.get("definition") if (character is Dictionary) else null
	var display_name: String = ""
	if definition and definition.info:
		display_name = definition.info.displayname if definition.info.displayname else definition.info.name
	if display_name.is_empty():
		display_name = "?"
	var font_inner = name_font.get("font") if typeof(name_font) == TYPE_DICTIONARY else null
	var use_fallback = typeof(name_font) != TYPE_DICTIONARY or font_inner == null or (typeof(font_inner) == TYPE_DICTIONARY and font_inner.get("font") == null)
	if use_fallback:
		var label = Label.new()
		label.text = display_name
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 2)
		label.position = versus_player.name_offset
		add_child(label)
	else:
		var label = UiLabel.new()
		label.set_text(display_name)
		label.set_font(name_font)
		label.position = versus_player.name_offset
		add_child(label)

func handle_timeout():
	emit_signal("done")
