# Pure GDScript SFF v2 parser (Godot 4 compatible).
# Returns same format as native sff_parser: read_images -> Dict[key "groupno-imageno" -> {groupno, imageno, x, y, image}]
# read_palettes -> Array of PackedColorArray (or Array of Color for compatibility with native export)

const SFF_SIGNATURE = "ElecbyteSpr"

func read_palettes(path: String):
	var f = FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var h = _read_header(f)
	if h == null:
		f.close()
		return null
	if h.verhi != 2:
		f.close()
		return null
	# Read palette nodes
	f.seek(h.first_palnode_offset)
	var pal_headers = []
	for i in range(h.total_palettes):
		pal_headers.append({
			"groupno": f.get_16(),
			"itemno": f.get_16(),
			"numcols": f.get_16(),
			"linked": f.get_16(),
			"offset": f.get_32(),
			"len": f.get_32()
		})
	# Build palette array (each entry: PackedColorArray of 256 colors for 8-bit)
	var palettes = []
	for ph in pal_headers:
		var colors = PackedColorArray()
		if ph.len > 0:
			f.seek(h.ldata_offset + ph.offset)
			for j in range(ph.numcols):
				var r = f.get_8()
				var g = f.get_8()
				var b = f.get_8()
				var a = f.get_8()
				if j == 0:
					a = 0
				else:
					a = 255
				colors.append(Color(r / 255.0, g / 255.0, b / 255.0, a / 255.0))
		else:
			# Linked palette
			for j in range(256):
				colors.append(Color(0, 0, 0, 0 if j == 0 else 1))
			if ph.linked >= 0 and ph.linked < palettes.size():
				colors = palettes[ph.linked].duplicate()
		# Pad to 256 if needed
		while colors.size() < 256:
			colors.append(Color(0, 0, 0, 0 if colors.size() == 0 else 1))
		palettes.append(colors)
	f.close()
	return palettes

func read_images(path: String, palette, groups) -> Dictionary:
	var f = FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var h = _read_header(f)
	if h == null:
		f.close()
		return {}
	if h.verhi != 2:
		f.close()
		return {}
	# Build palettes first
	var palettes = _read_palettes_raw(f, h)
	if palettes.is_empty():
		f.close()
		return {}
	# Apply optional palette override (first palette slot)
	var use_palette = palettes[0]
	if palette != null and palette is PackedColorArray and palette.size() >= 256:
		use_palette = palette
	elif palette != null and palette is Array and palette.size() >= 256:
		use_palette = PackedColorArray(palette)
	# Sprite nodes
	f.seek(h.first_sprnode_offset)
	var spr_headers = []
	var requested = []
	for i in range(h.total_frames):
		var sh = {
			"groupno": f.get_16(),
			"imageno": f.get_16(),
			"w": f.get_16(),
			"h": f.get_16(),
			"x": f.get_16(),
			"y": f.get_16(),
			"linked": f.get_16(),
			"fmt": f.get_8(),
			"colordepth": f.get_8(),
			"offset": f.get_32(),
			"len": f.get_32(),
			"palindex": f.get_16(),
			"flags": f.get_16()
		}
		spr_headers.append(sh)
		var include = false
		if groups == null or groups.size() == 0:
			include = true
		else:
			for g in range(groups.size()):
				var gv = int(groups[g]) if groups[g] != null else 0
				if sh.groupno == gv:
					include = true
					break
		if include:
			requested.append(i)
	# Resolve linked sprites: requested may reference linked index
	var expanded = {}
	for idx in requested:
		expanded[idx] = true
	for idx in requested:
		var sh = spr_headers[idx]
		if sh.len == 0 and sh.linked >= 0:
			expanded[sh.linked] = true
	# Read image data
	var result = {}
	var decoded = {}  # index -> PackedByteArray (pixels)
	var fmt_counts = {0: 0, 2: 0, 3: 0, 4: 0}
	var fmt_fail = {0: 0, 2: 0, 3: 0, 4: 0}
	for idx in expanded.keys():
		var sh = spr_headers[idx]
		if sh.len == 0:
			decoded[idx] = decoded.get(sh.linked, PackedByteArray())
			continue
		var data_offset = h.ldata_offset if sh.flags == 0 else h.tdata_offset
		f.seek(data_offset + sh.offset)
		var raw = f.get_buffer(sh.len)
		if raw.size() != sh.len:
			continue
		var pixels = raw
		if sh.fmt == 2:
			pixels = _decode_rle8(raw)
			fmt_counts[2] += 1
		elif sh.fmt == 3:
			pixels = _decode_rle5(raw)
			fmt_counts[3] += 1
		elif sh.fmt == 4:
			pixels = _decode_lz5(raw, sh.w * sh.h)
			fmt_counts[4] += 1
		else:
			fmt_counts[0] += 1
		var expected = sh.w * sh.h
		if expected <= 0 or pixels.size() != expected:
			if sh.fmt >= 0 and sh.fmt <= 4:
				fmt_fail[sh.fmt] = fmt_fail.get(sh.fmt, 0) + 1
			continue
		decoded[idx] = pixels
	if fmt_counts[4] > 0 or fmt_fail.get(4, 0) > 0:
		print("[SFF] %s: total_frames=%d, decoded_ok=%d, result_keys=%d (fmt: raw=%d rle8=%d rle5=%d lz5=%d, fail: lz5=%d)" % [path.get_file(), h.total_frames, decoded.size(), 0, fmt_counts[0], fmt_counts[2], fmt_counts[3], fmt_counts[4], fmt_fail.get(4, 0)])
	# Build output dict: groupno-imageno -> { groupno, imageno, x, y, image }
	for idx in requested:
		var sh = spr_headers[idx]
		var pixels = decoded.get(idx, PackedByteArray())
		if pixels.size() == 0:
			continue
		var pal = use_palette
		if sh.palindex >= 0 and sh.palindex < palettes.size():
			pal = palettes[sh.palindex]
		var img = _pixels_to_image(sh.w, sh.h, pixels, pal)
		if img == null:
			continue
		var key = "%d-%d" % [sh.groupno, sh.imageno]
		result[key] = {
			"groupno": sh.groupno,
			"imageno": sh.imageno,
			"x": sh.x,
			"y": sh.y,
			"image": img
		}
	f.close()
	return result

func _read_header(f: FileAccess):
	var sig = f.get_buffer(12)
	if sig.size() < 12:
		return null
	if sig.get_string_from_utf8().begins_with(SFF_SIGNATURE) == false:
		return null
	f.get_8()  # verlo3
	f.get_8()  # verlo2
	f.get_8()  # verlo1
	var verhi = f.get_8()
	f.get_buffer(4 + 4 + 4 + 4 + 4)  # reserved, compat, reserved
	var first_spr = f.get_32()
	var total_frames = f.get_32()
	var first_pal = f.get_32()
	var total_pals = f.get_32()
	var ldata_off = f.get_32()
	var ldata_len = f.get_32()
	var tdata_off = f.get_32()
	var tdata_len = f.get_32()
	f.get_buffer(4 + 4 + 436)
	return {
		"verhi": verhi,
		"first_sprnode_offset": first_spr,
		"total_frames": total_frames,
		"first_palnode_offset": first_pal,
		"total_palettes": total_pals,
		"ldata_offset": ldata_off,
		"ldata_length": ldata_len,
		"tdata_offset": tdata_off,
		"tdata_length": tdata_len
	}

func _read_palettes_raw(f: FileAccess, h) -> Array:
	f.seek(h.first_palnode_offset)
	var pal_headers = []
	for i in range(h.total_palettes):
		pal_headers.append({
			"groupno": f.get_16(),
			"itemno": f.get_16(),
			"numcols": f.get_16(),
			"linked": f.get_16(),
			"offset": f.get_32(),
			"len": f.get_32()
		})
	var palettes = []
	for ph in pal_headers:
		var colors = PackedColorArray()
		if ph.len > 0:
			f.seek(h.ldata_offset + ph.offset)
			for j in range(ph.numcols):
				var r = f.get_8()
				var g = f.get_8()
				var b = f.get_8()
				var a = f.get_8()
				if j == 0:
					a = 0
				else:
					a = 255
				colors.append(Color(r / 255.0, g / 255.0, b / 255.0, a / 255.0))
		else:
			if ph.linked >= 0 and ph.linked < palettes.size():
				colors = palettes[ph.linked].duplicate()
		while colors.size() < 256:
			colors.append(Color(0, 0, 0, 0 if colors.size() == 0 else 1))
		palettes.append(colors)
	return palettes

func _decode_rle8(raw: PackedByteArray) -> PackedByteArray:
	var out = PackedByteArray()
	var pos = 4  # skip first 4 bytes (size)
	while pos < raw.size():
		var ch = raw[pos]
		pos += 1
		if (ch & 0xc0) == 0x40:
			var run = ch & 0x3f
			if pos >= raw.size():
				break
			var color = raw[pos]
			pos += 1
			for k in range(run):
				out.append(color)
		else:
			out.append(ch)
	return out

func _decode_rle5(raw: PackedByteArray) -> PackedByteArray:
	var out = PackedByteArray()
	var pos = 4
	var color = 0
	while pos + 2 <= raw.size():
		var run_len = raw[pos]
		pos += 1
		var byte_process = raw[pos]
		pos += 1
		var color_bit = (byte_process >> 7) & 1
		var data_len = byte_process & 0x7f
		if color_bit == 1:
			if pos < raw.size():
				color = raw[pos] & 0x1f
				pos += 1
		else:
			color = 0
		for k in range(run_len):
			out.append(color)
		for k in range(data_len):
			if pos >= raw.size():
				break
			var one_byte = raw[pos]
			pos += 1
			color = one_byte & 0x1f
			var run = one_byte >> 5
			for r in range(run):
				out.append(color)
	return out

func _decode_lz5_one(raw: PackedByteArray, start_pos: int, expected_size: int) -> PackedByteArray:
	var out = PackedByteArray()
	var pos = start_pos
	var lz_recycled = 0
	var lz_recycled_bits_filled = 0
	while pos < raw.size():
		var ctrl_byte = raw[pos]
		pos += 1
		for a in range(8):
			if pos >= raw.size():
				break
			var flag = (ctrl_byte >> a) & 1
			if flag == 0:
				var byte1 = raw[pos]
				pos += 1
				var num_times = (byte1 >> 5) & 0x07
				if num_times == 0:
					if pos >= raw.size():
						break
					num_times = raw[pos] + 8
					pos += 1
				var color = byte1 & 0x1f
				for k in range(num_times):
					out.append(color)
			else:
				if pos >= raw.size():
					break
				var byte1 = raw[pos]
				pos += 1
				var pack_len = byte1 & 0x3f
				var pack_offset = 0
				if pack_len == 0:
					if pos + 2 > raw.size():
						break
					var byte2 = raw[pos]
					pos += 1
					var byte3 = raw[pos]
					pos += 1
					pack_offset = (byte1 & 0xc0) * 4 + byte2 + 1
					pack_len = byte3 + 3
				else:
					pack_len += 1
					var tmp_recyc = byte1 & 0xc0
					if lz_recycled_bits_filled == 2:
						tmp_recyc >>= 2
					elif lz_recycled_bits_filled == 4:
						tmp_recyc >>= 4
					elif lz_recycled_bits_filled == 6:
						tmp_recyc >>= 6
					lz_recycled += tmp_recyc
					lz_recycled_bits_filled += 2
					if lz_recycled_bits_filled < 8:
						if pos >= raw.size():
							break
						pack_offset = raw[pos]
						pos += 1
					else:
						pack_offset = lz_recycled
						lz_recycled = 0
						lz_recycled_bits_filled = 0
					pack_offset += 1
				var start = out.size() - pack_offset
				if start < 0 or pack_offset <= 0:
					continue
				for i in range(pack_len):
					out.append(out[start + (i % pack_offset)])
	return out

func _decode_lz5(raw: PackedByteArray, expected_size: int = 0) -> PackedByteArray:
	# Mugen SFF v2: LZ5 data may have 4-byte decompressed size (little-endian) at start
	var out = PackedByteArray()
	if raw.size() >= 4:
		out = _decode_lz5_one(raw, 4, expected_size)
		if expected_size > 0 and out.size() == expected_size:
			return out
	out = _decode_lz5_one(raw, 0, expected_size)
	return out

func _pixels_to_image(w: int, h: int, pixels: PackedByteArray, pal: PackedColorArray) -> Image:
	if w <= 0 or h <= 0 or pixels.size() != w * h:
		return null
	var rgba = PackedByteArray()
	rgba.resize(w * h * 4)
	for i in range(pixels.size()):
		var idx = pixels[i]
		if idx >= pal.size():
			idx = 0
		var c = pal[idx]
		rgba[i * 4 + 0] = int(c.r * 255)
		rgba[i * 4 + 1] = int(c.g * 255)
		rgba[i * 4 + 2] = int(c.b * 255)
		rgba[i * 4 + 3] = int(c.a * 255)
	var img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, rgba)
	return img
