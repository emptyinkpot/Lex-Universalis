extends Node

## LayoutService 负责运行时 UI 相对坐标适配、统一视觉样式与过场动效。
## 采用“锚点 + 相对比例（0.0~1.0）+ 容器 stretch_ratio”的弹性布局策略，
## 覆盖战斗界面与所有过场/结算/商店/地图/暂停/选牌弹窗，消除硬编码像素错位。

const DESIGN_SIZE: Vector2 = Vector2(720, 1280)
const MOBILE_WIDTH_THRESHOLD: float = 760.0
const SCREEN_MARGIN: float = 20.0


func refresh_from(node: Node) -> void:
	if not node:
		return
	var root := node.get_tree().current_scene
	if root:
		fit_root_controls(root)


## 统一的弹窗/过场柔和淡入与轻度弹入动效。
func present_overlay(overlay: Control) -> void:
	if not is_instance_valid(overlay):
		return
	overlay.visible = true
	if DisplayServer.get_name() == "headless":
		overlay.modulate.a = 1.0
		return
	overlay.modulate.a = 0.0
	var tw: Tween = overlay.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.20)
	var panel := overlay.get_node_or_null("Background2") as Control
	if is_instance_valid(panel):
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(0.95, 0.95)
		var ptw: Tween = panel.create_tween()
		ptw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		ptw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ptw.tween_property(panel, "scale", Vector2.ONE, 0.22)


func style_action_button(btn: Button, bg: Color, border: Color, hover_bg: Color, radius: int, font_size: int) -> void:
	_style_button(btn, bg, border, hover_bg, radius, font_size)


func fit_root_controls(root: Node) -> void:
	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	for child in root.get_children():
		if child is Control:
			fit_fullscreen_control(child, viewport_size)


func fit_fullscreen_control(control: Control, viewport_size: Vector2) -> void:
	var scale_factor: float = min(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	if scale_factor <= 0.0:
		scale_factor = 1.0
	var scaled_size: Vector2 = DESIGN_SIZE * scale_factor
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = (viewport_size - scaled_size) * 0.5
	control.size = DESIGN_SIZE
	control.scale = Vector2(scale_factor, scale_factor)
	control.custom_minimum_size = DESIGN_SIZE
	_fit_backgrounds(control)
	_fit_known_screens(control, DESIGN_SIZE)


func _fit_backgrounds(root: Control) -> void:
	for node in root.find_children("Background", "Control", true, false):
		var control := node as Control
		_fill_rect(control)


func _fit_known_screens(root: Control, viewport_size: Vector2) -> void:
	if root.name == "TitleScreen":
		_fit_title_screen(root, viewport_size)
	if root.name == "RunScreen":
		_fit_run_screen(root, viewport_size)


func _fit_title_screen(title_screen: Control, viewport_size: Vector2) -> void:
	_fit_main_menu(title_screen.get_node_or_null("MainMenu") as Control, viewport_size)
	_fit_new_run_menu(title_screen.get_node_or_null("NewRunMenu") as Control, viewport_size)
	_fit_codex_menu(title_screen.get_node_or_null("CodexMenu") as Control, viewport_size)


func _fit_run_screen(run_screen: Control, viewport_size: Vector2) -> void:
	_fit_combat_screen(run_screen.get_node_or_null("Combat") as Control, viewport_size)
	for screen_name in [
		"RestOverlay",
		"ShopOverlay",
		"DialogueOverlay",
		"RunSummaryOverlay",
		"RunStartOptions",
		"RewardOverlay",
		"CardSelectionOverlay",
		"CardDraftSelectionOverlay",
		"Map",
		"PauseOverlay",
	]:
		var screen := run_screen.get_node_or_null(screen_name) as Control
		if screen:
			_fill_rect(screen)
			_fit_backgrounds(screen)

	_fit_reward_overlay(run_screen.get_node_or_null("RewardOverlay") as Control)
	_fit_run_summary_overlay(run_screen.get_node_or_null("RunSummaryOverlay") as Control)
	_fit_shop_overlay(run_screen.get_node_or_null("ShopOverlay") as Control)
	_fit_rest_overlay(run_screen.get_node_or_null("RestOverlay") as Control)
	_fit_dialogue_overlay(run_screen.get_node_or_null("DialogueOverlay") as Control)
	_fit_run_start_options(run_screen.get_node_or_null("RunStartOptions") as Control)
	_fit_card_selection_overlay(run_screen.get_node_or_null("CardSelectionOverlay") as Control)
	_fit_card_draft_overlay(run_screen.get_node_or_null("CardDraftSelectionOverlay") as Control)
	_fit_map_overlay(run_screen.get_node_or_null("Map") as Control)
	_fit_pause_overlay(run_screen.get_node_or_null("PauseOverlay") as Control)


func _fit_combat_screen(combat: Control, _viewport_size: Vector2) -> void:
	if not combat:
		return
	_fill_rect(combat)

	var battle_layout := combat.get_node_or_null("BattleLayout") as VBoxContainer
	if battle_layout:
		_set_relative_rect(battle_layout, 0.02, 0.01, 0.98, 0.988)
		battle_layout.add_theme_constant_override("separation", 8)

	var top_bar := combat.get_node_or_null("BattleLayout/TopBar") as HBoxContainer
	if top_bar:
		top_bar.custom_minimum_size = Vector2(0.0, 62.0)
		top_bar.size_flags_vertical = Control.SIZE_FILL
		top_bar.add_theme_constant_override("separation", 10)

	var enemy_zone := combat.get_node_or_null("BattleLayout/EnemyZone") as VBoxContainer
	if enemy_zone:
		enemy_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
		enemy_zone.size_flags_stretch_ratio = 5.4
		enemy_zone.alignment = BoxContainer.ALIGNMENT_CENTER
		enemy_zone.add_theme_constant_override("separation", 18)

	var enemy_container := combat.get_node_or_null("BattleLayout/EnemyZone/EnemyContainer") as Control
	if enemy_container:
		enemy_container.custom_minimum_size = Vector2(640.0, 270.0)
		enemy_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		enemy_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		enemy_container.size_flags_stretch_ratio = 1.25

	var player_node := combat.get_node_or_null("BattleLayout/EnemyZone/Player") as Control
	if player_node:
		player_node.custom_minimum_size = Vector2(220.0, 210.0)
		player_node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var consumables := combat.get_node_or_null("BattleLayout/EnemyZone/Consumables") as Control
	if consumables:
		consumables.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var player_stats := combat.get_node_or_null("BattleLayout/PlayerStatsBar") as HBoxContainer
	if player_stats:
		player_stats.custom_minimum_size = Vector2(0.0, 56.0)
		player_stats.size_flags_vertical = Control.SIZE_FILL
		player_stats.alignment = BoxContainer.ALIGNMENT_CENTER
		_ensure_energy_bar(player_stats.get_node_or_null("Energy") as HBoxContainer)

	var hand_zone := combat.get_node_or_null("BattleLayout/HandZone") as MarginContainer
	if hand_zone:
		hand_zone.custom_minimum_size = Vector2(0.0, 250.0)
		hand_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hand_zone.size_flags_stretch_ratio = 2.9
		hand_zone.add_theme_constant_override("margin_left", 4)
		hand_zone.add_theme_constant_override("margin_right", 4)
		hand_zone.add_theme_constant_override("margin_top", 4)
		hand_zone.add_theme_constant_override("margin_bottom", 4)

	var bottom_bar := combat.get_node_or_null("BattleLayout/BottomBar") as HBoxContainer
	if bottom_bar:
		bottom_bar.custom_minimum_size = Vector2(0.0, 74.0)
		bottom_bar.size_flags_vertical = Control.SIZE_FILL
		bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		bottom_bar.add_theme_constant_override("separation", 10)
		_style_combat_bottom_bar(bottom_bar)

	var select_label := combat.get_node_or_null("SelectTargetLabel") as Label
	if select_label:
		_set_relative_rect(select_label, 0.18, 0.085, 0.82, 0.13)
		select_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		select_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		select_label.add_theme_font_size_override("font_size", 26)
		select_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
		select_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
		select_label.add_theme_constant_override("outline_size", 5)

	var chest := combat.get_node_or_null("Chest") as Control
	if chest:
		_set_relative_rect(chest, 0.34, 0.28, 0.66, 0.46)

	var shop := combat.get_node_or_null("Shop") as Control
	if shop:
		_set_relative_rect(shop, 0.34, 0.28, 0.66, 0.46)

	var card_picking := combat.get_node_or_null("CardPicking") as Control
	if card_picking:
		_set_relative_rect(card_picking, 0.06, 0.36, 0.94, 0.56)


func _fit_reward_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.04, 0.07, 0.78)
	var bg2 := overlay.get_node_or_null("Background2") as ColorRect
	if bg2:
		_set_relative_rect(bg2, 0.08, 0.16, 0.92, 0.82)
		bg2.color = Color(0.11, 0.12, 0.18, 0.96)
	var title := _ensure_overlay_title(overlay, "RewardTitleLabel", "战斗胜利 · 战利品", Color(1.0, 0.88, 0.46, 1.0), 30)
	_set_relative_rect(title, 0.10, 0.18, 0.90, 0.24)
	var container := overlay.get_node_or_null("RewardContainer") as VBoxContainer
	if container:
		_set_relative_rect(container, 0.14, 0.26, 0.86, 0.69)
		container.add_theme_constant_override("separation", 16)
	var btn := overlay.get_node_or_null("ContinueButton") as Button
	if btn:
		_set_relative_rect(btn, 0.22, 0.72, 0.78, 0.785)
		_style_button(btn, Color(0.76, 0.36, 0.16, 0.98), Color(1.0, 0.80, 0.42, 0.95), Color(0.88, 0.44, 0.20, 1.0), 14, 22)


func _fit_run_summary_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.03, 0.03, 0.06, 0.84)
	var bg2 := overlay.get_node_or_null("Background2") as ColorRect
	if bg2:
		_set_relative_rect(bg2, 0.08, 0.24, 0.92, 0.74)
		bg2.color = Color(0.11, 0.11, 0.16, 0.96)
	var victory := overlay.get_node_or_null("VictoryLabel") as Label
	if victory:
		_set_relative_rect(victory, 0.10, 0.30, 0.90, 0.46)
		victory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		victory.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		victory.add_theme_font_size_override("font_size", 58)
		victory.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38, 1.0))
		victory.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.02, 0.95))
		victory.add_theme_constant_override("outline_size", 8)
	var defeat := overlay.get_node_or_null("DefeatLabel") as Label
	if defeat:
		_set_relative_rect(defeat, 0.10, 0.30, 0.90, 0.46)
		defeat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		defeat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		defeat.add_theme_font_size_override("font_size", 58)
		defeat.add_theme_color_override("font_color", Color(0.96, 0.32, 0.30, 1.0))
		defeat.add_theme_color_override("font_outline_color", Color(0.14, 0.02, 0.02, 0.95))
		defeat.add_theme_constant_override("outline_size", 8)
	var btn := overlay.get_node_or_null("EndRunButton") as Button
	if btn:
		_set_relative_rect(btn, 0.20, 0.57, 0.80, 0.655)
		_style_button(btn, Color(0.20, 0.28, 0.42, 0.98), Color(0.58, 0.76, 0.98, 0.95), Color(0.28, 0.38, 0.56, 1.0), 14, 26)


func _fit_shop_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.04, 0.07, 0.80)
	var bg2 := overlay.get_node_or_null("Background2") as ColorRect
	if bg2:
		_set_relative_rect(bg2, 0.03, 0.05, 0.97, 0.95)
		bg2.color = Color(0.10, 0.11, 0.16, 0.96)
	var header := _ensure_overlay_title(overlay, "ShopHeaderLabel", "商店", Color(1.0, 0.88, 0.45, 1.0), 28)
	_set_relative_rect(header, 0.05, 0.065, 0.95, 0.115)
	var cards := overlay.get_node_or_null("CardContainer") as HBoxContainer
	if cards:
		_set_relative_rect(cards, 0.04, 0.135, 0.96, 0.45)
		cards.alignment = BoxContainer.ALIGNMENT_CENTER
		cards.add_theme_constant_override("separation", 10)
	var artifacts := overlay.get_node_or_null("ArtifactContainer") as VBoxContainer
	if artifacts:
		_set_relative_rect(artifacts, 0.06, 0.48, 0.48, 0.82)
		artifacts.add_theme_constant_override("separation", 14)
	var consumables := overlay.get_node_or_null("ConsumableContainer") as VBoxContainer
	if consumables:
		_set_relative_rect(consumables, 0.52, 0.48, 0.94, 0.82)
		consumables.add_theme_constant_override("separation", 14)
	var btn := overlay.get_node_or_null("ContinueButton") as Button
	if btn:
		_set_relative_rect(btn, 0.24, 0.855, 0.76, 0.925)
		_style_button(btn, Color(0.76, 0.36, 0.16, 0.98), Color(1.0, 0.80, 0.42, 0.95), Color(0.88, 0.44, 0.20, 1.0), 14, 22)


func _fit_rest_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.05, 0.04, 0.07, 0.84)
	var title := _ensure_overlay_title(overlay, "RestTitleLabel", "营火休整", Color(1.0, 0.78, 0.42, 1.0), 32)
	_set_relative_rect(title, 0.08, 0.10, 0.92, 0.17)
	var scroll := overlay.get_node_or_null("ScrollContainer") as Control
	if scroll:
		_set_relative_rect(scroll, 0.06, 0.19, 0.94, 0.79)
	var btn := overlay.get_node_or_null("ContinueButton") as Button
	if btn:
		_set_relative_rect(btn, 0.24, 0.83, 0.76, 0.90)
		_style_button(btn, Color(0.76, 0.36, 0.16, 0.98), Color(1.0, 0.80, 0.42, 0.95), Color(0.88, 0.44, 0.20, 1.0), 14, 22)


func _fit_dialogue_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.04, 0.07, 0.82)
	var bg2 := overlay.get_node_or_null("Background2") as ColorRect
	if bg2:
		_set_relative_rect(bg2, 0.05, 0.08, 0.95, 0.92)
		bg2.color = Color(0.10, 0.11, 0.16, 0.96)
	var tex := overlay.get_node_or_null("DialogueTextureRect") as TextureRect
	if tex:
		_set_relative_rect(tex, 0.16, 0.11, 0.84, 0.39)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var prompt := overlay.get_node_or_null("DialoguePromptLabel") as RichTextLabel
	if prompt:
		_set_relative_rect(prompt, 0.09, 0.41, 0.91, 0.62)
		prompt.add_theme_font_size_override("normal_font_size", 20)
	var options := overlay.get_node_or_null("DialogueOptionContainer") as VBoxContainer
	if options:
		_set_relative_rect(options, 0.09, 0.64, 0.91, 0.89)
		options.add_theme_constant_override("separation", 14)


func _fit_run_start_options(overlay: Control) -> void:
	if not overlay:
		return
	var container := overlay.get_node_or_null("StartingOptionContainer") as VBoxContainer
	if container:
		_set_relative_rect(container, 0.08, 0.32, 0.92, 0.78)
		container.add_theme_constant_override("separation", 16)


func _fit_card_selection_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.05, 0.08, 0.86)
	var lbl := overlay.get_node_or_null("CardPickLabel") as Label
	if lbl:
		_set_relative_rect(lbl, 0.06, 0.025, 0.94, 0.075)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 26)
		lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78, 1.0))
	var scroll := overlay.get_node_or_null("ScrollContainer") as Control
	if scroll:
		_set_relative_rect(scroll, 0.04, 0.09, 0.96, 0.87)
	var grid := overlay.get_node_or_null("ScrollContainer/MarginContainer/CardContainer") as GridContainer
	if grid:
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 18)
	var back_btn := overlay.get_node_or_null("BackButton") as Button
	if back_btn:
		_set_relative_rect(back_btn, 0.24, 0.895, 0.76, 0.955)
		_style_button(back_btn, Color(0.18, 0.21, 0.30, 0.96), Color(0.55, 0.64, 0.82, 0.88), Color(0.26, 0.31, 0.42, 1.0), 12, 20)
	var confirm_btn := overlay.get_node_or_null("ConfirmButton") as Button
	if confirm_btn:
		_set_relative_rect(confirm_btn, 0.24, 0.895, 0.76, 0.955)
		_style_button(confirm_btn, Color(0.18, 0.56, 0.36, 0.98), Color(0.54, 0.94, 0.72, 0.92), Color(0.24, 0.68, 0.44, 1.0), 12, 22)


func _fit_pause_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.03, 0.03, 0.06, 0.78)
	var bg2 := overlay.get_node_or_null("Background2") as ColorRect
	if bg2:
		_set_relative_rect(bg2, 0.14, 0.30, 0.86, 0.68)
		bg2.color = Color(0.11, 0.12, 0.18, 0.96)
		var vbox := bg2.get_node_or_null("VBoxContainer") as VBoxContainer
		if vbox:
			_set_relative_rect(vbox, 0.08, 0.12, 0.92, 0.88)
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_theme_constant_override("separation", 18)
			for child in vbox.get_children():
				if child is Button:
					_style_button(child as Button, Color(0.18, 0.22, 0.32, 0.96), Color(0.52, 0.64, 0.86, 0.88), Color(0.26, 0.32, 0.46, 1.0), 12, 22)


func _ensure_overlay_title(parent: Control, node_name: String, default_text: String, color: Color, font_size: int) -> Label:
	var lbl := parent.get_node_or_null(node_name) as Label
	if not lbl:
		lbl = Label.new()
		lbl.name = node_name
		lbl.text = default_text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(lbl)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	return lbl


func _ensure_energy_bar(energy_box: HBoxContainer) -> void:
	if not energy_box:
		return
	energy_box.add_theme_constant_override("separation", 10)
	var energy_label := energy_box.get_node_or_null("EnergyCount") as Label
	if energy_label:
		energy_label.add_theme_font_size_override("font_size", 24)
		energy_label.add_theme_color_override("font_color", Color(0.68, 0.94, 1.0, 1.0))
		energy_label.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.14, 0.95))
		energy_label.add_theme_constant_override("outline_size", 4)

	var bar := energy_box.get_node_or_null("EnergyBar") as ProgressBar
	if not bar:
		bar = ProgressBar.new()
		bar.name = "EnergyBar"
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(220.0, 18.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.min_value = 0.0
		bar.max_value = 3.0
		bar.value = 3.0
		var bg_style := StyleBoxFlat.new()
		bg_style.bg_color = Color(0.08, 0.12, 0.19, 0.95)
		bg_style.border_color = Color(0.24, 0.58, 0.80, 0.85)
		bg_style.set_border_width_all(2)
		bg_style.set_corner_radius_all(9)
		var fill_style := StyleBoxFlat.new()
		fill_style.bg_color = Color(0.22, 0.78, 0.96, 1.0)
		fill_style.set_corner_radius_all(7)
		bar.add_theme_stylebox_override("background", bg_style)
		bar.add_theme_stylebox_override("fill", fill_style)
		energy_box.add_child(bar)


func _style_combat_bottom_bar(bottom_bar: HBoxContainer) -> void:
	var draw_btn := bottom_bar.get_node_or_null("DrawPileButton") as Button
	var exhaust_btn := bottom_bar.get_node_or_null("ExhaustPileButton") as Button
	var end_btn := bottom_bar.get_node_or_null("EndTurnButton") as Button
	var discard_btn := bottom_bar.get_node_or_null("DiscardPileButton") as Button

	for btn in [draw_btn, exhaust_btn, end_btn, discard_btn]:
		if btn:
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0.0, 62.0)

	if draw_btn:
		draw_btn.size_flags_stretch_ratio = 1.0
		_style_button(draw_btn, Color(0.14, 0.21, 0.32, 0.95), Color(0.38, 0.64, 0.92, 0.85), Color(0.20, 0.30, 0.45, 0.98), 12, 16)
	if exhaust_btn:
		exhaust_btn.size_flags_stretch_ratio = 0.85
		_style_button(exhaust_btn, Color(0.20, 0.15, 0.28, 0.95), Color(0.62, 0.44, 0.86, 0.85), Color(0.28, 0.21, 0.38, 0.98), 12, 15)
	if end_btn:
		end_btn.size_flags_stretch_ratio = 1.35
		_style_button(end_btn, Color(0.76, 0.32, 0.16, 0.98), Color(1.0, 0.78, 0.38, 0.95), Color(0.88, 0.40, 0.20, 1.0), 14, 21)
	if discard_btn:
		discard_btn.size_flags_stretch_ratio = 1.0
		_style_button(discard_btn, Color(0.24, 0.19, 0.16, 0.95), Color(0.84, 0.62, 0.36, 0.85), Color(0.34, 0.27, 0.21, 0.98), 12, 16)


func _style_button(btn: Button, bg: Color, border: Color, hover_bg: Color, radius: int, font_size: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.2)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.16, 0.16, 0.19, 0.72)
	disabled.border_color = Color(0.32, 0.32, 0.38, 0.5)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0, 1.0))


func _fit_card_draft_overlay(overlay: Control) -> void:
	if not overlay:
		return
	var bg := overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.05, 0.08, 0.84)
	var title := _ensure_overlay_title(overlay, "DraftTitleLabel", "选择一张卡牌加入卡组", Color(1.0, 0.90, 0.54, 1.0), 28)
	_set_relative_rect(title, 0.08, 0.17, 0.92, 0.24)
	var card_container := overlay.get_node_or_null("CardContainer") as HBoxContainer
	if card_container:
		_set_relative_rect(card_container, 0.03, 0.28, 0.97, 0.66)
		card_container.alignment = BoxContainer.ALIGNMENT_CENTER
		card_container.add_theme_constant_override("separation", 16)
	var skip_btn := overlay.get_node_or_null("SkipButton") as Button
	if skip_btn:
		_set_relative_rect(skip_btn, 0.28, 0.73, 0.72, 0.795)
		_style_button(skip_btn, Color(0.22, 0.22, 0.28, 0.95), Color(0.58, 0.62, 0.74, 0.85), Color(0.30, 0.30, 0.38, 1.0), 12, 20)


func _fit_map_overlay(map_overlay: Control) -> void:
	if not map_overlay:
		return
	var bg := map_overlay.get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.04, 0.04, 0.07, 0.82)
	var bg2 := map_overlay.get_node_or_null("Background2") as Control
	if bg2:
		_set_relative_rect(bg2, 0.03, 0.075, 0.97, 0.965)
	var back_btn := map_overlay.get_node_or_null("BackButton") as Button
	if back_btn:
		_set_relative_rect(back_btn, 0.34, 0.02, 0.66, 0.062)
		_style_button(back_btn, Color(0.18, 0.20, 0.28, 0.95), Color(0.55, 0.62, 0.78, 0.85), Color(0.26, 0.30, 0.40, 1.0), 10, 18)
	var scroll := map_overlay.get_node_or_null("ScrollContainer") as Control
	if scroll:
		_set_relative_rect(scroll, 0.04, 0.085, 0.96, 0.955)


func _fit_main_menu(main_menu: Control, _viewport_size: Vector2) -> void:
	if not main_menu:
		return
	_fill_rect(main_menu)
	var title := main_menu.get_node_or_null("Label") as Label
	if title:
		_set_relative_rect(title, 0.06, 0.09, 0.94, 0.20)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var buttons := main_menu.get_node_or_null("VBoxContainer") as VBoxContainer
	if buttons:
		_set_relative_rect(buttons, 0.20, 0.52, 0.80, 0.84)
		buttons.add_theme_constant_override("separation", 12)


func _fit_new_run_menu(new_run_menu: Control, viewport_size: Vector2) -> void:
	if not new_run_menu:
		return
	_fill_rect(new_run_menu)
	_set_relative_rect(new_run_menu.get_node_or_null("CharacterButtonContainer") as Control, 0.04, 0.42, 0.96, 0.62)
	_set_relative_rect(new_run_menu.get_node_or_null("CustomRunModifierButtonContainer") as Control, 0.04, 0.65, 0.96, 0.80)
	_set_relative_rect(new_run_menu.get_node_or_null("SeedInput") as Control, 0.04, 0.82, 0.96, 0.865)
	_set_relative_rect(new_run_menu.get_node_or_null("StartRunButton") as Control, 0.22, 0.885, 0.78, 0.93)
	_set_relative_rect(new_run_menu.get_node_or_null("BackButton") as Control, 0.22, 0.94, 0.78, 0.98)
	_fit_card_grid(new_run_menu.get_node_or_null("CharacterButtonContainer/GridContainer") as GridContainer, viewport_size)


func _fit_codex_menu(codex_menu: Control, viewport_size: Vector2) -> void:
	if not codex_menu:
		return
	_fill_rect(codex_menu)
	_set_relative_rect(codex_menu.get_node_or_null("ScrollContainer") as Control, 0.04, 0.03, 0.96, 0.90)
	_set_relative_rect(codex_menu.get_node_or_null("BackButton") as Control, 0.22, 0.925, 0.78, 0.975)
	_fit_card_grid(codex_menu.get_node_or_null("ScrollContainer/MarginContainer/CodexCardContainer") as GridContainer, viewport_size)


func _set_relative_rect(control: Control, ax1: float, ay1: float, ax2: float, ay2: float, pad_l: float = 0.0, pad_t: float = 0.0, pad_r: float = 0.0, pad_b: float = 0.0) -> void:
	if not control:
		return
	control.anchor_left = ax1
	control.anchor_top = ay1
	control.anchor_right = ax2
	control.anchor_bottom = ay2
	control.offset_left = pad_l
	control.offset_top = pad_t
	control.offset_right = pad_r
	control.offset_bottom = pad_b


func _fill_rect(control: Control) -> void:
	_set_relative_rect(control, 0.0, 0.0, 1.0, 1.0)


func _fit_card_grid(grid: GridContainer, viewport_size: Vector2) -> void:
	if not grid:
		return
	grid.columns = 2 if viewport_size.x < MOBILE_WIDTH_THRESHOLD else 4
