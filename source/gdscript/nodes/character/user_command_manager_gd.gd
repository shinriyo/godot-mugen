# GDScript fallback for UserCommandManager when GDNative is unavailable (Godot 4).
# Simplified input buffer: only current frame input; command names added to active_commands when keys match.
var input_prefix: String = ""
var _constants = null
var commands: Array = []
var active_commands: Array = []
var is_facing_right: bool = true

func set_input_prefix(prefix: String) -> void:
	input_prefix = prefix

func set_constants(variant) -> void:
	_constants = variant

func set_commands(cmds: Array) -> void:
	commands = cmds

func update(_in_hit_pause: bool) -> void:
	var code = _get_current_input_code()
	active_commands.clear()
	for cmd in commands:
		if not cmd is Dictionary:
			continue
		var name_key = cmd.get("name", "")
		if name_key is String:
			name_key = name_key.strip_edges().trim_prefix(" \"").trim_suffix(" \"")
		var steps = cmd.get("cmd", [])
		for step in steps:
			if step is Dictionary:
				var step_code = step.get("code", 0)
				if _code_match(code, step_code):
					if not active_commands.has(name_key):
						active_commands.append(name_key)
					break

func _get_current_input_code() -> int:
	var code := 0
	if _constants == null:
		return code
	var inp = Input
	var p = input_prefix  # e.g. "P1_" or "P2_"
	if inp.is_action_pressed(p + "F"):
		code += _constants.KEY_F if is_facing_right else _constants.KEY_B
	if inp.is_action_pressed(p + "B"):
		code += _constants.KEY_B if is_facing_right else _constants.KEY_F
	if inp.is_action_pressed(p + "U"):
		code += _constants.KEY_U
	if inp.is_action_pressed(p + "D"):
		code += _constants.KEY_D
	if inp.is_action_pressed(p + "a"):
		code += _constants.KEY_a
	if inp.is_action_pressed(p + "b"):
		code += _constants.KEY_b
	if inp.is_action_pressed(p + "c"):
		code += _constants.KEY_c
	if inp.is_action_pressed(p + "x"):
		code += _constants.KEY_x
	if inp.is_action_pressed(p + "y"):
		code += _constants.KEY_y
	if inp.is_action_pressed(p + "z"):
		code += _constants.KEY_z
	if inp.is_action_pressed(p + "s"):
		code += _constants.KEY_s
	return code

func _code_match(input_code: int, element_code: int) -> bool:
	if element_code == 0:
		return false
	var dir_bits = _constants.ALL_DIRECTION_KEYS if _constants else 0
	var elem_dir = element_code & dir_bits
	if elem_dir != 0:
		return (input_code & dir_bits) == elem_dir
	return (input_code & element_code) == element_code
