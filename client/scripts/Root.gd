extends Node2D

const PORTRAIT_ASPECT := 720.0 / 1280.0
const TARGET_USABLE_HEIGHT_RATIO := 0.85
const TARGET_USABLE_WIDTH_RATIO := 0.90

func _ready() -> void:
	_fit_desktop_window()
	get_viewport().size_changed.connect(_apply_mobile_layout)
	call_deferred("_apply_mobile_layout")

func _fit_desktop_window() -> void:
	# 无头模式或移动端不调整桌面窗口尺寸。
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return

	var screen_id: int = DisplayServer.window_get_current_screen()
	var usable_rect: Rect2i = DisplayServer.screen_get_usable_rect(screen_id)
	if usable_rect.size.x <= 0 or usable_rect.size.y <= 0:
		return

	var raw_deco: Vector2i = DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	var deco_size := Vector2i(maxi(0, raw_deco.x), maxi(0, raw_deco.y))

	var max_content_height: int = maxi(320, int(round(usable_rect.size.y * TARGET_USABLE_HEIGHT_RATIO)) - deco_size.y)
	var max_content_width: int = maxi(180, int(round(usable_rect.size.x * TARGET_USABLE_WIDTH_RATIO)) - deco_size.x)
	var target_height: int = mini(max_content_height, int(round(max_content_width / PORTRAIT_ASPECT)))
	var target_width: int = int(round(target_height * PORTRAIT_ASPECT))

	DisplayServer.window_set_size(Vector2i(target_width, target_height))

	var total_size := Vector2i(target_width, target_height) + deco_size
	var target_pos := usable_rect.position + (usable_rect.size - total_size) / 2
	target_pos.x = maxi(usable_rect.position.x, target_pos.x)
	target_pos.y = maxi(usable_rect.position.y + deco_size.y, target_pos.y)
	DisplayServer.window_set_position(target_pos)

func _apply_mobile_layout() -> void:
	LayoutService.fit_root_controls(self)
