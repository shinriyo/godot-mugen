extends Node2D

var _custom_rect: Rect2 = Rect2()
var custom_rect: Rect2: get = get_custom_rect, set = set_custom_rect

func get_custom_rect() -> Rect2:
	return _custom_rect

func set_custom_rect(value: Rect2) -> void:
	if _custom_rect != value:
		_custom_rect = value
		queue_redraw()

func _draw():
	if _custom_rect:
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, _custom_rect)
		RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
	else:
		RenderingServer.canvas_item_set_clip(get_canvas_item(), false)
