## 战斗特效控制器（client 表现层）。
## 通过监听全局 Signals 统一驱动受击闪白、震屏、斩击/护盾/碎盾爆发、出牌能量轨迹和目标高亮，
## 与 core/ 战斗规则解耦。
extends Node2D
class_name CombatVfxController

const HIT_FLASH_SHADER: Shader = preload("res://client/vfx/hit_flash.gdshader")

var _shake_target: Control = null
var _shake_base_offset_left: float = 0.0
var _shake_base_offset_top: float = 0.0
var _shake_base_offset_right: float = 0.0
var _shake_base_offset_bottom: float = 0.0
var _shake_time_left: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0

var _highlighted_enemy: Enemy = null
var _highlight_tween: Tween = null


## 轻量程序化 2D 爆发节点（支持斩击、受击火花、护盾波纹、碎盾碎片、出牌轨迹）。
class ProceduralBurst extends Node2D:
	var kind: String = "hit"
	var primary_color: Color = Color(1.0, 0.4, 0.25, 1.0)
	var secondary_color: Color = Color(1.0, 0.92, 0.72, 1.0)
	var duration: float = 0.32
	var elapsed: float = 0.0
	var max_radius: float = 78.0
	var target_offset: Vector2 = Vector2.ZERO
	var sparks: Array[Dictionary] = []

	func _ready() -> void:
		if kind in ["hit", "kill", "shatter", "block"]:
			var count: int = 10 if kind == "hit" else (16 if kind == "kill" else 8)
			for i in range(count):
				var angle: float = (TAU / float(count)) * float(i) + randf_range(-0.22, 0.22)
				sparks.append({
					"dir": Vector2.from_angle(angle),
					"speed": randf_range(0.65, 1.25) * max_radius,
					"length": randf_range(12.0, 26.0),
					"width": randf_range(2.2, 4.2),
				})

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var alpha: float = 1.0 - pow(t, 1.6)

		match kind:
			"hit", "kill":
				# 冲击波环
				var ring_r: float = lerpf(14.0, max_radius, ease_out)
				draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 32, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.75), lerpf(6.0, 1.2, t), true)
				# 交叉斩击弧光
				var slash_len: float = lerpf(24.0, max_radius * 1.15, ease_out)
				var s1: Vector2 = Vector2(-slash_len, -slash_len * 0.65)
				var e1: Vector2 = Vector2(slash_len, slash_len * 0.65)
				draw_line(s1, e1, Color(primary_color.r, primary_color.g, primary_color.b, alpha), lerpf(10.0, 1.5, t), true)
				draw_line(s1 * 0.75, e1 * 0.75, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), lerpf(4.5, 0.8, t), true)
				# 放射火花
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					var p_start: Vector2 = d * dist
					var p_end: Vector2 = d * (dist + s["length"] * (1.0 - t * 0.6))
					draw_line(p_start, p_end, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), s["width"] * (1.0 - t * 0.5), true)

			"shield":
				var r1: float = lerpf(26.0, max_radius, ease_out)
				var r2: float = lerpf(16.0, max_radius * 0.72, ease_out)
				draw_arc(Vector2.ZERO, r1, 0.0, TAU, 36, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.85), lerpf(6.0, 1.5, t), true)
				draw_arc(Vector2.ZERO, r2, 0.0, TAU, 28, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.6), lerpf(3.0, 0.8, t), true)

			"block":
				var r: float = lerpf(22.0, max_radius * 0.9, ease_out)
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.9), lerpf(7.0, 1.5, t), true)
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					draw_line(d * dist, d * (dist + s["length"] * 0.7), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 3.0, true)

			"shatter":
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					var c: Vector2 = d * dist + Vector2(0.0, 28.0 * t * t)
					var perp: Vector2 = Vector2(-d.y, d.x)
					var sz: float = 8.0 * (1.0 - t * 0.5)
					var shard := PackedVector2Array([
						c + d * sz,
						c + perp * (sz * 0.6),
						c - d * (sz * 0.7),
						c - perp * (sz * 0.6),
					])
					draw_colored_polygon(shard, Color(primary_color.r, primary_color.g, primary_color.b, alpha))

			"streak":
				var head: Vector2 = target_offset * ease_out
				var tail_t: float = clampf((t - 0.18) / 0.82, 0.0, 1.0)
				var tail_ease: float = 1.0 - pow(1.0 - tail_t, 2.5)
				var tail: Vector2 = target_offset * tail_ease
				draw_line(tail, head, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.45), 14.0, true)
				draw_line(tail, head, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 5.0, true)
				draw_circle(head, lerpf(10.0, 3.0, t), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha))


func setup(shake_target: Control) -> void:
	_shake_target = shake_target
	if _shake_target:
		_shake_base_offset_left = _shake_target.offset_left
		_shake_base_offset_top = _shake_target.offset_top
		_shake_base_offset_right = _shake_target.offset_right
		_shake_base_offset_bottom = _shake_target.offset_bottom


func _ready() -> void:
	z_index = 180
	Signals.combatant_damaged.connect(_on_combatant_damaged)
	Signals.combatant_block_added.connect(_on_combatant_block_added)
	Signals.combatant_blocked.connect(_on_combatant_blocked)
	Signals.combatant_block_broken.connect(_on_combatant_block_broken)
	Signals.enemy_killed.connect(_on_enemy_killed)
	Signals.card_play_started.connect(_on_card_play_started)
	Signals.combat_ended.connect(_on_combat_ended)
	Signals.run_ended.connect(_on_combat_ended)


func _process(delta: float) -> void:
	if _shake_time_left <= 0.0 or not is_instance_valid(_shake_target):
		return
	_shake_time_left = maxf(0.0, _shake_time_left - delta)
	if _shake_time_left <= 0.0:
		_restore_shake_offsets()
		return
	var ratio: float = _shake_time_left / maxf(0.001, _shake_duration)
	var amp: float = _shake_intensity * ratio
	var dx: float = randf_range(-amp, amp)
	var dy: float = randf_range(-amp, amp)
	_shake_target.offset_left = _shake_base_offset_left + dx
	_shake_target.offset_right = _shake_base_offset_right + dx
	_shake_target.offset_top = _shake_base_offset_top + dy
	_shake_target.offset_bottom = _shake_base_offset_bottom + dy


func trigger_screen_shake(intensity: float = 8.0, duration: float = 0.18) -> void:
	if not is_instance_valid(_shake_target):
		return
	if _shake_time_left <= 0.0:
		_shake_base_offset_left = _shake_target.offset_left
		_shake_base_offset_top = _shake_target.offset_top
		_shake_base_offset_right = _shake_target.offset_right
		_shake_base_offset_bottom = _shake_target.offset_bottom
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time_left = maxf(_shake_time_left, duration)


func play_card_cast_streak(origin_global: Vector2, target_global: Vector2, color: Color = Color(1.0, 0.78, 0.35, 1.0)) -> void:
	var burst := ProceduralBurst.new()
	burst.kind = "streak"
	burst.primary_color = color
	burst.secondary_color = Color(1.0, 0.97, 0.88, 1.0)
	burst.duration = 0.22
	burst.position = to_local(origin_global)
	burst.target_offset = to_local(target_global) - burst.position
	add_child(burst)


func set_enemy_target_highlight(enemy: Enemy) -> void:
	if _highlighted_enemy == enemy:
		return
	_clear_enemy_highlight()
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return
	_highlighted_enemy = enemy
	if is_instance_valid(enemy.sprite):
		_highlight_tween = create_tween()
		_highlight_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_highlight_tween.tween_property(enemy.sprite, "scale", Vector2(1.09, 1.09), 0.12)
		enemy.sprite.modulate = Color(1.18, 1.06, 0.96, 1.0)


func clear_enemy_target_highlight() -> void:
	_clear_enemy_highlight()


func _clear_enemy_highlight() -> void:
	if _highlight_tween and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null
	if is_instance_valid(_highlighted_enemy) and is_instance_valid(_highlighted_enemy.sprite):
		var spr: Sprite2D = _highlighted_enemy.sprite
		spr.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var reset_tw: Tween = create_tween()
		reset_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		reset_tw.tween_property(spr, "scale", Vector2.ONE, 0.1)
	_highlighted_enemy = null


func _on_combatant_damaged(combatant: BaseCombatant, unblocked_damage: int) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	var is_player: bool = combatant is Player
	_play_hit_flash(combatant, Color(1.0, 0.35, 0.30, 1.0) if is_player else Color(1.0, 0.96, 0.90, 1.0))
	_play_hit_recoil(combatant, 1.0 if is_player else -1.0)
	_spawn_burst("hit", center, Color(1.0, 0.32, 0.22, 1.0), Color(1.0, 0.92, 0.70, 1.0), 0.30, clampf(58.0 + float(unblocked_damage) * 2.2, 62.0, 115.0))
	var shake_amp: float = clampf(4.5 + float(unblocked_damage) * 0.45, 5.0, 14.0)
	if is_player:
		shake_amp *= 1.25
	trigger_screen_shake(shake_amp, 0.18)


func _on_combatant_block_added(combatant: BaseCombatant) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_spawn_burst("shield", center, Color(0.32, 0.76, 1.0, 1.0), Color(0.82, 0.96, 1.0, 1.0), 0.34, 82.0)
	if is_instance_valid(combatant.block):
		var base_scale: Vector2 = Vector2(0.25, 0.25)
		combatant.block.scale = base_scale * 1.45
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(combatant.block, "scale", base_scale, 0.22)


func _on_combatant_blocked(combatant: BaseCombatant, _damage_blocked: int) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_play_hit_flash(combatant, Color(0.55, 0.88, 1.0, 1.0), 0.14)
	_spawn_burst("block", center, Color(0.35, 0.82, 1.0, 1.0), Color(0.92, 0.98, 1.0, 1.0), 0.28, 74.0)
	trigger_screen_shake(3.5, 0.10)


func _on_combatant_block_broken(combatant: BaseCombatant) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_spawn_burst("shatter", center, Color(0.42, 0.84, 1.0, 1.0), Color(0.95, 0.99, 1.0, 1.0), 0.38, 92.0)
	trigger_screen_shake(7.0, 0.16)


func _on_enemy_killed(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	if _highlighted_enemy == enemy:
		_clear_enemy_highlight()
	var center: Vector2 = _get_combatant_center(enemy)
	_spawn_burst("kill", center, Color(1.0, 0.45, 0.20, 1.0), Color(1.0, 0.92, 0.55, 1.0), 0.46, 128.0)
	trigger_screen_shake(11.0, 0.24)


func _on_card_play_started(card_play_request: CardPlayRequest) -> void:
	if card_play_request == null or card_play_request.card_data == null:
		return
	var card_type: int = card_play_request.card_data.card_type
	var accent: Color = Color(1.0, 0.42, 0.28, 1.0)
	if card_type == CardData.CARD_TYPES.SKILL:
		accent = Color(0.36, 0.78, 1.0, 1.0)
	elif card_type == CardData.CARD_TYPES.POWER:
		accent = Color(1.0, 0.84, 0.34, 1.0)

	if is_instance_valid(card_play_request.selected_target):
		var target_center: Vector2 = _get_combatant_center(card_play_request.selected_target)
		_spawn_burst("shield" if card_type != CardData.CARD_TYPES.ATTACK else "hit", target_center, accent, Color(1.0, 0.96, 0.88, 1.0), 0.24, 54.0)


func _on_combat_ended() -> void:
	_clear_enemy_highlight()
	_shake_time_left = 0.0
	_restore_shake_offsets()


func _spawn_burst(kind: String, global_pos: Vector2, primary: Color, secondary: Color, duration: float, max_radius: float) -> void:
	var burst := ProceduralBurst.new()
	burst.kind = kind
	burst.primary_color = primary
	burst.secondary_color = secondary
	burst.duration = duration
	burst.max_radius = max_radius
	burst.position = to_local(global_pos)
	add_child(burst)


func _play_hit_flash(combatant: BaseCombatant, color: Color, duration: float = 0.18) -> void:
	if not is_instance_valid(combatant.sprite):
		return
	var spr: Sprite2D = combatant.sprite
	var mat := spr.material as ShaderMaterial
	if mat == null or mat.shader != HIT_FLASH_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = HIT_FLASH_SHADER
		spr.material = mat
	mat.set_shader_parameter("flash_color", color)
	mat.set_shader_parameter("flash_amount", 0.92)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(spr) and spr.material == mat:
			mat.set_shader_parameter("flash_amount", v), 0.92, 0.0, duration)


func _play_hit_recoil(combatant: BaseCombatant, dir_y: float) -> void:
	if not is_instance_valid(combatant.sprite):
		return
	var spr: Sprite2D = combatant.sprite
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", Vector2(randf_range(-10.0, 10.0), dir_y * 12.0), 0.06)
	tw.tween_property(spr, "scale", Vector2(1.12, 0.88), 0.06)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", Vector2.ZERO, 0.18)
	tw.tween_property(spr, "scale", Vector2.ONE, 0.18)


func _get_combatant_center(combatant: BaseCombatant) -> Vector2:
	if is_instance_valid(combatant.sprite):
		return combatant.sprite.global_position
	return combatant.global_position + combatant.size * 0.5


func _restore_shake_offsets() -> void:
	if not is_instance_valid(_shake_target):
		return
	_shake_target.offset_left = _shake_base_offset_left
	_shake_target.offset_top = _shake_base_offset_top
	_shake_target.offset_right = _shake_base_offset_right
	_shake_target.offset_bottom = _shake_base_offset_bottom
