var Stage = load('res://source/gdscript/nodes/stage.gd')
var Definition = load('res://source/gdscript/nodes/stage/definition.gd')
var Background = load('res://source/gdscript/nodes/stage/background.gd')
var parser_helper = load('res://source/gdscript/helpers/parser_helper.gd').new()
var air_parser = load('res://source/gdscript/parsers/air_parser.gd').new()
var def_parser = load('res://source/gdscript/parsers/def_parser.gd').new()
# Do not load .gdns on Godot 4. Lazy-init to avoid top-level if.
var sff_parser = null
var _native_loaded = false

func _ensure_native_loaded():
	if _native_loaded:
		return
	_native_loaded = true
	if Engine.get_version_info().major >= 4:
		sff_parser = load("res://source/gdscript/parsers/sff_parser.gd").new()
		return
	var _sff_class = load("res://source/native/sff_parser.gdns")
	sff_parser = _sff_class.new() if _sff_class else null

func load_definition(path: String):
	var data: Dictionary = def_parser.read(path)

	return create_definition(data)

func load(path: String):
	_ensure_native_loaded()
	var definition: Dictionary = def_parser.read(path)
	var folder: String = path.substr(0, path.rfind('/'))
	var sprite_path: String = '%s/%s' % [folder, definition['bgdef']['spr']]
	if not sff_parser:
		printerr("Stage loader: sff_parser (GDNative) not available on Godot 4")
		return null
	var images = sff_parser.read_images(sprite_path, null, null)
	var animations = air_parser.read(path)
	var backgrounds = []

	# TODO: Use bg_parser
	for key in definition.keys():
		if key.begins_with('bg '):
			backgrounds.append(create_background(definition[key], images, animations))

	var stage = create_stage(definition)
	stage.backgrounds = backgrounds
	stage.setup()
	return stage

func create_stage(data: Dictionary):
	var stage = Stage.new()
	stage.definition = create_definition(data)
	return stage

func _ensure_dict(v):
	return v if typeof(v) == TYPE_DICTIONARY else {}

func create_definition(data: Dictionary):
	var result = Definition.new()
	var info: Dictionary = _ensure_dict(data.get('info', {}))
	var camera: Dictionary = _ensure_dict(data.get('camera', {}))
	var player: Dictionary = _ensure_dict(data.get('playerinfo', {}))
	var bound: Dictionary = _ensure_dict(data.get('bound', {}))
	var stageinfo: Dictionary = _ensure_dict(data.get('stageinfo', {}))
	var shadow: Dictionary = _ensure_dict(data.get('shadow', {}))
	var reflection: Dictionary = _ensure_dict(data.get('reflection', {}))
	var music: Dictionary = _ensure_dict(data.get('music', {}))

	if 'name' in info:
		result.info_name = info['name']
	if 'displayname' in info:
		result.info_displayname = info['displayname']
	else:
		result.info_displayname = result.info_name
	if 'mugenversion' in info:
		result.info_mugenversion = info['mugenversion']
	if 'author' in info:
		result.info_author = info['author']
	if 'startx' in camera:
		result.camera_startx = int(camera['startx'])
	if 'starty' in camera:
		result.camera_starty = int(camera['starty'])
	if 'boundleft' in camera:
		result.camera_boundleft = int(camera['boundleft'])
	if 'boundright' in camera:
		result.camera_boundright = int(camera['boundright'])
	if 'boundhigh' in camera:
		result.camera_boundhigh = int(camera['boundhigh'])
	if 'boundlow' in camera:
		result.camera_boundlow = int(camera['boundlow'])
	if 'verticalfollow' in camera:
		result.camera_verticalfollow = float(camera['verticalfollow'])
	if 'floortension' in camera:
		result.camera_floortension = float(camera['floortension'])
	if 'tension' in camera:
		result.camera_tension = float(camera['tension'])
	if 'p1startx' in player:
		result.player_p1startx = int(player['p1startx'])
	if 'p1starty' in player:
		result.player_p1starty = int(player['p1starty'])
	if 'p2startx' in player:
		result.player_p2startx = int(player['p2startx'])
	if 'p2starty' in player:
		result.player_p2starty = int(player['p2starty'])
	if 'p1facing' in player:
		result.player_p1facing = int(player['p1facing'])
	if 'p2facing' in player:
		result.player_p2facing = int(player['p2facing'])
	if 'leftbound' in player:
		result.player_leftbound = int(player['leftbound'])
	if 'rightbound' in player:
		result.player_rightbound = int(player['rightbound'])
	if 'screenleft' in bound:
		result.bound_screenleft = int(bound['screenleft'])
	if 'screenright' in bound:
		result.bound_screenright = int(bound['screenright'])
	if 'zoffset' in stageinfo:
		result.stageinfo_zoffset = int(stageinfo['zoffset'])
	if 'zoffsetlink' in stageinfo:
		result.stageinfo_zoffsetlink = int(stageinfo['zoffsetlink'])
	if 'autoturn' in stageinfo:
		result.stageinfo_autoturn = int(stageinfo['autoturn'])
	if 'resetbg' in stageinfo:
		result.stageinfo_resetbg = int(stageinfo['resetbg'])
	if 'localcoord' in stageinfo:
		result.stageinfo_localcoord = parser_helper.parse_vector(stageinfo['localcoord'])
	if 'xscale' in stageinfo:
		result.stageinfo_xscale = int(stageinfo['xscale'])
	if 'yscale' in stageinfo:
		result.stageinfo_yscale = int(stageinfo['yscale'])
	if 'intensity' in shadow:
		result.shadow_intensity = int(shadow['intensity'])
	if 'color' in shadow:
		result.shadow_color = parser_helper.parse_int_array(shadow['color'])
	if 'yscale' in shadow:
		result.shadow_yscale = int(shadow['yscale'])
	if 'fade.range' in shadow:
		result.shadow_fade_range = parser_helper.parse_int_array(shadow['fade.range'])
	if 'reflect' in reflection:
		result.reflection_reflect = int(reflection['reflect'])
	if 'bgmusic' in music:
		result.music_bgmusic = music['bgmusic']
	if 'bgvolume' in music:
		result.music_bgvolume = int(music['bgvolume'])

	return result

func create_background(definition: Dictionary, images: Dictionary, animations: Dictionary):
	var background = Background.new()

	background.images = images
	background.animations = animations
	background.type = definition['type'].to_lower()

	if 'positionlink' in definition:
		background.positionlink = int(definition['positionlink'])
	if 'velocity' in definition:
		background.velocity = parser_helper.parse_vector(definition['velocity'])
	if 'sin_x' in definition:
		background.sin_x = parser_helper.parse_int_array(definition['sin_x'])
	if 'sin_y' in definition:
		background.sin_y = parser_helper.parse_int_array(definition['sin_y'])
	if 'spriteno' in definition:
		var sn = definition['spriteno']
		if sn is String:
			background.spriteno = parser_helper.parse_int_array(sn)
		elif sn is Array or sn is PackedInt32Array:
			background.spriteno = sn
		elif sn is Dictionary:
			background.spriteno = [sn.get(0, sn.get("0", 0)), sn.get(1, sn.get("1", 0))]
		else:
			background.spriteno = []
	if 'id' in definition:
		background.id = int(definition['id'])
	if 'layerno' in definition:
		background.layerno = int(definition['layerno'])
	if 'start' in definition:
		background.start = parser_helper.parse_vector(definition['start'])
	if 'delta' in definition:
		background.delta = parser_helper.parse_vector(definition['delta'])
	if 'trans' in definition:
		background.trans = definition['trans'].to_lower()
	if 'alpha' in definition:
		background.alpha = parser_helper.parse_vector(definition['alpha'])
	if 'mask' in definition:
		background.mask = int(definition['mask'])
	if 'tile' in definition:
		background.tile = parser_helper.parse_vector(definition['tile'])
	if 'tilespacing' in definition:
		background.tilespacing = parser_helper.parse_vector(definition['tilespacing'])
	if 'window' in definition:
		background.window = parser_helper.parse_int_array(definition['window'])
	if 'windowdelta' in definition:
		background.windowdelta = parser_helper.parse_vector(definition['windowdelta'])
	if 'width' in definition:
		background.width = parser_helper.parse_float_array(definition['width'])
	if 'xscale' in definition:
		var v = definition['xscale']
		var top_s: float = 1.0
		var bottom_s: float = 1.0
		if v is String:
			var float_array = parser_helper.parse_float_array(v)
			top_s = float_array[0] if float_array.size() > 0 else 1.0
			bottom_s = float_array[1] if float_array.size() > 1 else 1.0
		elif v is Array or v is PackedFloat32Array:
			if v.size() > 0:
				top_s = float(v[0])
			if v.size() > 1:
				bottom_s = float(v[1])
		elif v is Dictionary:
			top_s = float(v.get(0, v.get("0", 1)))
			bottom_s = float(v.get(1, v.get("1", 1)))
		background.top_xscale = top_s
		background.bottom_xscale = bottom_s
	if 'yscalestart' in definition:
		background.yscalestart = float(definition['yscalestart'])
	if 'yscaledelta' in definition:
		background.yscaledelta = float(definition['yscaledelta'])
	# TODO: Implement scalestart and scaledelta
	return background
