extends Node2D

var sounds: Dictionary = {}
var channels: Array = []

func _init(_sounds: Dictionary):
    sounds = _sounds

func _ready():
    channels = []
    for i in range(16):
        var channel = AudioStreamPlayer.new()
        channel.volume_db = constants.DEFAULT_VOLUME_DB
        channels.append(channel)
        add_child(channels[i])

func play_sound(params: Dictionary):
    var stream = make_stream(params['value'])

    if not stream:
        return

    # TODO: Support channel number
    var channel = channels[0]
    channel.stream = stream
    channel.play()

# value may be Array or Dictionary from config; normalize before [0]/[1]
func _ensure_sound_pair(value):
    if value is Array or value is PackedInt32Array or value is PackedFloat32Array:
        if value.size() >= 2:
            return [value[0], value[1]]
        return []
    if value is Dictionary:
        var v0 = value.get(0) if value.has(0) else value.get("0")
        var v1 = value.get(1) if value.has(1) else value.get("1")
        if v0 != null and v1 != null:
            return [v0, v1]
        return []
    return []

func make_stream(value):
    var pair = _ensure_sound_pair(value)
    if pair.size() < 2:
        return null
    var kernel = constants.container["kernel"]
    var groupno = str(pair[0])
    var soundno = str(pair[1])
    var key = "%s-%s" % [groupno, soundno]

    if groupno.find("f") == 0:
        return kernel.get_common_sound([groupno.substr(1), soundno])

    if not sounds.has(key):
        push_warning("character sound not found: %s" % [value])
        return null

    return sounds[key]

