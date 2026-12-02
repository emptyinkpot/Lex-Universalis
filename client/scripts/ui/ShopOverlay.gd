# Overlay for a shop
extends Control

@onready var card_container: HBoxContainer = $CardContainer
@onready var artifact_container: VBoxContainer = $ArtifactContainer
@onready var consumable_container: VBoxContainer = $ConsumableContainer

@onready var continue_button: Button = $ContinueButton

@onready var map = $%Map

func _ready():
	Signals.combat_started.connect(_on_combat_started)
	
	Signals.map_location_selected.connect(_on_map_location_selected)
	Signals.shop_opened.connect(_on_shop_opened)
	
	Signals.card_purchased.connect(_on_card_purchased)
	Signals.artifact_purchased.connect(_on_artifact_purchased)
	Signals.consumable_purchased.connect(_on_consumable_purchased)
	Signals.run_started.connect(_on_run_started)
	Signals.run_ended.connect(_on_run_ended)

	continue_button.button_up.connect(_on_continue_button_up)

func populate_shop() -> void:
	clear_shop()
	
	var shop_data: ShopData = Global.get_shop_at_player_location()
	if shop_data == null:
		shop_data = Global.generate_shop_at_player_location()

	if shop_data != null:
		shop_data.visit_shop()	# ensure the shop is populated
		
		### populate shop cards
		var shop_cards: Array[CardData] = shop_data.shop_cards
		for card_data in shop_cards:
			# create card button asset
			var card_shop_button: BaseShopButton = Scenes.CARD_SHOP_BUTTON.instantiate()
			card_container.add_child(card_shop_button)
			
			# generate action payload
			var card_price: int = shop_data.get_shop_card_price(card_data)
			
			var purchase_card_action_data: Array[Dictionary] = [
				{
				Scripts.ACTION_SHOP_PURCHASE_ITEMS: {
					"card_data": card_data,
					"money_amount": card_price,
					}
				}
			]
			
			var purchase_card_action: BaseAction = ActionGenerator.create_actions(null, null, [], purchase_card_action_data, null)[0]
			
			# initialize button with payload
			card_shop_button.init(purchase_card_action)
		
		### populate shop artifacts
		var shop_artifacts: Array[ArtifactData] = shop_data.get_shop_artifact_options()
		for artifact_data in shop_artifacts:
			# create artifact button asset
			var artifact_shop_button: BaseShopButton = Scenes.ARTIFACT_SHOP_BUTTON.instantiate()
			artifact_container.add_child(artifact_shop_button)
			
			# generate action payload
			var artifact_id: String = artifact_data.object_id
			var artifact_price: int = shop_data.get_shop_artifact_price(artifact_id)
			
			var purchase_artifact_action_data: Array[Dictionary] = [
				{
				Scripts.ACTION_SHOP_PURCHASE_ITEMS: {
					"artifact_id": artifact_id,
					"money_amount": artifact_price,
					}
				}
			]
			
			var purchase_artifact_action: BaseAction = ActionGenerator.create_actions(null, null, [], purchase_artifact_action_data, null)[0]
			
			# initialize button with payload
			artifact_shop_button.init(purchase_artifact_action)
		
		### populate shop consumables
		for consumable_slot_index in shop_data.shop_consumable_slot_to_consumable_object_id.keys():
			# create consumable button asset
			var consumable_shop_button: BaseShopButton = Scenes.CONSUMABLE_SHOP_BUTTON.instantiate()
			consumable_container.add_child(consumable_shop_button)
			
			# generate action payload
			var consumable_object_id: String = shop_data.shop_consumable_slot_to_consumable_object_id[consumable_slot_index]
			var consumable_price: int = shop_data.get_shop_consumable_price(consumable_slot_index)
			
			var purchase_consumable_action_data: Array[Dictionary] = [
				{
				Scripts.ACTION_SHOP_PURCHASE_ITEMS: {
					"consumable_object_id": consumable_object_id,
					"consumable_slot_index": consumable_slot_index,
					"money_amount": consumable_price,
					}
				}
			]
			
			var purchase_consumable_action: BaseAction = ActionGenerator.create_actions(null, null, [], purchase_consumable_action_data, null)[0]
			
			# initialize button with payload
			consumable_shop_button.init(purchase_consumable_action)
		

func clear_shop():
	for child in card_container.get_children():
		child.queue_free()
	for child in artifact_container.get_children():
		child.queue_free()
	for child in consumable_container.get_children():
		child.queue_free()

func _on_combat_started(_event_id: String):
	visible = false
	clear_shop()

func _on_shop_opened():
	populate_shop()
	_update_shop_header_and_fit()
	LayoutService.present_overlay(self)

func _update_shop_header_and_fit() -> void:
	var header := get_node_or_null("ShopHeaderLabel") as Label
	if header and Global.player_data != null:
		header.text = "商店   |   金币: " + str(Global.player_data.player_money)
	# 防止商品卡过多时横向撑出 720 竖屏：根据卡片数量自动等比缩放
	var count: int = card_container.get_child_count()
	if count > 0:
		var available_w: float = 650.0
		var total_w: float = float(count) * 156.0 + float(maxi(0, count - 1)) * 10.0
		var s: float = clampf(available_w / maxf(1.0, total_w), 0.55, 1.0)
		for child in card_container.get_children():
			if child is Control:
				var c := child as Control
				c.scale = Vector2(s, s)
				c.custom_minimum_size = Vector2(156.0 * s, 250.0 * s)

func _on_card_purchased(_card_data: CardData):
	_repopulate_shop_after_actions_ended()

func _on_artifact_purchased(_artifact_data: ArtifactData):
	_repopulate_shop_after_actions_ended()

func _on_consumable_purchased(_consumable_object_id: String):
	_repopulate_shop_after_actions_ended()

func _repopulate_shop_after_actions_ended() -> void:
	if ActionHandler.actions_being_performed:
		await ActionHandler.actions_ended
	populate_shop()
	_update_shop_header_and_fit()

func _on_continue_button_up():
	visible = false
	# increment the act and potentially generate a new one
	if Global.is_end_of_act():
		if not Global.is_end_of_run():
			ActionGenerator.generate_next_act()

	if not Global.is_end_of_run():
		Global.player_data.player_values["location_completed"] = true
		FileLoader.autosave()
		map.can_travel = true
		map.show_map()
	else:
		Signals.run_victory.emit()

func _on_map_location_selected(_location_data: LocationData):
	visible = false

func _on_run_started():
	visible = false
	clear_shop()

func _on_run_ended():
	visible = false
	clear_shop()
