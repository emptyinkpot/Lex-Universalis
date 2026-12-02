extends Control

@onready var victory_label = $VictoryLabel
@onready var defeat_label = $DefeatLabel

@onready var end_run_button = $EndRunButton

var player_run_end_state: int = Global.RUN_ENDS.QUIT # store if the player won or lost in the ui

func _ready():
	end_run_button.button_up.connect(_on_end_run_button_up)
	Signals.combat_ended.connect(_on_combat_ended)
	Signals.run_started.connect(_on_run_started)
	Signals.run_ended.connect(_on_run_ended)
	Signals.run_victory.connect(_on_run_victory)
	Signals.player_death_animation_finished.connect(_on_player_death_animation_finished)

func _on_combat_ended():
	var player_node: Player = Global.get_player()
	if player_node != null and player_node.is_alive() and Global.is_end_of_run():
		Signals.run_victory.emit()

func _on_run_started():
	visible = false

func _on_run_ended():
	visible = false

func _on_run_victory():
	victory_label.visible = true
	defeat_label.visible = false
	player_run_end_state = Global.RUN_ENDS.VICTORY
	LayoutService.present_overlay(self)
	_animate_banner(victory_label)

func _on_player_death_animation_finished(_player: Player):
	victory_label.visible = false
	defeat_label.visible = true
	player_run_end_state = Global.RUN_ENDS.LOSS
	LayoutService.present_overlay(self)
	_animate_banner(defeat_label)

func _animate_banner(label: Label) -> void:
	if not is_instance_valid(label):
		return
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.6, 0.6)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2(1.06, 1.06), 0.28)
	tw.tween_property(label, "scale", Vector2.ONE, 0.16)

func _on_end_run_button_up():
	visible = false
	Global.end_run(player_run_end_state)
