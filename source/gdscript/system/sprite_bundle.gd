var images: Dictionary = {}

func _init(initial_images):
	if not initial_images:
		return
	images = initial_images

# Avoid "Invalid access to key '0' on Dictionary": normalize to Array before [0]/[1].
func _ensure_path_array(path):
	if path is Array or path is PackedInt32Array or path is PackedFloat32Array:
		if path.size() >= 2:
			return [path[0], path[1]]
		return []
	if path is Dictionary:
		var p0 = path.get(0, path.get("0", null))
		var p1 = path.get(1, path.get("1", null))
		if p0 != null and p1 != null:
			return [p0, p1]
		return []
	return []

func get_image(path: Array):
	path = _ensure_path_array(path)
	if path.size() < 2:
		return null
	var key = "%s-%s" % [path[0], path[1]]

	if not images.has(key):
		if path[0] >= 0:
			push_error("Missing image: %s" % [key])
		return null

	return self.images[key]

func create_texture(image, flags: int = 0):
	if image == null or not (image is Dictionary) or not image.has("image"):
		return create_placeholder_texture()
	var img = image["image"]
	if img == null or not (img is Image):
		return create_placeholder_texture()
	var sz = img.get_size()
	if sz.x <= 0 or sz.y <= 0:
		return create_placeholder_texture()
	var texture = ImageTexture.create_from_image(img)
	if not texture or texture.get_size() == Vector2.ZERO:
		return create_placeholder_texture()
	return texture

# 画像がない/空のとき用。Godot の "image is empty" を避け、キャラ・背景が読めないときも何か見えるようにする
func create_placeholder_texture():
	var img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.5, 0.8, 0.9))
	return ImageTexture.create_from_image(img)

func create_empty_texture():
	return create_placeholder_texture()

func create_sprite(path: Array, facing: int = 1):
	var image = self.get_image(path)
	var texture = self.create_texture(image)
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	if image:
		sprite.offset = Vector2(-image["x"], -image["y"])
		if facing == -1:
			sprite.offset.x = -image["image"].get_size().x - sprite.offset.x
			sprite.flip_h = true

	return sprite
