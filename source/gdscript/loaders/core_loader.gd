var data_hydrator = load('res://source/gdscript/helpers/data_hydrator.gd').new()
var air_parser = load("res://source/gdscript/parsers/air_parser.gd").new()
var bg_parser = load("res://source/gdscript/parsers/bg_parser.gd").new()
var cfg_parser = load("res://source/gdscript/parsers/cfg_parser.gd").new()
var select_parser = load('res://source/gdscript/parsers/select_parser.gd').new()
# GDNative (.gdns) not supported in Godot 4; use GDScript SFF parser when 4.x
var sff_parser = null
var snd_parser = null
var SpriteBundle = load("res://source/gdscript/system/sprite_bundle.gd")
var SelectBundle = load("res://source/gdscript/system/select_bundle.gd")
var CoreConfiguration = load("res://source/gdscript/system/core_configuration.gd")
var MotifConfiguration = load("res://source/gdscript/system/motif_configuration.gd")
var FightConfiguration = load("res://source/gdscript/system/fight_configuration.gd")

func load(base_path: String):
	if sff_parser == null and Engine.get_version_info().major >= 4:
		sff_parser = load("res://source/gdscript/parsers/sff_parser.gd").new()
	var system_path = "%s/%s" % [base_path, "data"]
	var core_path = "%s/%s" % [system_path, "mugen.cfg"]
	# Support flat layout: data/mugen.cfg (no data/data/)
	if not FileAccess.file_exists(core_path):
		core_path = "%s/mugen.cfg" % base_path
		if FileAccess.file_exists(core_path):
			system_path = base_path
	var core_configuration = load_core_configuration(core_path)

	var motif_opt = core_configuration.options.motif
	# When using flat layout, motif "data/mugen1/system.def" -> base_path/mugen1/system.def
	if system_path == base_path and motif_opt.begins_with("data/"):
		motif_opt = motif_opt.substr(5)  # strip "data/"
	var motif_path = "%s/%s" % [base_path, motif_opt]
	var motif = load_motif_configuration(motif_path, base_path)

	var fight_path = find_file_path(motif_path, motif.files.fight)
	var fight = load_fight_configuration(fight_path)

	core_configuration.motif_configuration = motif
	core_configuration.fight_configuration = fight

	return core_configuration

func load_core_configuration(path: String):
	var sections = cfg_parser.read(path, false, true)
	var result = CoreConfiguration.new()
	data_hydrator.hydrate_object(result, sections)
	return result

func load_motif_configuration(path: String, base_path: String = ""):
	var sections = cfg_parser.read(path, false, true)
	var result = MotifConfiguration.new()
	data_hydrator.hydrate_object(result, sections)

	var animations = air_parser.read(path)
	result.animations = animations

	var backgrounds = bg_parser.read(path)
	result.backgrounds = backgrounds

	if result.files.snd and snd_parser:
		var sound_path = find_file_path(path, result.files.snd)
		var sounds = snd_parser.read_sounds(sound_path)
		if sounds:
			result.sounds = sounds

	if result.files.spr and sff_parser:
		var spr_path = find_file_path(path, result.files.spr)
		var images = sff_parser.read_images(spr_path, null, null)
		if images:
			result.sprite_bundle = SpriteBundle.new(images)

	if result.files.select:
		var select_path = find_file_path(path, result.files.select)
		var select_data = select_parser.read(select_path)
		if select_data:
			result.select_bundle = SelectBundle.new(select_data)

	# Fallback: no characters from motif select — try select.def at base_path then data/select.def then kfm
	if base_path and (_select_bundle_empty(result.select_bundle)):
		# Try res://data/select.def (project has data/select.def with kfm, kfm720)
		var fallback_select = "%s/select.def" % base_path
		if not FileAccess.file_exists(fallback_select):
			fallback_select = "%s/data/select.def" % base_path
		if FileAccess.file_exists(fallback_select):
			var select_data = select_parser.read(fallback_select)
			if select_data and select_data.get("characters", []).size() > 0:
				result.select_bundle = SelectBundle.new(select_data)
		if _select_bundle_empty(result.select_bundle):
			var kfm_path = "%s/chars/kfm/kfm.def" % base_path
			if not FileAccess.file_exists(kfm_path):
				kfm_path = "%s/data/chars/kfm/kfm.def" % base_path
			if FileAccess.file_exists(kfm_path):
				result.select_bundle = SelectBundle.new({
					"characters": [{"name": "kfm", "stage": "stages/kfm.def", "options": {"order": 1, "includestage": 1, "music": null}}],
					"extra_stages": []
				})
	# Ensure select_bundle is never null so select_screen does not crash
	if result.select_bundle == null:
		result.select_bundle = SelectBundle.new({"characters": [], "extra_stages": []})

	return result

func _select_bundle_empty(sb) -> bool:
	if sb == null:
		return true
	if sb.data.get("characters", []).size() == 0:
		return true
	return false

func find_file_path(referrer: String, name: String) -> String:
	var pieces = referrer.split("/")
	var base_path: String = "res://"

	while pieces.size() > 1:
		pieces.remove_at(pieces.size() - 1)
		base_path = "/".join(pieces)
		if FileAccess.file_exists("%s/%s" % [base_path, name]):
			return "%s/%s" % [base_path, name]

	return "%s/%s" % [base_path, name]

func load_fight_configuration(path: String):
	var sections = cfg_parser.read(path, false, true)
	var result = FightConfiguration.new()
	data_hydrator.hydrate_object(result, sections)

	var animations = air_parser.read(path)
	result.animations = animations

	if result.files.snd and snd_parser:
		var sound_path = find_file_path(path, result.files.snd)
		var sounds = snd_parser.read_sounds(sound_path)
		if sounds:
			result.sounds = sounds

	if result.files.sff and sff_parser:
		var spr_path = find_file_path(path, result.files.sff)
		var images = sff_parser.read_images(spr_path, null, null)
		if images:
			result.sprite_bundle = SpriteBundle.new(images)

	if result.files.fightfx_sff and sff_parser:
		var spr_path = find_file_path(path, result.files.fightfx_sff)
		var images = sff_parser.read_images(spr_path, null, null)
		if images:
			result.fightfx_sprite_bundle = SpriteBundle.new(images)

	if result.files.fightfx_air:
		var air_path = find_file_path(path, result.files.fightfx_air)
		var fightfx_animations = air_parser.read(air_path)
		if fightfx_animations:
			result.fightfx_animations = fightfx_animations

	if result.files.common_snd and snd_parser:
		var sound_path = find_file_path(path, result.files.common_snd)
		var sounds = snd_parser.read_sounds(sound_path)
		if sounds:
			result.common_sounds = sounds

	return result
