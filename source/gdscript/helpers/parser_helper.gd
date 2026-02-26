
# Strip quotes and optional comment from def string attribute (e.g. name = "Kung Fu Man" ; comment)
func _str_attr(v) -> String:
	if v == null:
		return ""
	var s = str(v).strip_edges()
	var comment = s.find(";")
	if comment >= 0:
		s = s.substr(0, comment).strip_edges()
	if s.begins_with('"'):
		s = s.substr(1)
	if s.ends_with('"'):
		s = s.substr(0, s.length() - 1)
	return s.strip_edges()

func parse_int_array(value: String) -> PackedInt32Array:
	var raw_values = value.split(',')
	var out := PackedInt32Array()
	for item in raw_values:
		out.append(int(item))
	return out

func parse_float_array(value: String) -> PackedFloat32Array:
	var raw_values = value.split(',')
	var out := PackedFloat32Array()
	for item in raw_values:
		out.append(float(item))
	return out

func parse_string_array(value: String):
	var values = value.split(",")
	return PackedStringArray(values)

func parse_vector(value):
	var raw_values = [0, 0]

	if typeof(value) == TYPE_STRING:
		raw_values = value.split(',')
	elif typeof(value) == TYPE_ARRAY:
		raw_values = value
	elif value:
		raw_values = [value]

	var vector: Vector2 = Vector2(0, 0)

	if raw_values.size() > 0:
		vector.x = float(raw_values[0])
	if raw_values.size() > 1:
		vector.y = float(raw_values[1])

	return vector

func parse_rect(value: String):
	var values = parse_float_array(value)
	return Rect2(values[0], values[1], values[2], values[3])
