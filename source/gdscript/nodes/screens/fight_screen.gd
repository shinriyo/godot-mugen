extends Node2D

var Fight = load("res://source/gdscript/nodes/fight/fight.gd")
var Team = load("res://source/gdscript/nodes/fight/team.gd")
# May be null on Godot 4 (GDNative not supported)
var _ucm_class = load('res://source/native/user_command_manager.gdns')
var UserCommandManager = _ucm_class if _ucm_class else load("res://source/gdscript/nodes/character/user_command_manager_gd.gd")
var AiCommandManager = load("res://source/gdscript/nodes/character/ai_command_manager.gd")
var CharacterLoader = load("res://source/gdscript/loaders/character_loader.gd").new()
var StageLoader = load("res://source/gdscript/loaders/stage_loader.gd").new()
var Stage = load("res://source/gdscript/nodes/stage.gd")

signal done

var kernel: Object
var store: Object
var fight = null
var stage = null
var _fallback_mode: bool = false

func _init():
	setup_fight()

func _ready():
	if _fallback_mode:
		var t = get_tree().create_timer(3.0)
		t.timeout.connect(_emit_done)

func setup_fight():
	var store_ref = constants.container.get("store")
	var kernel_ref = constants.container.get("kernel")
	var base_path = kernel_ref.base_path if kernel_ref else "res://data"

	var stage_path = _get_stage_path(store_ref, base_path)
	stage = load_stage(stage_path)
	if stage == null:
		_fallback_mode = true
		_add_fallback_fight()
		return

	fight = Fight.new()
	fight.set_stage(stage)

	var p1_char = _get_character_path_and_palette(store_ref, 1, base_path)
	var p2_char = _get_character_path_and_palette(store_ref, 2, base_path)
	var character1 = load_character(1, p1_char.path, p1_char.palette)
	var character2 = load_character(2, p2_char.path, p2_char.palette)
	if character1 == null or character2 == null:
		_fallback_mode = true
		_add_fallback_fight()
		return

	fight.set_team(1, Team.new(constants.TEAM_SIDE_LEFT, character1))
	fight.set_team(2, Team.new(constants.TEAM_SIDE_RIGHT, character2))

	add_child(fight)
	return

func _get_stage_path(store_ref, base_path: String) -> String:
	if store_ref and store_ref.get("stage_select_path"):
		var p = store_ref.stage_select_path
		if p and FileAccess.file_exists(p):
			return p
	var data_path = "%s/data" % base_path
	if FileAccess.file_exists("%s/stages/kfm.def" % data_path):
		return "%s/stages/kfm.def" % data_path
	return "%s/stages/kfm.def" % base_path

func _get_character_path_and_palette(store_ref, team: int, base_path: String) -> Dictionary:
	var path = "%s/chars/kfm/kfm.def" % base_path
	var palette = 0 if team == 1 else 3
	if store_ref and store_ref.character_select_result.size() > 0:
		for sel in store_ref.character_select_result:
			if sel.get("team") != team:
				continue
			var char_data = sel.get("character")
			if char_data == null:
				continue
			var def = char_data.get("definition")
			if def == null:
				continue
			var base_dir = def.base_path
			if base_dir:
				path = "%s/%s.def" % [base_dir, base_dir.get_file()]
			palette = sel.get("palette", palette)
			break
	if not FileAccess.file_exists(path):
		var alt = "%s/data/chars/kfm/kfm.def" % base_path
		if FileAccess.file_exists(alt):
			path = alt
	return {"path": path, "palette": palette}

func _add_fallback_fight():
	var layer = CanvasLayer.new()
	layer.layer = 10
	var lbl = Label.new()
	lbl.text = "Fight\n(GDNative needed for characters)\nAuto: back to title in 3s"
	lbl.add_theme_color_override("font_color", Color.BLACK)
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(constants.WINDOW_SIZE.x * 0.5 - 180, constants.WINDOW_SIZE.y * 0.5 - 40)
	lbl.custom_minimum_size.x = 360
	layer.add_child(lbl)
	add_child(layer)

func _emit_done():
	emit_signal("done")

func _physics_process(_delta: float):
	if fight:
		fight.update_tick()

func load_character(index: int, path: String, palette: int):
	var command_manager = UserCommandManager.new()
	command_manager.set_input_prefix('P%s_' % [index])
	command_manager.set_constants(constants)
	var character = CharacterLoader.load(path, palette, command_manager)
	return character

func load_ai(path: String, palette):
	var command_manager = AiCommandManager.new()
	var character = CharacterLoader.load(path, palette, command_manager)
	return character

func load_stage(path: String):
	return StageLoader.load(path)
