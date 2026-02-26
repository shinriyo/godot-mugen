var cfg_parser = load('res://source/gdscript/parsers/cfg_parser.gd').new()
var HitAttribute = load('res://source/gdscript/nodes/character/hit_attribute.gd')

# Simple GDScript fallback for MugenExpression when GDNative is not available (Godot 4).
class GDScriptMugenExpression:
	var text: String = ""

	func _init(t := ""):
		text = str(t)

	func parse(t):
		text = str(t)

	func has_error() -> bool:
		return false

	func get_error_text() -> String:
		return ""

	func execute(_context):
		var s := text.strip_edges()
		if s.is_valid_int():
			return int(s)
		if s.is_valid_float():
			return float(s)
		var lower := s.to_lower()
		if lower == "true":
			return true
		if lower == "false":
			return false
		return 0

# Do not load .gdns on Godot 4. Lazy-init to avoid top-level if.
var MugenExpression = null
var _native_loaded = false

func _ensure_native_loaded():
	if _native_loaded:
		return
	_native_loaded = true
	if Engine.get_version_info().major >= 4:
		MugenExpression = GDScriptMugenExpression
		return
	var _mugen_class = load("res://source/native/mugen_expression.gdns")
	MugenExpression = _mugen_class

func read(path):
	_ensure_native_loaded()
	var sections = cfg_parser.read(path)

	var states = {
		'-3': {'controllers': []},
		'-2': {'controllers': []},
		'-1': {'controllers': []},
	}
	var current_state: String = ''

	var definitions = {
		'data': {},
		'size': {},
		'velocity': {},
		'movement': {},
		'quotes': {},
	}

	for section in sections:
		var key: String = section['key']

		if definitions.has(key):
			for attribute in section['attributes']:
				definitions[key][attribute] = section['attributes'][attribute]
			continue

		var statedef_idx: int = key.find('statedef')
		var start_index: int = 0
		var length: int = key.length()

		if statedef_idx == 0:
			start_index = statedef_idx + 9
			current_state = key.substr(start_index, length - start_index).strip_edges()
			if states.has(current_state) == false:
				states[current_state] = section['attributes']
				states[current_state]['number'] = key
				states[current_state]['controllers'] = []
			continue

		var state_idx = key.find('state ')

		if current_state != '' && state_idx == 0:
			if section['attributes'].has('type') == false:
				continue
			if section['attributes']['type'].to_lower() == 'null':
				continue
			states[current_state]['controllers'].append(parse_controller(section['attributes'], key))
			continue

	return {
		'data': definitions['data'],
		'size': definitions['size'],
		'velocity': definitions['velocity'],
		'movement': definitions['movement'],
		'quotes': definitions['quotes'],
		'states': states,
	}

func parse_controller(data: Dictionary, key: String):
	# This is used in cmd parser too
	var type: String = data['type'].to_lower()
	var controller: Dictionary = {
		'type': type,
		'key': key.strip_edges(),
	}

	for k in data:
		if k == 'type':
			continue

		var value = data[k]

		if k.substr(0, 7) == 'trigger':
			controller[k] = []
			for item in value:
				controller[k].append(parse_expression(item))
		else:
			if (type == 'hitby' || type == 'nothitby') and (k == "value" or k == "value2"):
				var hitattr = HitAttribute.new()
				hitattr.parse(value)
				controller[k] = hitattr
			elif type == 'hitoverride' and k == 'attr':
				var hitattr = HitAttribute.new()
				hitattr.parse(value)
				controller[k] = hitattr
			elif type == 'hitdef':
				# This will be parsed at state manager
				controller[k] = value.to_lower()
			else:
				controller[k] = parse_expression(value)

	return controller

func parse_expression(text):
	_ensure_native_loaded()
	if not MugenExpression:
		return null
	var expression = MugenExpression.new()
	if expression.has_method("parse"):
		expression.parse(text)
	if expression.has_method("has_error") and expression.has_error():
		push_error("%s: %s" % [text, expression.get_error_text()])
	return expression
